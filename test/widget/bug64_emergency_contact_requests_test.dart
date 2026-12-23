import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/profile/data/models/emergency_contact_request_model.dart';
import 'package:sevanest_worker_app/features/profile/data/repositories/emergency_contact_request_repository.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';

class _MemTokenStorage implements TokenStorage {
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

class _MemDraftStorage implements LocalDraftStorage {
  final Map<String, dynamic> _data = {};

  @override
  Future<void> clearOnboardingDraft() async => _data.clear();

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async =>
      Map<String, dynamic>.from(_data);

  @override
  Future<String?> getPreferredLanguage() async => 'en';

  @override
  Future<bool> isFirstLaunchCompleted() async => true;

  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> draft) async =>
      _data.addAll(draft);

  @override
  Future<void> setFirstLaunchCompleted() async {}

  @override
  Future<void> setPreferredLanguage(String lang) async {}
}

class _FakeHttp extends http.BaseClient {
  _FakeHttp(this._handler);

  final Future<http.Response> Function(http.BaseRequest req) _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await _handler(request);
    return http.StreamedResponse(
      Stream.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
      request: request,
    );
  }
}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

class _StubWorkProfileRepo implements WorkProfileRepository {
  @override
  Future<WorkProfileModel> getWorkProfile() async => const WorkProfileModel();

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

class _StubWorkBookingRepo implements WorkBookingRepository {
  @override
  Future<List<WorkBookingModel>> getBookings() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _StubNotificationsRepo implements NotificationsRepository {
  @override
  Future<int> getUnreadCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

Widget _buildProfileTestApp(ApiClient client) {
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(client),
      draftStorageProvider.overrideWithValue(_MemDraftStorage()),
      workProfileRepositoryProvider.overrideWithValue(_StubWorkProfileRepo()),
      ratingsRepositoryProvider.overrideWithValue(_StubRatingsRepo()),
      workBookingRepositoryProvider.overrideWithValue(_StubWorkBookingRepo()),
      notificationsRepositoryProvider.overrideWithValue(
        _StubNotificationsRepo(),
      ),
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
  );
}

void main() {
  group('BUG-64: Emergency Contact Request Repository & Model', () {
    test(
      'parses all 5 lifecycle statuses distinctly without treating APPROVED as COMPLETED',
      () {
        final submitted = EmergencyContactRequestModel.fromJson({
          'id': 'r1',
          'status': 'SUBMITTED',
          'name': 'Sita Devi',
          'mobile': '9876543211',
          'relationship': 'Mother',
        });
        final inReview = EmergencyContactRequestModel.fromJson({
          'id': 'r2',
          'status': 'IN_REVIEW',
          'name': 'Sita Devi',
          'mobile': '9876543211',
        });
        final approved = EmergencyContactRequestModel.fromJson({
          'id': 'r3',
          'status': 'APPROVED',
          'name': 'Sita Devi',
          'mobile': '9876543211',
          'adminRemarks': 'Approved, applying to profile.',
        });
        final rejected = EmergencyContactRequestModel.fromJson({
          'id': 'r4',
          'status': 'REJECTED',
          'name': 'Sita Devi',
          'mobile': '9876543211',
          'rejectionReason': 'Number could not be verified.',
        });
        final completed = EmergencyContactRequestModel.fromJson({
          'id': 'r5',
          'status': 'COMPLETED',
          'name': 'Sita Devi',
          'mobile': '9876543211',
          'adminRemarks': 'Profile updated.',
        });

        expect(submitted.isPending, isTrue);
        expect(submitted.displayStatus, 'Submitted');
        expect(inReview.isPending, isTrue);
        expect(inReview.displayStatus, 'In Review');

        expect(approved.isApproved, isTrue);
        expect(approved.isCompleted, isFalse);
        expect(approved.displayStatus, 'Approved');

        expect(rejected.isRejected, isTrue);
        expect(rejected.rejectionReason, 'Number could not be verified.');
        expect(rejected.displayStatus, 'Rejected');

        expect(completed.isCompleted, isTrue);
        expect(completed.isApproved, isFalse);
        expect(completed.displayStatus, 'Completed');
      },
    );

    test(
      'maps 409 EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN to clear English Failure',
      () async {
        final client = ApiClient(
          tokenStorage: _MemTokenStorage(),
          httpClient: _FakeHttp((req) async {
            return http.Response(
              jsonEncode({
                'code': 'EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN',
                'message': 'An open request already exists',
              }),
              409,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        final repo = EmergencyContactRequestRepositoryImpl(client);

        await expectLater(
          () => repo.submitRequest(
            name: 'Lakshmi',
            mobile: '9012345678',
            relationship: 'Sister',
          ),
          throwsA(
            isA<ValidationFailure>()
                .having((e) => e.statusCode, 'statusCode', 409)
                .having(
                  (e) => e.message,
                  'message',
                  EmergencyContactRequestRepositoryImpl.alreadyOpenMessage,
                ),
          ),
        );
      },
    );
  });

  group('BUG-64: ProfileTabScreen Emergency Contact Update Request UI', () {
    testWidgets(
      'shows saved contact, empty request history, submits request without optimistic profile mutation, and blocks duplicate SUBMITTED request',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final requests = <Map<String, dynamic>>[];
        Map<String, dynamic>? postedBody;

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
                  'emergencyContact': {
                    'name': 'Sita',
                    'mobile': '9123456789',
                    'relationship': 'Mother',
                  },
                }),
                200,
              );
            }
            if (req.url.path ==
                    '/api/v1/workers/me/emergency-contact-requests' &&
                req.method == 'GET') {
              return http.Response(jsonEncode({'data': requests}), 200);
            }
            if (req.url.path ==
                    '/api/v1/workers/me/emergency-contact-requests' &&
                req.method == 'POST') {
              postedBody =
                  jsonDecode((req as http.Request).body)
                      as Map<String, dynamic>;
              final created = {
                'id': 'req_101',
                'status': 'SUBMITTED',
                'name': postedBody!['name'],
                'mobile': '+91${postedBody!['mobile']}',
                'relationship': postedBody!['relationship'],
                'reason': postedBody!['reason'],
                'createdAt': '2026-12-22T04:00:00Z',
              };
              requests.add(created);
              return http.Response(jsonEncode({'data': created}), 201);
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(_buildProfileTestApp(client));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('savedEmergencyContactCard')),
          findsOneWidget,
        );
        expect(find.text('Sita'), findsOneWidget);
        expect(find.text('Relationship: Mother'), findsOneWidget);
        expect(
          find.byKey(const Key('emergencyRequestsEmptyState')),
          findsOneWidget,
        );
        expect(find.text('Save Contact'), findsNothing);

        await tester.tap(find.byKey(const Key('requestContactUpdateButton')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('emergencyRequestNameField')),
          'Lakshmi Devi',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyRequestMobileField')),
          '9012345678',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyRequestRelationshipField')),
          'Sister',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyRequestReasonField')),
          'Changed family number',
        );
        await tester.tap(
          find.byKey(const Key('submitEmergencyContactRequestButton')),
        );
        await tester.pumpAndSettle();

        expect(postedBody, {
          'name': 'Lakshmi Devi',
          'mobile': '9012345678',
          'relationship': 'Sister',
          'reason': 'Changed family number',
        });
        expect(find.textContaining('Sita • +91 9123456789'), findsOneWidget);
        expect(find.textContaining('Update Submitted'), findsOneWidget);

        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pendingEmergencyRequestNotice')),
          findsOneWidget,
        );
        expect(find.text('Submitted'), findsOneWidget);
        final requestBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('requestContactUpdateButton')),
        );
        expect(requestBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'displays REJECTED reason + admin remarks and allows new request; COMPLETED refreshes saved emergency contact',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        var profilePhase = 0;
        var requestsList = <Map<String, dynamic>>[
          {
            'id': 'req_rej',
            'status': 'REJECTED',
            'name': 'Old Request',
            'mobile': '+919000000999',
            'relationship': 'Cousin',
            'adminRemarks': 'Please provide immediate family contact.',
            'rejectionReason': 'Unreachable number.',
            'createdAt': '2026-12-20T10:00:00Z',
          },
        ];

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
                  'emergencyContact': profilePhase == 0
                      ? {'name': 'Sita', 'mobile': '9123456789'}
                      : {
                          'name': 'Lakshmi',
                          'mobile': '9012345678',
                          'relationship': 'Sister',
                        },
                }),
                200,
              );
            }
            if (req.url.path ==
                    '/api/v1/workers/me/emergency-contact-requests' &&
                req.method == 'GET') {
              return http.Response(jsonEncode({'data': requestsList}), 200);
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(_buildProfileTestApp(client));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        expect(find.text('Rejected'), findsOneWidget);
        expect(
          find.text('Admin remarks: Please provide immediate family contact.'),
          findsOneWidget,
        );
        expect(
          find.text('Rejection reason: Unreachable number.'),
          findsOneWidget,
        );
        final requestBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('requestContactUpdateButton')),
        );
        expect(requestBtn.onPressed, isNotNull);

        profilePhase = 1;
        requestsList = [
          {
            'id': 'req_done',
            'status': 'COMPLETED',
            'name': 'Lakshmi',
            'mobile': '+919012345678',
            'relationship': 'Sister',
            'adminRemarks': 'Updated on worker profile.',
            'createdAt': '2026-12-22T05:00:00Z',
          },
        ];

        await tester.tap(find.byKey(const Key('refreshEmergencyStatusButton')));
        await tester.pumpAndSettle();

        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Lakshmi'), findsNWidgets(2));
        expect(find.text('Relationship: Sister'), findsNWidgets(2));
      },
    );

    testWidgets(
      'displays error banner with Retry when loading requests fails and handles 409 on submit',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        var failGet = true;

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
                }),
                200,
              );
            }
            if (req.url.path ==
                    '/api/v1/workers/me/emergency-contact-requests' &&
                req.method == 'GET') {
              if (failGet) {
                return http.Response(
                  jsonEncode({'message': 'Database error'}),
                  500,
                );
              }
              return http.Response(jsonEncode({'data': []}), 200);
            }
            if (req.url.path ==
                    '/api/v1/workers/me/emergency-contact-requests' &&
                req.method == 'POST') {
              return http.Response(
                jsonEncode({
                  'code': 'EMERGENCY_CONTACT_REQUEST_ALREADY_OPEN',
                  'message': 'Open request exists',
                }),
                409,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('{}', 200);
          }),
        );

        await tester.pumpWidget(_buildProfileTestApp(client));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Emergency Contact & Nominee'));
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('emergencyRequestsErrorBanner')),
          findsOneWidget,
        );
        failGet = false;
        await tester.tap(
          find.byKey(const Key('retryEmergencyContactRequestsButton')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('emergencyRequestsEmptyState')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('requestContactUpdateButton')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('emergencyRequestNameField')),
          'Lakshmi',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyRequestMobileField')),
          '9012345678',
        );
        await tester.enterText(
          find.byKey(const Key('emergencyRequestRelationshipField')),
          'Sister',
        );
        await tester.tap(
          find.byKey(const Key('submitEmergencyContactRequestButton')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(EmergencyContactRequestRepositoryImpl.alreadyOpenMessage),
          findsOneWidget,
        );
      },
    );
  });
}
