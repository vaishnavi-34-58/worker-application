import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/app/router.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/services/fcm_service.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/utils/age_validation_utils.dart';
import 'package:sevanest_worker_app/core/utils/display_formatters.dart';
import 'package:sevanest_worker_app/core/utils/document_upload_diagnostics.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/data/repositories/work_booking_repository_impl.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/attendance/data/models/attendance_model.dart';
import 'package:sevanest_worker_app/features/attendance/data/repositories/attendance_repository_impl.dart';
import 'package:sevanest_worker_app/features/attendance/presentation/state/attendance_state.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/bank_account_entity.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_transaction_item_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/repositories/earnings_repository_impl.dart';
import 'package:sevanest_worker_app/features/earnings/presentation/state/wallet_state.dart';
import 'package:sevanest_worker_app/features/interviews/data/repositories/interviews_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/data/models/job_opportunity_model.dart';
import 'package:sevanest_worker_app/features/jobs/data/repositories/jobs_repository_impl.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/state/jobs_state.dart';
import 'package:sevanest_worker_app/features/notifications/data/models/notification_model.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/presentation/state/notifications_state.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/state/ratings_state.dart';
import 'package:sevanest_worker_app/features/safety/data/repositories/safety_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/data/repositories/support_repository_impl.dart';
import 'package:sevanest_worker_app/features/support/presentation/state/support_state.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/state/work_profile_state.dart';

class _MemTokenStorage implements TokenStorage {
  _MemTokenStorage({this.accessToken = 'acc-1', this.refreshToken = 'ref-1'});

  String? accessToken;
  String? refreshToken;
  String? workerId = 'w-1';

  @override
  Future<void> clearTokens() async {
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
    this.workerId = workerId ?? this.workerId;
  }
}

class _MemDraftStorage implements LocalDraftStorage {
  Map<String, dynamic>? _draft;
  String? _lang;
  bool _first = false;

  @override
  Future<void> clearOnboardingDraft() async => _draft = null;

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async => _draft;

  @override
  Future<String?> getPreferredLanguage() async => _lang;

  @override
  Future<bool> isFirstLaunchCompleted() async => _first;

  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> draft) async {
    _draft = Map<String, dynamic>.from(draft);
  }

  @override
  Future<void> setFirstLaunchCompleted() async => _first = true;

  @override
  Future<void> setPreferredLanguage(String lang) async => _lang = lang;
}

class _SlowFailFailingCheckRepo extends OnboardingRepositoryImpl {
  _SlowFailFailingCheckRepo({
    required super.apiClient,
    required super.draftStorage,
    this.failIdentityCheck = false,
  });

  final bool failIdentityCheck;

  @override
  Future<void> submitCheck(
    String checkType, {
    String? documentNumber,
    String? expiresOn,
  }) async {
    if (failIdentityCheck && checkType == 'IDENTITY') {
      throw const ServerFailure(
        message: 'Identity check submit failed',
        statusCode: 500,
      );
    }
    return super.submitCheck(
      checkType,
      documentNumber: documentNumber,
      expiresOn: expiresOn,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Phase 1 — Auth, Core & Onboarding Defects (DEF-001..006, 019..022, 025, 026, 029, 035, 036)',
    () {
      test(
        'DEF-001 & DEF-036 & DEF-026: Onboarding submission preserves languages, omits invented 3-yr default, uses clean PATCH/submit contracts',
        () async {
          final recorded = <({String method, String path, dynamic body})>[];
          final mockClient = MockClient((req) async {
            final decoded = req.body.isNotEmpty ? jsonDecode(req.body) : null;
            recorded.add((
              method: req.method,
              path: req.url.path,
              body: decoded,
            ));
            if (req.method == 'GET' && req.url.path == '/api/v1/workers/me') {
              return http.Response('{"id":"w1","name":"Rani"}', 200);
            }
            if (req.url.path == '/api/v1/workers/me/verification') {
              return http.Response(
                '{"applicationStatus":"SUBMITTED","checks":[]}',
                200,
              );
            }
            return http.Response('{"success":true}', 200);
          });

          final draft = _MemDraftStorage();
          final repo = OnboardingRepositoryImpl(
            apiClient: ApiClient(
              tokenStorage: _MemTokenStorage(),
              httpClient: mockClient,
            ),
            draftStorage: draft,
          );
          final container = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(repo),
            ],
          );
          addTearDown(container.dispose);

          final notifier = container.read(onboardingStateProvider.notifier);
          await notifier.saveStepDraft({
            'dateOfBirth': '1995-05-15',
            'roleCategoryIds': ['01a11ef1-5797-7741-ba6a-54b7e8b21270'],
            'areaIds': ['01a11ef1-4cd2-76ae-9298-2a7fab49474c'],
            'languages': ['te', 'hi'],
            'preferredLanguage': 'te',
            'expectedSalary': 15000,
            'engagementPreference': 'PART_TIME',
          });

          final ok = await notifier.submitVerification();
          expect(ok, isTrue);

          final patchCall = recorded.firstWhere(
            (r) => r.method == 'PATCH' && r.path == '/api/v1/workers/me',
          );
          final patchBody = patchCall.body as Map<String, dynamic>;
          expect(patchBody['languages'], equals(['te', 'hi']));
          expect(patchBody['preferredLanguage'], equals('te'));
          expect(patchBody.containsKey('experience'), isFalse);
          expect(patchBody.containsKey('experienceYears'), isFalse);
          expect(patchBody.containsKey('experienceMonths'), isFalse);
          expect(patchBody.containsKey('engagementPreference'), isFalse);

          final submitCall = recorded.firstWhere(
            (r) => r.method == 'POST' && r.path == '/api/v1/workers/me/submit',
          );
          expect(submitCall.body, isNull);
        },
      );

      test(
        'DEF-002: Deferred document has isUploaded=false without draft_ ID, and transfers during submitVerification',
        () async {
          final tmpDir = await Directory.systemTemp.createTemp('seva_doc_test');
          addTearDown(() => tmpDir.delete(recursive: true));
          final tmpFile = File('${tmpDir.path}/id.pdf');
          await tmpFile.writeAsBytes([
            0x25,
            0x50,
            0x44,
            0x46,
            0x2D,
            0x31,
            0x2E,
            0x34,
          ]);

          bool rolesAndAreasReady = false;
          bool profileSubmitted = false;
          final uploadedDocs = <String>[];
          final mockClient = MockClient((req) async {
            if (req.url.path.contains(
              '/verification/checks/IDENTITY/documents',
            )) {
              if (!profileSubmitted) {
                return http.Response(
                  jsonEncode({
                    'message':
                        'Submit your profile before starting verification',
                  }),
                  422,
                );
              }
              return http.Response(
                jsonEncode({
                  'documentId': 'doc-real-1',
                  'checkType': 'IDENTITY',
                  'uploadUrl': 'https://storage.example.com/put',
                  'httpMethod': 'PUT',
                  'contentType': 'application/pdf',
                  'maxBytes': 5000000,
                }),
                201,
              );
            }
            if (req.url.host == 'storage.example.com' ||
                req.url.path.endsWith('/documents/doc-real-1/confirm')) {
              uploadedDocs.add(req.url.toString());
              return http.Response('', 200);
            }
            if (req.url.path == '/api/v1/workers/me/submit' &&
                req.method == 'POST') {
              if (!rolesAndAreasReady) {
                return http.Response(
                  '{"message":"Select categories and areas first"}',
                  422,
                );
              }
              profileSubmitted = true;
              return http.Response('{"success":true}', 200);
            }
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'id': 'w1',
                  'name': 'Rani',
                  'onboardingStatus': profileSubmitted ? 'SUBMITTED' : 'DRAFT',
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/workers/me/verification') {
              return http.Response(
                '{"applicationStatus":"SUBMITTED","checks":[]}',
                200,
              );
            }
            return http.Response('{"success":true}', 200);
          });

          final draft = _MemDraftStorage();
          final repo = OnboardingRepositoryImpl(
            apiClient: ApiClient(
              tokenStorage: _MemTokenStorage(),
              httpClient: mockClient,
            ),
            draftStorage: draft,
          );
          final container = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(repo),
            ],
          );
          addTearDown(container.dispose);

          final notifier = container.read(onboardingStateProvider.notifier);
          // Step 4: roles and areas are not yet selected, so backend 422 defers upload.
          await notifier.saveStepDraft({'dateOfBirth': '1995-05-15'});

          final item = await notifier.uploadDocumentFile(
            checkType: 'IDENTITY',
            filePath: tmpFile.path,
            documentType: 'aadhaar',
          );
          expect(item.isDeferred, isTrue);
          expect(item.isUploaded, isFalse);
          expect(item.status, 'PENDING_SUBMIT');
          expect((item.documentId ?? ''), isEmpty);

          // Step 5/6 completed before final submission
          rolesAndAreasReady = true;
          await notifier.saveStepDraft({
            'dateOfBirth': '1995-05-15',
            'roleCategoryIds': ['01a11ef1-5797-7741-ba6a-54b7e8b21270'],
            'areaIds': ['01a11ef1-4cd2-76ae-9298-2a7fab49474c'],
          });

          final ok = await notifier.submitVerification();
          expect(ok, isTrue);
          expect(uploadedDocs, isNotEmpty);
          expect(
            container
                .read(onboardingStateProvider)
                .documents['IDENTITY']
                ?.isUploaded,
            isTrue,
          );
          expect(
            container
                .read(onboardingStateProvider)
                .documents['IDENTITY']
                ?.documentId,
            'doc-real-1',
          );
        },
      );

      test(
        'DEF-003 & DEF-004: Submission is blocked when roles or areas are empty without assigning whole catalog',
        () async {
          final calls = <String>[];
          final mockClient = MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response('{"id":"w1","name":"Rani"}', 200);
            }
            if (req.url.path == '/api/v1/service-categories') {
              return http.Response(
                '{"data":[{"id":"01a11ef1-4cd2-76ae-9298-2a7fab49474c","name":"Cook"}]}',
                200,
              );
            }
            if (req.url.path == '/api/v1/service-areas') {
              return http.Response(
                '{"data":[{"id":"01a11ef1-5797-7741-ba6a-54b7e8b21270","name":"HSR"}]}',
                200,
              );
            }
            return http.Response('{}', 200);
          });

          final draft = _MemDraftStorage();
          final repo = OnboardingRepositoryImpl(
            apiClient: ApiClient(
              tokenStorage: _MemTokenStorage(),
              httpClient: mockClient,
            ),
            draftStorage: draft,
          );
          final container = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(repo),
            ],
          );
          addTearDown(container.dispose);

          final notifier = container.read(onboardingStateProvider.notifier);
          await notifier.saveStepDraft({'dateOfBirth': '1995-05-15'});
          expect(await notifier.submitVerification(), isFalse);
          expect(
            calls.where(
              (c) => c.startsWith('PUT /api/v1/workers/me/categories'),
            ),
            isEmpty,
          );

          await notifier.saveStepDraft({
            'dateOfBirth': '1995-05-15',
            'roleCategoryIds': ['01a11ef1-4cd2-76ae-9298-2a7fab49474c'],
          });
          expect(await notifier.submitVerification(), isFalse);
          expect(
            calls.where(
              (c) => c.startsWith('PATCH /api/v1/workers/me/availability'),
            ),
            isEmpty,
          );
        },
      );

      test(
        'DEF-005: Failed IDENTITY check submission reports failure instead of success',
        () async {
          final mockClient = MockClient((req) async {
            if (req.url.path == '/api/v1/workers/me' && req.method == 'GET') {
              return http.Response(
                '{"id":"w1","name":"Rani","onboardingStatus":"SUBMITTED"}',
                200,
              );
            }
            if (req.url.path.contains('/verification/checks/IDENTITY/submit')) {
              return http.Response('{"message":"Missing identity doc"}', 500);
            }
            return http.Response(
              '{"applicationStatus":"DRAFT","checks":[]}',
              200,
            );
          });

          final draft = _MemDraftStorage();
          final repo = _SlowFailFailingCheckRepo(
            apiClient: ApiClient(
              tokenStorage: _MemTokenStorage(),
              httpClient: mockClient,
            ),
            draftStorage: draft,
            failIdentityCheck: true,
          );
          final container = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(repo),
            ],
          );
          addTearDown(container.dispose);

          final notifier = container.read(onboardingStateProvider.notifier);
          await notifier.saveStepDraft({
            'isAadhaarUploaded': true,
            'aadhaarDocId': 'd1',
          });
          expect(await notifier.submitVerification(), isFalse);
        },
      );

      test(
        'DEF-006: Network, 503, and 409 REFRESH_IN_PROGRESS errors during token refresh preserve refresh token',
        () async {
          // 1. Network loss preserves refreshToken & surfaces NetworkFailure
          final netStorage = _MemTokenStorage();
          final netClient = ApiClient(
            tokenStorage: netStorage,
            httpClient: MockClient((req) async {
              if (req.url.path == '/api/v1/auth/token/refresh') {
                throw const SocketException('offline');
              }
              return http.Response('{}', 401);
            }),
          );
          await expectLater(
            netClient.get('/api/v1/workers/me'),
            throwsA(isA<NetworkFailure>()),
          );
          expect(await netStorage.getRefreshToken(), 'ref-1');

          // 2. Server 503 preserves refreshToken & surfaces ServerFailure
          final srvStorage = _MemTokenStorage();
          final srvClient = ApiClient(
            tokenStorage: srvStorage,
            httpClient: MockClient((req) async {
              if (req.url.path == '/api/v1/auth/token/refresh') {
                return http.Response('{"message":"unavailable"}', 503);
              }
              return http.Response('{}', 401);
            }),
          );
          await expectLater(
            srvClient.get('/api/v1/workers/me'),
            throwsA(isA<ServerFailure>()),
          );
          expect(await srvStorage.getRefreshToken(), 'ref-1');

          // 3. 409 REFRESH_IN_PROGRESS retries and retains refreshToken
          final conflictStorage = _MemTokenStorage();
          int refreshCalls = 0;
          final conflictClient = ApiClient(
            tokenStorage: conflictStorage,
            httpClient: MockClient((req) async {
              if (req.url.path == '/api/v1/auth/token/refresh') {
                refreshCalls++;
                return http.Response('{"code":"REFRESH_IN_PROGRESS"}', 409);
              }
              return http.Response('{}', 401);
            }),
          );
          await expectLater(
            conflictClient.get('/api/v1/workers/me'),
            throwsA(isA<ServerFailure>()),
          );
          expect(refreshCalls, greaterThan(1));
          expect(await conflictStorage.getRefreshToken(), 'ref-1');
        },
      );

      test(
        'DEF-019: Token-less OTP reply does not overwrite stored session tokens',
        () async {
          final storage = _MemTokenStorage(
            accessToken: 'acc-1',
            refreshToken: 'ref-1',
          );
          final client = ApiClient(
            tokenStorage: storage,
            httpClient: MockClient(
              (_) async => http.Response('{"user":{"id":"u1"}}', 200),
            ),
          );
          final repo = AuthRepositoryImpl(
            apiClient: client,
            tokenStorage: storage,
          );
          await expectLater(
            repo.verifyOtp(mobile: '+919876543210', otp: '123456'),
            throwsA(isA<ServerFailure>()),
          );
          expect(await storage.getAccessToken(), 'acc-1');
          expect(await storage.getRefreshToken(), 'ref-1');
        },
      );

      test(
        'DEF-020: Auto-retried POST attaches Idempotency-Key header',
        () async {
          final headersList = <Map<String, String>>[];
          int attempt = 0;
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              attempt++;
              headersList.add(Map<String, String>.from(req.headers));
              if (attempt == 1) {
                return http.Response('timeout', 504);
              }
              return http.Response('{"id":"t1"}', 201);
            }),
          );
          await client.post(
            '/api/v1/support/tickets',
            body: {'description': 'help'},
          );
          expect(headersList.length, 2);
          expect(
            headersList[1].keys.map((k) => k.toLowerCase()),
            contains('idempotency-key'),
          );
          expect(
            headersList[1]['Idempotency-Key'],
            equals(headersList[0]['Idempotency-Key']),
          );
        },
      );

      test(
        'DEF-021: Upload diagnostics & ApiClient redact nested secrets cleanly without literal \$1',
        () async {
          DocumentUploadDiagnostics.instance.clearHistory();
          final evt = DocumentUploadDiagnostics.instance.logStage(
            UploadDiagnosticStage.STORAGE_UPLOAD_FAILED,
            message:
                'Authorization Bearer mysecret.jwt X-Amz-Signature=abcd1234',
          );
          expect(evt.sanitizedMessage, contains('Bearer ***REDACTED***'));
          expect(evt.sanitizedMessage, isNot(contains(r'$1')));

          final logs = <String>[];
          final prevDebugPrint = debugPrint;
          debugPrint = (String? message, {int? wrapWidth}) {
            if (message != null) logs.add(message);
          };
          addTearDown(() => debugPrint = prevDebugPrint);

          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient(
              (_) async => http.Response(
                '{"data":{"refreshToken":"SECRET-NESTED"}}',
                500,
              ),
            ),
          );
          await expectLater(client.get('/x'), throwsA(isA<ServerFailure>()));
          expect(logs.join('\n'), isNot(contains('SECRET-NESTED')));
        },
      );

      test(
        'DEF-022: Malformed plain-String 200 bodies throw typed ServerFailure instead of raw _TypeError',
        () async {
          final stringClient = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient(
              (_) async => http.Response('"not-a-json-object"', 200),
            ),
          );
          final storage = _MemTokenStorage();
          final authRepo = AuthRepositoryImpl(
            apiClient: stringClient,
            tokenStorage: storage,
          );
          final bookingRepo = WorkBookingRepositoryImpl(stringClient);
          final interviewRepo = InterviewsRepositoryImpl(
            apiClient: stringClient,
          );
          final onboardingRepo = OnboardingRepositoryImpl(
            apiClient: stringClient,
            draftStorage: _MemDraftStorage(),
          );
          final safetyRepo = SafetyRepositoryImpl(apiClient: stringClient);

          for (final call in <Future<dynamic> Function()>[
            () => authRepo.verifyOtp(mobile: '9876543210', otp: '123456'),
            () => authRepo.requestAccountDeletion(),
            () => bookingRepo.proposeSlot(
              'b1',
              proposedAt: '2026-12-10T10:00:00Z',
            ),
            () => bookingRepo.completeBooking('b1'),
            () => bookingRepo.cancelBooking('b1', reason: 'busy'),
            () => interviewRepo.acceptInterview('i1'),
            () => interviewRepo.declineInterview('i1', reason: 'busy'),
            () => interviewRepo.proposeInterviewSlot(
              'i1',
              proposedAt: '2026-12-10T10:00:00Z',
            ),
            () => interviewRepo.cancelInterview('i1', reason: 'busy'),
            () => onboardingRepo.requestPhotoUpload(
              contentType: 'image/jpeg',
              sizeBytes: 100,
            ),
            () => onboardingRepo.requestDocumentUpload(
              checkType: 'IDENTITY',
              contentType: 'application/pdf',
              sizeBytes: 100,
            ),
            () => onboardingRepo.getVerificationStatus(),
            () => onboardingRepo.setCriminalDeclaration(
              hasCriminalRecord: false,
              accepted: true,
            ),
            () => safetyRepo.blockCustomer(bookingId: 'b1'),
            () =>
                safetyRepo.reportIncident(bookingId: 'b1', reasonCode: 'OTHER'),
          ]) {
            await expectLater(call, throwsA(isA<ServerFailure>()));
          }
        },
      );

      test(
        'DEF-025: updateRoles and updateAvailability do not fall back to undocumented categories/areas properties',
        () async {
          final sentBodies = <Map<String, dynamic>>[];
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              sentBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return http.Response('{"message":"Validation error"}', 400);
            }),
          );
          final repo = OnboardingRepositoryImpl(
            apiClient: client,
            draftStorage: _MemDraftStorage(),
          );
          await expectLater(
            repo.updateRoles(['c1']),
            throwsA(isA<ValidationFailure>()),
          );
          await expectLater(
            repo.updateAvailability(areaIds: ['a1']),
            throwsA(isA<ValidationFailure>()),
          );
          expect(sentBodies.length, 2);
          expect(sentBodies[0].containsKey('categories'), isFalse);
          expect(sentBodies[1].containsKey('areas'), isFalse);
        },
      );

      test(
        'DEF-029 & DEF-035: copyWith retains hasProfilePhoto and failed savePersonalDetails preserves currentStep=1',
        () async {
          const p = WorkerProfileModel(name: 'Rani', hasProfilePhoto: true);
          expect(
            p.copyWith(onboardingStatus: 'SUBMITTED').hasProfilePhoto,
            isTrue,
          );

          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient(
              (_) async => http.Response('{"message":"err"}', 500),
            ),
          );
          final draft = _MemDraftStorage();
          final container = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(
                OnboardingRepositoryImpl(
                  apiClient: client,
                  draftStorage: draft,
                ),
              ),
            ],
          );
          addTearDown(container.dispose);

          final notifier = container.read(onboardingStateProvider.notifier);
          final ok = await notifier.savePersonalDetails(
            fullName: 'Rani',
            dateOfBirth: '1995-05-15',
            gender: 'FEMALE',
          );
          expect(ok, isFalse);
          expect(container.read(onboardingStateProvider).currentStep, 1);
        },
      );
    },
  );

  group(
    'Phase 2, 3 & 4 — Models, Active Work, Jobs, Attendance, Support, Notifications, Wallet, Config, Push',
    () {
      test(
        'DEF-007 & DEF-034 & DEF-017: WalletNotifier reports summary error, guards missing bank/double-tap, preserves filters, clears custom dates',
        () async {
          final calls =
              <({String method, String path, Map<String, String> query})>[];
          bool failSummary = true;
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              calls.add((
                method: req.method,
                path: req.url.path,
                query: req.url.queryParameters,
              ));
              if (req.url.path.endsWith('/wallet/summary')) {
                if (failSummary) {
                  return http.Response('{"message":"down"}', 500);
                }
                return http.Response(
                  '{"availableBalanceMinor":50000,"totalEarningsMinor":50000}',
                  200,
                );
              }
              if (req.url.path.endsWith('/bank-accounts')) {
                return http.Response('[]', 200);
              }
              if (req.url.path.endsWith('/wallet/withdrawals')) {
                await Future<void>.delayed(const Duration(milliseconds: 30));
                return http.Response(
                  '{"id":"wd-1","amountMinor":20000,"status":"PENDING"}',
                  201,
                );
              }
              return http.Response('{"data":[]}', 200);
            }),
          );
          final container = ProviderContainer(
            overrides: [
              earningsRepositoryProvider.overrideWithValue(
                EarningsRepositoryImpl(apiClient: client),
              ),
            ],
          );
          addTearDown(container.dispose);
          final notifier = container.read(walletStateProvider.notifier);

          await notifier.fetchSummary();
          expect(container.read(walletStateProvider).errorMessage, isNotNull);

          failSummary = false;
          await notifier.fetchBankAccounts();
          final blocked = await notifier.requestWithdrawal(
            amountMinor: 20000,
            bankAccountId: '',
            idempotencyKey: 'k1',
          );
          expect(blocked, isNull);
          expect(calls.where((c) => c.path.endsWith('/withdrawals')), isEmpty);

          await notifier.fetchSummary();
          // Reset _hasLoadedBankAccounts scenario with explicit valid bankAccountId by calling new container without empty bank list
          final c2 = ProviderContainer(
            overrides: [
              earningsRepositoryProvider.overrideWithValue(
                EarningsRepositoryImpl(apiClient: client),
              ),
            ],
          );
          addTearDown(c2.dispose);
          final n2 = c2.read(walletStateProvider.notifier);
          await n2.fetchSummary();
          await Future.wait([
            n2.requestWithdrawal(
              amountMinor: 20000,
              bankAccountId: 'acct-1',
              idempotencyKey: 'k2',
            ),
            n2.requestWithdrawal(
              amountMinor: 20000,
              bankAccountId: 'acct-1',
              idempotencyKey: 'k3',
            ),
          ]);
          expect(calls.where((c) => c.path.endsWith('/withdrawals')).length, 1);

          await n2.fetchTransactions(type: 'DEBIT');
          await n2.refreshAll();
          final txCalls = calls
              .where((c) => c.path.endsWith('/wallet/transactions'))
              .toList();
          expect(txCalls.last.query['type'], 'DEBIT');

          await n2.fetchAnalytics(
            period: 'CUSTOM',
            from: '2026-11-01',
            to: '2026-11-30',
          );
          await n2.fetchAnalytics(period: 'THIS_MONTH');
          final lastAnalytics = calls
              .where((c) => c.path.endsWith('/wallet/analytics'))
              .last;
          expect(lastAnalytics.query.containsKey('from'), isFalse);
        },
      );

      test(
        'DEF-008 & DEF-011 & DEF-018 & DEF-032: JobsRepository/Notifier clears withdrawn items, reports errors, debounces decline, maps all statuses',
        () async {
          final calls = <String>[];
          int stage = 0;
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              calls.add('${req.method} ${req.url.path}');
              if (req.url.path.endsWith('/decline')) {
                await Future<void>.delayed(const Duration(milliseconds: 30));
                return http.Response('{"success":true}', 200);
              }
              if (stage == 0) {
                return http.Response(
                  '{"data":[{"id":"j1","status":"MATCHED"}]}',
                  200,
                );
              }
              if (stage == 1) {
                return http.Response('{"data":[]}', 200);
              }
              return http.Response('{"message":"offline"}', 500);
            }),
          );
          final container = ProviderContainer(
            overrides: [
              jobsRepositoryProvider.overrideWithValue(
                JobsRepositoryImpl(apiClient: client),
              ),
            ],
          );
          addTearDown(container.dispose);
          final notifier = container.read(jobsStateProvider.notifier);

          await notifier.loadOpportunities();
          expect(container.read(jobsStateProvider).opportunities.length, 1);

          stage = 1;
          await notifier.loadOpportunities();
          expect(container.read(jobsStateProvider).opportunities, isEmpty);

          stage = 2;
          await notifier.loadOpportunities();
          expect(container.read(jobsStateProvider).errorMessage, isNotNull);

          stage = 1;
          await Future.wait([
            notifier.declineJob('j1'),
            notifier.declineJob('j1'),
          ]);
          expect(calls.where((c) => c.endsWith('/decline')).length, 1);

          final statuses = [
            'INTERVIEW_SET',
            'TRIAL_SCHEDULED',
            'COMPLETED',
            'NEW',
            'PENDING_REVIEW',
          ];
          final jobs = statuses
              .map((s) => JobOpportunityModel.fromJson({'id': s, 'status': s}))
              .toList();
          final js = JobsState(opportunities: jobs);
          expect(
            js.newCount + js.scheduledCount + js.historyCount,
            statuses.length,
          );
        },
      );

      test(
        'DEF-009 & DEF-010: Models preserve unknown/null state instead of fabricating escrow, present, settled, 0/5-star, bank verification, or sample IDs',
        () {
          // Escrow missing vs explicit false/true
          final missingEscrow = WorkBookingModel.fromJson({});
          expect(missingEscrow.isEscrowProtected, isNull);
          expect(missingEscrow.hasKnownEscrowStatus, isFalse);
          expect(
            WorkBookingModel.fromJson({
              'isEscrowProtected': false,
            }).isEscrowProtected,
            isFalse,
          );

          // Attendance missing status vs explicit status
          final att = AttendanceRecordModel.fromJson({});
          expect(att.status, isNot('PRESENT'));
          expect(att.hasKnownStatus, isFalse);
          expect(att.displayStatus, 'UNKNOWN');
          expect(att.bookingId, isNot('bk-7821'));

          // Payment transaction missing type/status
          final txn = WalletLedgerTransactionModel.fromJson({});
          expect(txn.isSettled, isFalse);
          expect(txn.hasKnownType, isFalse);
          expect(txn.hasKnownStatus, isFalse);
          expect(txn.displayStatus, 'UNKNOWN');

          // Rating missing score is null (never 0.0 or 5.0)
          final rating = RatingItemModel.fromJson({});
          expect(rating.score, isNull);
          expect(rating.hasScore, isFalse);
          expect(rating.formattedScore, 'Not rated');
          expect(rating.punctualityRating, isNull);

          final job = JobOpportunityModel.fromJson({});
          expect(job.requirementNote, isEmpty);
          expect(job.timings, isEmpty);

          const bank = BankAccountModel();
          expect(bank.isVerified, isFalse);
          expect(bank.accountHolderName, isEmpty);

          // Missing bank verificationStatus does not become VERIFIED or PENDING
          final unknownBank = WorkerBankAccountModel.fromJson({'id': 'b0'});
          expect(unknownBank.isVerified, isFalse);
          expect(unknownBank.isVerificationUnknown, isTrue);
          expect(
            WalletScreenState(
              bankAccounts: [unknownBank],
            ).legacyBankAccount.verifiedAt,
            'Status unknown',
          );

          expect(DisplayFormatters.formatApplicationReference(null), isEmpty);
          expect(SupportTicketModel.fromJson({}).category, isNot('PAYMENT'));
          expect(
            const WalletScreenState(
              bankAccounts: [
                WorkerBankAccountModel(
                  id: 'b1',
                  accountHolderName: 'A',
                  accountNumberMasked: '1234',
                  bankName: 'SBI',
                  ifscCode: 'SBIN0001234',
                  verificationStatus: 'VERIFIED',
                  isPrimary: true,
                ),
              ],
            ).legacyBankAccount.verifiedAt,
            'Verified',
          );
        },
      );

      test(
        'DEF-012..016 & DEF-026 & DEF-028: Attendance & WorkBooking enforce errors, booking isolation, LEAVE status, date, no bk-7821, cancel reason & debouncing',
        () async {
          final calls = <({String method, String path, String body})>[];
          bool failAtt = false;
          bool failWork = false;
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              calls.add((
                method: req.method,
                path: req.url.path,
                body: req.body,
              ));
              if (req.url.path.contains('/attendance/')) {
                if (failAtt) return http.Response('{"message":"err"}', 500);
                if (req.method == 'GET') {
                  if (req.url.path.endsWith('/b1')) {
                    return http.Response(
                      '{"data":[{"id":"a1","bookingId":"b1","status":"PRESENT"}]}',
                      200,
                    );
                  }
                  return http.Response('{"data":[]}', 200);
                }
                return http.Response(
                  '{"id":"a2","bookingId":"b1","status":"LEAVE"}',
                  200,
                );
              }
              if (req.url.path.contains('/bookings')) {
                if (failWork) return http.Response('{"message":"err"}', 500);
                await Future<void>.delayed(const Duration(milliseconds: 25));
                return http.Response('{"data":[]}', 200);
              }
              return http.Response('{}', 200);
            }),
          );

          final c = ProviderContainer(
            overrides: [
              attendanceRepositoryProvider.overrideWithValue(
                AttendanceRepositoryImpl(client),
              ),
              workBookingRepositoryProvider.overrideWithValue(
                WorkBookingRepositoryImpl(client),
              ),
            ],
          );
          addTearDown(c.dispose);

          final attN = c.read(attendanceStateProvider.notifier);
          await attN.loadHistory();
          expect(calls.where((x) => x.path.contains('bk-7821')), isEmpty);

          await attN.setBookingId('b1');
          expect(c.read(attendanceStateProvider).history.length, 1);

          failAtt = true;
          await attN.setBookingId('b2');
          expect(c.read(attendanceStateProvider).history, isEmpty);
          expect(c.read(attendanceStateProvider).errorMessage, isNotNull);

          failAtt = false;
          await attN.setBookingId('b1');
          attN.setStatus('ON_LEAVE');
          attN.setNotes('Family function');
          attN.setDate(DateTime(2026, 12, 1));
          expect(await attN.saveAttendance(), isTrue);
          expect(c.read(attendanceStateProvider).selectedStatus, isNull);
          final postBody = calls.lastWhere((x) => x.method == 'POST').body;
          expect(postBody, contains('"LEAVE"'));
          expect(postBody, contains('2026-12-01'));

          final wbN = c.read(workBookingStateProvider.notifier);
          failWork = true;
          await wbN.loadBookings();
          expect(c.read(workBookingStateProvider).errorMessage, isNotNull);

          expect(await wbN.cancelBooking('b1', reason: '   '), isFalse);

          failWork = false;
          failAtt = false;
          await Future.wait([wbN.checkIn('b1'), wbN.checkIn('b1')]);
          expect(calls.where((x) => x.path.endsWith('/b1/check-in')).length, 1);
          final startCall = calls.firstWhere(
            (x) => x.path.endsWith('/b1/start'),
          );
          expect(startCall.body, isEmpty);

          // DEF-016: API-013-E1/E2/E3, API-014-E1/E2/E3, SAW-004, SAW-005
          // Attendance check-in errors (500, 401 with unrefreshable token, SocketException)
          // & booking start errors must propagate, never return true, and never show "Shift started".
          for (final stage in [
            'att500',
            'att401',
            'attNet',
            'start500',
            'start401',
            'startNet',
          ]) {
            final tStorage = _MemTokenStorage(
              accessToken: 'a1',
              refreshToken: 'r1',
            );
            final eClient = ApiClient(
              tokenStorage: tStorage,
              httpClient: MockClient((req) async {
                if (req.url.path == '/api/v1/auth/token/refresh') {
                  return http.Response('{"message":"invalid"}', 401);
                }
                if (req.url.path.endsWith('/check-in')) {
                  if (stage == 'att500') {
                    return http.Response('{"message":"err"}', 500);
                  }
                  if (stage == 'att401') {
                    return http.Response('{"message":"unauth"}', 401);
                  }
                  if (stage == 'attNet') {
                    throw const SocketException('offline');
                  }
                  return http.Response('{"id":"a1"}', 200);
                }
                if (req.url.path.endsWith('/start')) {
                  if (stage == 'start500') {
                    return http.Response('{"message":"err"}', 500);
                  }
                  if (stage == 'start401') {
                    return http.Response('{"message":"unauth"}', 401);
                  }
                  if (stage == 'startNet') {
                    throw const SocketException('offline');
                  }
                  return http.Response('{"id":"b1"}', 200);
                }
                return http.Response('{"data":[]}', 200);
              }),
            );
            final wbC = ProviderContainer(
              overrides: [
                workBookingRepositoryProvider.overrideWithValue(
                  WorkBookingRepositoryImpl(eClient),
                ),
              ],
            );
            final okCheckIn = await wbC
                .read(workBookingStateProvider.notifier)
                .checkIn('b1');
            final st = wbC.read(workBookingStateProvider);
            expect(
              okCheckIn,
              isFalse,
              reason: 'Failed stage $stage must return false',
            );
            expect(st.actionSuccess, isNull);
            expect(st.actionError, isNotNull);
            if (stage.endsWith('401')) {
              expect(await tStorage.getRefreshToken(), isNull);
            }
            wbC.dispose();
          }
        },
      );

      test(
        'DEF-011 SRT & DEF-018 Onboarding & DEF-023..038: Ratings error, Onboarding debounce/salary, Support, Notifications, Config, Formatters, Push',
        () async {
          final calls =
              <
                ({
                  String method,
                  String path,
                  Map<String, String> q,
                  dynamic body,
                })
              >[];
          final client = ApiClient(
            tokenStorage: _MemTokenStorage(),
            httpClient: MockClient((req) async {
              calls.add((
                method: req.method,
                path: req.url.path,
                q: req.url.queryParameters,
                body: req.body.isNotEmpty ? jsonDecode(req.body) : null,
              ));
              if (req.url.path.contains('/ratings')) {
                return http.Response('{"message":"err"}', 500);
              }
              if ((req.method == 'PATCH' || req.method == 'PUT') &&
                  req.url.path.startsWith('/api/v1/workers/me')) {
                await Future<void>.delayed(const Duration(milliseconds: 25));
                return http.Response('{"id":"w1","name":"Rani"}', 200);
              }
              if (req.url.path.endsWith('/read') ||
                  req.url.path.endsWith('/ack')) {
                return http.Response('{"message":"err"}', 500);
              }
              if (req.url.path == '/api/v1/support/tickets' &&
                  req.method == 'POST') {
                return http.Response(
                  '{"id":"t-1","description":"ok","status":"OPEN","createdAt":"2026-12-01"}',
                  201,
                );
              }
              return http.Response('{"data":[]}', 200);
            }),
          );

          final draft = _MemDraftStorage();
          final c = ProviderContainer(
            overrides: [
              draftStorageProvider.overrideWithValue(draft),
              onboardingRepositoryProvider.overrideWithValue(
                OnboardingRepositoryImpl(
                  apiClient: client,
                  draftStorage: draft,
                ),
              ),
              ratingsRepositoryProvider.overrideWithValue(
                RatingsRepositoryImpl(apiClient: client),
              ),
              supportRepositoryProvider.overrideWithValue(
                SupportRepositoryImpl(apiClient: client),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                NotificationsRepositoryImpl(apiClient: client),
              ),
              workProfileRepositoryProvider.overrideWithValue(
                WorkProfileRepositoryImpl(apiClient: client),
              ),
            ],
          );
          addTearDown(c.dispose);

          // Ratings load error (DEF-011)
          await c.read(ratingsStateProvider.notifier).loadRatings();
          expect(c.read(ratingsStateProvider).errorMessage, isNotNull);

          // Onboarding double-tap (DEF-018) & salary limit (DEF-028)
          final obN = c.read(onboardingStateProvider.notifier);
          await Future.wait([
            obN.savePreviousEmployer(name: 'A', phone: '9876543210'),
            obN.savePreviousEmployer(name: 'A', phone: '9876543210'),
          ]);
          expect(
            calls
                .where(
                  (x) => x.method == 'PATCH' && x.path == '/api/v1/workers/me',
                )
                .length,
            1,
          );
          // SOB-014 & SOB-015: saveRolesAndLanguages and savePreferences debounce rapid taps
          await Future.wait([
            obN.saveRolesAndLanguages(
              roleCategoryIds: const ['01a11ef1-5797-7741-ba6a-54b7e8b21270'],
              languageCodes: const ['en'],
              experienceYears: 2,
            ),
            obN.saveRolesAndLanguages(
              roleCategoryIds: const ['01a11ef1-5797-7741-ba6a-54b7e8b21270'],
              languageCodes: const ['en'],
              experienceYears: 2,
            ),
          ]);
          expect(
            calls
                .where(
                  (x) =>
                      x.method == 'PUT' &&
                      x.path == '/api/v1/workers/me/categories',
                )
                .length,
            1,
          );
          await Future.wait([
            obN.savePreferences(
              engagementPreference: 'FULL_TIME',
              expectedSalary: 15000,
              areaIds: const ['a1'],
            ),
            obN.savePreferences(
              engagementPreference: 'FULL_TIME',
              expectedSalary: 15000,
              areaIds: const ['a1'],
            ),
          ]);
          expect(
            calls
                .where(
                  (x) =>
                      x.method == 'PATCH' &&
                      x.path == '/api/v1/workers/me/availability',
                )
                .length,
            1,
          );
          expect(
            await obN.savePreferences(
              engagementPreference: 'FULL_TIME',
              expectedSalary: 600000,
              areaIds: ['a1'],
            ),
            isFalse,
          );

          // Support filter enum + 4001 limit + clean createTicket body (DEF-023, DEF-024, DEF-026)
          final supN = c.read(supportStateProvider.notifier);
          await supN.loadTickets(tab: 'Open');
          await supN.loadTickets(tab: 'Pending');
          await supN.loadTickets(tab: 'Resolved');
          final supGets = calls
              .where(
                (x) => x.method == 'GET' && x.path == '/api/v1/support/tickets',
              )
              .toList();
          expect(
            supGets.map((x) => x.q['status']),
            equals(['OPEN', 'IN_PROGRESS', 'CLOSED']),
          );

          supN.setCategory('APP_PROBLEM');
          supN.setDescription('x' * 4001);
          expect(await supN.submitTicket(), isNull);

          supN.setDescription(
            'Detailed support request exceeding twenty characters',
          );
          supN.setBookingReference('BK-NOT-UUID');
          await supN.submitTicket();
          final createPost =
              calls
                      .firstWhere(
                        (x) =>
                            x.method == 'POST' &&
                            x.path == '/api/v1/support/tickets',
                      )
                      .body
                  as Map<String, dynamic>;
          expect(createPost.containsKey('category'), isFalse);
          expect(createPost.containsKey('bookingReference'), isFalse);

          // Notifications (DEF-033)
          final notifN = c.read(notificationsStateProvider.notifier);
          notifN.addNotification(
            const NotificationItemModel(
              id: 'n1',
              title: 'T',
              message: 'B',
              time: 'now',
              category: 'TICKET_REPLY',
            ),
          );
          expect(c.read(notificationsStateProvider).unreadCount, 1);
          notifN.addNotification(
            const NotificationItemModel(
              id: 'n1',
              title: 'T',
              message: 'B',
              time: 'now',
              category: 'TICKET_REPLY',
            ),
          );
          notifN.addNotification(
            const NotificationItemModel(
              id: 'n2',
              title: 'T2',
              message: 'B',
              time: 'now',
              category: 'SYSTEM',
              isRead: true,
            ),
          );
          expect(c.read(notificationsStateProvider).unreadCount, 1);
          notifN.setFilter('Support');
          expect(
            c.read(notificationsStateProvider).filteredNotifications.length,
            1,
          );
          await notifN.markAsRead('n1');
          expect(c.read(notificationsStateProvider).unreadCount, 1);
          expect(
            c
                .read(notificationsStateProvider)
                .notifications
                .firstWhere((n) => n.id == 'n1')
                .isRead,
            isFalse,
          );

          // WorkProfile (DEF-028, DEF-030)
          final wpN = c.read(workProfileStateProvider.notifier);
          expect(await wpN.updateRoles([]), isFalse);
          expect(
            await wpN.updateProfileDetails(
              experienceYears: 1,
              languages: ['en'],
              expectedSalary: 600000,
            ),
            isFalse,
          );
          expect(
            WorkProfileModel.fromJson({'experienceMonths': 6}).experienceYears,
            0,
          );
          expect(
            WorkerProfileModel.fromJson({
              'name': 'X',
              'experienceMonths': 24.0,
            }).experienceMonths,
            24,
          );

          // Formatters, Age & Config (DEF-030, DEF-031, DEF-037)
          expect(
            AgeValidationUtils.validateDateOfBirthString('2000-02-30'),
            AgeValidationUtils.invalidDateErrorMessage,
          );
          expect(
            DisplayFormatters.formatCurrencyCompact(99990),
            isNot('₹100.0K'),
          );
          expect(
            DisplayFormatters.resolveBookingUuid<String>(
              '01a11ef1',
              [
                '01a11ef1-5797-7741-ba6a-54b7e8b21270',
                '01a11ef1-aaaa-bbbb-cccc-111111111111',
              ],
              (s) => s,
              (s) => '',
            ),
            isNull,
          );
          expect(
            CategoryEngagementConfig.resolve('CLEANING_HELPER').categoryName,
            'Cleaning Helper',
          );

          // Push routing (DEF-038)
          final fcm = c.read(fcmServiceProvider);
          expect(
            fcm.resolveDeepLinkRouteForTesting('VERIFICATION_APPROVED', null),
            RouteNames.verificationStatus,
          );
          expect(
            fcm.resolveDeepLinkRouteForTesting('BOOKING_REQUEST', null),
            RouteNames.jobs,
          );
          expect(
            fcm.resolveDeepLinkRouteForTesting('PAYOUT_PAID', null),
            RouteNames.wallet,
          );
        },
      );

      testWidgets(
        'DEF-038 widget tap routes VERIFICATION_APPROVED, BOOKING_REQUEST, PAYOUT_PAID cleanly',
        (tester) async {
          final pushed = <String>[];
          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: AppRouter.navigatorKey,
              onGenerateRoute: (settings) {
                pushed.add(settings.name ?? '');
                return MaterialPageRoute<void>(
                  builder: (_) => const SizedBox.shrink(),
                );
              },
              home: const SizedBox.shrink(),
            ),
          );
          handleNotificationPayloadTap({'event': 'VERIFICATION_APPROVED'});
          handleNotificationPayloadTap({'type': 'BOOKING_REQUEST', 'id': 'x'});
          handleNotificationPayloadTap({'category': 'PAYOUT_PAID'});
          expect(
            pushed,
            equals([
              RouteNames.verificationStatus,
              RouteNames.jobDetail,
              RouteNames.wallet,
            ]),
          );
        },
      );
    },
  );
}
