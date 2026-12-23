import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/features/active_work/data/models/work_booking_model.dart';
import 'package:sevanest_worker_app/features/active_work/domain/repositories/work_booking_repository.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/login_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:sevanest_worker_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/data/models/worker_profile_model.dart';
import 'package:sevanest_worker_app/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/address_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/profile/data/repositories/emergency_contact_request_repository.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';

class _FakeAuthRepository implements AuthRepository {
  int requestOtpCalls = 0;
  Completer<void>? requestOtpCompleter;

  @override
  Future<void> requestOtp({required String mobile}) async {
    requestOtpCalls += 1;
    if (requestOtpCompleter != null) {
      await requestOtpCompleter!.future;
    }
  }

  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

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

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeOnboardingRepo implements OnboardingRepository {
  @override
  Future<WorkerProfileModel?> getProfile() async => const WorkerProfileModel(
    id: 'w_1',
    name: 'Sarojini Kolla',
    mobile: '+919000000101',
    emergencyContact: EmergencyContactModel(
      name: 'Lakshmi',
      mobile: '9876543210',
      relationship: 'Mother',
    ),
  );

  @override
  Future<Map<String, dynamic>?> getDraft() async => null;

  @override
  Future<VerificationStatusModel> getVerificationStatus() async =>
      const VerificationStatusModel(
        level: 'VERIFIED',
        applicationStatus: 'ACTIVE',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeEmergencyRequestRepo implements EmergencyContactRequestRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeWorkProfileRepo implements WorkProfileRepository {
  @override
  Future<WorkProfileModel> getWorkProfile() async => const WorkProfileModel();

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeRatingsRepo implements RatingsRepository {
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

class _FakeWorkBookingRepo implements WorkBookingRepository {
  @override
  Future<List<WorkBookingModel>> getBookings() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

class _FakeNotificationsRepo implements NotificationsRepository {
  @override
  Future<int> getUnreadCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

void main() {
  group('Automation Report Defects Regression Tests', () {
    testWidgets(
      'LGN-018: Double-tapping Continue sends OTP once and pushes only one OTP screen',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeAuthRepo = _FakeAuthRepository()
          ..requestOtpCompleter = Completer<void>();
        int otpRoutePushCount = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuthRepo),
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const LoginScreen(),
              onGenerateRoute: (settings) {
                if (settings.name == RouteNames.otpVerification) {
                  otpRoutePushCount += 1;
                  return MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('OTP Screen')),
                  );
                }
                return null;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField), '9876543210');
        await tester.pump();

        final continueBtn = find.byKey(const Key('continueButton'));
        await tester.tap(continueBtn);
        await tester.pump();
        // Rapid second tap while OTP request is still in-flight
        await tester.tap(continueBtn, warnIfMissed: false);
        await tester.pump();

        expect(fakeAuthRepo.requestOtpCalls, 1);

        fakeAuthRepo.requestOtpCompleter!.complete();
        await tester.pumpAndSettle();

        expect(otpRoutePushCount, 1);
        expect(find.text('OTP Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'ONB-027: Step 5 AddressScreen pincode rejects alphabetic input and keeps 6-digit numeric input',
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
              onboardingRepositoryProvider.overrideWithValue(
                _FakeOnboardingRepo(),
              ),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const AddressScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pincodeField = find.byKey(const Key('homeAddressPincodeField'));
        expect(pincodeField, findsOneWidget);

        // Simulate typing/pasting alphabetic characters
        await tester.enterText(pincodeField, 'abcdef');
        await tester.pump();
        expect(tester.widget<TextField>(pincodeField).controller!.text, '');

        // Mixed alphanumeric paste keeps only digits up to 6
        await tester.enterText(pincodeField, '50a0b03499');
        await tester.pump();
        expect(
          tester.widget<TextField>(pincodeField).controller!.text,
          '500034',
        );
      },
    );

    testWidgets(
      'EMC-010: Emergency contact mobile field rejects alphabetic characters in Request Contact Update dialog',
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
              onboardingRepositoryProvider.overrideWithValue(
                _FakeOnboardingRepo(),
              ),
              emergencyContactRequestRepositoryProvider.overrideWithValue(
                _FakeEmergencyRequestRepo(),
              ),
              workProfileRepositoryProvider.overrideWithValue(
                _FakeWorkProfileRepo(),
              ),
              ratingsRepositoryProvider.overrideWithValue(_FakeRatingsRepo()),
              workBookingRepositoryProvider.overrideWithValue(
                _FakeWorkBookingRepo(),
              ),
              notificationsRepositoryProvider.overrideWithValue(
                _FakeNotificationsRepo(),
              ),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: ProfileTabScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Emergency Contact & Nominee'),
          200,
        );
        await tester.tap(find.text('Emergency Contact & Nominee'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Request Contact Update'));
        await tester.pumpAndSettle();

        final mobileField = find.byKey(
          const Key('emergencyRequestMobileField'),
        );
        expect(mobileField, findsOneWidget);

        // Simulate typing/pasting alphabetic characters
        await tester.enterText(mobileField, 'abcdefghij');
        await tester.pump();
        expect(tester.widget<TextField>(mobileField).controller!.text, '');

        // Mixed paste keeps digits only up to 10 digits
        await tester.enterText(mobileField, '98ab7654321099');
        await tester.pump();
        expect(
          tester.widget<TextField>(mobileField).controller!.text,
          '9876543210',
        );
      },
    );
  });
}
