import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/app/router.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/availability_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'jwt_test_token';

  @override
  Future<String?> getRefreshToken() async => 'ref_test_token';

  @override
  Future<String?> getWorkerId() async => 'worker-uuid-1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

OnboardingRepositoryImpl _buildRepo(
  LocalDraftStorage storage, {
  Duration categoryDelay = Duration.zero,
  Completer<void>? availabilityPatchGate,
  bool failAvailabilityPatch = false,
  bool failAvailabilityStep9Patch = false,
  Map<String, dynamic>? workerMeOverride,
  Map<String, dynamic>? availabilityGetOverride,
  void Function(String method, String path)? onRequest,
}) {
  final savedRoles = <String>[];
  final savedCatPrefs = <Map<String, dynamic>>[];

  final client = ApiClient(
    tokenStorage: _MemTokenStorage(),
    httpClient: http_testing.MockClient((req) async {
      final path = req.url.path;
      onRequest?.call(req.method, path);

      if (path == '/api/v1/service-categories') {
        if (categoryDelay > Duration.zero) {
          await Future<void>.delayed(categoryDelay);
        }
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': '11111111-1111-1111-1111-111111111111',
                'code': 'HOUSE_MAID',
                'name': 'House Maid',
                'allowedEngagements': ['PART_TIME', 'FULL_TIME', 'LIVE_IN'],
              },
              {
                'id': '22222222-2222-2222-2222-222222222222',
                'code': 'DRIVER',
                'name': 'Driver',
                'allowedEngagements': ['HOURLY', 'DAILY', 'MONTHLY'],
              },
              {
                'id': '33333333-3333-3333-3333-333333333333',
                'code': 'ELDERLY_CARE_HELPER',
                'name': 'Elderly Care Helper',
                'allowedEngagements': ['SHIFT', 'FULL_TIME'],
              },
              {
                'id': '44444444-4444-4444-4444-444444444444',
                'code': 'CLEANING_HELPER',
                'name': 'Cleaning Helper',
                'allowedEngagements': ['ONE_TIME', 'HOURLY'],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/service-areas') {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'area-uuid-1', 'name': 'Madhapur'},
              {'id': 'area-uuid-2', 'name': 'Gachibowli'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/workers/me/categories' && req.method == 'PUT') {
        final decoded = jsonDecode(req.body) as Map<String, dynamic>;
        savedRoles
          ..clear()
          ..addAll((decoded['categoryIds'] as List).map((e) => e.toString()));
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      if (path == '/api/v1/workers/me/availability') {
        if (req.method == 'PATCH') {
          if (availabilityPatchGate != null &&
              !availabilityPatchGate.isCompleted) {
            await availabilityPatchGate.future;
          }
          final decoded = jsonDecode(req.body) as Map<String, dynamic>;
          final isStep9WindowsPatch = decoded.containsKey('timeWindows');
          if ((!isStep9WindowsPatch && failAvailabilityPatch) ||
              (isStep9WindowsPatch && failAvailabilityStep9Patch)) {
            return http.Response(
              jsonEncode({'message': 'Unable to save availability right now'}),
              500,
              headers: {'content-type': 'application/json'},
            );
          }
          if (decoded['categoryPreferences'] is List) {
            savedCatPrefs
              ..clear()
              ..addAll(
                (decoded['categoryPreferences'] as List).map(
                  (e) => Map<String, dynamic>.from(e as Map),
                ),
              );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        }
        return http.Response(
          jsonEncode({
            'data':
                availabilityGetOverride ??
                {
                  'engagementPreference': null,
                  'categoryPreferences': savedCatPrefs,
                  'areaIds': [],
                  'timeWindows': [],
                },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/workers/me') {
        return http.Response(
          jsonEncode({
            'data':
                workerMeOverride ??
                {
                  'id': 'worker-uuid-1',
                  'name': 'Test Worker',
                  'mobile': '+919876543210',
                  'onboardingStatus': 'DRAFT',
                  'categories': [
                    for (final id in savedRoles)
                      {'id': id, 'experienceMonths': 24},
                  ],
                  'languages': ['hi'],
                  'experienceMonths': 24,
                },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/workers/me/verification') {
        return http.Response(
          jsonEncode({
            'data': {'level': 'UNVERIFIED', 'checks': []},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'data': {}}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  return OnboardingRepositoryImpl(apiClient: client, draftStorage: storage);
}

void main() {
  testWidgets(
    '1-3 & 7. Step 6 -> 7 -> 8 -> 9 -> 10 succeeds end-to-end with backend categoryPreferences and zero ErrorWidget',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      final repo = _buildRepo(
        storage,
        categoryDelay: const Duration(milliseconds: 50),
      );
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        prevOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = prevOnError);

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: RouteNames.workProfile,
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Step 6: Select House Maid + Driver
      expect(find.text('Step 6 of 10'), findsOneWidget);
      await tester.tap(find.text('House Maid'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Driver'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Driver'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Step 7: Experience for both services
      expect(find.text('Step 7 of 10'), findsOneWidget);
      await tester.ensureVisible(find.text('1-2 years'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1-2 years'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('experienceNextServiceButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('experienceNextServiceButton')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('3-5 years'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3-5 years'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hindi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hindi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Step 8: WorkPreferencesScreen
      expect(find.text('Step 8 of 10'), findsOneWidget);
      await tester.ensureVisible(find.text('Live-in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Live-in'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Madhapur'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      // Immediately after Step 8 -> Step 9 AvailabilityScreen renders cleanly
      expect(
        errors,
        isEmpty,
        reason:
            'Step 8 -> 9 errors: ${errors.map((e) => e.exceptionAsString()).join('\n')}',
      );
      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Step 9 of 10'), findsOneWidget);
      expect(find.text('Availability & expected pay'), findsOneWidget);

      // Step 9 -> Step 10 (Live-in House Maid -> Driver Morning Commute + Hourly rate)
      await tester.ensureVisible(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '20000');
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('availabilityNextServiceButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('availabilityNextServiceButton')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Driver'), findsWidgets);
      await tester.ensureVisible(find.text('Morning Commute'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Morning Commute'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hourly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hourly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '250');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(errors, isEmpty);
      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Step 10 of 10'), findsOneWidget);
    },
  );

  testWidgets(
    '4 & 6. API failure at Step 8 shows error SnackBar, stays on Step 8, and preserves entered data without blank screen',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      await storage.saveOnboardingDraft({
        'roles': ['House Maid'],
        'roleCategoryIds': ['11111111-1111-1111-1111-111111111111'],
        'languages': ['hi'],
        'experienceYears': 2,
      });
      final repo = _buildRepo(storage, failAvailabilityPatch: true);
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: RouteNames.workPreferences,
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Madhapur'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Step 8 of 10'), findsOneWidget);
      expect(
        find.text('Unable to save availability right now'),
        findsOneWidget,
      );
      final savedDraft = await storage.getOnboardingDraft();
      expect(savedDraft?['areaIds'], contains('area-uuid-1'));
    },
  );

  testWidgets(
    '5. Missing/null API response fields on /workers/me and /workers/me/availability do not crash Step 8 or Step 9',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      final repo = _buildRepo(
        storage,
        workerMeOverride: {
          'id': null,
          'name': null,
          'onboardingStatus': 'DRAFT',
          'categories': [
            {
              'id': '11111111-1111-1111-1111-111111111111',
              'name': null,
              'experienceMonths': null,
            },
          ],
          'languages': null,
          'address': {
            'line1': '12 Rd',
            'area': null,
            'city': null,
            'pincode': 500081,
          },
        },
        availabilityGetOverride: {
          'engagementPreference': null,
          'categoryPreferences': [
            {
              'categoryId': '11111111-1111-1111-1111-111111111111',
              'categoryName': null,
              'engagementPreferences': ['PART_TIME'],
            },
          ],
          'areaIds': ['area-uuid-1'],
          'timeWindows': null,
        },
      );
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: RouteNames.workPreferences,
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Step 8 of 10'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Step 9 of 10'), findsOneWidget);
      expect(find.text('Availability & expected pay'), findsOneWidget);
    },
  );

  testWidgets(
    '8 & 9. Repeated Continue taps are debounced cleanly and async disposal causes no errors',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      await storage.saveOnboardingDraft({
        'roles': ['House Maid'],
        'roleCategoryIds': ['11111111-1111-1111-1111-111111111111'],
        'areaIds': ['area-uuid-1'],
      });
      final patchGate = Completer<void>();
      var patchCalls = 0;
      final repo = _buildRepo(
        storage,
        availabilityPatchGate: patchGate,
        onRequest: (method, path) {
          if (method == 'PATCH' && path == '/api/v1/workers/me/availability') {
            patchCalls++;
          }
        },
      );
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        prevOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = prevOnError);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: RouteNames.workPreferences,
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Rapid double tap Continue while in flight
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.pump();

      expect(patchCalls, 1);

      // Dispose widget tree while async saveWorkPreferences is still awaiting
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('DISPOSED'))),
      );
      patchGate.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(errors, isEmpty);
      expect(find.text('DISPOSED'), findsOneWidget);
    },
  );

  testWidgets(
    '10. Back navigation from Step 9 -> Step 8 -> Step 9 preserves saved engagements, areas, and rates',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      await storage.saveOnboardingDraft({
        'roles': ['House Maid'],
        'roleCategoryIds': ['11111111-1111-1111-1111-111111111111'],
        'areaIds': ['area-uuid-1'],
        'areas': ['Madhapur'],
        'engagementPreferencesByCategory': {
          'House Maid': ['FULL_TIME'],
        },
      });
      final repo = _buildRepo(storage);
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: RouteNames.workPreferences,
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Step 9 of 10'), findsOneWidget);
      await tester.ensureVisible(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '16500');
      await tester.pumpAndSettle();

      // Navigate back to Step 8
      await tester.tap(find.byKey(const Key('onboardingHeaderBackButton')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Step 8 of 10'), findsOneWidget);
      expect(find.byType(ErrorWidget), findsNothing);

      // Re-enter Step 9 and verify draft/rates/schedule survived
      await tester.tap(find.text('Continue'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Step 9 of 10'), findsOneWidget);
      expect(find.text('16500'), findsOneWidget);
    },
  );

  testWidgets(
    'Multi-service AvailabilityScreen across compact 320dp + textScale 1.5 has zero overflow or ErrorWidget',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesDraftStorage(
        tokenStorage: _MemTokenStorage(),
      );
      await storage.saveOnboardingDraft({
        'roles': ['Elderly Care Helper', 'Cleaning Helper'],
        'roleCategoryIds': [
          '33333333-3333-3333-3333-333333333333',
          '44444444-4444-4444-4444-444444444444',
        ],
        'engagementPreferencesByCategory': {
          'Elderly Care Helper': ['SHIFT'],
          'Cleaning Helper': ['ONE_TIME', 'HOURLY'],
        },
      });
      final repo = _buildRepo(storage);
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
        prevOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = prevOnError);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: const AvailabilityScreen(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(
        errors,
        isEmpty,
        reason:
            'Multi-service errors: ${errors.map((e) => e.exceptionAsString()).join('\n')}',
      );
      expect(find.byType(ErrorWidget), findsNothing);
    },
  );
}
