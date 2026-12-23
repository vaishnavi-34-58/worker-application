import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/state/work_profile_state.dart';
import 'package:sevanest_worker_app/features/profile/data/models/emergency_contact_request_model.dart';

abstract class EmergencyContactRequestRepository {
  Future<List<EmergencyContactRequestModel>> getRequests();

  Future<EmergencyContactRequestModel> submitRequest({
    required String name,
    required String mobile,
    required String relationship,
    String? reason,
  });
}

class EmergencyContactRequestRepositoryImpl
    implements EmergencyContactRequestRepository {
  EmergencyContactRequestRepositoryImpl(this._apiClient);

  final ApiClient _apiClient;

  static const String alreadyOpenMessage =
      'You already have an open emergency contact update request. Please wait for it to be reviewed before submitting another.';

  @override
  Future<List<EmergencyContactRequestModel>> getRequests() async {
    final res = await _apiClient.get(
      '/api/v1/workers/me/emergency-contact-requests',
      requiresAuth: true,
    );
    final rawList = res is Map<String, dynamic>
        ? (res['data'] ?? res['items'] ?? res['requests'])
        : res;
    if (rawList is! List) return const [];
    final items = rawList
        .whereType<Map>()
        .map(
          (e) => EmergencyContactRequestModel.fromJson(
            Map<String, dynamic>.from(e),
          ),
        )
        .toList();
    items.sort((a, b) {
      final aDt = a.createdAt ?? a.updatedAt;
      final bDt = b.createdAt ?? b.updatedAt;
      if (aDt != null && bDt != null) return bDt.compareTo(aDt);
      if (bDt != null) return 1;
      if (aDt != null) return -1;
      return 0;
    });
    return items;
  }

  @override
  Future<EmergencyContactRequestModel> submitRequest({
    required String name,
    required String mobile,
    required String relationship,
    String? reason,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'mobile': PhoneNumberUtils.normalize(mobile),
      'relationship': relationship.trim(),
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    try {
      final res = await _apiClient.post(
        '/api/v1/workers/me/emergency-contact-requests',
        body: body,
        requiresAuth: true,
      );
      final data = res is Map<String, dynamic> ? (res['data'] ?? res) : null;
      if (data is Map) {
        return EmergencyContactRequestModel.fromJson(
          Map<String, dynamic>.from(data),
        );
      }
      throw const ServerFailure(
        message: 'Unexpected response while submitting your request.',
      );
    } on Failure catch (e) {
      if (e.code == 'EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN' ||
          e.statusCode == 409) {
        throw ValidationFailure(
          message: alreadyOpenMessage,
          code: 'EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN',
          statusCode: 409,
        );
      }
      rethrow;
    }
  }
}

final emergencyContactRequestRepositoryProvider =
    Provider<EmergencyContactRequestRepository>((ref) {
      return EmergencyContactRequestRepositoryImpl(ref.read(apiClientProvider));
    });

class EmergencyContactRequestsState {
  const EmergencyContactRequestsState({
    this.requests = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.submitErrorMessage,
  });

  final List<EmergencyContactRequestModel> requests;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? submitErrorMessage;

  EmergencyContactRequestModel? get latestRequest =>
      requests.isNotEmpty ? requests.first : null;

  bool get hasOpenPendingRequest => requests.any((r) => r.isPending);

  EmergencyContactRequestsState copyWith({
    List<EmergencyContactRequestModel>? requests,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? submitErrorMessage,
    bool clearError = false,
    bool clearSubmitError = false,
  }) {
    return EmergencyContactRequestsState(
      requests: requests ?? this.requests,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      submitErrorMessage: clearSubmitError
          ? null
          : (submitErrorMessage ?? this.submitErrorMessage),
    );
  }
}

class EmergencyContactRequestsNotifier
    extends Notifier<EmergencyContactRequestsState> {
  @override
  EmergencyContactRequestsState build() =>
      const EmergencyContactRequestsState();

  Future<void> loadRequests() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await ref
          .read(emergencyContactRequestRepositoryProvider)
          .getRequests();
      if (!ref.mounted) return;
      state = state.copyWith(
        requests: list,
        isLoading: false,
        clearError: true,
      );
      if (list.any((r) => r.isCompleted)) {
        await ref
            .read(onboardingStateProvider.notifier)
            .loadInitialProgress(silent: true);
        if (!ref.mounted) return;
        await ref.read(workProfileStateProvider.notifier).loadData();
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: PhoneNumberUtils.sanitizeErrorMessage(
          e.toString(),
          defaultMessage:
              'Unable to load emergency contact requests. Please try again.',
        ),
      );
    }
  }

  Future<EmergencyContactRequestModel?> submitRequest({
    required String name,
    required String mobile,
    required String relationship,
    String? reason,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, clearSubmitError: true);
    try {
      final created = await ref
          .read(emergencyContactRequestRepositoryProvider)
          .submitRequest(
            name: name,
            mobile: mobile,
            relationship: relationship,
            reason: reason,
          );
      if (!ref.mounted) return null;
      final updatedList = [
        created,
        ...state.requests.where((r) => r.id != created.id),
      ];
      state = state.copyWith(
        requests: updatedList,
        isSubmitting: false,
        clearSubmitError: true,
      );
      return created;
    } catch (e) {
      if (!ref.mounted) return null;
      final friendly =
          (e is Failure && e.code == 'EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN')
          ? EmergencyContactRequestRepositoryImpl.alreadyOpenMessage
          : PhoneNumberUtils.sanitizeErrorMessage(
              e.toString(),
              defaultMessage:
                  'Unable to submit your emergency contact update request. Please try again.',
            );
      state = state.copyWith(isSubmitting: false, submitErrorMessage: friendly);
      return null;
    }
  }
}

final emergencyContactRequestsProvider =
    NotifierProvider<
      EmergencyContactRequestsNotifier,
      EmergencyContactRequestsState
    >(EmergencyContactRequestsNotifier.new);
