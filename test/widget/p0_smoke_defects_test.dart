import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/app/router.dart';
import 'package:sevanest_worker_app/core/config/app_config.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/config/support_contact_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/storage/worker_session_cache.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/data/models/deletion_request_model.dart';
import 'package:sevanest_worker_app/features/auth/data/models/user_session_model.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/worker_home_screen.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_category_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_message_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/domain/repositories/support_repository.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';

class _TestTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'token_1';

  @override
  Future<String?> getRefreshToken() async => 'refresh_1';

  @override
  Future<String?> getWorkerId() async => 'w_1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _TestDraftStorage implements LocalDraftStorage {
  @override
  Future<void> clearOnboardingDraft() async {}

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async => null;

  @override
  Future<String?> getPreferredLanguage() async => 'en';

  @override
  Future<bool> isFirstLaunchCompleted() async => true;

  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> draft) async {}

  @override
  Future<void> setFirstLaunchCompleted() async {}

  @override
  Future<void> setPreferredLanguage(String lang) async {}
}

class _StubAuthRepo implements AuthRepository {
  @override
  Future<void> cancelAccountDeletion() async {}

  @override
  Future<DeletionRequestModel?> getAccountDeletionStatus() async => null;

  @override
  Future<List<UserSessionModel>> listSessions() async => const [];

  @override
  Future<void> logout() async {}

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {}

  @override
  Future<DeletionRequestModel> requestAccountDeletion({String? reason}) async =>
      const DeletionRequestModel(
        id: 'del_1',
        userId: 'w_1',
        status: 'REQUESTED',
        requestedAt: '2026-12-08T00:00:00Z',
      );

  @override
  Future<void> requestOtp({required String mobile}) async {}

  @override
  Future<AuthSession?> restoreSession() async => const AuthSession(
    accessToken: 'token_1',
    refreshToken: 'refresh_1',
    workerId: 'w_1',
  );

  @override
  Future<void> revokeSession(String sessionId) async {}

  @override
  Future<void> unbindDeviceToken() async {}

  @override
  Future<AuthSession> verifyOtp({
    required String mobile,
    required String otp,
  }) async => const AuthSession(
    accessToken: 'token_1',
    refreshToken: 'refresh_1',
    workerId: 'w_1',
  );
}

class _OfflineCapableOnboardingRepo implements OnboardingRepository {
  bool failOffline = true;
  WorkerProfileModel profile = const WorkerProfileModel(
    id: 'w_1',
    name: 'Test Worker',
    onboardingStatus: 'SUBMITTED',
    applicationReference: 'APP-001',
  );
  VerificationStatusModel verification = const VerificationStatusModel(
    level: 'VERIFIED',
    applicationReference: 'APP-001',
    applicationStatus: 'ACTIVE',
  );

  @override
  Future<WorkerProfileModel?> getProfile() async {
    if (failOffline) throw const NetworkFailure();
    return profile;
  }

  @override
  Future<VerificationStatusModel> getVerificationStatus() async {
    if (failOffline) throw const NetworkFailure();
    return verification;
  }

  @override
  Future<void> clearDraft() async {}

  @override
  Future<void> confirmDocumentUpload(String documentId) async {}

  @override
  Future<void> confirmPhotoUpload(String photoId) async {}

  @override
  Future<void> createProfile({
    required String name,
    String? dateOfBirth,
    String? gender,
  }) async {}

  @override
  Future<Map<String, dynamic>?> getDraft() async => null;

  @override
  Future<String?> getPhotoUrl() async => null;

  @override
  Future<Map<String, dynamic>?> getPricingGuidance({
    required String category,
    String? areaId,
    String? engagement,
  }) async => null;

  @override
  Future<List<Map<String, dynamic>>> getReferences() async => const [];

  @override
  Future<Map<String, dynamic>?> getServiceAreaById(String areaId) async => null;

  @override
  Future<List<Map<String, dynamic>>> getServiceAreas({String? city}) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async => const [];

  @override
  Future<Map<String, dynamic>?> getServiceCategoryById(
    String categoryId,
  ) async => null;

  @override
  Future<DocumentUploadInstructionModel> requestDocumentUpload({
    required String checkType,
    required String contentType,
    required int sizeBytes,
  }) async => const DocumentUploadInstructionModel(
    documentId: 'doc_1',
    checkType: 'IDENTITY',
    uploadUrl: '',
    httpMethod: 'PUT',
    contentType: 'application/pdf',
    maxBytes: 1000,
  );

  @override
  Future<DocumentUploadInstructionModel> requestPhotoUpload({
    required String contentType,
    required int sizeBytes,
  }) async => const DocumentUploadInstructionModel(
    documentId: 'photo_1',
    checkType: 'PHOTO',
    uploadUrl: '',
    httpMethod: 'PUT',
    contentType: 'image/jpeg',
    maxBytes: 1000,
  );

  @override
  Future<Map<String, dynamic>?> resolveServiceArea({
    required double latitude,
    required double longitude,
  }) async => null;

  @override
  Future<void> saveDraft(Map<String, dynamic> draft) async {}

  @override
  Future<WorkerProfileModel> setCriminalDeclaration({
    required bool hasCriminalRecord,
    String? details,
    required bool accepted,
  }) async => profile;

  @override
  Future<void> setReferences(List<Map<String, dynamic>> references) async {}

  @override
  Future<void> submitCheck(
    String checkType, {
    String? documentNumber,
    String? expiresOn,
  }) async {}

  @override
  Future<void> submitProfileForVerification([
    Map<String, dynamic>? data,
  ]) async {}

  @override
  Future<void> updateAvailability({
    String? engagementPreference,
    List<String>? areaIds,
    List<Map<String, dynamic>>? timeWindows,
  }) async {}

  @override
  Future<void> updateProfileStep(
    Map<String, dynamic> stepData, {
    String? defaultName,
  }) async {}

  @override
  Future<void> updateRoles(List<String> categoryIds) async {}

  @override
  Future<void> uploadDocumentFile({
    required String uploadUrl,
    required String httpMethod,
    required List<int> fileBytes,
    required String contentType,
  }) async {}
}

class _FakeSupportContactRepo implements SupportContactRepository {
  _FakeSupportContactRepo(this.config);
  final SupportContactConfig config;

  @override
  Future<SupportContactConfig> getSupportContact() async => config;
}

class _StubWorkProfileRepo implements WorkProfileRepository {
  @override
  Future<List<Map<String, dynamic>>> getServiceAreas() async => const [];

  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async => const [];

  @override
  Future<WorkProfileModel> getWorkProfile() async =>
      const WorkProfileModel(name: 'Test Worker');

  @override
  Future<void> updateAvailability({
    required String engagementPreference,
    required List<String> areaIds,
    required List<Map<String, dynamic>> timeWindows,
  }) async {}

  @override
  Future<void> updateProfile({
    required int experienceYears,
    required List<String> languages,
    required int expectedSalary,
  }) async {}

  @override
  Future<void> updateRoles(List<String> categoryIds) async {}
}

class _StubRatingsRepo implements RatingsRepository {
  @override
  Future<RatingItemModel?> getRatingForBooking(String bookingId) async => null;

  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async => const [];

  @override
  Future<RatingSummaryModel> getRatingSummary() async =>
      const RatingSummaryModel(overallScore: 4.8, totalReviews: 5);
}

class _StubJobsRepo implements JobsRepository {
  @override
  Future<JobOpportunityModel> acceptJob(String jobId) =>
      throw UnimplementedError();

  @override
  Future<void> declineJob(String jobId, {String? reason}) async {}

  @override
  Future<JobOpportunityModel?> getJobDetails(String jobId) async => null;

  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => const [];
}

class _StubBookingsRepo implements WorkBookingRepository {
  @override
  Future<WorkBookingModel> cancelBooking(
    String bookingId, {
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<bool> checkIn(String bookingId) async => true;

  @override
  Future<bool> checkOut(String bookingId) async => true;

  @override
  void clearCache() {}

  @override
  Future<WorkBookingModel> completeBooking(String bookingId) =>
      throw UnimplementedError();

  @override
  Future<WorkBookingModel?> getBookingById(String id) async => null;

  @override
  Future<List<WorkBookingModel>> getBookings() async => const [];

  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) => throw UnimplementedError();
}

class _StubSupportRepo implements SupportRepository {
  @override
  Future<SupportTicketModel> createTicket({
    required String category,
    String? subject,
    required String description,
    String? bookingReference,
  }) => throw UnimplementedError();

  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [];

  @override
  Future<SupportTicketModel?> getTicketById(String id) async => null;

  @override
  Future<List<SupportTicketMessageModel>> getTicketMessages(
    String ticketId,
  ) async => const [];

  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async =>
      const [];

  @override
  Future<SupportTicketMessageModel> postTicketMessage(
    String ticketId,
    String body,
  ) => throw UnimplementedError();
}

class _StubNotificationsRepo implements NotificationsRepository {
  @override
  Future<void> acknowledgeNotification(
    String id, {
    String eventType = 'RECEIVED',
  }) async {}

  @override
  Future<List<NotificationItemModel>> getNotifications({
    int page = 1,
    int limit = 20,
    bool? unreadOnly,
  }) async => const [];

  @override
  Future<int> getUnreadCount() async => 0;

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> markAsRead(String id) async {}

  @override
  Future<void> registerDeviceToken(String token, {String? platform}) async {}

  @override
  Future<dynamic> sendTestPushNotification({
    required String token,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async => null;

  @override
  Future<void> unbindDeviceToken() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('P0 Smoke Defects (SN-D01, SN-D02, SN-D03)', () {
    testWidgets(
      'SN-D01: Offline cold start with cached ACTIVE worker opens Home instead of onboarding',
      (tester) async {
        final tokenStorage = _TestTokenStorage();
        final sessionCache = SharedPreferencesWorkerSessionCache(
          tokenStorage: tokenStorage,
        );
        final repo = _OfflineCapableOnboardingRepo()..failOffline = true;

        await sessionCache.saveSnapshot(
          profile: repo.profile,
          verificationStatus: repo.verification,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(tokenStorage),
              draftStorageProvider.overrideWithValue(_TestDraftStorage()),
              workerSessionCacheProvider.overrideWithValue(sessionCache),
              authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
              onboardingRepositoryProvider.overrideWithValue(repo),
              jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _StubBookingsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(_StubSupportRepo()),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
            ],
            child: const MaterialApp(
              initialRoute: RouteNames.splash,
              onGenerateRoute: AppRouter.onGenerateRoute,
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byType(WorkerHomeScreen), findsOneWidget);
        expect(
          find.byKey(const Key('workerHomeOfflineBanner')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SN-D01: Offline cold start without cached snapshot shows retry overlay instead of onboarding',
      (tester) async {
        final tokenStorage = _TestTokenStorage();
        final sessionCache = SharedPreferencesWorkerSessionCache(
          tokenStorage: tokenStorage,
        );
        final repo = _OfflineCapableOnboardingRepo()..failOffline = true;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(tokenStorage),
              draftStorageProvider.overrideWithValue(_TestDraftStorage()),
              workerSessionCacheProvider.overrideWithValue(sessionCache),
              authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
              onboardingRepositoryProvider.overrideWithValue(repo),
              jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _StubBookingsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(_StubSupportRepo()),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
            ],
            child: const MaterialApp(
              initialRoute: RouteNames.splash,
              onGenerateRoute: AppRouter.onGenerateRoute,
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byKey(const Key('splashOfflineRetryCard')), findsOneWidget);
        expect(find.byKey(const Key('splashRetryButton')), findsOneWidget);
        expect(find.text('Upload Profile Photo'), findsNothing);

        // Come back online and tap Retry -> navigates to WorkerHomeScreen
        repo.failOffline = false;
        await tester.tap(find.byKey(const Key('splashRetryButton')));
        await tester.pumpAndSettle();

        expect(find.byType(WorkerHomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'SN-D02: Profile SOS Help launches dialer when support phone is configured and shows unavailable dialog when null',
      (tester) async {
        Uri? dialedUri;

        // 1. Configured phone launches tel: URI after confirmation
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('sos_test_configured'),
            overrides: [
              supportContactRepositoryProvider.overrideWithValue(
                _FakeSupportContactRepo(
                  const SupportContactConfig(phone: '+91 9876543210'),
                ),
              ),
              phoneCallLauncherProvider.overrideWithValue((uri) async {
                dialedUri = uri;
                return true;
              }),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              onboardingRepositoryProvider.overrideWithValue(
                _OfflineCapableOnboardingRepo()..failOffline = false,
              ),
              workBookingRepositoryProvider.overrideWithValue(
                _StubBookingsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(_StubSupportRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
            ],
            child: const MaterialApp(home: ProfileTabScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('profileSosHelpButton')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('sosConfirmCallDialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('confirmSosCallButton')));
        await tester.pumpAndSettle();
        expect(dialedUri?.toString(), 'tel:+919876543210');

        // 2. Unconfigured null phone shows explicit unavailable dialog
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('sos_test_unconfigured'),
            overrides: [
              supportContactRepositoryProvider.overrideWithValue(
                _FakeSupportContactRepo(
                  const SupportContactConfig(phone: null),
                ),
              ),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              onboardingRepositoryProvider.overrideWithValue(
                _OfflineCapableOnboardingRepo()..failOffline = false,
              ),
              workBookingRepositoryProvider.overrideWithValue(
                _StubBookingsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(_StubSupportRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
            ],
            child: const MaterialApp(home: ProfileTabScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('profileSosHelpButton')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('sosPhoneUnavailableDialog')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Connecting to SevaNest Emergency Helpline'),
          findsNothing,
        );
      },
    );

    test(
      'SN-D03: AppConfig.enableDemoOtp defaults to false unless explicitly enabled',
      () {
        expect(AppConfig.enableDemoOtp, isFalse);
      },
    );
  });
}
