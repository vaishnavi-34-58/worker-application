import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sevanest_worker_app/core/config/support_contact_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/services/location_service.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_summary_model.dart';
import 'package:sevanest_worker_app/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/screens/attendance_status_screen.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_category_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/domain/repositories/support_repository.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_screen.dart';

class _StubTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'jwt';

  @override
  Future<String?> getRefreshToken() async => 'ref';

  @override
  Future<String?> getWorkerId() async => 'w_1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _ThrowingHttp extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw const SocketException('Failed host lookup');
  }
}

class _SequenceSupportRepo implements SupportRepository {
  int getTicketsCalls = 0;
  bool failNext = false;
  Completer<void>? holdNext;
  List<SupportTicketModel> ticketsToReturn = const [
    SupportTicketModel(
      id: 't_1',
      category: 'APP_PROBLEM',
      subject: 'Cached ticket',
      description: 'Existing cached support request',
      status: 'OPEN',
      createdAt: '2026-12-24T10:00:00Z',
    ),
  ];

  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async {
    getTicketsCalls += 1;
    if (holdNext != null) {
      await holdNext!.future;
    }
    if (failNext) {
      throw const NetworkFailure(
        message: 'No internet connection. Please check your network.',
      );
    }
    return ticketsToReturn;
  }

  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeNotificationsRepo implements NotificationsRepository {
  @override
  Future<int> getUnreadCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubLocationService extends LocationService {
  _StubLocationService(this.coords);
  final LocationCoordinates? coords;

  @override
  Future<LocationCoordinates?> tryGetCurrentPositionIfSupported() async =>
      coords;
}

class _FakeWorkBookingRepo implements WorkBookingRepository {
  _FakeWorkBookingRepo(this.booking);
  final WorkBookingModel booking;

  @override
  Future<WorkBookingModel?> getBookingById(String bookingId) async => booking;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeAttendanceRepo implements AttendanceRepository {
  int checkInCalls = 0;

  @override
  Future<List<AttendanceRecordModel>> getAttendanceHistory(
    String bookingId,
  ) async => const [];

  @override
  Future<AttendanceSummaryModel?> getAttendanceSummary(
    String bookingId, {
    String? month,
  }) async => null;

  @override
  Future<AttendanceRecordModel?> checkIn(String bookingId) async {
    checkInCalls += 1;
    return AttendanceRecordModel(
      id: 'att_1',
      bookingId: bookingId,
      bookingReference: '#BK-01A11EF8',
      date: DateTime(2026, 12, 28),
      status: 'PRESENT',
      checkInTime: '09:00',
      idempotencyKey: 'idem-1',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

WorkBookingModel _activeBooking({double? latitude, double? longitude}) {
  return WorkBookingModel(
    id: '01a11ef8-0000-0000-0000-000000000001',
    referenceId: '#BK-01A11EF8',
    title: 'House Maid',
    customerName: 'Harish Balakrishnan',
    area: 'Banjara Hills, Hyderabad',
    status: 'ACTIVE',
    dateDescription: 'Today, 28 Dec 2026',
    monthlyRetainer: 6000,
    scheduleTime: '09:00 - 13:00',
    latitude: latitude,
    longitude: longitude,
  );
}

void main() {
  group('TC_NET_003 / DEF-013: Support Offline Refresh & Retry', () {
    test(
      'SupportRepositoryImpl.getTickets propagates network errors instead of swallowing them',
      () async {
        final client = ApiClient(
          httpClient: _ThrowingHttp(),
          tokenStorage: _StubTokenStorage(),
        );
        final repo = SupportRepositoryImpl(apiClient: client);

        await expectLater(
          () => repo.getTickets(),
          throwsA(isA<NetworkFailure>()),
        );
      },
    );

    testWidgets(
      'Offline Support refresh shows error feedback, preserves cached tickets, blocks duplicate refresh, and retries cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final supportRepo = _SequenceSupportRepo();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(supportRepo),
              notificationsRepositoryProvider.overrideWithValue(
                _FakeNotificationsRepo(),
              ),
              supportContactProvider.overrideWith(
                (ref) async => const SupportContactConfig(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const SupportScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cached ticket'), findsOneWidget);
        expect(supportRepo.getTicketsCalls, 1);

        // Simulate offline refresh with duplicate tap while in-flight
        supportRepo.failNext = true;
        supportRepo.holdNext = Completer<void>();

        await tester.tap(find.byKey(const Key('supportRefreshButton')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('supportRefreshButton')));
        await tester.pump();

        expect(supportRepo.getTicketsCalls, 2);

        supportRepo.holdNext!.complete();
        supportRepo.holdNext = null;
        await tester.pumpAndSettle();

        // Error feedback shown and cached ticket still visible
        expect(find.byKey(const Key('supportErrorBanner')), findsOneWidget);
        expect(
          find.byKey(const Key('supportRefreshErrorSnackBar')),
          findsOneWidget,
        );
        expect(find.text('Cached ticket'), findsOneWidget);

        // Restore connectivity and retry
        supportRepo.failNext = false;
        await tester.tap(find.byKey(const Key('supportRefreshButton')));
        await tester.pumpAndSettle();

        expect(supportRepo.getTicketsCalls, 3);
        expect(find.byKey(const Key('supportErrorBanner')), findsNothing);
        expect(find.text('Cached ticket'), findsOneWidget);
      },
    );
  });

  group('TC_ATT_008: Attendance GPS Geofence & Missing Coordinates Guard', () {
    testWidgets(
      'Blocks check-in when worker is ~500 km away (Bengaluru vs Banjara Hills, Hyderabad)',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final attRepo = _FakeAttendanceRepo();
        final bookingRepo = _FakeWorkBookingRepo(
          _activeBooking(latitude: 17.4156, longitude: 78.4347),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                // Bengaluru coordinates (~500 km from Hyderabad)
                _StubLocationService(
                  const LocationCoordinates(
                    latitude: 12.9716,
                    longitude: 77.5946,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a11ef8-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A11EF8',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pumpAndSettle();

        expect(attRepo.checkInCalls, 0);
        expect(
          find.textContaining('away from the shift location'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Blocks check-in when booking coordinates are missing instead of bypassing GPS verification',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final attRepo = _FakeAttendanceRepo();
        final bookingRepo = _FakeWorkBookingRepo(
          _activeBooking(latitude: null, longitude: null),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(bookingRepo),
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              locationServiceProvider.overrideWithValue(
                _StubLocationService(
                  const LocationCoordinates(
                    latitude: 12.9716,
                    longitude: 77.5946,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: AttendanceStatusScreen(
                bookingId: '01a11ef8-0000-0000-0000-000000000001',
                bookingReference: '#BK-01A11EF8',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pumpAndSettle();

        expect(attRepo.checkInCalls, 0);
        expect(
          find.textContaining('Booking location coordinates are unavailable'),
          findsOneWidget,
        );
      },
    );
  });
}
