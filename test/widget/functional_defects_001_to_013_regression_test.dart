import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/screens/confirmed_booking_screen.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/screens/my_work_screen.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_summary_model.dart';
import 'package:sevanest_worker_app/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/screens/attendance_status_screen.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/widgets/attendance_map_template.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/data/models/deletion_request_model.dart';
import 'package:sevanest_worker_app/features/auth/data/models/user_session_model.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/interviews/data/models/interview_model.dart';
import 'package:sevanest_worker_app/features/interviews/data/repositories/interviews_repository_impl.dart';
import 'package:sevanest_worker_app/features/interviews/domain/repositories/interviews_repository.dart';
import 'package:sevanest_worker_app/features/interviews/presentation/screens/interview_details_screen.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/work_profile_screen.dart'
    as onboarding_role_screen;
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_category_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_message_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/domain/repositories/support_repository.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/create_support_request_screen.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_screen.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_ticket_detail_screen.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/verification_status_screen.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/screens/work_profile_screen.dart';

class _MemTokenStorage implements TokenStorage {
  String? accessToken;
  String? refreshToken;
  String? workerId;
  bool clearCalled = false;

  @override
  Future<void> clearTokens() async {
    clearCalled = true;
    accessToken = null;
    refreshToken = null;
    workerId = null;
  }

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<String?> getWorkerId() async => workerId;

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
    this.workerId = workerId;
  }
}

class _MemDraftStorage implements LocalDraftStorage {
  _MemDraftStorage([Map<String, dynamic>? initial]) : draft = initial;

  Map<String, dynamic>? draft;

  @override
  Future<void> clearOnboardingDraft() async => draft = null;

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async =>
      draft != null ? Map<String, dynamic>.from(draft!) : null;

  @override
  Future<String?> getPreferredLanguage() async => 'en';

  @override
  Future<bool> isFirstLaunchCompleted() async => true;

  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> d) async {
    draft = Map<String, dynamic>.from(d);
  }

  @override
  Future<void> setFirstLaunchCompleted() async {}

  @override
  Future<void> setPreferredLanguage(String lang) async {}
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this.tokenStorage);

  final _MemTokenStorage tokenStorage;
  bool logoutCalled = false;

  @override
  Future<void> cancelAccountDeletion() async {}

  @override
  Future<DeletionRequestModel?> getAccountDeletionStatus() async => null;

  @override
  Future<List<UserSessionModel>> listSessions() async => const [];

  @override
  Future<void> logout() async {
    logoutCalled = true;
    await tokenStorage.clearTokens();
  }

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {}

  @override
  Future<DeletionRequestModel> requestAccountDeletion({String? reason}) async =>
      const DeletionRequestModel(
        id: 'del',
        userId: 'w_1',
        status: 'REQUESTED',
        requestedAt: '2026-12-10T00:00:00Z',
      );

  @override
  Future<void> requestOtp({required String mobile}) async {}

  @override
  Future<AuthSession?> restoreSession() async {
    final token = await tokenStorage.getAccessToken();
    final refresh = await tokenStorage.getRefreshToken();
    if (token == null || token.isEmpty || refresh == null || refresh.isEmpty) {
      return null;
    }
    return AuthSession(
      accessToken: token,
      refreshToken: refresh,
      workerId: await tokenStorage.getWorkerId(),
    );
  }

  @override
  Future<void> revokeSession(String sessionId) async {}

  @override
  Future<void> unbindDeviceToken() async {}

  @override
  Future<AuthSession> verifyOtp({
    required String mobile,
    required String otp,
  }) async {
    const session = AuthSession(
      accessToken: 'jwt_existing_worker',
      refreshToken: 'ref_existing_worker',
      workerId: 'w_existing',
      isNewUser: false,
    );
    await tokenStorage.saveSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
      workerId: session.workerId,
    );
    return session;
  }
}

class _FakeOnboardingRepo implements OnboardingRepository {
  _FakeOnboardingRepo({
    this.profile,
    this.verification = const VerificationStatusModel(level: 'IN_PROGRESS'),
    this.draftStorage,
  });

  final WorkerProfileModel? profile;
  final VerificationStatusModel verification;
  final LocalDraftStorage? draftStorage;

  @override
  Future<void> clearDraft() async => await draftStorage?.clearOnboardingDraft();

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
  Future<Map<String, dynamic>?> getDraft() async =>
      await draftStorage?.getOnboardingDraft();

  @override
  Future<String?> getPhotoUrl() async => null;

  @override
  Future<Map<String, dynamic>?> getPricingGuidance({
    required String category,
    String? areaId,
    String? engagement,
  }) async => null;

  @override
  Future<WorkerProfileModel?> getProfile() async => profile;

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
  Future<VerificationStatusModel> getVerificationStatus() async => verification;

  @override
  Future<DocumentUploadInstructionModel> requestDocumentUpload({
    required String checkType,
    required String contentType,
    required int sizeBytes,
  }) async => throw UnimplementedError();

  @override
  Future<DocumentUploadInstructionModel> requestPhotoUpload({
    required String contentType,
    required int sizeBytes,
  }) async => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>?> resolveServiceArea({
    required double latitude,
    required double longitude,
  }) async => null;

  @override
  Future<void> saveDraft(Map<String, dynamic> draft) async =>
      await draftStorage?.saveOnboardingDraft(draft);

  @override
  Future<WorkerProfileModel> setCriminalDeclaration({
    required bool hasCriminalRecord,
    String? details,
    required bool accepted,
  }) async => profile ?? const WorkerProfileModel(name: 'Test');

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

class _FakeWorkBookingRepo implements WorkBookingRepository {
  _FakeWorkBookingRepo(this.bookings);

  final List<WorkBookingModel> bookings;

  @override
  Future<WorkBookingModel> cancelBooking(
    String bookingId, {
    required String reason,
  }) async => bookings.first;

  @override
  Future<bool> checkIn(String bookingId) async => true;

  @override
  Future<bool> checkOut(String bookingId) async => true;

  @override
  void clearCache() {}

  @override
  Future<WorkBookingModel> completeBooking(String bookingId) async =>
      bookings.first;

  @override
  Future<WorkBookingModel?> getBookingById(String id) async =>
      bookings.where((b) => b.id == id).firstOrNull;

  @override
  Future<List<WorkBookingModel>> getBookings() async => bookings;

  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) async => bookings.first;
}

class _FakeAttendanceRepo implements AttendanceRepository {
  bool failCheckIn = false;
  int checkInAttempts = 0;

  @override
  Future<AttendanceRecordModel?> checkIn(String bookingId) async {
    checkInAttempts++;
    if (failCheckIn) {
      throw const ServerFailure(
        message: 'This booking is not active yet.',
        statusCode: 409,
      );
    }
    return AttendanceRecordModel(
      id: 'att_1',
      bookingId: bookingId,
      bookingReference: '#BK-101',
      date: DateTime.now(),
      status: 'PRESENT',
      checkInTime: DateTime.now().toIso8601String(),
      idempotencyKey: 'idem_1',
    );
  }

  @override
  Future<AttendanceRecordModel?> checkOut(String bookingId) async => null;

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
  Future<bool> markAttendance(AttendanceRecordModel record) async => true;
}

class _FakeInterviewsRepo implements InterviewsRepository {
  _FakeInterviewsRepo(this.interview);

  InterviewModel interview;
  String? cancelledReason;
  int cancelCalls = 0;

  @override
  Future<InterviewModel> acceptInterview(String interviewId) async => interview;

  @override
  Future<InterviewModel> cancelInterview(
    String interviewId, {
    required String reason,
  }) async {
    cancelCalls++;
    cancelledReason = reason;
    interview = InterviewModel.fromJson({
      ...interview.toJson(),
      'status': 'CANCELLED',
      'allowedActions': const <String>[],
    });
    return interview;
  }

  @override
  Future<InterviewModel> declineInterview(
    String interviewId, {
    required String reason,
  }) async => interview;

  @override
  Future<List<InterviewModel>> getBookingInterviews(String bookingId) async => [
    interview,
  ];

  @override
  Future<InterviewModel?> getInterviewById(String interviewId) async =>
      interview;

  @override
  Future<List<InterviewModel>> getInterviews({
    int page = 1,
    int limit = 20,
    String? status,
    String? type,
  }) async => [interview];

  @override
  Future<InterviewModel> proposeInterviewSlot(
    String interviewId, {
    required String proposedAt,
    String? note,
  }) async => interview;
}

class _FakeWorkProfileRepo implements WorkProfileRepository {
  _FakeWorkProfileRepo(this.profile);

  WorkProfileModel profile;

  @override
  Future<List<Map<String, dynamic>>> getServiceAreas() async => const [
    {'id': 'area_1', 'name': 'Madhapur'},
  ];

  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async => const [
    {'id': 'cat_1', 'name': 'House Maid'},
  ];

  @override
  Future<WorkProfileModel> getWorkProfile() async => profile;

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
  }) async {
    profile = profile.copyWith(
      experienceYears: experienceYears,
      languages: languages,
      expectedSalary: expectedSalary,
    );
  }

  @override
  Future<void> updateRoles(List<String> categoryIds) async {}
}

class _FakeSupportRepo implements SupportRepository {
  bool failTickets = false;
  List<SupportTicketModel> tickets = const [];

  @override
  Future<SupportTicketModel> createTicket({
    required String category,
    String? subject,
    required String description,
    String? bookingReference,
  }) async => SupportTicketModel(
    id: 't_new',
    category: category,
    subject: subject,
    description: description,
    status: 'OPEN',
    createdAt: '2026-12-10T00:00:00Z',
    bookingReference: bookingReference,
  );

  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [
    SupportCategoryModel(
      id: '01a11ef1-4cd2-76ae-9298-2a7fab49474c',
      code: 'BOOKING_ISSUE',
      name: 'Booking Issue',
    ),
  ];

  @override
  Future<SupportTicketModel?> getTicketById(String id) async => null;

  @override
  Future<List<SupportTicketMessageModel>> getTicketMessages(
    String ticketId,
  ) async => const [];

  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async {
    if (failTickets) {
      throw const NetworkFailure();
    }
    return tickets;
  }

  @override
  Future<SupportTicketMessageModel> postTicketMessage(
    String ticketId,
    String body,
  ) async => throw UnimplementedError();
}

class _FakeNotificationsRepo implements NotificationsRepository {
  bool failUnread = false;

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
  Future<int> getUnreadCount() async {
    if (failUnread) throw const NetworkFailure();
    return 0;
  }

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

class _FakeJobsRepo implements JobsRepository {
  @override
  Future<JobOpportunityModel> acceptJob(String jobId) async =>
      throw UnimplementedError();

  @override
  Future<void> declineJob(String jobId, {String? reason}) async {}

  @override
  Future<JobOpportunityModel?> getJobDetails(String jobId) async => null;

  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => const [];
}

class _FakeRatingsRepo implements RatingsRepository {
  @override
  Future<RatingItemModel?> getRatingForBooking(String bookingId) async => null;

  @override
  Future<RatingSummaryModel> getRatingSummary() async =>
      const RatingSummaryModel();

  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Functional Defects DEF-001 to DEF-013 & OBS-01 Regression Suite', () {
    testWidgets(
      'DEF-001: ConfirmedBookingScreen & MyWorkScreen never show fabricated Ayyappa Society address and display real address or unavailable state',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const bookingNoAddress = WorkBookingModel(
          id: 'bk_no_addr',
          referenceId: '#BK-101',
          title: 'House Maid',
          customerName: 'Harish Balakrishnan',
          area: 'Banjara Hills',
          scheduleTime: '08:00 AM – 12:00 PM',
          dateDescription: 'Starts: Tomorrow',
          monthlyRetainer: 9000,
          budgetPeriod: 'MONTH',
          status: 'CONFIRMED',
          customerAddress: null,
        );

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: ConfirmedBookingScreen(booking: bookingNoAddress),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Ayyappa Society'), findsNothing);
        expect(find.text('Banjara Hills, Hyderabad'), findsNothing);
        expect(find.text('Banjara Hills'), findsOneWidget);
        expect(
          find.text('Street address not provided by customer'),
          findsOneWidget,
        );

        const bookingWithAddress = WorkBookingModel(
          id: 'bk_with_addr',
          referenceId: '#BK-102',
          title: 'Cook',
          customerName: 'Anita Rao',
          area: 'Jubilee Hills',
          scheduleTime: '09:00 AM – 01:00 PM',
          dateDescription: 'Starts: Tomorrow',
          monthlyRetainer: 11000,
          budgetPeriod: 'MONTH',
          status: 'CONFIRMED',
          customerAddress: 'Plot 42, Road No 36, Jubilee Hills',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('def001_mywork'),
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(const [
                  bookingNoAddress,
                  bookingWithAddress,
                ]),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Ayyappa Society'), findsNothing);
        expect(find.textContaining('Address authorized'), findsNothing);
        expect(
          find.text('Banjara Hills (Street address unavailable)'),
          findsOneWidget,
        );
        expect(find.text('Plot 42, Road No 36, Jubilee Hills'), findsOneWidget);
      },
    );

    testWidgets(
      'DEF-002: Existing worker on registration OTP clears unintended session and does not stay signed in on relaunch',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final tokenStorage = _MemTokenStorage();
        final draftStorage = _MemDraftStorage({'name': 'Sarojini Kolla'});
        final authRepo = _FakeAuthRepo(tokenStorage);
        final onboardingRepo = _FakeOnboardingRepo(
          profile: const WorkerProfileModel(
            id: 'w_existing',
            name: 'Sarojini Kolla',
            onboardingStatus: 'SUBMITTED',
          ),
          verification: const VerificationStatusModel(
            level: 'VERIFIED',
            applicationStatus: 'ACTIVE',
          ),
          draftStorage: draftStorage,
        );

        final container = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage),
            draftStorageProvider.overrideWithValue(draftStorage),
            authRepositoryProvider.overrideWithValue(authRepo),
            onboardingRepositoryProvider.overrideWithValue(onboardingRepo),
          ],
        );
        addTearDown(container.dispose);

        container
            .read(authStateProvider.notifier)
            .setPendingMobile('9876543210');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              routes: {
                RouteNames.login: (_) =>
                    const Scaffold(body: Text('Sign In Screen Marker')),
                RouteNames.home: (_) =>
                    const Scaffold(body: Text('Home Screen Marker')),
              },
              home: const OtpVerificationScreen(
                mobileNumber: '9876543210',
                isRegistration: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('otpInputField')),
          '123456',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('verifyButton')));
        await tester.pumpAndSettle();

        expect(find.text('Home Screen Marker'), findsOneWidget);
        expect(find.text('Sign In Screen Marker'), findsNothing);
        expect(authRepo.logoutCalled, isFalse);
        expect(tokenStorage.clearCalled, isFalse);
        expect(await tokenStorage.getAccessToken(), isNotNull);
        expect(
          container.read(authStateProvider).status,
          AuthStatus.authenticated,
        );
      },
    );

    testWidgets(
      'DEF-003: Contact customer button gives honest unavailability notice with Support escalation instead of fake masked contact message',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const booking = WorkBookingModel(
          id: 'bk_contact',
          referenceId: '#BK-204',
          title: 'Cook',
          customerName: 'Harish Balakrishnan',
          area: 'Madhapur',
          scheduleTime: '08:00 AM',
          dateDescription: 'Today',
          monthlyRetainer: 8000,
          budgetPeriod: 'MONTH',
          status: 'CONFIRMED',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(const [booking]),
              ),
            ],
            child: const MaterialApp(
              home: ConfirmedBookingScreen(booking: booking),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Contact Harish Balakrishnan'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Masked contact channel active'),
          findsNothing,
        );
        expect(
          find.textContaining('currently unavailable for this booking'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('contactCustomerSupportButton')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('contactCustomerSupportButton')));
        await tester.pumpAndSettle();
        expect(find.byType(CreateSupportRequestScreen), findsOneWidget);
      },
    );

    testWidgets(
      'DEF-004 & DEF-008: MyWorkScreen hides Shift Attendance on PENDING_PAYMENT and excludes cancelled/completed bookings from summary total & shift start',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const pendingAndCancelled = [
          WorkBookingModel(
            id: 'bk_pending',
            referenceId: '#BK-301',
            title: 'Cook',
            customerName: 'Client A',
            area: 'Madhapur',
            scheduleTime: '08:00 – 10:00',
            dateDescription: 'Pending',
            monthlyRetainer: 5000,
            budgetPeriod: 'MONTH',
            status: 'PENDING_PAYMENT',
          ),
          WorkBookingModel(
            id: 'bk_cancelled',
            referenceId: '#BK-302',
            title: 'Driver',
            customerName: 'Client B',
            area: 'Gachibowli',
            scheduleTime: '12:00 – 16:00',
            dateDescription: 'Cancelled',
            monthlyRetainer: 6000,
            budgetPeriod: 'MONTH',
            status: 'CANCELLED',
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(pendingAndCancelled),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // DEF-004: PENDING_PAYMENT must not offer Shift Attendance
        expect(
          find.textContaining('Proceed to Shift Attendance'),
          findsNothing,
        );
        expect(find.text('View Schedule & Booking Details'), findsOneWidget);

        // DEF-008: Summary counts only open ₹5,000 and 08:00 (not cancelled ₹6,000 / 12:00)
        expect(find.text('₹5,000'), findsAtLeastNWidgets(1));
        expect(find.text('₹11,000'), findsNothing);
        expect(find.text('08:00'), findsOneWidget);

        // Now test with ONLY cancelled booking -> summary shows '—'
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('def008_cancelled_only'),
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo([pendingAndCancelled[1]]),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('—'), findsNWidgets(2));
        expect(find.text('12:00'), findsNothing);
      },
    );

    testWidgets(
      'DEF-005: InterviewDetailsScreen renders Cancel Interview when server allowedActions includes cancel and submits reason',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final interview = InterviewModel.fromJson({
          'id': 'int_cancel_1',
          'bookingId': 'bk_1',
          'bookingReference': '#BK-1',
          'serviceCategoryName': 'Cook',
          'customerName': 'Meera',
          'areaName': 'Kondapur',
          'mode': 'CALL',
          'status': 'CONFIRMED',
          'scheduledAt': '2026-12-15T10:00:00Z',
          'allowedActions': const ['cancel'],
        });
        final repo = _FakeInterviewsRepo(interview);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              interviewsRepositoryProvider.overrideWithValue(repo),
              jobsRepositoryProvider.overrideWithValue(_FakeJobsRepo()),
            ],
            child: MaterialApp(
              home: InterviewDetailsScreen(interview: interview),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('cancelInterviewButton')), findsOneWidget);
        expect(find.text('Cancel Interview'), findsOneWidget);

        await tester.tap(find.byKey(const Key('cancelInterviewButton')));
        await tester.pumpAndSettle();

        // Empty reason validation
        await tester.tap(find.byKey(const Key('confirmCancelInterviewButton')));
        await tester.pumpAndSettle();
        expect(
          find.text('Please state the reason for cancelling.'),
          findsOneWidget,
        );
        expect(repo.cancelCalls, 0);

        await tester.enterText(
          find.byKey(const Key('cancelInterviewReasonField')),
          'Family emergency',
        );
        await tester.tap(find.byKey(const Key('confirmCancelInterviewButton')));
        await tester.pumpAndSettle();

        expect(repo.cancelCalls, 1);
        expect(repo.cancelledReason, 'Family emergency');
        expect(find.byKey(const Key('cancelInterviewButton')), findsNothing);
      },
    );

    testWidgets(
      'DEF-006: extractLegacyEngagements and ProfileTabScreen render readable labels instead of raw arrangement maps',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final tokens = CategoryEngagementPreference.extractLegacyEngagements({
          'arrangements': [
            {
              'engagementPreference': 'HOURLY',
              'expectedSalary': null,
              'chargePeriod': null,
              'availableDays': const [],
              'shiftPreference': null,
              'timeWindows': const [],
            },
          ],
        });
        expect(tokens, ['HOURLY']);

        final merged = WorkProfileModel.fromJson({'id': 'w_1', 'name': 'Priya'})
            .mergeAvailabilityJson({
              'arrangements': [
                {
                  'engagementPreference': 'HOURLY',
                  'expectedSalary': null,
                  'chargePeriod': null,
                },
              ],
            });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workProfileRepositoryProvider.overrideWithValue(
                _FakeWorkProfileRepo(merged),
              ),
              onboardingRepositoryProvider.overrideWithValue(
                _FakeOnboardingRepo(
                  profile: const WorkerProfileModel(id: 'w_1', name: 'Priya'),
                ),
              ),
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(const [
                  WorkBookingModel(
                    id: 'bk_err',
                    referenceId: '#BK-ERR',
                    title: 'Cook',
                    customerName: 'Verified Household',
                    area: 'Hyderabad',
                    scheduleTime: '08:00 AM – 12:00 PM',
                    dateDescription: 'Active Assignment',
                    monthlyRetainer: 500,
                    status: 'CONFIRMED',
                  ),
                ]),
              ),
              ratingsRepositoryProvider.overrideWithValue(_FakeRatingsRepo()),
              supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _FakeNotificationsRepo(),
              ),
            ],
            child: const MaterialApp(home: ProfileTabScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('ENGAGEMENTPREFERENCE'), findsNothing);
        expect(find.textContaining('{'), findsNothing);
        expect(find.text('Hourly'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'DEF-007 & DEF-009: Attendance check-in error displays dismissible inline banner without lingering SnackBar and map never claims You (Verified) when unverified',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final attRepo = _FakeAttendanceRepo()..failCheckIn = true;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              attendanceRepositoryProvider.overrideWithValue(attRepo),
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(const [
                  WorkBookingModel(
                    id: 'bk_err',
                    referenceId: '#BK-ERR',
                    title: 'Cook',
                    customerName: 'Verified Household',
                    area: 'Hyderabad',
                    scheduleTime: '08:00 AM – 12:00 PM',
                    dateDescription: 'Active Assignment',
                    monthlyRetainer: 500,
                    status: 'CONFIRMED',
                  ),
                ]),
              ),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const AttendanceStatusScreen(bookingId: 'bk_err'),
                        ),
                      );
                    },
                    child: const Text('Open Attendance'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open Attendance'));
        await tester.pumpAndSettle();

        // DEF-009: Unverified map does not show 'You (Verified)'
        expect(find.text('GPS Unverified'), findsOneWidget);
        expect(find.text('You (Verified)'), findsNothing);

        await tester.tap(find.text('Verify Location & Check-In'));
        await tester.pumpAndSettle();

        // DEF-007: Inline dismissible error banner shown instead of persistent SnackBar
        expect(
          find.byKey(const Key('attendanceActionErrorBanner')),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsNothing);
        expect(
          find.textContaining('This booking is not active yet.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('dismissAttendanceErrorButton')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('attendanceActionErrorBanner')),
          findsNothing,
        );

        // Verified map shows 'You (Verified)'
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AttendanceMapTemplate(
                  customerName: 'Asha',
                  locality: 'Madhapur',
                  isGeofenceVerified: true,
                  onGetDirections: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('You (Verified)'), findsOneWidget);
      },
    );

    testWidgets(
      'DEF-010 & DEF-011: WorkProfileScreen preserves Hourly basis from draft/backend and never displays developer wording',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final draftStorage = _MemDraftStorage({
          'salaryPeriod': 'HOUR',
          'salaryCadence': 'Per Hour',
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              draftStorageProvider.overrideWithValue(draftStorage),
              workProfileRepositoryProvider.overrideWithValue(
                _FakeWorkProfileRepo(
                  const WorkProfileModel(
                    id: 'w_1',
                    name: 'Priya',
                    categoryIds: ['cat_1'],
                    categoryNames: ['House Maid'],
                    areaIds: ['area_1'],
                    areaNames: ['Madhapur'],
                    languages: ['Telugu'],
                    expectedSalary: 150,
                    salaryPeriod: null,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: WorkProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Expected Hourly Charge'), findsOneWidget);
        expect(find.text('₹150 / hr'), findsOneWidget);
        expect(
          find.textContaining('Period not returned by backend profile API'),
          findsNothing,
        );
        expect(find.textContaining('session-only'), findsNothing);

        // Also check when basis is completely unknown (no draft & no backend basis)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('def011_unknown_basis'),
            overrides: [
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              workProfileRepositoryProvider.overrideWithValue(
                _FakeWorkProfileRepo(
                  const WorkProfileModel(
                    id: 'w_1',
                    name: 'Priya',
                    expectedSalary: 150,
                    salaryPeriod: null,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: WorkProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Period not returned by backend profile API'),
          findsNothing,
        );
        expect(find.textContaining('backend'), findsNothing);
      },
    );

    testWidgets(
      'DEF-012: VerificationStatusScreen What happens next does not demand missing documents when only optional checks are NOT_SUBMITTED',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final obRepo = _FakeOnboardingRepo(
          profile: const WorkerProfileModel(
            id: 'w_1',
            name: 'Priya',
            onboardingStatus: 'SUBMITTED',
            applicationReference: 'APP-101',
          ),
          verification: const VerificationStatusModel(
            level: 'IN_PROGRESS',
            applicationStatus: 'SUBMITTED',
            requiredChecks: ['IDENTITY', 'ADDRESS', 'CRIMINAL_DECLARATION'],
            checks: [
              CheckViewModel(
                checkType: 'IDENTITY',
                status: 'SUBMITTED',
                required: true,
              ),
              CheckViewModel(
                checkType: 'ADDRESS',
                status: 'SUBMITTED',
                required: true,
              ),
              CheckViewModel(
                checkType: 'CRIMINAL_DECLARATION',
                status: 'APPROVED',
                required: true,
              ),
              CheckViewModel(
                checkType: 'PREVIOUS_EMPLOYMENT',
                status: 'NOT_SUBMITTED',
                required: false,
              ),
              CheckViewModel(
                checkType: 'SKILL_CERTIFICATE',
                status: 'NOT_SUBMITTED',
                required: false,
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [onboardingRepositoryProvider.overrideWithValue(obRepo)],
            child: const MaterialApp(home: VerificationStatusScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Action required: please submit missing documents.'),
          findsNothing,
        );
        expect(find.text('In progress (typically 24-48 hrs)'), findsOneWidget);

        // When a mandatory check IS NOT_SUBMITTED, action required guidance still appears
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        final obRepoMissingMandatory = _FakeOnboardingRepo(
          profile: const WorkerProfileModel(
            id: 'w_1',
            name: 'Priya',
            onboardingStatus: 'SUBMITTED',
          ),
          verification: const VerificationStatusModel(
            level: 'IN_PROGRESS',
            applicationStatus: 'SUBMITTED',
            requiredChecks: ['IDENTITY'],
            checks: [
              CheckViewModel(
                checkType: 'IDENTITY',
                status: 'NOT_SUBMITTED',
                required: true,
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('def012_mandatory_missing'),
            overrides: [
              onboardingRepositoryProvider.overrideWithValue(
                obRepoMissingMandatory,
              ),
            ],
            child: const MaterialApp(home: VerificationStatusScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Action required: please submit missing documents.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'DEF-013: Offline refresh on SupportScreen shows user-friendly error banner and SnackBar feedback',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final supportRepo = _FakeSupportRepo()..failTickets = false;
        final notifsRepo = _FakeNotificationsRepo();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(supportRepo),
              notificationsRepositoryProvider.overrideWithValue(notifsRepo),
            ],
            child: const MaterialApp(home: SupportScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('supportErrorBanner')), findsNothing);

        // Go offline and tap Refresh
        supportRepo.failTickets = true;
        notifsRepo.failUnread = true;

        await tester.tap(find.byKey(const Key('supportRefreshButton')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('supportErrorBanner')), findsOneWidget);
        expect(
          find.byKey(const Key('supportRefreshErrorSnackBar')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'OBS-01: OnboardingWorkProfileScreen fallback catalogue contains only valid service categories without garbage strings',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              onboardingRepositoryProvider.overrideWithValue(
                _FakeOnboardingRepo(),
              ),
            ],
            child: const MaterialApp(
              home: onboarding_role_screen.OnboardingWorkProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('House Maid'), findsOneWidget);
        expect(find.text('Driver'), findsOneWidget);
        expect(find.text('Cook'), findsOneWidget);
        expect(find.text('Babysitter'), findsOneWidget);
        expect(find.text('Elderly Care Helper'), findsOneWidget);
        expect(find.text('Cleaning Helper'), findsOneWidget);
        expect(find.textContaining('Dfdf'), findsNothing);
      },
    );

    testWidgets('DEF_018: ProfileTabScreen shows installed version 1.0.2', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workProfileRepositoryProvider.overrideWithValue(
              _FakeWorkProfileRepo(
                const WorkProfileModel(id: 'w_1', name: 'Priya'),
              ),
            ),
            onboardingRepositoryProvider.overrideWithValue(
              _FakeOnboardingRepo(
                profile: const WorkerProfileModel(id: 'w_1', name: 'Priya'),
              ),
            ),
            workBookingRepositoryProvider.overrideWithValue(
              _FakeWorkBookingRepo(const []),
            ),
            ratingsRepositoryProvider.overrideWithValue(_FakeRatingsRepo()),
            supportRepositoryProvider.overrideWithValue(_FakeSupportRepo()),
            notificationsRepositoryProvider.overrideWithValue(
              _FakeNotificationsRepo(),
            ),
          ],
          child: const MaterialApp(home: ProfileTabScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Version 1.0.2 (Build 3)'), findsOneWidget);
      expect(find.textContaining('Version 1.0.0'), findsNothing);
    });

    testWidgets(
      'DEF_009 & DEF_013: MyWorkScreen excludes cancelled bookings from Done tab and shows offline error banner instead of empty state',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final bookings = <WorkBookingModel>[
          const WorkBookingModel(
            id: 'b_cancel',
            referenceId: 'BK-9001',
            title: 'Cook',
            customerName: 'Asha',
            area: 'Madhapur',
            monthlyRetainer: 500,
            dateDescription: '10 Dec 2026',
            scheduleTime: '08:00 - 10:00',
            status: 'CANCELLED',
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(bookings),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Done (0)'), findsOneWidget);

        // Tear down tree before pumping offline ProviderScope so initState reloads
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        // Offline error state should not show "No bookings yet" empty state
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _FailingWorkBookingRepo(),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('myWorkOfflineErrorBanner')),
          findsOneWidget,
        );
        expect(find.text('No bookings yet'), findsNothing);
      },
    );

    testWidgets(
      'DEF_015: InterviewDetailsScreen Confirmed timeline entry does not show future scheduledAt',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const interview = InterviewModel(
          id: 'iv_1',
          bookingId: '01a26488-48cd-74a2-bf3a-60a0c7f57099',
          type: 'INTERVIEW',
          status: 'CONFIRMED',
          statusLabel: 'Confirmed',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-25T10:30:00.000Z',
          scheduledAt: '2026-12-25T10:30:00.000Z',
          createdAt: '2026-12-09T09:00:00.000Z',
          updatedAt: '2026-12-10T09:00:00.000Z',
          timeline: [
            InterviewTimelineEntry(label: 'Confirmed', time: '', state: 'done'),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              interviewsRepositoryProvider.overrideWithValue(
                _FakeInterviewsRepo(interview),
              ),
            ],
            child: const MaterialApp(
              home: InterviewDetailsScreen(
                interviewId: 'iv_1',
                interview: interview,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Timeline'), findsOneWidget);
        expect(find.text('Confirmed'), findsWidgets);
        // No confirmedAt or entry.time -> shows 'Completed' without inventing updatedAt or scheduledAt
        expect(find.text('Completed'), findsOneWidget);
        expect(find.textContaining('10 Dec 2026'), findsNothing);
        expect(find.textContaining('25 Dec 2026'), findsNWidgets(2));
      },
    );

    testWidgets(
      'DEF_017: SupportTicketDetailScreen formats booking UUID instead of showing raw UUID',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const rawUuid = '01a26488-48cd-74a2-bf3a-60a0c7f57099';
        const ticket = SupportTicketModel(
          id: 't_1',
          category: 'APP_PROBLEM',
          description: 'Need help',
          status: 'OPEN',
          bookingReference: rawUuid,
          createdAt: '2026-12-10T00:00:00.000Z',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(
                _FakeSupportRepoWithTicket(ticket),
              ),
            ],
            child: const MaterialApp(
              home: SupportTicketDetailScreen(ticketId: 't_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(rawUuid), findsNothing);
      },
    );

    testWidgets(
      'DEF_007: OTP flows (existing login, new registration, invalid OTP, expired OTP, app restart)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        // 1. Existing worker logs in normally (isRegistration: false)
        final tokenStorage1 = _MemTokenStorage();
        final draftStorage1 = _MemDraftStorage();
        final authRepo1 = _ConfigurableAuthRepo(tokenStorage1);
        final onboardingRepo1 = _FakeOnboardingRepo(
          profile: const WorkerProfileModel(
            id: 'w_existing',
            name: 'Sarojini Kolla',
            onboardingStatus: 'SUBMITTED',
          ),
          verification: const VerificationStatusModel(
            level: 'VERIFIED',
            applicationStatus: 'ACTIVE',
          ),
          draftStorage: draftStorage1,
        );
        final c1 = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage1),
            draftStorageProvider.overrideWithValue(draftStorage1),
            authRepositoryProvider.overrideWithValue(authRepo1),
            onboardingRepositoryProvider.overrideWithValue(onboardingRepo1),
          ],
        );
        addTearDown(c1.dispose);
        c1.read(authStateProvider.notifier).setPendingMobile('9876543210');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: c1,
            child: MaterialApp(
              routes: {
                RouteNames.home: (_) =>
                    const Scaffold(body: Text('Home Marker')),
              },
              home: const OtpVerificationScreen(
                mobileNumber: '9876543210',
                isRegistration: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('otpInputField')),
          '123456',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('verifyButton')));
        await tester.pumpAndSettle();
        expect(find.text('Home Marker'), findsOneWidget);
        expect(c1.read(authStateProvider).status, AuthStatus.authenticated);

        // App restart after authentication preserves session
        await c1.read(authStateProvider.notifier).checkSession();
        expect(c1.read(authStateProvider).status, AuthStatus.authenticated);
        expect(await tokenStorage1.getAccessToken(), 'jwt_existing_worker');

        // 2. New worker registers with OTP -> routes to onboarding
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        final tokenStorage2 = _MemTokenStorage();
        final draftStorage2 = _MemDraftStorage();
        final authRepo2 = _ConfigurableAuthRepo(tokenStorage2, isNewUser: true);
        final onboardingRepo2 = _FakeOnboardingRepo(
          profile: null,
          draftStorage: draftStorage2,
        );
        final c2 = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage2),
            draftStorageProvider.overrideWithValue(draftStorage2),
            authRepositoryProvider.overrideWithValue(authRepo2),
            onboardingRepositoryProvider.overrideWithValue(onboardingRepo2),
          ],
        );
        addTearDown(c2.dispose);
        c2.read(authStateProvider.notifier).setPendingMobile('9876543211');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: c2,
            child: MaterialApp(
              routes: {
                RouteNames.profilePhoto: (_) =>
                    const Scaffold(body: Text('Onboarding Step 1 Marker')),
              },
              home: const OtpVerificationScreen(
                mobileNumber: '9876543211',
                isRegistration: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('otpInputField')),
          '123456',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('verifyButton')));
        await tester.pumpAndSettle();
        expect(find.text('Onboarding Step 1 Marker'), findsOneWidget);
        expect(c2.read(authStateProvider).status, AuthStatus.authenticated);

        // 3. Invalid OTP & 4. Expired OTP
        final tokenStorage3 = _MemTokenStorage();
        final authRepo3 = _ConfigurableAuthRepo(
          tokenStorage3,
          errorToThrow: const ValidationFailure(
            message: 'Invalid OTP code',
            code: 'INVALID_OTP',
            statusCode: 400,
          ),
        );
        final c3 = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage3),
            authRepositoryProvider.overrideWithValue(authRepo3),
          ],
        );
        addTearDown(c3.dispose);
        c3.read(authStateProvider.notifier).setPendingMobile('9876543210');

        final invalidOk = await c3
            .read(authStateProvider.notifier)
            .verifyOtp('000000');
        expect(invalidOk, isFalse);
        expect(c3.read(authStateProvider).status, AuthStatus.unauthenticated);
        expect(
          c3.read(authStateProvider).errorMessage,
          contains('Invalid OTP'),
        );

        authRepo3.errorToThrow = const ValidationFailure(
          message: 'OTP has expired. Please request a new one.',
          code: 'OTP_EXPIRED',
          statusCode: 400,
        );
        final expiredOk = await c3
            .read(authStateProvider.notifier)
            .verifyOtp('123456');
        expect(expiredOk, isFalse);
        expect(c3.read(authStateProvider).status, AuthStatus.unauthenticated);
        expect(c3.read(authStateProvider).errorMessage, contains('expired'));
      },
    );
  });
}

class _ConfigurableAuthRepo extends _FakeAuthRepo {
  _ConfigurableAuthRepo(
    super.tokenStorage, {
    this.isNewUser = false,
    this.errorToThrow,
  });

  final bool isNewUser;
  Failure? errorToThrow;

  @override
  Future<AuthSession> verifyOtp({
    required String mobile,
    required String otp,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    final session = AuthSession(
      accessToken: isNewUser ? 'jwt_new_worker' : 'jwt_existing_worker',
      refreshToken: isNewUser ? 'ref_new_worker' : 'ref_existing_worker',
      workerId: isNewUser ? 'w_new' : 'w_existing',
      isNewUser: isNewUser,
    );
    await tokenStorage.saveSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
      workerId: session.workerId,
    );
    return session;
  }
}

class _FailingWorkBookingRepo extends _FakeWorkBookingRepo {
  _FailingWorkBookingRepo() : super(const []);

  @override
  Future<List<WorkBookingModel>> getBookings() async =>
      throw const NetworkFailure(message: 'No internet connection');
}

class _FakeSupportRepoWithTicket extends _FakeSupportRepo {
  _FakeSupportRepoWithTicket(this.ticket);
  final SupportTicketModel ticket;

  @override
  Future<SupportTicketModel?> getTicketById(String id) async => ticket;

  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async => [
    ticket,
  ];
}
