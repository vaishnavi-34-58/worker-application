import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/domain/repositories/jobs_repository.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/state/jobs_state.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'test-token';

  @override
  Future<String?> getRefreshToken() async => 'test-refresh';

  @override
  Future<String?> getWorkerId() async => 'worker-1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _MemDraftStorage implements LocalDraftStorage {
  Map<String, dynamic>? _draft = <String, dynamic>{};

  @override
  Future<void> clearOnboardingDraft() async => _draft = null;

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async => _draft;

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

class _FailingJobsRepo implements JobsRepository {
  @override
  Future<JobOpportunityModel> acceptJob(String jobId) async =>
      throw Exception('SocketException: Failed host lookup');

  @override
  Future<void> declineJob(String jobId, {String? reason}) async =>
      throw Exception('SocketException: Failed host lookup');

  @override
  Future<JobOpportunityModel> getJobDetails(String jobId) async =>
      throw UnimplementedError();

  @override
  Future<List<JobOpportunityModel>> getOpportunities() async => throw Exception(
    'ClientException with SocketException: Connection refused',
  );
}

void main() {
  group('Defect Fixes Batch Regression Unit Tests', () {
    test(
      'DEF_002: saveAvailability sends availableDays and chargePeriod to PATCH /api/v1/workers/me/availability',
      () async {
        Map<String, dynamic>? availabilityPatchBody;
        Map<String, dynamic>? profilePatchBody;

        final mockClient = MockClient((request) async {
          if (request.method == 'PATCH' &&
              request.url.path == '/api/v1/workers/me') {
            profilePatchBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({'id': 'w1', 'name': 'Worker', 'expectedSalary': 150}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'PATCH' &&
              request.url.path == '/api/v1/workers/me/availability') {
            availabilityPatchBody =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({'ok': true}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({'id': 'w1', 'name': 'Worker', 'expectedSalary': 150}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final draftStorage = _MemDraftStorage();
        final repo = OnboardingRepositoryImpl(
          apiClient: ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: mockClient,
          ),
          draftStorage: draftStorage,
        );
        final container = ProviderContainer(
          overrides: [
            draftStorageProvider.overrideWithValue(draftStorage),
            onboardingRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final ok = await container
            .read(onboardingStateProvider.notifier)
            .saveAvailability(
              shifts: const ['Morning'],
              days: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
              salaryCadence: 'HOUR',
              expectedSalary: 150,
              timeWindows: const [
                {'start': '06:00', 'end': '12:00'},
              ],
            );

        expect(ok, isTrue);
        expect(profilePatchBody, equals({'expectedSalary': 150}));
        expect(availabilityPatchBody, isNotNull);
        expect(
          availabilityPatchBody!['availableDays'],
          equals(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']),
        );
        expect(availabilityPatchBody!['chargePeriod'], equals('HOURLY'));
      },
    );

    test(
      'DEF_010: JobsNotifier sanitizes internal SocketException text into a friendly message',
      () async {
        final container = ProviderContainer(
          overrides: [
            jobsRepositoryProvider.overrideWithValue(_FailingJobsRepo()),
          ],
        );
        addTearDown(container.dispose);

        await container.read(jobsStateProvider.notifier).loadOpportunities();
        final msg = container.read(jobsStateProvider).errorMessage;
        expect(msg, isNotNull);
        expect(msg, isNot(contains('SocketException')));
        expect(msg, isNot(contains('ClientException')));
      },
    );

    test(
      'DEF_012: submitVerification propagates 422 ValidationFailure on POLICE_VERIFICATION instead of ignoring it',
      () async {
        final mockClient = MockClient((request) async {
          if (request.url.path ==
              '/api/v1/workers/me/verification/checks/POLICE_VERIFICATION/submit') {
            return http.Response(
              jsonEncode({
                'code': 'CHECK_INCOMPLETE',
                'message': 'Police verification document is invalid or expired',
              }),
              422,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({
                'id': 'w1',
                'name': 'Rani',
                'dateOfBirth': '1995-05-05',
                'gender': 'FEMALE',
                'address': {
                  'line1': '12 Main St',
                  'city': 'Hyderabad',
                  'pincode': '500001',
                },
                'emergencyContact': {'name': 'Sita', 'phone': '9876543210'},
                'categories': [
                  {'id': 'cat-1', 'name': 'Cook'},
                ],
                'areas': [
                  {'id': 'area-1', 'name': 'Madhapur'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/workers/me/verification') {
            return http.Response(
              jsonEncode({
                'applicationStatus': 'DRAFT',
                'checks': [
                  {
                    'checkType': 'IDENTITY',
                    'status': 'SUBMITTED',
                    'documents': [
                      {'id': 'd1', 'submitted': true},
                    ],
                  },
                  {
                    'checkType': 'ADDRESS',
                    'status': 'SUBMITTED',
                    'documents': [
                      {'id': 'd2', 'submitted': true},
                    ],
                  },
                  {
                    'checkType': 'POLICE_VERIFICATION',
                    'status': 'NOT_SUBMITTED',
                    'documents': [
                      {'id': 'd3', 'submitted': false},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'ok': true}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final draftStorage = _MemDraftStorage();
        await draftStorage.saveOnboardingDraft({
          'isPoliceUploaded': true,
          'isFirstTimeWorker': true,
          'categories': ['cat-1'],
          'areaIds': ['area-1'],
          'timeWindows': [
            {'start': '08:00', 'end': '12:00'},
          ],
        });

        final repo = OnboardingRepositoryImpl(
          apiClient: ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: mockClient,
          ),
          draftStorage: draftStorage,
        );
        final container = ProviderContainer(
          overrides: [
            draftStorageProvider.overrideWithValue(draftStorage),
            onboardingRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(onboardingStateProvider.notifier)
            .loadInitialProgress();
        final ok = await container
            .read(onboardingStateProvider.notifier)
            .submitVerification();

        expect(ok, isFalse);
        expect(
          container.read(onboardingStateProvider).errorMessage,
          contains('Police verification document is invalid or expired'),
        );
      },
    );

    test(
      'DEF_002: loadInitialProgress hydrates availableDays and chargePeriod from GET /api/v1/workers/me/availability',
      () async {
        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({'id': 'w1', 'name': 'Worker', 'expectedSalary': 150}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/workers/me/availability') {
            return http.Response(
              jsonEncode({
                'arrangements': [
                  {
                    'engagementPreference': 'HOURLY',
                    'expectedSalary': 150,
                    'chargePeriod': 'HOURLY',
                    'availableDays': ['MON', 'TUE', 'WED'],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final draftStorage = _MemDraftStorage();
        final repo = OnboardingRepositoryImpl(
          apiClient: ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: mockClient,
          ),
          draftStorage: draftStorage,
        );
        final container = ProviderContainer(
          overrides: [
            draftStorageProvider.overrideWithValue(draftStorage),
            onboardingRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(onboardingStateProvider.notifier)
            .loadInitialProgress();
        final draft = container.read(onboardingStateProvider).draftData;
        expect(draft['days'], equals(['MON', 'TUE', 'WED']));
        expect(draft['salaryPeriod'], equals('HOUR'));
        expect(draft['salaryCadence'], equals('Per Hour'));
      },
    );

    test(
      'DEF_014: Scheduled Trial bucket includes only scheduled interviews/trials and excludes accepted unscheduled, cancelled, and completed bookings',
      () {
        const acceptedUnscheduled = JobOpportunityModel(
          id: 'j_acc',
          bookingNumber: 'BK-1',
          serviceTitle: 'Cook',
          serviceCategory: 'Cooking',
          customerName: 'A',
          areaName: 'Madhapur',
          city: 'Hyderabad',
          monthlyRate: 500,
          engagementType: 'Hourly',
          timings: 'Morning',
          status: 'MATCHED',
          workerRespondedAt: '2026-12-10T09:00:00.000Z',
        );
        const scheduledTrial = JobOpportunityModel(
          id: 'j_sched',
          bookingNumber: 'BK-2',
          serviceTitle: 'Cook',
          serviceCategory: 'Cooking',
          customerName: 'B',
          areaName: 'Madhapur',
          city: 'Hyderabad',
          monthlyRate: 500,
          engagementType: 'Hourly',
          timings: 'Morning',
          status: 'TRIAL_SCHEDULED',
        );
        const cancelledInterview = JobOpportunityModel(
          id: 'j_cancel',
          bookingNumber: 'BK-3',
          serviceTitle: 'Cook',
          serviceCategory: 'Cooking',
          customerName: 'C',
          areaName: 'Madhapur',
          city: 'Hyderabad',
          monthlyRate: 500,
          engagementType: 'Hourly',
          timings: 'Morning',
          status: 'CANCELLED',
        );
        const completedTrial = JobOpportunityModel(
          id: 'j_done',
          bookingNumber: 'BK-4',
          serviceTitle: 'Cook',
          serviceCategory: 'Cooking',
          customerName: 'D',
          areaName: 'Madhapur',
          city: 'Hyderabad',
          monthlyRate: 500,
          engagementType: 'Hourly',
          timings: 'Morning',
          status: 'INTERVIEW_TRIAL_COMPLETED',
        );

        final state = const JobsState(
          opportunities: [
            acceptedUnscheduled,
            scheduledTrial,
            cancelledInterview,
            completedTrial,
          ],
          activeFilter: 'SCHEDULED',
        );

        expect(state.scheduledCount, 1);
        expect(
          state.filteredOpportunities.map((j) => j.id),
          equals(['j_sched']),
        );
        expect(state.historyCount, 2);
        expect(state.newCount, 0);
      },
    );

    test(
      'Error sanitization converts raw JSON, HTTP codes, stack traces, and overlap errors into user-friendly English',
      () {
        expect(
          PhoneNumberUtils.sanitizeErrorMessage('{"unexpected":"payload"}'),
          'Something went wrong. Please try again.',
        );
        expect(
          PhoneNumberUtils.sanitizeErrorMessage('{"message":"Invalid OTP"}'),
          'The OTP you entered is incorrect. Please try again.',
        );
        expect(
          PhoneNumberUtils.sanitizeErrorMessage('{"error":"NetworkException"}'),
          'Network connection issue. Please check your internet and try again.',
        );
        expect(
          PhoneNumberUtils.sanitizeErrorMessage('422 Unprocessable Entity'),
          'Some of the information provided is invalid. Please review your details.',
        );
        expect(
          PhoneNumberUtils.sanitizeErrorMessage(
            'RangeError: Invalid value #0 main (package:sevanest_worker_app/main.dart:10:5)',
          ),
          'Something went wrong. Please try again.',
        );
        expect(
          PhoneNumberUtils.sanitizeErrorMessage(
            'Time windows must not overlap.',
          ),
          'Your selected shifts overlap. Please choose different time slots.',
        );
      },
    );

    test(
      'ApiClient parses structured 422 details and 500 errors without leaking raw maps or status codes',
      () async {
        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/v1/test-422') {
            return http.Response(
              jsonEncode({
                'message': 'Request validation failed',
                'details': [
                  {
                    'field': 'categoryIds',
                    'messages': ['at least one categoryId is required'],
                  },
                ],
              }),
              422,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            '',
            500,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: mockClient,
        );

        await expectLater(
          () => client.get('/api/v1/test-422'),
          throwsA(
            isA<ValidationFailure>().having(
              (f) => f.message,
              'message',
              'at least one categoryId is required',
            ),
          ),
        );

        await expectLater(
          () => client.get('/api/v1/test-500'),
          throwsA(
            isA<ServerFailure>().having(
              (f) => f.message,
              'message',
              allOf(isNot(contains('500')), isNot(contains('{'))),
            ),
          ),
        );
      },
    );

    test(
      'Shift overlap validation returns simplified message for overlapping shifts and null for valid shifts',
      () {
        final overlapMsg =
            CategoryEngagementConfig.validateNonOverlappingWindows([
              {'start': '06:00', 'end': '12:00'},
              {'start': '10:00', 'end': '14:00'},
            ]);
        expect(
          overlapMsg,
          'Your selected shifts overlap. Please choose different time slots.',
        );

        final validMsg = CategoryEngagementConfig.validateNonOverlappingWindows(
          [
            {'start': '06:00', 'end': '12:00'},
            {'start': '12:00', 'end': '17:00'},
          ],
        );
        expect(validMsg, isNull);
      },
    );
  });
}
