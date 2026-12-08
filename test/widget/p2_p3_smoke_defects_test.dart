import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sevanest_worker_app/core/config/app_config.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/services/fcm_service.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/utils/display_formatters.dart';
import 'package:sevanest_worker_app/core/utils/document_validation_utils.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/data/repositories/work_booking_repository_impl.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/screens/my_work_screen.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_summary_model.dart';
import 'package:sevanest_worker_app/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';
import 'package:sevanest_worker_app/features/interviews/data/models/interview_model.dart';
import 'package:sevanest_worker_app/features/interviews/data/repositories/interviews_repository_impl.dart';
import 'package:sevanest_worker_app/features/interviews/domain/repositories/interviews_repository.dart';
import 'package:sevanest_worker_app/features/interviews/presentation/screens/interview_details_screen.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/screens/jobs_opportunity_list_screen.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/state/jobs_state.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/availability_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_upload_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/profile/presentation/screens/about_screen.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/screens/ratings_received_screen.dart';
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
import 'package:sevanest_worker_app/shared/widgets/sn_ui.dart';

class _MemTokenStorage implements TokenStorage {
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

class _MemDraftStorage implements LocalDraftStorage {
  Map<String, dynamic> data = {};
  @override
  Future<void> clearOnboardingDraft() async => data = {};
  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async => data;
  @override
  Future<String?> getPreferredLanguage() async => 'en';
  @override
  Future<bool> isFirstLaunchCompleted() async => true;
  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> draft) async =>
      data = Map<String, dynamic>.from(draft);
  @override
  Future<void> setFirstLaunchCompleted() async {}
  @override
  Future<void> setPreferredLanguage(String lang) async {}
}

class _StubApiClient extends ApiClient {
  _StubApiClient() : super(tokenStorage: _MemTokenStorage());

  Future<dynamic> Function(String path, dynamic body)? onPost;
  Future<dynamic> Function(String path, Map<String, dynamic>? query)? onGet;

  @override
  Future<dynamic> post(
    String path, {
    dynamic body,
    bool requiresAuth = true,
  }) async {
    if (onPost != null) return onPost!(path, body);
    return <String, dynamic>{};
  }

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
  }) async {
    if (onGet != null) return onGet!(path, queryParams);
    return <String, dynamic>{};
  }
}

class _SpyOnboardingRepo implements OnboardingRepository {
  final List<String> submittedChecks = [];
  VerificationStatusModel status = const VerificationStatusModel(
    level: 'IN_PROGRESS',
    applicationStatus: 'UNDER_REVIEW',
  );
  WorkerProfileModel profile = const WorkerProfileModel(
    id: 'w_1',
    name: 'Test Worker',
    onboardingStatus: 'SUBMITTED',
    criminalDeclaration: CriminalDeclarationModel(
      hasCriminalRecord: false,
      acceptedAt: '2026-12-08T00:00:00Z',
    ),
  );

  @override
  Future<void> submitCheck(
    String checkType, {
    String? documentNumber,
    String? expiresOn,
  }) async {
    submittedChecks.add(checkType);
  }

  @override
  Future<VerificationStatusModel> getVerificationStatus() async => status;
  @override
  Future<WorkerProfileModel?> getProfile() async => profile;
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
    contentType: 'image/jpeg',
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

class _P2JobsRepo implements JobsRepository {
  _P2JobsRepo(this.jobs);
  final List<JobOpportunityModel> jobs;

  @override
  Future<JobOpportunityModel> acceptJob(String jobId) async =>
      jobs.firstWhere((e) => e.id == jobId);
  @override
  Future<void> declineJob(String jobId, {String? reason}) async {}
  @override
  Future<JobOpportunityModel?> getJobDetails(String jobId) async =>
      jobs.where((e) => e.id == jobId).firstOrNull;
  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => jobs;
}

class _P2WorkBookingRepo implements WorkBookingRepository {
  _P2WorkBookingRepo(this.bookings);
  final List<WorkBookingModel> bookings;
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
  Future<WorkBookingModel?> getBookingById(String bookingId) async =>
      bookings.where((e) => e.id == bookingId).firstOrNull;
  @override
  Future<List<WorkBookingModel>> getBookings() async => bookings;
  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) => throw UnimplementedError();
}

class _P2AttendanceRepo implements AttendanceRepository {
  @override
  Future<AttendanceRecordModel?> checkIn(String bookingId) async => null;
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

class _P2RatingsRepo implements RatingsRepository {
  _P2RatingsRepo(this.summary, this.ratings);
  final RatingSummaryModel summary;
  final List<RatingItemModel> ratings;
  @override
  Future<RatingItemModel?> getRatingForBooking(String bookingId) async => null;
  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async => ratings;
  @override
  Future<RatingSummaryModel> getRatingSummary() async => summary;
}

class _P2SupportRepo implements SupportRepository {
  _P2SupportRepo(this.tickets);
  final List<SupportTicketModel> tickets;

  @override
  Future<SupportTicketModel> createTicket({
    required String category,
    required String description,
    String? subject,
    String? bookingReference,
  }) async => tickets.first;
  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [];
  @override
  Future<List<SupportTicketMessageModel>> getTicketMessages(
    String ticketId,
  ) async => const [];
  @override
  Future<SupportTicketModel?> getTicketById(String id) async =>
      tickets.where((t) => t.id == id).firstOrNull;
  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async =>
      tickets;
  @override
  Future<SupportTicketMessageModel> postTicketMessage(
    String ticketId,
    String body,
  ) async => const SupportTicketMessageModel(
    id: 'm1',
    from: 'USER',
    body: 'ok',
    createdAt: '2026-12-08T10:00:00Z',
  );
}

class _P2InterviewsRepo implements InterviewsRepository {
  int getByIdCalls = 0;
  @override
  Future<InterviewModel> acceptInterview(String interviewId) =>
      throw UnimplementedError();
  @override
  Future<InterviewModel> cancelInterview(
    String interviewId, {
    required String reason,
  }) => throw UnimplementedError();
  @override
  Future<InterviewModel> declineInterview(
    String interviewId, {
    required String reason,
  }) => throw UnimplementedError();
  @override
  Future<List<InterviewModel>> getBookingInterviews(String bookingId) async =>
      const [];
  @override
  Future<InterviewModel?> getInterviewById(String interviewId) async {
    getByIdCalls++;
    return InterviewModel(
      id: interviewId,
      bookingId: 'bk_1',
      type: 'INTERVIEW',
      status: getByIdCalls >= 2 ? 'CONFIRMED' : 'REQUESTED',
      statusLabel: getByIdCalls >= 2 ? 'Confirmed' : 'Pending Response',
      requestedBy: 'CUSTOMER',
      preferredAt: '2026-12-10T10:00:00Z',
      scheduledAt: getByIdCalls >= 2 ? '2026-12-10T10:00:00Z' : null,
      createdAt: '2026-12-08T08:00:00Z',
      updatedAt: '2026-12-08T09:00:00Z',
    );
  }

  @override
  Future<List<InterviewModel>> getInterviews({
    int page = 1,
    int limit = 20,
    String? status,
    String? type,
  }) async => const [];
  @override
  Future<InterviewModel> proposeInterviewSlot(
    String interviewId, {
    required String proposedAt,
    String? note,
  }) => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('P2/P3 Smoke Defects', () {
    testWidgets(
      'SN-D10: KycUploadScreen avoids submitCheck 422 crash path & VerificationStatus shows Decl. Saved when criminal declaration saved without document',
      (tester) async {
        final obRepo = _SpyOnboardingRepo();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              onboardingRepositoryProvider.overrideWithValue(obRepo),
            ],
            child: const MaterialApp(home: KycUploadScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(KycUploadScreen), findsOneWidget);
        expect(obRepo.submittedChecks, isEmpty);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              onboardingRepositoryProvider.overrideWithValue(obRepo),
            ],
            child: const MaterialApp(home: VerificationStatusScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Decl. Saved'), findsOneWidget);
        expect(find.text('4. Criminal Self-Declaration'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'SN-D11 & SN-D27: Jobs counts active requests accurately and hides fabricated manager name',
      (tester) async {
        const jobs = [
          JobOpportunityModel(
            id: 'j1',
            bookingNumber: 'BK-001',
            serviceTitle: 'Cook',
            serviceCategory: 'COOKING',
            customerName: 'Asha',
            areaName: 'Madhapur',
            city: 'Hyderabad',
            monthlyRate: 8000,
            engagementType: 'FULL_TIME',
            timings: '8 AM - 4 PM',
            status: 'MATCHED',
            responseDeadlineHours: 24,
            requirementNote: '',
          ),
          JobOpportunityModel(
            id: 'j2',
            bookingNumber: 'BK-002',
            serviceTitle: 'Cleaning',
            serviceCategory: 'CLEANING',
            customerName: 'Ramesh',
            areaName: 'Kondapur',
            city: 'Hyderabad',
            monthlyRate: 6000,
            engagementType: 'PART_TIME',
            timings: '9 AM - 12 PM',
            status: 'CONFIRMED',
            responseDeadlineHours: 24,
            requirementNote: '',
          ),
        ];

        const state = JobsState(opportunities: jobs);
        expect(state.activeRequestCount, 1);
        expect(state.historyCount, 0);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              jobsRepositoryProvider.overrideWithValue(_P2JobsRepo(jobs)),
            ],
            child: const MaterialApp(home: JobsOpportunityListScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('1 '), findsWidgets);
        expect(find.textContaining('Suresh'), findsNothing);
        expect(find.text('SevaNest Worker Support Desk'), findsOneWidget);
      },
    );

    testWidgets(
      'SN-D12 & O-02: MyWorkScreen badge uses accepted/active bookings count & checkIn rethrows non-409 failures',
      (tester) async {
        const bookings = [
          WorkBookingModel(
            id: 'b1',
            referenceId: '#BK-1',
            title: 'Cook',
            customerName: 'Asha',
            area: 'Madhapur',
            scheduleTime: '08:00 AM',
            dateDescription: 'Today',
            monthlyRetainer: 8000,
            status: 'CONFIRMED',
          ),
          WorkBookingModel(
            id: 'b2',
            referenceId: '#BK-2',
            title: 'Old Job',
            customerName: 'Ravi',
            area: 'Kondapur',
            scheduleTime: '09:00 AM',
            dateDescription: 'Yesterday',
            monthlyRetainer: 5000,
            status: 'COMPLETED',
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workBookingRepositoryProvider.overrideWithValue(
                _P2WorkBookingRepo(bookings),
              ),
              attendanceRepositoryProvider.overrideWithValue(
                _P2AttendanceRepo(),
              ),
            ],
            child: const MaterialApp(home: MyWorkScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 Active'), findsOneWidget);
        expect(find.text('2 Active'), findsNothing);

        final api500 = _StubApiClient()
          ..onPost = (_, _) => Future<dynamic>.error(
            const ServerFailure(
              message: 'Server error during check-in',
              statusCode: 500,
            ),
          );
        final repo500 = WorkBookingRepositoryImpl(api500);
        expect(() => repo500.checkIn('b1'), throwsA(isA<ServerFailure>()));

        final api409 = _StubApiClient()
          ..onPost = (_, _) => Future<dynamic>.error(
            const ValidationFailure(
              message: 'Already checked in for today',
              statusCode: 409,
            ),
          );
        final repo409 = WorkBookingRepositoryImpl(api409);
        await expectLater(repo409.checkIn('b1'), completes);
      },
    );

    testWidgets(
      'SN-D13: RatingModel avoids BK-REF/Home Care placeholders & RatingsReceivedScreen shows N/A without fabricated bars',
      (tester) async {
        final item = RatingItemModel.fromJson({
          'id': 'r1',
          'score': 4,
          'createdAt': '2026-12-08T05:00:00Z',
        });
        expect(item.bookingReference, '');
        expect(item.categoryName, 'Service Booking');
        expect(item.date.contains('Recent'), isFalse);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ratingsRepositoryProvider.overrideWithValue(
                _P2RatingsRepo(
                  const RatingSummaryModel(
                    overallScore: 4.0,
                    totalReviews: 2,
                    punctualityPct: 0,
                    hygieneScore: 0,
                    reliabilityScore: 0,
                  ),
                  [item],
                ),
              ),
            ],
            child: const MaterialApp(home: RatingsReceivedScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('N/A'), findsNWidgets(3));
        expect(
          find.textContaining('Star-level distribution is unavailable'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SN-D19, SN-D20, SN-D21, SN-D24, SN-D26: formatters, About version, local timestamps, file size formatting & safe interviews fetch',
      (tester) async {
        expect(
          PhoneNumberUtils.formatIndianDisplay('+919876543210'),
          '+91 9876543210',
        );
        expect(
          PhoneNumberUtils.formatIndianDisplay('9876543210'),
          '+91 9876543210',
        );

        expect(DocumentValidationUtils.formatFileSize(512), '512 B');
        expect(DocumentValidationUtils.formatFileSize(2048), '2 KB');
        expect(
          DocumentValidationUtils.formatFileSize(10 * 1024 * 1024),
          '10.0 MB',
        );
        expect(DocumentValidationUtils.formatBytesToMb(0), '0.0 MB');

        final notif = NotificationItemModel.fromJson({
          'id': 'n1',
          'title': 'Alert',
          'message': 'Test',
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        });
        expect(notif.timeAgo.trim().isNotEmpty, isTrue);

        final ts = DisplayFormatters.formatLocalTimestamp(
          '2026-12-08T05:30:00Z',
        );
        expect(ts, isNotEmpty);

        await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
        expect(
          find.textContaining(
            'Version ${AppConfig.appVersion} (Build ${AppConfig.appBuildNumber})',
          ),
          findsOneWidget,
        );

        final badApi = _StubApiClient()
          ..onGet = (_, _) => Future<dynamic>.error(
            const ServerFailure(message: 'Internal error', statusCode: 500),
          );
        final interviewsRepo = InterviewsRepositoryImpl(apiClient: badApi);
        expect(await interviewsRepo.getBookingInterviews('b1'), isEmpty);
      },
    );

    testWidgets(
      'SN-D22, SN-D23, SN-D25: AvailabilityScreen has clean wage helper text, OnboardingShell renders footer cleanly, Support avoids invented SLA',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              onboardingRepositoryProvider.overrideWithValue(
                _SpyOnboardingRepo(),
              ),
            ],
            child: const MaterialApp(home: AvailabilityScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('expectedSalary'), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            home: OnboardingShell(
              stepId: 'step_test',
              title: 'Test Step',
              body: const SizedBox(height: 1200, child: Text('Content')),
              footer: ElevatedButton(
                onPressed: () {},
                child: const Text('Continue'),
              ),
            ),
          ),
        );
        expect(find.byType(Divider), findsOneWidget);
        expect(find.byType(ClipRect), findsWidgets);

        const ticket = SupportTicketModel(
          id: 't_1',
          category: 'TECHNICAL',
          description: 'App issue',
          status: 'OPEN',
          createdAt: '2026-12-08T05:00:00Z',
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(
                _P2SupportRepo([ticket]),
              ),
            ],
            child: const MaterialApp(home: SupportScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sent'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(
                _P2SupportRepo([ticket]),
              ),
            ],
            child: const MaterialApp(
              home: SupportTicketDetailScreen(ticketId: 't_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('4 business hours'), findsNothing);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportRepositoryProvider.overrideWithValue(
                _P2SupportRepo([ticket]),
              ),
            ],
            child: const MaterialApp(home: CreateSupportRequestScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('4 business hours'), findsNothing);
      },
    );

    testWidgets(
      'SN-D31 & SN-D32: FcmService provider initializes safely and InterviewDetailsScreen refresh reloads latest status',
      (tester) async {
        late FcmService fcmService;
        final repo = _P2InterviewsRepo();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              interviewsRepositoryProvider.overrideWithValue(repo),
              jobsRepositoryProvider.overrideWithValue(_P2JobsRepo(const [])),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                fcmService = ref.watch(fcmServiceProvider);
                return const MaterialApp(
                  home: InterviewDetailsScreen(interviewId: 'int_1'),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(fcmService, isNotNull);
        expect(find.text('Pending Response'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('interviewDetailsRefreshButton')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Confirmed'), findsOneWidget);
      },
    );
  });
}
