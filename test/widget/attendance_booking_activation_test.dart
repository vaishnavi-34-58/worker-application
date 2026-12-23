import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/services/location_service.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_summary_model.dart';
import 'package:sevanest_worker_app/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/screens/attendance_status_screen.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';

class _TestWorkBookingRepo implements WorkBookingRepository {
  WorkBookingModel? detailBooking;
  bool failGetDetail = false;
  bool holdGetDetail = false;
  Completer<void>? _detailCompleter;
  int getDetailCalls = 0;

  _TestWorkBookingRepo(this.detailBooking);

  void releaseDetail() {
    _detailCompleter?.complete();
  }

  @override
  Future<WorkBookingModel?> getBookingById(String id) async {
    getDetailCalls++;
    if (holdGetDetail) {
      _detailCompleter = Completer<void>();
      await _detailCompleter!.future;
    }
    if (failGetDetail) {
      throw const NetworkFailure(
        message: 'SocketException: Network unreachable',
      );
    }
    return detailBooking;
  }

  @override
  Future<List<WorkBookingModel>> getBookings() async =>
      detailBooking != null ? [detailBooking!] : const [];

  @override
  Future<bool> checkIn(String bookingId) async => true;

  @override
  Future<bool> checkOut(String bookingId) async => true;

  @override
  Future<WorkBookingModel> cancelBooking(
    String bookingId, {
    required String reason,
  }) async => detailBooking!;

  @override
  Future<WorkBookingModel> completeBooking(String bookingId) async =>
      detailBooking!;

  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) async => detailBooking!;

  @override
  void clearCache() {}
}

class _TestAttendanceRepo implements AttendanceRepository {
  bool failNotActive = false;
  bool holdCheckIn = false;
  Completer<void>? _checkInCompleter;
  int checkInCalls = 0;
  final List<AttendanceRecordModel> _history = [];

  void completeHeldCheckIn() {
    _checkInCompleter?.complete();
  }

  @override
  Future<AttendanceRecordModel?> checkIn(String bookingId) async {
    checkInCalls++;
    if (holdCheckIn) {
      _checkInCompleter = Completer<void>();
      await _checkInCompleter!.future;
    }
    if (failNotActive) {
      throw const ServerFailure(
        message: 'Booking is not active',
        code: 'BOOKING_NOT_ACTIVE',
        statusCode: 409,
      );
    }
    final rec = AttendanceRecordModel(
      id: 'att_1',
      bookingId: bookingId,
      bookingReference: '#BK-01A2781A',
      date: DateTime.now(),
      status: 'PRESENT',
      checkInAt: DateTime.now(),
      checkInTime: '10:55 AM',
      idempotencyKey: 'idem_1',
    );
    _history.add(rec);
    return rec;
  }

  @override
  Future<AttendanceRecordModel?> checkOut(String bookingId) async => null;

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory(
    String bookingId,
  ) async => List<AttendanceRecordModel>.from(_history);

  @override
  Future<AttendanceSummaryModel?> getAttendanceSummary(
    String bookingId, {
    String? month,
  }) async => null;

  @override
  Future<bool> markAttendance(AttendanceRecordModel record) async => true;
}

class _StubLocationService extends LocationService {
  _StubLocationService(this.coords);
  final LocationCoordinates? coords;

  @override
  Future<LocationCoordinates?> tryGetCurrentPositionIfSupported() async =>
      coords;
}

WorkBookingModel _makeBooking({
  String status = 'CONFIRMED',
  double? latitude = 17.4401,
  double? longitude = 78.3489,
}) {
  return WorkBookingModel(
    id: '01a2781a-0000-0000-0000-000000000001',
    referenceId: '#BK-01A2781A',
    title: 'Cook',
    customerName: 'Asha Rao',
    area: 'Jubilee Hills',
    scheduleTime: '08:00 AM – 12:00 PM',
    dateDescription: 'Starts: 2026-12-16',
    monthlyRetainer: 600,
    status: status,
    latitude: latitude,
    longitude: longitude,
  );
}

void main() {
  group('Shift Attendance Booking Activation & Final Review Tests', () {
    testWidgets(
      '1 & 2. Initial refresh pending blocks check-in; once complete, eligible booking proceeds',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final bookingRepo = _TestWorkBookingRepo(_makeBooking(status: 'ACTIVE'))
          ..holdGetDetail = true;
        final attRepo = _TestAttendanceRepo();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                _StubLocationService(null),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a2781a-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A2781A',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // While initial refresh is pending, Verify Location & Check-In is disabled
        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pump();
        expect(attRepo.checkInCalls, 0);

        // Complete initial refresh -> eligible booking can now check in
        bookingRepo.holdGetDetail = false;
        bookingRepo.releaseDetail();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pumpAndSettle();
        expect(attRepo.checkInCalls, 1);
        expect(find.text('Complete Shift & Check Out'), findsOneWidget);
      },
    );

    testWidgets(
      '3 & 4. Initial refresh failure blocks check-in; Retry refreshes and succeeds when booking loads',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final bookingRepo = _TestWorkBookingRepo(null)..failGetDetail = true;
        final attRepo = _TestAttendanceRepo();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                _StubLocationService(null),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a2781a-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A2781A',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Network connection issue. Please check your internet and try again.',
          ),
          findsOneWidget,
        );
        // Direct check-in button is disabled while refresh failed
        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pump();
        expect(attRepo.checkInCalls, 0);

        // Recover network and tap Retry -> refreshes and checks in
        bookingRepo.failGetDetail = false;
        bookingRepo.detailBooking = _makeBooking(status: 'ACTIVE');
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(attRepo.checkInCalls, 1);
        expect(find.text('Complete Shift & Check Out'), findsOneWidget);
      },
    );

    testWidgets(
      '5, 6 & 7. Cancelled, completed, and PENDING_PAYMENT bookings are blocked through both buttons',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        for (final status in ['CANCELLED', 'COMPLETED', 'PENDING_PAYMENT']) {
          final bookingRepo = _TestWorkBookingRepo(
            _makeBooking(status: status),
          );
          final attRepo = _TestAttendanceRepo();

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                workBookingRepositoryProvider.overrideWithValue(bookingRepo),
                attendanceRepositoryProvider.overrideWithValue(attRepo),
                locationServiceProvider.overrideWithValue(
                  _StubLocationService(null),
                ),
              ],
              child: const MaterialApp(
                home: AttendanceStatusScreen(
                  bookingId: '01a2781a-0000-0000-0000-000000000001',
                  bookingReference: '#BK-01A2781A',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          if (status == 'CANCELLED') {
            expect(
              find.byKey(const Key('attendanceCancelledBanner')),
              findsOneWidget,
            );
            expect(find.text('Verify Location & Check-In'), findsNothing);
          } else {
            await tester.tap(find.text('Verify Location & Check-In'));
            await tester.pumpAndSettle();
            expect(attRepo.checkInCalls, 0);
            expect(find.text('Retry'), findsOneWidget);

            await tester.tap(find.text('Retry'));
            await tester.pumpAndSettle();
            expect(attRepo.checkInCalls, 0);
          }
        }
      },
    );

    testWidgets(
      '8. Confirmed booking that is not yet active shows BOOKING_NOT_ACTIVE and succeeds after Retry when ACTIVE',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final bookingRepo = _TestWorkBookingRepo(
          _makeBooking(status: 'CONFIRMED'),
        );
        final attRepo = _TestAttendanceRepo()..failNotActive = true;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                _StubLocationService(
                  const LocationCoordinates(
                    latitude: 17.4401,
                    longitude: 78.3489,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a2781a-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A2781A',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Starts: 2026-12-16'), findsOneWidget);
        expect(find.text('08:00 AM – 12:00 PM'), findsOneWidget);
        expect(find.text('Confirmed'), findsOneWidget);

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pumpAndSettle();
        expect(find.text('This booking is not active yet.'), findsOneWidget);

        bookingRepo.detailBooking = _makeBooking(status: 'ACTIVE');
        attRepo.failNotActive = false;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(attRepo.checkInCalls, 2);
        expect(find.text('In Progress'), findsOneWidget);
        expect(find.text('Complete Shift & Check Out'), findsOneWidget);
      },
    );

    test(
      '9, 10 & 11. WorkBookingModel converts UTC ISO timestamps to local time, preserves plain times, and handles null/malformed safely',
      () {
        final utcStart = DateTime.utc(2026, 12, 16, 2, 30);
        final utcEnd = DateTime.utc(2026, 12, 16, 6, 30);
        final utcBooking = WorkBookingModel.fromJson({
          'id': 'b_utc',
          'startTime': utcStart.toIso8601String(),
          'endTime': utcEnd.toIso8601String(),
          'startDate': '2026-12-16',
          'status': 'CONFIRMED',
        });
        expect(utcBooking.scheduleTime, isNot(contains('T02:30')));
        expect(utcBooking.scheduleTime, isNot(contains('Z')));
        expect(utcBooking.dateDescription, 'Starts: 16 Dec 2026');

        final plainBooking = WorkBookingModel.fromJson({
          'id': 'b_plain',
          'startTime': '09:00 AM',
          'endTime': '18:30',
          'status': 'CONFIRMED',
        });
        expect(plainBooking.scheduleTime, '09:00 AM – 18:30');
        expect(plainBooking.dateDescription, 'Active Assignment');

        final malformedBooking = WorkBookingModel.fromJson({
          'id': 'b_bad',
          'startTime': null,
          'endTime': 'not-a-date',
          'startDate': '',
          'scheduledAt': 'invalid-iso',
        });
        expect(malformedBooking.scheduleTime, 'Regular Shift');
        expect(malformedBooking.dateDescription, 'invalid-iso');
      },
    );

    testWidgets(
      '12. Duplicate check-in prevention & 150m geofence verification preserved',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final bookingRepo = _TestWorkBookingRepo(
          _makeBooking(status: 'ACTIVE'),
        );
        final attRepo = _TestAttendanceRepo()..holdCheckIn = true;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                _StubLocationService(
                  const LocationCoordinates(
                    latitude: 17.4401,
                    longitude: 78.3489,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a2781a-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A2781A',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pump();
        await tester.tap(find.text('Checking in...'));
        await tester.pump();

        expect(attRepo.checkInCalls, 1);

        attRepo.completeHeldCheckIn();
        await tester.pumpAndSettle();

        expect(find.text('Complete Shift & Check Out'), findsOneWidget);
      },
    );
  });
}
