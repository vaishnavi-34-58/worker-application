import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_summary_model.dart';
import 'package:sevanest_worker_app/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/screens/attendance_status_screen.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/widgets/attendance_map_template.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/screens/job_requirement_summary_screen.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_upload_screen.dart';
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
import 'package:sevanest_worker_app/features/verification/presentation/screens/resubmit_document_screen.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/verification_status_screen.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';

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

class _P1OnboardingRepo implements OnboardingRepository {
  VerificationStatusModel status = const VerificationStatusModel(
    level: 'IN_PROGRESS',
    applicationStatus: 'UNDER_REVIEW',
  );
  WorkerProfileModel profile = const WorkerProfileModel(
    id: 'w_1',
    name: 'Test Worker',
    onboardingStatus: 'SUBMITTED',
  );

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

class _P1AttendanceRepo implements AttendanceRepository {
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

class _P1BookingsRepo implements WorkBookingRepository {
  _P1BookingsRepo(this.bookings);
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
  Future<WorkBookingModel?> getBookingById(String id) async =>
      bookings.where((b) => b.id == id).firstOrNull;
  @override
  Future<List<WorkBookingModel>> getBookings() async => bookings;
  @override
  Future<WorkBookingModel> proposeSlot(
    String bookingId, {
    required String proposedAt,
    String? note,
  }) => throw UnimplementedError();
}

class _P1WorkProfileRepo implements WorkProfileRepository {
  _P1WorkProfileRepo(this.profile);
  final WorkProfileModel profile;

  @override
  Future<List<Map<String, dynamic>>> getServiceAreas() async => const [
    {'id': 'a1', 'name': 'Gachibowli'},
    {'id': 'a2', 'name': 'Kondapur'},
  ];

  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async => const [
    {'id': 'cat_cook', 'name': 'Cook'},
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
  }) async {}

  @override
  Future<void> updateRoles(List<String> categoryIds) async {}
}

class _P1RatingsRepo implements RatingsRepository {
  _P1RatingsRepo(this.summary);
  final RatingSummaryModel summary;
  @override
  Future<RatingItemModel?> getRatingForBooking(String bookingId) async => null;
  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async => const [];
  @override
  Future<RatingSummaryModel> getRatingSummary() async => summary;
}

class _P1SupportRepo implements SupportRepository {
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

class _P1NotifsRepo implements NotificationsRepository {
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

class _P1StubJobsRepo implements JobsRepository {
  _P1StubJobsRepo(this.job);
  final JobOpportunityModel job;

  @override
  Future<JobOpportunityModel> acceptJob(String jobId) =>
      throw UnimplementedError();

  @override
  Future<void> declineJob(String jobId, {String? reason}) async {}

  @override
  Future<JobOpportunityModel?> getJobDetails(String jobId) async => job;

  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => [job];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('P1 Smoke Defects', () {
    testWidgets(
      'SN-D04: AttendanceMapTemplate never falsely claims WITHIN GEOFENCE or Perimeter Verified by default & cancelled bookings disable check-in',
      (tester) async {
        final bookingsRepo = _P1BookingsRepo(const [
          WorkBookingModel(
            id: 'bk_cancel',
            referenceId: '#BK-901',
            title: 'Cook',
            customerName: 'Test Customer',
            area: 'Kondapur',
            scheduleTime: '08:00 AM',
            dateDescription: 'Today',
            monthlyRetainer: 5000,
            status: 'CANCELLED',
          ),
        ]);

        final container = ProviderContainer(
          overrides: [
            attendanceRepositoryProvider.overrideWithValue(_P1AttendanceRepo()),
            workBookingRepositoryProvider.overrideWithValue(bookingsRepo),
          ],
        );
        await container.read(workBookingStateProvider.notifier).loadBookings();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AttendanceMapTemplate(
                    customerName: 'Asha',
                    locality: 'Madhapur',
                    onGetDirections: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.textContaining('WITHIN GEOFENCE'), findsNothing);
        expect(find.text('Perimeter Verified'), findsNothing);
        expect(find.text('GPS Unverified'), findsOneWidget);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: AttendanceStatusScreen(bookingId: 'bk_cancel'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('attendanceCancelledBanner')),
          findsOneWidget,
        );
        expect(find.text('Verify Location & Check-In'), findsNothing);
      },
    );

    testWidgets(
      'SN-D05 & SN-D06: WorkProfileModel prefers categoryPreferences & ProfileTab shows N/A on-time when punctualityPct is 0',
      (tester) async {
        final model = WorkProfileModel.fromJson({
          'id': 'w_1',
          'name': 'Priya',
          'categories': [
            {'id': 'cat_cook', 'name': 'Cook'},
          ],
          'categoryPreferences': [
            {
              'categoryId': 'cat_cook',
              'engagementPreferences': ['PART_TIME'],
            },
          ],
          'engagementPreference': 'FULL_TIME',
          'areas': [
            {'areaId': 'a1', 'areaName': 'Gachibowli'},
            {
              'area': {'id': 'a2', 'name': 'Kondapur'},
            },
          ],
        });

        expect(model.engagementPreference, 'PART_TIME');
        expect(model.areaNames, ['Gachibowli', 'Kondapur']);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              workProfileRepositoryProvider.overrideWithValue(
                _P1WorkProfileRepo(model),
              ),
              ratingsRepositoryProvider.overrideWithValue(
                _P1RatingsRepo(
                  const RatingSummaryModel(
                    overallScore: 0,
                    totalReviews: 0,
                    punctualityPct: 0,
                  ),
                ),
              ),
              onboardingRepositoryProvider.overrideWithValue(
                _P1OnboardingRepo(),
              ),
              workBookingRepositoryProvider.overrideWithValue(
                _P1BookingsRepo(const []),
              ),
              supportRepositoryProvider.overrideWithValue(_P1SupportRepo()),
              notificationsRepositoryProvider.overrideWithValue(
                _P1NotifsRepo(),
              ),
            ],
            child: const MaterialApp(home: ProfileTabScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Part Time'), findsOneWidget);
        expect(find.text('Full Time'), findsNothing);
        expect(find.text('Gachibowli, Kondapur'), findsWidgets);
        expect(find.text('N/A'), findsOneWidget);
        expect(find.text('100%'), findsNothing);
      },
    );

    testWidgets(
      'SN-D07: JobOpportunityModel does not fabricate customer note when omitted',
      (tester) async {
        final job = JobOpportunityModel.fromJson({
          'id': 'job_1',
          'serviceCategory': 'Cook',
          'areaName': 'Madhapur',
          'engagementType': 'PART_TIME',
          'monthlyRate': 6000,
        });

        expect(job.requirementNote, isEmpty);
        expect(
          job.requirementNote,
          isNot(contains('Customer specifically requested')),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              jobsRepositoryProvider.overrideWithValue(_P1StubJobsRepo(job)),
            ],
            child: MaterialApp(home: JobRequirementSummaryScreen(job: job)),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('No additional requirements provided.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SN-D09: KycUploadScreen starts with criminal declaration unselected and requires selection',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              onboardingRepositoryProvider.overrideWithValue(
                _P1OnboardingRepo(),
              ),
            ],
            child: const MaterialApp(home: KycUploadScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final radioGroup = tester.widget<RadioGroup<bool>>(
          find.byKey(const Key('criminalDeclarationRadioGroup')),
        );
        expect(radioGroup.groupValue, isNull);
      },
    );

    testWidgets(
      'SN-D28 & SN-D29: UNDER_REVIEW with level VERIFIED does not show Verification Approved and respects requiredChecks',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final obRepo = _P1OnboardingRepo()
          ..status = const VerificationStatusModel(
            level: 'VERIFIED',
            applicationStatus: 'UNDER_REVIEW',
            requiredChecks: [
              'MOBILE_OTP',
              'IDENTITY',
              'ADDRESS',
              'POLICE_VERIFICATION',
              'PREVIOUS_EMPLOYMENT',
            ],
            checks: [
              CheckViewModel(
                checkType: 'PREVIOUS_EMPLOYMENT',
                status: 'NOT_SUBMITTED',
                required: false,
              ),
            ],
          );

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
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();

        expect(find.text('Verification Approved!'), findsNothing);
        expect(find.text('VERIFIED PARTNER'), findsNothing);
        expect(find.text('UNDER REVIEW'), findsOneWidget);
        expect(find.text('Optional'), findsNothing);
        expect(find.text('Not Submitted'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'SN-D30 & SN-D33: ResubmitDocumentScreen renders employer inputs for PREVIOUS_EMPLOYMENT and 10 MB limits',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              onboardingRepositoryProvider.overrideWithValue(
                _P1OnboardingRepo(),
              ),
            ],
            child: const MaterialApp(
              home: ResubmitDocumentScreen(
                checkType: 'PREVIOUS_EMPLOYMENT',
                checkTitle: '6. Prior Employee Reference',
                isInitialUpload: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('resubmitEmployerNameField')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('resubmitEmployerMobileField')),
          findsOneWidget,
        );
        expect(find.text('JPG or PNG up to 10 MB'), findsOneWidget);
        expect(find.text('JPG or PNG up to 5 MB'), findsNothing);
      },
    );
  });
}
