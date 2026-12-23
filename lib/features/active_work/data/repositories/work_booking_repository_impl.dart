import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';

class WorkBookingRepositoryImpl implements WorkBookingRepository {
  final ApiClient _apiClient;

  WorkBookingRepositoryImpl(this._apiClient);

  List<WorkBookingModel> _cache = const [];

  @override
  void clearCache() {
    _cache = const [];
  }

  @override
  Future<List<WorkBookingModel>> getBookings() async {
    final res = await _apiClient.get('/api/v1/workers/me/bookings');
    final rawList = res is Map<String, dynamic>
        ? (res['data'] ?? res['items'])
        : res;
    if (rawList is List) {
      final list = rawList
          .whereType<Map<String, dynamic>>()
          .map(WorkBookingModel.fromJson)
          .toList();
      _cache = list;
      return list;
    }
    _cache = const [];
    return const [];
  }

  @override
  Future<WorkBookingModel?> getBookingById(String id) async {
    try {
      final res = await _apiClient.get('/api/v1/workers/me/bookings/$id');
      final data = res is Map<String, dynamic> ? (res['data'] ?? res) : null;
      if (data is Map<String, dynamic>) {
        return WorkBookingModel.fromJson(data);
      }
      return null;
    } on NotFoundFailure {
      return null;
    } on UnauthorizedFailure {
      rethrow;
    } on AccountRestrictedFailure {
      rethrow;
    } catch (_) {
      for (final booking in _cache) {
        if (booking.id == id) {
          return booking;
        }
      }
      rethrow;
    }
  }

  @override
  Future<bool> checkIn(String bookingId) async {
    try {
      await _apiClient.post(
        '/api/v1/workers/me/attendance/bookings/$bookingId/check-in',
      );
    } on Failure catch (e) {
      final isAlreadyCheckedIn =
          e.statusCode == 409 &&
          (e.code == 'ATTENDANCE_ALREADY_RECORDED' ||
              e.message.toUpperCase().contains('ATTENDANCE_ALREADY_RECORDED') ||
              e.message.toLowerCase().contains('already'));
      if (!isAlreadyCheckedIn) rethrow;
    }
    try {
      await _apiClient.post('/api/v1/workers/me/bookings/$bookingId/start');
    } on Failure catch (e) {
      if (e.statusCode != 409) rethrow;
    }
    _updateLocalStatus(bookingId, 'IN_PROGRESS');
    return true;
  }

  @override
  Future<bool> checkOut(String bookingId) async {
    try {
      await _apiClient.post(
        '/api/v1/workers/me/attendance/bookings/$bookingId/check-out',
      );
      return true;
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) async {
    final res = await _apiClient.put(
      '/api/v1/workers/me/bookings/$bookingId/slot-proposal',
      body: {
        'proposedAt': proposedAt,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    final resMap = ApiClient.expectJsonMap(res, context: 'propose slot');
    final data = ApiClient.expectJsonMap(
      resMap['data'] ?? resMap,
      context: 'propose slot',
    );
    final updated = WorkBookingModel.fromJson(data);
    _updateLocalModel(updated);
    return updated;
  }

  @override
  Future<WorkBookingModel> completeBooking(String bookingId) async {
    final res = await _apiClient.post(
      '/api/v1/workers/me/bookings/$bookingId/complete',
    );
    final resMap = ApiClient.expectJsonMap(res, context: 'complete booking');
    final data = ApiClient.expectJsonMap(
      resMap['data'] ?? resMap,
      context: 'complete booking',
    );
    final updated = WorkBookingModel.fromJson(data);
    _updateLocalModel(updated);
    return updated;
  }

  @override
  Future<WorkBookingModel> cancelBooking(
    String bookingId, {
    required String reason,
  }) async {
    final res = await _apiClient.post(
      '/api/v1/workers/me/bookings/$bookingId/cancel',
      body: {'reason': reason.trim()},
    );
    final resMap = ApiClient.expectJsonMap(res, context: 'cancel booking');
    final data = ApiClient.expectJsonMap(
      resMap['data'] ?? resMap,
      context: 'cancel booking',
    );
    final updated = WorkBookingModel.fromJson(data);
    _updateLocalModel(updated);
    return updated;
  }

  void _updateLocalModel(WorkBookingModel updated) {
    _cache = _cache.map((b) => b.id == updated.id ? updated : b).toList();
  }

  void _updateLocalStatus(String bookingId, String newStatus) {
    _cache = _cache.map((b) {
      if (b.id == bookingId) {
        return b.copyWith(status: newStatus);
      }
      return b;
    }).toList();
  }
}
