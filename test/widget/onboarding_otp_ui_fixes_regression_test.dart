import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/utils/document_validation_utils.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/login_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/register_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/availability_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_success_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_upload_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/profile_photo_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/work_experience_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/work_preferences_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';

class _MemDraftStorage implements LocalDraftStorage {
  _MemDraftStorage([Map<String, dynamic>? initial])
    : draft = initial != null ? Map<String, dynamic>.from(initial) : {};

  Map<String, dynamic>? draft;
  bool firstLaunch = true;
  String lang = 'en';

  @override
  Future<void> clearOnboardingDraft() async => draft = null;

  @override
  Future<Map<String, dynamic>?> getOnboardingDraft() async =>
      draft != null ? Map<String, dynamic>.from(draft!) : null;

  @override
  Future<String?> getPreferredLanguage() async => lang;

  @override
  Future<bool> isFirstLaunchCompleted() async => firstLaunch;

  @override
  Future<void> saveOnboardingDraft(Map<String, dynamic> data) async {
    draft = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> setFirstLaunchCompleted() async => firstLaunch = true;

  @override
  Future<void> setPreferredLanguage(String l) async => lang = l;
}

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'jwt_test_token';

  @override
  Future<String?> getRefreshToken() async => 'ref_test_token';

  @override
  Future<String?> getWorkerId() async => 'worker_1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _SpyAuthNotifier extends AuthNotifier {
  _SpyAuthNotifier({this.onVerify});

  final void Function(String otp)? onVerify;

  @override
  AuthState build() => const AuthState(
    status: AuthStatus.unauthenticated,
    pendingMobile: '9876543210',
  );

  @override
  Future<bool> verifyOtp(String otp) async {
    onVerify?.call(otp);
    state = state.copyWith(
      status: AuthStatus.authenticated,
      session: const AuthSession(
        accessToken: 'acc_123',
        refreshToken: 'ref_123',
      ),
    );
    return true;
  }
}

OnboardingRepositoryImpl _buildRepo(
  _MemDraftStorage storage, {
  bool failVerificationSubmit = false,
}) {
  final client = ApiClient(
    tokenStorage: _MemTokenStorage(),
    httpClient: http_testing.MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/v1/service-categories') {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'cat-maid', 'name': 'House Maid'},
              {'id': 'cat-driver', 'name': 'Driver'},
              {'id': 'cat-cook', 'name': 'Cook'},
              {'id': 'cat-elder', 'name': 'Elderly Helper'},
              {'id': 'cat-helper', 'name': 'Helper'},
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
              {'id': 'area-1', 'name': 'Madhapur'},
              {'id': 'area-2', 'name': 'Gachibowli'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/workers/me/availability') {
        return http.Response(
          jsonEncode({
            'data': {
              'areaIds': ['area-1'],
              'timeWindows': [
                {'start': '08:00', 'end': '12:00'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if ((path == '/api/v1/workers/me/submit' ||
              path == '/api/v1/workers/me/verification/submit' ||
              path == '/api/v1/workers/me/onboarding/submit') &&
          failVerificationSubmit) {
        return http.Response(
          jsonEncode({'message': 'Verification submission failed'}),
          422,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/workers/me') {
        return http.Response(
          jsonEncode({
            'data': {
              'id': 'w-1',
              'name': 'Test Worker',
              'categoryIds': storage.draft?['roleCategoryIds'] ?? const [],
              'languages': storage.draft?['languages'] ?? const ['en'],
              'experienceMonths':
                  ((storage.draft?['experienceYears'] as num?)?.toInt() ?? 0) *
                  12,
              if (storage.draft?['expectedSalary'] != null)
                'expectedSalary': storage.draft?['expectedSalary'],
              if (storage.draft?['salaryPeriod'] != null)
                'salaryPeriod': storage.draft?['salaryPeriod'],
              'dateOfBirth': '1995-05-15',
              'gender': 'FEMALE',
              'address': {
                'line1': '12 Main Rd',
                'city': 'Hyderabad',
                'state': 'Telangana',
                'pincode': '500081',
              },
            },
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
    '1. LoginScreen and RegisterScreen do not display Privacy Policy or Terms footer lines',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Privacy Policy'), findsNothing);
      expect(find.textContaining('Terms of Service'), findsNothing);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: RegisterScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Privacy Policy'), findsNothing);
      expect(find.textContaining('Terms of Service'), findsNothing);
    },
  );

  testWidgets(
    '2. OtpVerificationScreen reopens keyboard repeatedly after dismissal while keeping OTP entry & verify intact',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final textInputMethods = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        (call) async {
          textInputMethods.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.textInput,
          null,
        ),
      );

      String? verifiedOtp;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              () => _SpyAuthNotifier(onVerify: (otp) => verifiedOtp = otp),
            ),
          ],
          child: const MaterialApp(
            home: OtpVerificationScreen(mobileNumber: '9876543210'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss keyboard / unfocus twice and verify tapping OTP box area reopens it
      for (var attempt = 0; attempt < 2; attempt++) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        textInputMethods.clear();

        await tester.tap(find.byKey(const Key('otpInputTapArea')));
        await tester.pump();

        expect(
          textInputMethods.contains('TextInput.show'),
          isTrue,
          reason:
              'Tapping OTP area must invoke TextInput.show on attempt $attempt',
        );
      }

      await tester.enterText(find.byKey(const Key('otpInputField')), '482910');
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('verifyButton')));
      await tester.tap(find.byKey(const Key('verifyButton')));
      await tester.pump();

      expect(verifiedOtp, '482910');
    },
  );

  testWidgets(
    '3. ProfilePhotoScreen hides image size badge below photo while keeping preview & 10MB validation',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tempDir = Directory.systemTemp.createTempSync('sn_photo_reg_');
      // Minimal valid 1x1 transparent PNG so Image.file / PhotoAdjust renders cleanly.
      const tinyPng = <int>[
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
      final validPhoto = File('${tempDir.path}/avatar.png')
        ..writeAsBytesSync(tinyPng);
      final oversizedBytes = Uint8List(11 * 1024 * 1024);
      oversizedBytes.setRange(0, tinyPng.length, tinyPng);
      final oversizedPhoto = File('${tempDir.path}/huge.png')
        ..writeAsBytesSync(oversizedBytes);
      addTearDown(() {
        try {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        } catch (_) {}
      });

      final storage = _MemDraftStorage({'profilePhotoPath': validPhoto.path});
      final repo = _buildRepo(storage);
      final photoContainer = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(photoContainer.dispose);
      await photoContainer
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: photoContainer,
          child: const MaterialApp(home: ProfilePhotoScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selectedPhotoSizeText')), findsNothing);
      expect(find.textContaining('Selected image size:'), findsNothing);
      expect(find.text('Looking good!'), findsOneWidget);

      // Action menu still exposes preview, replacement, and removal options
      await tester.tap(find.byKey(const Key('profilePhotoAvatarTap')));
      await tester.pumpAndSettle();
      expect(find.text('Take photo using camera'), findsOneWidget);
      expect(find.text('Choose photo from gallery'), findsOneWidget);
      expect(find.byKey(const Key('actionRemovePhoto')), findsOneWidget);

      // Upload size validation stays active (>10MB file rejected by validator)
      expect(
        DocumentValidationUtils.isFileSizeValid(oversizedPhoto.lengthSync()),
        isFalse,
      );
    },
  );

  testWidgets(
    '4. WorkExperienceScreen enforces sequential experience for every service, blocks missing, prunes removed, preserves back/forward',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = _MemDraftStorage({
        'roles': ['House Maid', 'Driver'],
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            key: const ValueKey('workExpAfterRemoval'),
            routes: {
              '/': (_) => const WorkExperienceScreen(),
              RouteNames.workPreferences: (_) =>
                  const Scaffold(body: Text('WORK_PREFS_NEXT')),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Service 1 of 2: House Maid'), findsOneWidget);
      expect(
        find.textContaining('Remaining (2): House Maid, Driver'),
        findsOneWidget,
      );

      // Select experience ONLY for House Maid and choose Hindi
      await tester.tap(find.text('1-2 years'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Hindi'));
      await tester.tap(find.text('Hindi'));
      await tester.pumpAndSettle();

      // Continue must block because Driver still has no experience selected
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('WORK_PREFS_NEXT'), findsNothing);
      expect(
        find.textContaining(
          'Please select experience for all selected services',
        ),
        findsOneWidget,
      );
      expect(find.text('Service 2 of 2: Driver'), findsOneWidget);

      // Select 5+ years for Driver and verify Continue now advances & saves both
      await tester.tap(find.text('5+ years'));
      await tester.pumpAndSettle();
      expect(find.text('All selected services configured.'), findsOneWidget);

      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('WORK_PREFS_NEXT'), findsOneWidget);
      expect(
        storage.draft?['roleExperiences'],
        equals({'House Maid': 2, 'Driver': 6}),
      );

      // Simulate removing Driver and adding Cook in storage/draft -> stale Driver pruned, Cook required
      storage.draft = {
        ...?storage.draft,
        'roles': ['House Maid', 'Cook'],
        'languages': ['hi'],
        'roleExperiences': {'House Maid': 2, 'Driver': 6},
      };
      final container2 = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(storage),
          onboardingRepositoryProvider.overrideWithValue(_buildRepo(storage)),
        ],
      );
      addTearDown(container2.dispose);
      await container2
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container2,
          child: MaterialApp(
            key: const ValueKey('workExpAfterRemoval'),
            routes: {
              '/': (_) => const WorkExperienceScreen(),
              RouteNames.workPreferences: (_) =>
                  const Scaffold(body: Text('WORK_PREFS_NEXT')),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('House Maid (2y)'), findsOneWidget);
      expect(find.textContaining('Driver'), findsNothing);
      expect(find.text('Remaining (1): Cook'), findsOneWidget);

      // Must block advance until newly added Cook gets experience
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('WORK_PREFS_NEXT'), findsNothing);
      expect(find.text('Service 2 of 2: Cook'), findsOneWidget);
    },
  );

  testWidgets(
    '5. Elderly Helper and Helper display only their service-specific engagement types',
    (tester) async {
      final elderlyHelper = CategoryEngagementConfig.resolve('Elderly Helper');
      expect(elderlyHelper.categoryName, 'Elderly Care Helper');
      expect(
        elderlyHelper.allowedEngagements.map((e) => e.value).toList(),
        equals(['SHIFT', 'FULL_TIME']),
      );

      final helper = CategoryEngagementConfig.resolve('Helper');
      expect(helper.categoryName, 'Cleaning Helper');
      expect(
        helper.allowedEngagements.map((e) => e.value).toList(),
        equals(['ONE_TIME', 'HOURLY']),
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = _MemDraftStorage({
        'roles': ['Elderly Helper', 'Helper'],
        'roleCategoryIds': ['cat-elder', 'cat-helper'],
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: WorkPreferencesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Elderly Care Helper'), findsOneWidget);
      expect(find.text('Cleaning Helper'), findsOneWidget);
      expect(find.text('Shift'), findsOneWidget);
      expect(find.text('Full-time'), findsOneWidget);
      expect(find.text('One-time'), findsOneWidget);
      expect(find.text('Hourly'), findsOneWidget);
      // Disallowed types for Elderly Helper + Helper must NOT appear
      expect(find.text('Part-time'), findsNothing);
      expect(find.text('Live-in'), findsNothing);
      expect(find.text('Daily'), findsNothing);
      expect(find.text('Monthly'), findsNothing);
    },
  );

  testWidgets(
    '6 & 7. AvailabilityScreen configures services individually, preserves per-service values, and validates overlapping time windows',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = _MemDraftStorage({
        'roles': ['House Maid', 'Driver'],
        'roleCategoryIds': ['cat-maid', 'cat-driver'],
        'engagementPreferencesByCategory': {
          'House Maid': ['LIVE_IN'],
          'Driver': ['HOURLY'],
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            routes: {
              '/': (_) => const AvailabilityScreen(),
              RouteNames.kycUpload: (_) =>
                  const Scaffold(body: Text('KYC_UPLOAD_NEXT')),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Service 1: House Maid (LIVE_IN) shows residential stay & Monthly default
      expect(find.text('Service 1 of 2: House Maid'), findsOneWidget);
      expect(find.text('Engagement: Live-in'), findsOneWidget);
      expect(
        find.text('Live-in Arrangement (On-premise Stay)'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), '18000');
      await tester.pumpAndSettle();

      // Move to Service 2: Driver (HOURLY)
      await tester.ensureVisible(
        find.byKey(const Key('availabilityNextServiceButton')),
      );
      await tester.tap(find.byKey(const Key('availabilityNextServiceButton')));
      await tester.pumpAndSettle();

      expect(find.text('Service 2 of 2: Driver'), findsOneWidget);
      expect(find.text('Engagement: Hourly'), findsOneWidget);
      // House Maid's rate must NOT bleed into Driver
      expect(find.text('18000'), findsNothing);

      // Select Morning Commute (07:00 - 12:00)
      await tester.tap(find.text('Morning Commute'));
      await tester.pumpAndSettle();

      // Try adding overlapping custom slot 08:00 - 12:00 -> friendly overlap message
      await tester.ensureVisible(
        find.byKey(const Key('onboardingAddCustomTimeButton')),
      );
      await tester.tap(find.byKey(const Key('onboardingAddCustomTimeButton')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('onboardingConfirmCustomTimeButton')),
      );
      await tester.tap(
        find.byKey(const Key('onboardingConfirmCustomTimeButton')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(CategoryEngagementConfig.overlappingTimeWindowsMessage),
        findsOneWidget,
      );

      // Fix timing to adjacent non-overlapping slot 12:00 - 15:00
      await tester.tap(find.byKey(const Key('onboardingCustomStart')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('12:00').last,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('12:00').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboardingCustomEnd')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('15:00').last,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('15:00').last);
      await tester.pumpAndSettle();

      expect(
        find.text(CategoryEngagementConfig.overlappingTimeWindowsMessage),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const Key('onboardingConfirmCustomTimeButton')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Custom (12:00 - 15:00)'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '250');
      await tester.pumpAndSettle();

      // Switch back to House Maid -> its 18000 is preserved; then switch to Driver -> 250 preserved
      await tester.ensureVisible(
        find.byKey(const Key('availabilityServiceChip_House Maid')),
      );
      await tester.tap(
        find.byKey(const Key('availabilityServiceChip_House Maid')),
      );
      await tester.pumpAndSettle();
      expect(find.text('18000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('availabilityServiceChip_Driver')));
      await tester.pumpAndSettle();
      expect(find.text('250'), findsOneWidget);

      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('KYC_UPLOAD_NEXT'), findsOneWidget);
      final perSvc =
          storage.draft?['availabilityByService'] as Map<String, dynamic>?;
      expect(perSvc, isNotNull);
      expect(perSvc?['House Maid']?['expectedSalary'], 18000);
      expect(perSvc?['Driver']?['expectedSalary'], 250);
    },
  );

  testWidgets(
    '8 & 9. KycUploadScreen hides Selected Locally text & KycSuccessScreen hides continuous spinner when idle',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tempDir = Directory.systemTemp.createTempSync('sn_kyc_reg_');
      final aadhaar = File('${tempDir.path}/id_card.pdf')
        ..writeAsBytesSync([0x25, 0x50, 0x44, 0x46]);
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final kycStorage = _MemDraftStorage({
        'aadhaarFilePath': aadhaar.path,
        'aadhaarFileName': 'id_card.pdf',
        'roleCategoryIds': ['cat-maid'],
      });
      final repo = _buildRepo(kycStorage);

      final kycContainer = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(kycStorage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(kycContainer.dispose);
      await kycContainer
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: kycContainer,
          child: const MaterialApp(home: KycUploadScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('id_card.pdf'), findsOneWidget);
      expect(find.text('Selected Locally'), findsNothing);

      // KycSuccessScreen when idle has zero spinners, and handles failure cleanly
      final failRepo = _buildRepo(kycStorage, failVerificationSubmit: true);
      final failContainer = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(kycStorage),
          onboardingRepositoryProvider.overrideWithValue(failRepo),
        ],
      );
      addTearDown(failContainer.dispose);
      await failContainer
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: failContainer,
          child: const MaterialApp(home: KycSuccessScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Documents ready'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.ensureVisible(find.text('Review verification status'));
      await tester.tap(find.text('Review verification status'));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(
        find.textContaining('Verification submission failed'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets(
    '10. GET /api/v1/workers/me categories[].experienceMonths restores per-service experience across logout/second device',
    (tester) async {
      final serverPayload = <String, dynamic>{
        'id': 'w-restore',
        'name': 'Restored Worker',
        'categories': [
          {'id': 'cat-maid', 'name': 'House Maid', 'experienceMonths': 24},
          {'id': 'cat-driver', 'name': 'Driver', 'experienceMonths': 72},
        ],
        'languages': ['hi', 'en'],
        'experienceMonths': 72,
      };

      final obProfile = WorkerProfileModel.fromJson(serverPayload);
      expect(
        obProfile.categoryExperienceMonths,
        equals({'cat-maid': 24, 'cat-driver': 72}),
      );
      final wpProfile = WorkProfileModel.fromJson(serverPayload);
      expect(
        wpProfile.categoryExperienceMonths,
        equals({'cat-maid': 24, 'cat-driver': 72}),
      );

      // Fresh empty local draft simulating login on another device
      final freshStorage = _MemDraftStorage();
      final client = ApiClient(
        tokenStorage: _MemTokenStorage(),
        httpClient: http_testing.MockClient((req) async {
          if (req.url.path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({'data': serverPayload}),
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
      final repo = OnboardingRepositoryImpl(
        apiClient: client,
        draftStorage: freshStorage,
      );
      final container = ProviderContainer(
        overrides: [
          draftStorageProvider.overrideWithValue(freshStorage),
          onboardingRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: WorkExperienceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('House Maid (2y)'), findsOneWidget);
      expect(find.text('Driver (6y)'), findsOneWidget);
      expect(find.text('All selected services configured.'), findsOneWidget);
    },
  );

  testWidgets(
    '11. AvailabilityScreen keeps per-service schedules independent while storing rates per engagement type and parsing arrangements',
    (tester) async {
      final wp = const WorkProfileModel(id: 'w-1').mergeAvailabilityJson({
        'engagementPreference': 'PART_TIME',
        'engagementPreferences': ['PART_TIME'],
        'arrangements': [
          {
            'engagementPreference': 'PART_TIME',
            'expectedSalary': 12000,
            'salaryPeriod': 'MONTH',
            'availableDays': ['MON', 'TUE'],
          },
        ],
      });
      expect(wp.arrangements.length, 1);
      expect(wp.arrangements.first['engagementPreference'], 'PART_TIME');

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Two services sharing the same PART_TIME engagement type share rate while keeping independent shifts
      final storage = _MemDraftStorage({
        'roles': ['House Maid', 'Cook'],
        'roleCategoryIds': ['cat-maid', 'cat-cook'],
        'engagementPreferencesByCategory': {
          'House Maid': ['PART_TIME'],
          'Cook': ['PART_TIME'],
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            routes: {
              '/': (_) => const AvailabilityScreen(),
              RouteNames.kycUpload: (_) =>
                  const Scaffold(body: Text('KYC_UPLOAD_NEXT')),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Configure House Maid shift (Morning) + Monthly rate 12000 for PART_TIME
      await tester.tap(find.text('Morning'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Monthly'));
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '12000');
      await tester.pumpAndSettle();

      // Switch to Cook (also PART_TIME): schedule is independent, rate for PART_TIME is preserved
      await tester.ensureVisible(
        find.byKey(const Key('availabilityNextServiceButton')),
      );
      await tester.tap(find.byKey(const Key('availabilityNextServiceButton')));
      await tester.pumpAndSettle();

      expect(find.text('Service 2 of 2: Cook'), findsOneWidget);
      expect(find.text('12000'), findsOneWidget);
      // Select Cook shift Evening (Dinner) independently and proceed
      await tester.ensureVisible(find.text('Evening (Dinner)'));
      await tester.tap(find.text('Evening (Dinner)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('KYC_UPLOAD_NEXT'), findsOneWidget);
      final rates =
          storage.draft?['ratesByEngagement'] as Map<String, dynamic>?;
      expect(rates?['PART_TIME']?['expectedSalary'], 12000);
      final perSvc =
          storage.draft?['availabilityByService'] as Map<String, dynamic>?;
      expect(perSvc?['House Maid']?['shifts'], equals(['Morning']));
      expect(perSvc?['Cook']?['shifts'], equals(['Evening (Dinner)']));
    },
  );

  testWidgets(
    '12. Dynamic service-categories engagement types honor backend CLEANING_HELPER / ELDERLY_CARE_HELPER lists and handle empty arrays explicitly',
    (tester) async {
      // Backend explicit non-empty lists override hardcoded assumptions without silent mixing
      final backendCats = [
        {
          'id': 'cat-elder',
          'code': 'ELDERLY_CARE_HELPER',
          'name': 'Elderly Care Helper',
          'allowedEngagements': ['SHIFT'],
        },
        {
          'id': 'cat-clean',
          'code': 'CLEANING_HELPER',
          'name': 'Cleaning Helper',
          'engagements': ['DAILY'],
        },
      ];
      final elderCfg = CategoryEngagementConfig.resolveMany([
        'ELDERLY_CARE_HELPER',
      ], backendCategories: backendCats);
      expect(
        elderCfg.allowedEngagements.map((e) => e.value).toList(),
        equals(['SHIFT']),
      );
      final cleanCfg = CategoryEngagementConfig.resolveMany([
        'CLEANING_HELPER',
      ], backendCategories: backendCats);
      expect(
        cleanCfg.allowedEngagements.map((e) => e.value).toList(),
        equals(['DAILY']),
      );

      // Explicit empty array from backend MUST NOT fall back to hardcoded or all engagement types
      final emptyBackendCats = [
        {
          'id': 'cat-clean',
          'code': 'CLEANING_HELPER',
          'name': 'Cleaning Helper',
          'allowedEngagements': <String>[],
        },
      ];
      final emptyResolved = CategoryEngagementConfig.resolveMany([
        'cat-clean',
      ], backendCategories: emptyBackendCats);
      expect(emptyResolved.allowedEngagements, isEmpty);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = _MemDraftStorage({
        'roles': ['Cleaning Helper'],
        'roleCategoryIds': ['cat-clean'],
      });
      final client = ApiClient(
        tokenStorage: _MemTokenStorage(),
        httpClient: http_testing.MockClient((req) async {
          if (req.url.path == '/api/v1/service-categories') {
            return http.Response(
              jsonEncode({'data': emptyBackendCats}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/api/v1/service-areas') {
            return http.Response(
              jsonEncode({
                'data': [
                  {'id': 'area-1', 'name': 'Madhapur'},
                ],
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
      final repo = OnboardingRepositoryImpl(
        apiClient: client,
        draftStorage: storage,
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: WorkPreferencesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No engagement options are configured for Cleaning Helper.'),
        findsOneWidget,
      );
      expect(find.text('Part-time'), findsNothing);
      expect(find.text('Full-time'), findsNothing);
      expect(find.text('Hourly'), findsNothing);
      expect(find.text('One-time'), findsNothing);
    },
  );
}
