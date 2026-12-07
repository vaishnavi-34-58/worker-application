import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/app/router.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/config/support_contact_config.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/screens/my_work_screen.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/data/models/deletion_request_model.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/worker_home_screen.dart';
import 'package:sevanest_worker_app/features/interviews/data/models/interview_model.dart';
import 'package:sevanest_worker_app/features/interviews/data/repositories/interviews_repository_impl.dart';
import 'package:sevanest_worker_app/features/interviews/domain/repositories/interviews_repository.dart';
import 'package:sevanest_worker_app/features/interviews/presentation/screens/interview_details_screen.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/screens/jobs_opportunity_list_screen.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/work_preferences_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/profile/presentation/screens/about_screen.dart';
import 'package:sevanest_worker_app/features/profile/presentation/screens/account_deletion_screen.dart';
import 'package:sevanest_worker_app/features/profile/presentation/screens/documents_verification_screen.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/screens/ratings_received_screen.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/screens/review_detail_screen.dart';
import 'package:sevanest_worker_app/features/safety/data/models/safety_model.dart';
import 'package:sevanest_worker_app/features/safety/data/repositories/safety_repository_impl.dart';
import 'package:sevanest_worker_app/features/safety/domain/repositories/safety_repository.dart';
import 'package:sevanest_worker_app/features/safety/presentation/screens/safety_blocked_users_screen.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_category_model.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/domain/repositories/support_repository.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_screen.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/resubmit_document_screen.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/verification_status_screen.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/screens/work_profile_screen.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/state/work_profile_state.dart';

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}
  @override
  Future<String?> getAccessToken() async => 'jwt_1';
  @override
  Future<String?> getRefreshToken() async => 'ref_1';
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
  _MemDraftStorage([Map<String, dynamic>? initial])
    : _draft = initial != null ? Map<String, dynamic>.from(initial) : {};
  Map<String, dynamic>? _draft;
  @override
  Future<void> clearOnboardingDraft() async => _draft = null;
  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async =>
      _draft != null ? Map<String, dynamic>.from(_draft!) : null;
  @override
  Future<String?> getPreferredLanguage() async => 'en';
  @override
  Future<bool> isFirstLaunchCompleted() async => true;
  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> draft) async {
    _draft = Map<String, dynamic>.from(draft);
  }

  @override
  Future<void> setFirstLaunchCompleted() async {}
  @override
  Future<void> setPreferredLanguage(String lang) async {}
}

class _FakeHttp extends http.BaseClient {
  _FakeHttp(this.handler);
  final Future<http.Response> Function(http.BaseRequest req) handler;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await handler(request);
    return http.StreamedResponse(
      Stream.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
    );
  }
}

class _MockImagePicker extends ImagePickerPlatform {
  String? returnPath;
  @override
  Future<LostDataResponse> getLostData() async => LostDataResponse.empty();
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    return returnPath != null ? XFile(returnPath!) : null;
  }
}

File _createValidPng(String name) {
  final dir = Directory.systemTemp.createTempSync('strict_bug_test_');
  final file = File('${dir.path}/$name');
  const pngBytes = <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0A,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0x00,
    0x01,
    0x00,
    0x00,
    0x05,
    0x00,
    0x01,
    0x0D,
    0x0A,
    0x2D,
    0xB4,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ];
  file.writeAsBytesSync(pngBytes);
  return file;
}

Future<void> _pumpWithRealIo(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

class _StubOnboardingRepo implements OnboardingRepository {
  VerificationStatusModel status;
  _StubOnboardingRepo({
    this.status = const VerificationStatusModel(
      level: 'VERIFIED',
      applicationStatus: 'ACTIVE',
    ),
  });

  @override
  Future<WorkerProfileModel?> getProfile() async => const WorkerProfileModel(
    id: 'w_1',
    name: 'Asha Devi',
    mobile: '9876543210',
    status: 'ACTIVE',
  );
  @override
  Future<VerificationStatusModel> getVerificationStatus() async => status;
  @override
  Future<String?> getPhotoUrl() async => null;
  @override
  Future<Map<String, dynamic>?> getDraft() async => {};
  @override
  Future<void> saveDraft(Map<String, dynamic> draft) async {}
  @override
  Future<void> clearDraft() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubWorkProfileRepo implements WorkProfileRepository {
  WorkProfileModel profile;
  bool blockSave = false;
  bool delaySave = false;
  Completer<void>? saveCompleter;
  int updateProfileCalls = 0;

  _StubWorkProfileRepo({required this.profile});

  @override
  Future<WorkProfileModel> getWorkProfile() async => profile;
  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async => const [
    {'id': 'c1', 'name': 'Cook'},
  ];
  @override
  Future<List<Map<String, dynamic>>> getServiceAreas() async => const [
    {'id': 'a1', 'name': 'Madhapur'},
  ];
  @override
  Future<void> updateRoles(List<String> categoryIds) async {}
  @override
  Future<void> updateAvailability({
    required String engagementPreference,
    required List<String> areaIds,
    required List<Map<String, dynamic>> timeWindows,
  }) async {
    profile = profile.copyWith(
      engagementPreference: engagementPreference,
      areaIds: areaIds,
      timeWindows: timeWindows,
    );
  }

  @override
  Future<void> updateProfile({
    required int experienceYears,
    required List<String> languages,
    required int expectedSalary,
  }) async {
    updateProfileCalls++;
    if (delaySave && saveCompleter != null) {
      await saveCompleter!.future;
    }
    if (blockSave) {
      throw Exception('Unable to update profile on server');
    }
    profile = profile.copyWith(
      experienceYears: experienceYears,
      languages: languages,
      expectedSalary: expectedSalary,
    );
  }
}

class _StubSupportRepo implements SupportRepository {
  int createCalls = 0;
  String? lastSubject;
  String? lastDescription;
  final List<SupportTicketModel> tickets;

  _StubSupportRepo({this.tickets = const []});

  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [];
  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async =>
      tickets;
  @override
  Future<SupportTicketModel?> getTicketById(String id) async => null;
  @override
  Future<SupportTicketModel> createTicket({
    required String category,
    String? subject,
    required String description,
    String? bookingReference,
  }) async {
    createCalls++;
    lastSubject = subject;
    lastDescription = description;
    return SupportTicketModel(
      id: 'TKT-901',
      category: category,
      subject: subject ?? category,
      description: description,
      status: 'OPEN',
      createdAt: '2026-12-07T00:00:00Z',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubSafetyRepo implements SafetyRepository {
  @override
  Future<List<SafetyBlockModel>> listBlocks() async => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubAuthRepo implements AuthRepository {
  @override
  Future<DeletionRequestModel?> getAccountDeletionStatus() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubWorkBookingRepo implements WorkBookingRepository {
  final List<WorkBookingModel> items;
  _StubWorkBookingRepo(this.items);
  @override
  Future<List<WorkBookingModel>> getBookings() async => items;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubJobsRepo implements JobsRepository {
  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => const [];
  @override
  Future<JobOpportunityModel?> getJobDetails(String jobId) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubNotificationsRepo implements NotificationsRepository {
  @override
  Future<int> getUnreadCount() async => 0;
  @override
  Future<List<NotificationItemModel>> getNotifications({
    int page = 1,
    int limit = 20,
    bool? unreadOnly,
  }) async => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubRatingsRepo implements RatingsRepository {
  @override
  Future<RatingSummaryModel> getRatingSummary() async =>
      const RatingSummaryModel();
  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubInterviewsRepo implements InterviewsRepository {
  List<InterviewModel> list;
  final List<List<InterviewModel>>? scriptedResponses;
  int _getCalls = 0;
  _StubInterviewsRepo(this.list, {this.scriptedResponses});

  @override
  Future<List<InterviewModel>> getInterviews({
    int page = 1,
    int limit = 20,
    String? status,
    String? type,
  }) async {
    if (scriptedResponses != null && scriptedResponses!.isNotEmpty) {
      final idx = _getCalls < scriptedResponses!.length
          ? _getCalls
          : scriptedResponses!.length - 1;
      _getCalls++;
      list = scriptedResponses![idx];
    }
    return list;
  }

  @override
  Future<InterviewModel?> getInterviewById(String interviewId) async =>
      list.where((e) => e.id == interviewId).firstOrNull;

  @override
  Future<InterviewModel> acceptInterview(String interviewId) async =>
      list.firstWhere((e) => e.id == interviewId);

  @override
  Future<InterviewModel> declineInterview(
    String interviewId, {
    required String reason,
  }) async => throw UnimplementedError();

  @override
  Future<InterviewModel> proposeInterviewSlot(
    String interviewId, {
    required String proposedAt,
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<InterviewModel> cancelInterview(
    String interviewId, {
    required String reason,
  }) async => throw UnimplementedError();

  @override
  Future<List<InterviewModel>> getBookingInterviews(String bookingId) async =>
      const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BUG-43: VerificationStatusScreen Back & System Back Guard', () {
    testWidgets(
      'System back at root stack falls back in-app without closing app',
      (tester) async {
        final obRepo = _StubOnboardingRepo(
          status: const VerificationStatusModel(
            level: 'IN_PROGRESS',
            applicationStatus: 'UNDER_REVIEW',
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [onboardingRepositoryProvider.overrideWithValue(obRepo)],
            child: const MaterialApp(
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: VerificationStatusScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Back'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Documents ready'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('BUG-46: Independent Multi-Category Engagements & Allowed Validation', () {
    testWidgets(
      'WorkPreferencesScreen retains independent engagement selections for multiple categories',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final draft = _MemDraftStorage({
          'roles': ['House Maid', 'Driver'],
        });
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me/availability') {
              return http.Response('{}', 200);
            }
            return http.Response('{"data": []}', 200);
          }),
        );
        final obRepo = OnboardingRepositoryImpl(
          apiClient: client,
          draftStorage: draft,
        );

        final container = ProviderContainer(
          overrides: [
            draftStorageProvider.overrideWithValue(draft),
            onboardingRepositoryProvider.overrideWithValue(obRepo),
          ],
        );
        addTearDown(container.dispose);
        await container
            .read(onboardingStateProvider.notifier)
            .loadInitialProgress();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              onGenerateRoute: AppRouter.onGenerateRoute,
              routes: {
                RouteNames.availability: (_) =>
                    const Scaffold(body: Text('Availability Route')),
              },
              home: const WorkPreferencesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('House Maid'), findsOneWidget);
        expect(find.text('Driver'), findsOneWidget);
        expect(find.text('Live-in'), findsOneWidget);
        expect(find.text('Daily'), findsOneWidget);

        await tester.ensureVisible(find.text('Live-in'));
        await tester.tap(find.text('Live-in'));
        await tester.ensureVisible(find.text('Daily'));
        await tester.tap(find.text('Daily'));
        await tester.ensureVisible(find.text('Indiranagar'));
        await tester.tap(find.text('Indiranagar'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        final saved = await draft.getOnboardingDraft();
        final byCategory =
            saved?['engagementPreferencesByCategory'] as Map<String, dynamic>?;
        expect(byCategory?['House Maid'], contains('LIVE_IN'));
        expect(byCategory?['Driver'], contains('DAILY'));
      },
    );

    testWidgets(
      'Edit Preferences blocks saving invalid engagement option for selected category (Cook rejects Full-time)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final repo = _StubWorkProfileRepo(
          profile: const WorkProfileModel(
            id: 'w_1',
            name: 'Anita',
            categoryNames: ['Cook'],
            areaIds: ['a1'],
            areaNames: ['Madhapur'],
            engagementPreference:
                'FULL_TIME', // Invalid for Cook (Part-time, Monthly)
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [workProfileRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: WorkProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('edit_Work_Areas_&_Schedule')),
        );
        await tester.tap(find.byKey(const Key('edit_Work_Areas_&_Schedule')));
        await tester.pumpAndSettle();

        expect(find.text('Part-time'), findsOneWidget);
        expect(find.text('Monthly'), findsOneWidget);
        expect(find.text('Full-time'), findsNothing);

        final saveBtnFinder = find.byKey(const Key('savePreferencesButton'));
        expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNull);

        await tester.tap(find.text('Monthly'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<ElevatedButton>(saveBtnFinder).onPressed,
          isNotNull,
        );
      },
    );
  });

  group('BUG-47 & BUG-48: Normalized Dirty State & Validation Guard', () {
    testWidgets(
      'Normalized identical salary (015000), invalid salary (0), and in-flight state keep Save Details disabled',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final repo = _StubWorkProfileRepo(
          profile: const WorkProfileModel(
            id: 'w_1',
            name: 'Ravi',
            languages: ['English'],
            expectedSalary: 15000,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [workProfileRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: WorkProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('edit_Languages_&_Fixing_Charge')),
        );
        await tester.tap(
          find.byKey(const Key('edit_Languages_&_Fixing_Charge')),
        );
        await tester.pumpAndSettle();

        final saveBtnFinder = find.byKey(const Key('saveDetailsButton'));

        // Leading zero represents unchanged numeric 15000 -> remains disabled
        await tester.enterText(find.byType(TextFormField), '015000');
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNull);

        // Zero salary is invalid -> remains disabled
        await tester.enterText(find.byType(TextFormField), '0');
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNull);

        // Valid salary change enables button, disables while in flight, shows confirmation
        repo.delaySave = true;
        repo.saveCompleter = Completer<void>();
        await tester.enterText(find.byType(TextFormField), '18500');
        await tester.pumpAndSettle();
        expect(
          tester.widget<ElevatedButton>(saveBtnFinder).onPressed,
          isNotNull,
        );

        await tester.ensureVisible(saveBtnFinder);
        await tester.tap(saveBtnFinder);
        await tester.pump();
        expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNull);

        repo.saveCompleter!.complete();
        await tester.pumpAndSettle();

        expect(repo.updateProfileCalls, 1);
        expect(
          find.text('Your work profile details have been saved successfully.'),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'BUG-50: Optional Document Labels & Upload on VerificationStatusScreen',
    () {
      testWidgets(
        'VerificationStatusScreen labels optional NOT_SUBMITTED docs as Optional and opens initial upload',
        (tester) async {
          final repo = _StubOnboardingRepo(
            status: const VerificationStatusModel(
              level: 'IN_PROGRESS',
              applicationStatus: 'UNDER_REVIEW',
              checks: [
                CheckViewModel(
                  checkType: 'IDENTITY',
                  status: 'APPROVED',
                  required: true,
                ),
                CheckViewModel(
                  checkType: 'ADDRESS',
                  status: 'NOT_SUBMITTED',
                  required: true,
                ),
                CheckViewModel(
                  checkType: 'POLICE_VERIFICATION',
                  status: 'PENDING',
                  required: true,
                ),
                CheckViewModel(
                  checkType: 'SELFIE',
                  status: 'APPROVED',
                  required: true,
                ),
                CheckViewModel(
                  checkType: 'SKILL_CERTIFICATE',
                  status: 'NOT_SUBMITTED',
                  required: false,
                ),
                CheckViewModel(
                  checkType: 'PREVIOUS_EMPLOYMENT',
                  status: 'NOT_SUBMITTED',
                  required: false,
                ),
              ],
            ),
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [onboardingRepositoryProvider.overrideWithValue(repo)],
              child: const MaterialApp(home: VerificationStatusScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Optional'), findsNWidgets(2));
          expect(find.text('Not Submitted'), findsOneWidget);

          await tester.ensureVisible(
            find.text('5. Skill Certificate / License'),
          );
          await tester.tap(find.text('5. Skill Certificate / License'));
          await tester.pumpAndSettle();

          expect(find.byType(ResubmitDocumentScreen), findsOneWidget);
          expect(
            find.text('Upload 5. Skill Certificate / License'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group('BUG-59 & BUG-60: System Back Never Exits App From Secondary Modules', () {
    testWidgets(
      'System back at root on profile modules returns in-app to Home instead of closing app',
      (tester) async {
        final obRepo = _StubOnboardingRepo();
        final screens = <Widget>[
          const DocumentsVerificationScreen(),
          const SafetyBlockedUsersScreen(),
          const AboutScreen(),
          const AccountDeletionScreen(),
          const SupportScreen(),
          const ReviewDetailScreen(),
          const MyWorkScreen(),
          const RatingsReceivedScreen(),
        ];

        for (final screen in screens) {
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey('scope_${screen.runtimeType}'),
              overrides: [
                onboardingRepositoryProvider.overrideWithValue(obRepo),
                safetyRepositoryProvider.overrideWithValue(_StubSafetyRepo()),
                authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
                supportRepositoryProvider.overrideWithValue(_StubSupportRepo()),
                notificationsRepositoryProvider.overrideWithValue(
                  _StubNotificationsRepo(),
                ),
                workBookingRepositoryProvider.overrideWithValue(
                  _StubWorkBookingRepo(const []),
                ),
                jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
                ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
                workProfileRepositoryProvider.overrideWithValue(
                  _StubWorkProfileRepo(profile: const WorkProfileModel()),
                ),
              ],
              child: MaterialApp(
                onGenerateRoute: AppRouter.onGenerateRoute,
                home: screen,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await ProviderScope.containerOf(
            tester.element(find.byWidget(screen)),
          ).read(onboardingStateProvider.notifier).loadInitialProgress();
          await tester.pumpAndSettle();

          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          expect(
            find.byType(WorkerHomeScreen),
            findsOneWidget,
            reason:
                '${screen.runtimeType} should navigate back to WorkerHomeScreen',
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('BUG-62: SupportContactConfig Validation & Defensive Key Parsing', () {
    test(
      'Rejects non-dialable garbage and reads alternate backend support phone keys',
      () {
        expect(const SupportContactConfig(phone: 'abc').sanitizedPhone, isNull);
        expect(const SupportContactConfig(phone: '+').sanitizedPhone, isNull);

        final parsed = SupportContactConfig.fromAppConfigJson({
          'support': {'phoneNumber': '+91 98765-43210'},
        });
        expect(parsed.sanitizedPhone, '+919876543210');
      },
    );
  });

  group('BUG-63: Interview Overlap Checks Cross-Timezone & Fresh Fetch', () {
    test(
      'Detects IST/UTC offset overlap and accepts ACCEPTED/SCHEDULED reservations',
      () {
        final confirmedIst = InterviewModel(
          id: 'c1',
          bookingId: 'b1',
          type: 'INTERVIEW',
          status: 'ACCEPTED',
          statusLabel: 'Accepted',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-10T10:00:00+05:30', // 04:30Z - 05:30Z
          scheduledAt: '2026-12-10T10:00:00+05:30',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
        );
        final overlappingUtc = InterviewModel(
          id: 'r1',
          bookingId: 'b2',
          type: 'TRIAL',
          status: 'REQUESTED',
          statusLabel: 'Requested',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-10T05:00:00Z',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
        );
        final cancelledSameTime = InterviewModel(
          id: 'x1',
          bookingId: 'b3',
          type: 'TRIAL',
          status: 'CANCELLED',
          statusLabel: 'Cancelled',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-10T05:00:00Z',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
        );

        expect(overlappingUtc.findOverlapWith([confirmedIst]), isNotNull);
        expect(overlappingUtc.findOverlapWith([cancelledSameTime]), isNull);
      },
    );

    testWidgets(
      'InterviewDetailsScreen fetches fresh server schedule when cache is empty/stale before accepting',
      (tester) async {
        const candidate = InterviewModel(
          id: 'req-1',
          bookingId: 'b2',
          type: 'INTERVIEW',
          status: 'REQUESTED',
          statusLabel: 'Requested',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-18T10:30:00Z',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
          allowedActions: ['accept', 'decline'],
        );
        const remoteConfirmed = InterviewModel(
          id: 'conf-remote',
          bookingId: 'b1',
          type: 'INTERVIEW',
          status: 'CONFIRMED',
          statusLabel: 'Confirmed',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-18T10:00:00Z',
          scheduledAt: '2026-12-18T10:00:00Z',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
        );

        final repo = _StubInterviewsRepo(
          [candidate],
          scriptedResponses: [
            [candidate],
            [candidate, remoteConfirmed],
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              interviewsRepositoryProvider.overrideWithValue(repo),
              jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: InterviewDetailsScreen(interview: candidate),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final acceptBtn = find.byKey(const Key('acceptInterviewButton'));
        await tester.ensureVisible(acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        expect(find.text('Schedule Conflict Detected'), findsOneWidget);
      },
    );
  });

  group('BUG-64: Dedicated Emergency Contact Support Request Fallback', () {
    testWidgets(
      'When direct emergency contact PATCH fails, Request via Support submits Emergency Contact Update Request without faking saved display',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final supportRepo = _StubSupportRepo();
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'id': 'w_1',
                  'name': 'Priya',
                  'mobile': '9876543210',
                  'status': 'ACTIVE',
                  'emergencyContact': {'name': 'Sita', 'mobile': '9123456789'},
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me' && req.method == 'PATCH') {
              return http.Response(
                jsonEncode({
                  'message': 'Direct emergency edits require staff review',
                }),
                403,
              );
            }
            if (req.url.path == '/api/v1/workers/me/verification') {
              return http.Response(
                jsonEncode({
                  'level': 'VERIFIED',
                  'applicationStatus': 'ACTIVE',
                  'checks': [],
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(client),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(profile: const WorkProfileModel()),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _StubWorkBookingRepo(const []),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(supportRepo),
              authStateProvider.overrideWith(
                () => _TestAuthNotifier(
                  const AuthState(
                    status: AuthStatus.authenticated,
                    session: AuthSession(
                      accessToken: 'jwt',
                      refreshToken: 'ref',
                      workerId: 'w_1',
                      mobile: '9876543210',
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ProfileTabScreen())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('emergencyNameEditField')),
          'Lakshmi',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyMobileEditField')),
          '9012345678',
        );
        await tester.tap(find.byKey(const Key('saveEmergencyContactButton')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('requestEmergencyViaSupportButton')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Emergency Contact Update Request'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('submitEmergencySupportRequestButton')),
        );
        await tester.pumpAndSettle();

        expect(supportRepo.createCalls, 1);
        expect(supportRepo.lastSubject, 'Emergency Contact Update Request');
        expect(
          supportRepo.lastDescription,
          contains('Proposed Emergency Contact: Lakshmi (+91 9012345678)'),
        );
        // Saved display keeps Sita (+91 9123456789) until operations approves
        expect(find.textContaining('Sita • +91 9123456789'), findsOneWidget);
        expect(
          find.textContaining('Update Pending (Sent • TKT-901)'),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'BUG-65: Partial Bracket Stripping, Expired Session & Non-Retryable Validation',
    () {
      test(
        'Sanitizer strips partial/truncated :[{field: check errors cleanly',
        () {
          final cleaned = PhoneNumberUtils.sanitizeErrorMessage(
            'the check cannot be submitted yet :[{field: check',
          );
          expect(cleaned, 'the check cannot be submitted yet');
          expect(cleaned.contains('[{field:'), isFalse);
          expect(cleaned.contains('field:'), isFalse);
        },
      );

      testWidgets(
        '400 validation hides Retry button and never shows Tap Retry, while 500 exposes Retry button',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          final origPicker = ImagePickerPlatform.instance;
          final mockPicker = _MockImagePicker();
          final tempImg = _createValidPng('doc.png');
          mockPicker.returnPath = tempImg.path;
          ImagePickerPlatform.instance = mockPicker;
          addTearDown(() {
            ImagePickerPlatform.instance = origPicker;
            PaintingBinding.instance.imageCache.clear();
            try {
              if (tempImg.parent.existsSync()) {
                tempImg.parent.deleteSync(recursive: true);
              }
            } catch (_) {}
          });

          int requestUploadStatus = 400;
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: _FakeHttp((req) async {
              if (req.url.path.contains('/documents')) {
                if (requestUploadStatus == 400) {
                  return http.Response(
                    jsonEncode({
                      'message':
                          'the check cannot be submitted yet :[{field: check',
                    }),
                    400,
                  );
                }
                return http.Response(
                  jsonEncode({'message': 'Server down'}),
                  500,
                );
              }
              return http.Response('{}', 200);
            }),
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                apiClientProvider.overrideWithValue(client),
                draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              ],
              child: const MaterialApp(
                home: ResubmitDocumentScreen(
                  checkType: 'SKILL_CERTIFICATE',
                  checkTitle: 'Skill Certificate / License',
                  isInitialUpload: true,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('Or choose from photo gallery'));
          await tester.tap(find.text('Or choose from photo gallery'));
          await _pumpWithRealIo(tester);
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.widgetWithText(ElevatedButton, 'Upload & Submit'),
          );
          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Upload & Submit'),
          );
          await _pumpWithRealIo(tester);
          await tester.pumpAndSettle();

          // 400 validation: sanitized text, NO Tap Retry, NO Retry button
          expect(find.textContaining('[{field:'), findsNothing);
          expect(find.textContaining('Tap Retry'), findsNothing);
          expect(
            find.byKey(const Key('retryDocumentUploadButton')),
            findsNothing,
          );

          // 500 server error: shows user-friendly message + Retry button
          requestUploadStatus = 500;
          await tester.ensureVisible(
            find.widgetWithText(ElevatedButton, 'Upload & Submit'),
          );
          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Upload & Submit'),
          );
          await _pumpWithRealIo(tester);
          await tester.pumpAndSettle();

          expect(
            find.text(
              "We couldn't complete your request right now. Tap Retry to try again.",
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('retryDocumentUploadButton')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group('Phase 2: Frontend Completion Without Invented Backend Persistence', () {
    test(
      'BUG-46: CategoryEngagementPreference serializes/deserializes cleanly and preserves backend honesty',
      () {
        final fromList = CategoryEngagementPreference.parseList([
          {
            'categoryId': 'cat_cook',
            'categoryName': 'Cook',
            'engagementTypes': ['PART_TIME', 'MONTHLY'],
          },
          {
            'categoryId': 'cat_driver',
            'categoryName': 'Driver',
            'engagementPreference': 'DAILY',
          },
        ]);
        expect(fromList.length, 2);
        expect(fromList[0].categoryId, 'cat_cook');
        expect(fromList[0].engagementTypes, ['PART_TIME', 'MONTHLY']);
        expect(fromList[0].isValidForCategory(), isTrue);
        expect(fromList[1].primaryEngagement, 'DAILY');
        expect(fromList[1].isValidForCategory(), isTrue);

        final invalidCook = const CategoryEngagementPreference(
          categoryId: 'cat_cook',
          categoryName: 'Cook',
          engagementTypes: ['FULL_TIME'],
        );
        expect(invalidCook.isValidForCategory(), isFalse);

        final serializedApi = CategoryEngagementPreference.serializeList(
          fromList,
        );
        expect(serializedApi, [
          {
            'categoryId': 'cat_cook',
            'engagementPreferences': ['PART_TIME', 'MONTHLY'],
          },
          {
            'categoryId': 'cat_driver',
            'engagementPreferences': ['DAILY'],
          },
        ]);
        final roundTrip = CategoryEngagementPreference.parseList(
          CategoryEngagementPreference.serializeDraftList(fromList),
        );
        expect(roundTrip, fromList);

        final wpWithLegacyArrangements = WorkProfileModel.fromJson({
          'id': 'w_1',
          'arrangements': ['HOURLY', 'DAILY'],
        });
        expect(wpWithLegacyArrangements.engagementPreference, 'HOURLY');
        expect(wpWithLegacyArrangements.legacyEngagementPreferences, [
          'HOURLY',
          'DAILY',
        ]);

        final wpWithBackend = WorkProfileModel.fromJson({
          'id': 'w_1',
          'categoryPreferences': [
            {
              'categoryId': 'cat_cook',
              'categoryName': 'Cook',
              'engagementTypes': ['MONTHLY'],
            },
          ],
        });
        expect(wpWithBackend.hasBackendCategoryPreferences, isTrue);
        expect(wpWithBackend.engagementPreference, 'MONTHLY');
        expect(wpWithBackend.toJson()['categoryPreferences'], isNotNull);

        final wpWithoutBackend = WorkProfileModel.fromJson({
          'id': 'w_1',
          'engagementPreference': 'PART_TIME',
        });
        expect(wpWithoutBackend.hasBackendCategoryPreferences, isFalse);

        final workerProfile = WorkerProfileModel.fromJson({
          'name': 'Priya',
          'categoryPreferences': {
            'House Maid': ['PART_TIME', 'LIVE_IN'],
          },
        });
        expect(workerProfile.hasBackendCategoryPreferences, isTrue);
        expect(workerProfile.toJson()['categoryPreferences'], hasLength(1));
      },
    );

    test(
      'BUG-63: InterviewsRepositoryImpl surfaces HTTP 409 INTERVIEW_CONFLICT cleanly',
      () async {
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            return http.Response(
              jsonEncode({
                'code': 'INTERVIEW_CONFLICT',
                'message': 'This time overlaps with a confirmed slot.',
              }),
              409,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        final repo = InterviewsRepositoryImpl(apiClient: client);
        expect(
          () => repo.acceptInterview('int_1'),
          throwsA(
            isA<Failure>()
                .having((f) => f.statusCode, 'statusCode', 409)
                .having((f) => f.code, 'code', 'INTERVIEW_CONFLICT'),
          ),
        );
      },
    );

    testWidgets(
      'BUG-63: 409 INTERVIEW_CONFLICT asks worker to choose another time and preserves interview details',
      (tester) async {
        const candidate = InterviewModel(
          id: 'int_409',
          bookingId: 'bk_409',
          type: 'TRIAL',
          status: 'REQUESTED',
          statusLabel: 'Requested',
          requestedBy: 'CUSTOMER',
          preferredAt: '2026-12-22T09:00:00Z',
          note: 'Prefer morning kitchen trial',
          createdAt: '2026-12-01T00:00:00Z',
          updatedAt: '2026-12-01T00:00:00Z',
          allowedActions: ['accept', 'decline', 'propose'],
        );

        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me/interviews') {
              return http.Response(
                jsonEncode({
                  'data': [candidate.toJson()],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/interviews/int_409') {
              return http.Response(
                jsonEncode({'data': candidate.toJson()}),
                200,
              );
            }
            if (req.url.path ==
                '/api/v1/workers/me/interviews/int_409/accept') {
              return http.Response(
                jsonEncode({
                  'code': 'INTERVIEW_CONFLICT',
                  'message':
                      'Selected time conflicts with an existing interview.',
                }),
                409,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(client),
              jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
            ],
            child: const MaterialApp(
              home: InterviewDetailsScreen(interview: candidate),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final acceptBtn = find.byKey(const Key('acceptInterviewButton'));
        await tester.ensureVisible(acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirm Accept'));
        await tester.pumpAndSettle();

        expect(find.text('Schedule Conflict'), findsOneWidget);
        expect(
          find.textContaining('Please choose another time.'),
          findsOneWidget,
        );
        expect(find.text('Choose Another Time'), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Selected interview details remain preserved after 409 conflict
        expect(
          find.textContaining('Prefer morning kitchen trial'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('acceptInterviewButton')), findsOneWidget);
      },
    );

    testWidgets(
      'BUG-64: ProfileTabScreen retrieves existing pending emergency contact ticket and rejects registered number',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final supportRepo = _StubSupportRepo(
          tickets: const [
            SupportTicketModel(
              id: 'TKT-777',
              category: 'OTHER',
              subject: 'Emergency Contact Update Request',
              description:
                  'Request Type: Emergency Contact Update\nProposed Emergency Contact: Asha (+91 9012345678)',
              status: 'IN_PROGRESS',
              createdAt: '2026-12-06T12:00:00Z',
            ),
          ],
        );

        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'id': 'w_1',
                  'name': 'Priya',
                  'mobile': '9876543210',
                  'status': 'ACTIVE',
                  'emergencyContact': {'name': 'Sita', 'mobile': '9123456789'},
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/verification') {
              return http.Response(
                jsonEncode({
                  'level': 'VERIFIED',
                  'applicationStatus': 'ACTIVE',
                  'checks': [],
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(client),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(profile: const WorkProfileModel()),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _StubWorkBookingRepo(const []),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(supportRepo),
              authStateProvider.overrideWith(
                () => _TestAuthNotifier(
                  const AuthState(
                    status: AuthStatus.authenticated,
                    session: AuthSession(
                      accessToken: 'jwt',
                      refreshToken: 'ref',
                      workerId: 'w_1',
                      mobile: '9876543210',
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ProfileTabScreen())),
          ),
        );
        await tester.pumpAndSettle();

        // Retrieved pending ticket state shown alongside unchanged saved contact
        expect(find.textContaining('Sita • +91 9123456789'), findsOneWidget);
        expect(
          find.textContaining('Update Pending (Being handled • TKT-777)'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pendingEmergencyTicketBanner')),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Pending Support Request (TKT-777): Being handled',
          ),
          findsOneWidget,
        );

        // Blocks worker's own registered mobile number
        await tester.enterText(
          find.byKey(const Key('emergencyNameEditField')),
          'Self',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyMobileEditField')),
          '9876543210',
        );
        await tester.tap(find.byKey(const Key('saveEmergencyContactButton')));
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'cannot be the same as your registered mobile number',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'BUG-62: Integrates GET /api/v1/app-config support.phone, rejects invalid values, and launches dialer',
      (tester) async {
        final validClient = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/app-config') {
              return http.Response(
                jsonEncode({
                  'support': {
                    'phone': '+91 800-123-4567',
                    'email': 'care@sevanest.in',
                  },
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        );

        Uri? launchedUri;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(validClient),
              jobsRepositoryProvider.overrideWithValue(_StubJobsRepo()),
              onboardingRepositoryProvider.overrideWithValue(
                _StubOnboardingRepo(),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
              phoneCallLauncherProvider.overrideWithValue((uri) async {
                launchedUri = uri;
                return true;
              }),
            ],
            child: const MaterialApp(home: JobsOpportunityListScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final callBtn = find.byKey(const Key('bookingAssistanceCallButton'));
        await tester.ensureVisible(callBtn);
        await tester.tap(callBtn);
        await tester.pumpAndSettle();

        expect(launchedUri, Uri(scheme: 'tel', path: '+918001234567'));
      },
    );
  });

  group('Final Backend Integration Contracts (68b0406)', () {
    test(
      'BUG-46: WorkProfileRepositoryImpl merges GET /availability, sends categoryPreferences on PATCH, reads fresh GET, and handles 422 ENGAGEMENT_NOT_OFFERED',
      () async {
        Map<String, dynamic>? savedPatchBody;
        var currentCatPrefs = <Map<String, dynamic>>[];

        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'data': {
                    'id': 'w_1',
                    'name': 'Priya',
                    'categories': [
                      {'id': 'uuid_cook', 'name': 'Cook'},
                      {'id': 'uuid_driver', 'name': 'Driver'},
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/availability' &&
                req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'data': {
                    'engagementPreference': 'PART_TIME',
                    'categoryPreferences': currentCatPrefs,
                    'areaIds': ['area_1'],
                    'timeWindows': [
                      {'start': '08:00', 'end': '12:00'},
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/availability' &&
                req.method == 'PATCH') {
              savedPatchBody =
                  jsonDecode((req as http.Request).body)
                      as Map<String, dynamic>;
              final reqCatPrefs =
                  (savedPatchBody!['categoryPreferences'] as List?) ?? [];
              for (final entry in reqCatPrefs) {
                final m = entry as Map;
                final engs = (m['engagementPreferences'] as List?) ?? [];
                if (m['categoryId'] == 'uuid_cook' &&
                    engs.contains('FULL_TIME')) {
                  return http.Response(
                    jsonEncode({
                      'code': 'ENGAGEMENT_NOT_OFFERED',
                      'message': 'FULL_TIME is not offered for Cook.',
                    }),
                    422,
                    headers: {'content-type': 'application/json'},
                  );
                }
              }
              currentCatPrefs = reqCatPrefs
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            if (req.url.path == '/api/v1/service-categories') {
              return http.Response(
                jsonEncode({
                  'data': [
                    {'id': 'uuid_cook', 'name': 'Cook'},
                    {'id': 'uuid_driver', 'name': 'Driver'},
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/service-areas') {
              return http.Response(
                jsonEncode({
                  'data': [
                    {'id': 'area_1', 'name': 'Madhapur'},
                  ],
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final repo = WorkProfileRepositoryImpl(apiClient: client);
        final container = ProviderContainer(
          overrides: [workProfileRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(workProfileStateProvider.notifier);
        await notifier.loadData();

        // Save independent per-category preferences
        final ok = await notifier.updateAvailability(
          engagementPreference: 'MONTHLY',
          categoryPreferences: const [
            CategoryEngagementPreference(
              categoryId: 'uuid_cook',
              categoryName: 'Cook',
              engagementTypes: ['MONTHLY'],
            ),
            CategoryEngagementPreference(
              categoryId: 'uuid_driver',
              categoryName: 'Driver',
              engagementTypes: ['DAILY', 'HOURLY'],
            ),
          ],
          areaIds: const ['area_1'],
          timeWindows: const [
            {'start': '08:00', 'end': '12:00'},
          ],
        );
        expect(ok, isTrue);
        expect(savedPatchBody?['categoryPreferences'], [
          {
            'categoryId': 'uuid_cook',
            'engagementPreferences': ['MONTHLY'],
          },
          {
            'categoryId': 'uuid_driver',
            'engagementPreferences': ['DAILY', 'HOURLY'],
          },
        ]);

        // Reopen / fresh GET returns saved categoryPreferences
        final freshProfile = await repo.getWorkProfile();
        expect(freshProfile.hasBackendCategoryPreferences, isTrue);
        expect(freshProfile.categoryPreferences[0].categoryId, 'uuid_cook');
        expect(freshProfile.categoryPreferences[0].engagementTypes, [
          'MONTHLY',
        ]);
        expect(freshProfile.categoryPreferences[1].categoryId, 'uuid_driver');
        expect(freshProfile.categoryPreferences[1].engagementTypes, [
          'DAILY',
          'HOURLY',
        ]);

        // Backend 422 ENGAGEMENT_NOT_OFFERED handled cleanly without crash or false success
        final badOk = await notifier.updateAvailability(
          engagementPreference: 'FULL_TIME',
          categoryPreferences: const [
            CategoryEngagementPreference(
              categoryId: 'uuid_cook',
              categoryName: 'Cook',
              engagementTypes: ['FULL_TIME'],
            ),
          ],
          areaIds: const ['area_1'],
          timeWindows: const [
            {'start': '08:00', 'end': '12:00'},
          ],
        );
        expect(badOk, isFalse);
        expect(
          container.read(workProfileStateProvider).errorMessage,
          contains('not offered'),
        );
      },
    );

    testWidgets(
      'BUG-46: Editing one category in multi-category _EditPreferencesBottomSheet preserves the other category',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        Map<String, dynamic>? savedPatchBody;
        var currentCatPrefs = <Map<String, dynamic>>[
          {
            'categoryId': 'uuid_cook',
            'engagementPreferences': ['PART_TIME'],
          },
          {
            'categoryId': 'uuid_driver',
            'engagementPreferences': ['DAILY'],
          },
        ];

        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'data': {
                    'id': 'w_1',
                    'name': 'Priya',
                    'categories': [
                      {'id': 'uuid_cook', 'name': 'Cook'},
                      {'id': 'uuid_driver', 'name': 'Driver'},
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/availability' &&
                req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'data': {
                    'engagementPreference': 'PART_TIME',
                    'categoryPreferences': currentCatPrefs,
                    'areaIds': ['area_1'],
                    'timeWindows': [
                      {'start': '08:00', 'end': '12:00'},
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/availability' &&
                req.method == 'PATCH') {
              savedPatchBody =
                  jsonDecode((req as http.Request).body)
                      as Map<String, dynamic>;
              currentCatPrefs = (savedPatchBody!['categoryPreferences'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            if (req.url.path == '/api/v1/service-categories') {
              return http.Response(
                jsonEncode({
                  'data': [
                    {'id': 'uuid_cook', 'name': 'Cook'},
                    {'id': 'uuid_driver', 'name': 'Driver'},
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/service-areas') {
              return http.Response(
                jsonEncode({
                  'data': [
                    {'id': 'area_1', 'name': 'Madhapur'},
                  ],
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final repo = WorkProfileRepositoryImpl(apiClient: client);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [workProfileRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: WorkProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final editBtn = find.byKey(const Key('edit_Work_Areas_&_Schedule'));
        await tester.ensureVisible(editBtn);
        await tester.tap(editBtn);
        await tester.pumpAndSettle();

        // Both Cook and Driver have independent chips rendered
        final cookMonthly = find.byKey(const Key('prefChip_uuid_cook_MONTHLY'));
        expect(cookMonthly, findsOneWidget);
        expect(
          find.byKey(const Key('prefChip_uuid_driver_DAILY')),
          findsOneWidget,
        );

        // Update only Cook (add Monthly); Driver (Daily) must remain untouched
        await tester.ensureVisible(cookMonthly);
        await tester.tap(cookMonthly);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('savePreferencesButton')),
        );
        await tester.tap(find.byKey(const Key('savePreferencesButton')));
        await tester.pumpAndSettle();

        expect(savedPatchBody?['categoryPreferences'], [
          {
            'categoryId': 'uuid_cook',
            'engagementPreferences': ['PART_TIME', 'MONTHLY'],
          },
          {
            'categoryId': 'uuid_driver',
            'engagementPreferences': ['DAILY'],
          },
        ]);
      },
    );

    testWidgets(
      'BUG-64: Approved and Rejected emergency contact ticket statuses update UI and refresh GET /workers/me cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        var ecName = 'Sita';
        var ecMobile = '9123456789';
        var tickets = <SupportTicketModel>[
          const SupportTicketModel(
            id: 'TKT-888',
            category: 'OTHER',
            subject: 'Emergency Contact Update Request',
            description: 'Request Type: Emergency Contact Update',
            status: 'REJECTED',
            resolutionNotes: 'Provided number could not be verified.',
            createdAt: '2026-12-06T12:00:00Z',
          ),
        ];

        final supportRepo = _DynamicSupportRepo(() => tickets);
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'id': 'w_1',
                  'name': 'Priya',
                  'mobile': '9876543210',
                  'status': 'ACTIVE',
                  'emergencyContact': {'name': ecName, 'mobile': ecMobile},
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/verification') {
              return http.Response(
                jsonEncode({
                  'level': 'VERIFIED',
                  'applicationStatus': 'ACTIVE',
                  'checks': [],
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(client),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              workProfileRepositoryProvider.overrideWithValue(
                _StubWorkProfileRepo(profile: const WorkProfileModel()),
              ),
              ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _StubWorkBookingRepo(const []),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                _StubNotificationsRepo(),
              ),
              supportRepositoryProvider.overrideWithValue(supportRepo),
              authStateProvider.overrideWith(
                () => _TestAuthNotifier(
                  const AuthState(
                    status: AuthStatus.authenticated,
                    session: AuthSession(
                      accessToken: 'jwt',
                      refreshToken: 'ref',
                      workerId: 'w_1',
                      mobile: '9876543210',
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ProfileTabScreen())),
          ),
        );
        await tester.pumpAndSettle();

        // Rejected ticket displays Rejected cleanly and does not show Update Pending
        expect(
          find.textContaining('Update Rejected (TKT-888)'),
          findsOneWidget,
        );
        expect(find.textContaining('Update Pending'), findsNothing);
        expect(find.textContaining('Sita • +91 9123456789'), findsOneWidget);

        // Admin approves follow-up ticket and updates worker record on backend
        ecName = 'Radha';
        ecMobile = '9090909090';
        tickets = [
          const SupportTicketModel(
            id: 'TKT-889',
            category: 'OTHER',
            subject: 'Emergency Contact Update Request',
            description: 'Request Type: Emergency Contact Update',
            status: 'APPROVED',
            createdAt: '2026-12-07T08:00:00Z',
          ),
        ];

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('refreshEmergencyStatusButton')));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Support Request (TKT-889): Approved'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Saved emergency contact now shows refreshed GET /workers/me value
        expect(find.textContaining('Radha • +91 9090909090'), findsOneWidget);
      },
    );

    test(
      'BUG-62: SupportContactRepositoryImpl does not stale-cache null phone and picks up valid support.phone',
      () async {
        var returnNullPhone = true;
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            if (req.url.path == '/api/v1/app-config') {
              return http.Response(
                jsonEncode({
                  'support': {
                    'phone': returnNullPhone ? null : '+91 800-555-0199',
                    'email': 'help@sevanest.in',
                  },
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final container = ProviderContainer(
          overrides: [apiClientProvider.overrideWithValue(client)],
        );
        addTearDown(container.dispose);

        final repo = container.read(supportContactRepositoryProvider);
        final first = await repo.getSupportContact();
        expect(first.sanitizedPhone, isNull);

        returnNullPhone = false;
        final second = await repo.getSupportContact();
        expect(second.sanitizedPhone, '+918005550199');
      },
    );
  });
}

class _DynamicSupportRepo implements SupportRepository {
  final List<SupportTicketModel> Function() _getTicketsFn;
  _DynamicSupportRepo(this._getTicketsFn);

  @override
  Future<List<SupportCategoryModel>> getCategories() async => const [];
  @override
  Future<List<SupportTicketModel>> getTickets({String? statusFilter}) async =>
      _getTicketsFn();
  @override
  Future<SupportTicketModel?> getTicketById(String id) async => null;
  @override
  Future<SupportTicketModel> createTicket({
    required String category,
    String? subject,
    required String description,
    String? bookingReference,
  }) async => throw UnimplementedError();
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}
