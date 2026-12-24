import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/auth/data/models/auth_session.dart';
import 'package:sevanest_worker_app/features/auth/data/repositories/auth_repository.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/login_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/screens/register_screen.dart';
import 'package:sevanest_worker_app/features/auth/presentation/state/auth_state.dart';

class _RecordingAuthRepo implements AuthRepository {
  final List<String> sentMobiles = [];
  Completer<void>? requestOtpCompleter;

  @override
  Future<void> requestOtp({required String mobile}) async {
    sentMobiles.add(mobile);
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
  Future<String?> getAccessToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<String?> getWorkerId() async => null;

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _MemDraftStorage implements LocalDraftStorage {
  @override
  Future<String?> getPreferredLanguage() async => 'en';

  @override
  Future<bool> isFirstLaunchCompleted() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value(null);
}

void main() {
  group('DEF-001: Indian Mobile & Country-Code Normalization Unit Tests', () {
    test('1. Valid 10-digit Indian mobile 9000000000 is accepted as-is', () {
      final res = PhoneNumberUtils.parseAndValidateIndianMobile('9000000000');
      expect(res.isValid, isTrue);
      expect(res.normalizedNumber, '9000000000');
    });

    test('2. +919000000000 normalizes to 9000000000 without truncation', () {
      final res = PhoneNumberUtils.parseAndValidateIndianMobile(
        '+919000000000',
      );
      expect(res.isValid, isTrue);
      expect(res.normalizedNumber, '9000000000');

      const formatter = IndianMobileInputFormatter();
      final formatted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '+919000000000'),
      );
      expect(formatted.text, '9000000000');
    });

    test('3. 919000000000 normalizes to 9000000000 without truncation', () {
      final res = PhoneNumberUtils.parseAndValidateIndianMobile('919000000000');
      expect(res.isValid, isTrue);
      expect(res.normalizedNumber, '9000000000');

      const formatter = IndianMobileInputFormatter();
      final formatted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '919000000000'),
      );
      expect(formatted.text, '9000000000');
    });

    test('4. Invalid country-code prefixes are rejected, never stripped', () {
      final uk = PhoneNumberUtils.parseAndValidateIndianMobile('+449000000000');
      expect(uk.isValid, isFalse);
      expect(uk.errorMessage, contains('Invalid country code'));

      final us = PhoneNumberUtils.parseAndValidateIndianMobile('+19000000000');
      expect(us.isValid, isFalse);
      expect(us.errorMessage, contains('Invalid country code'));

      const formatter = IndianMobileInputFormatter();
      final kept = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '+449000000000'),
      );
      expect(kept.text, '+449000000000');
    });

    test('5. Leading-zero numbers are explicitly rejected, not truncated', () {
      final r1 = PhoneNumberUtils.parseAndValidateIndianMobile('09000000000');
      expect(r1.isValid, isFalse);
      expect(r1.errorMessage, contains('without a leading 0'));

      final r2 = PhoneNumberUtils.parseAndValidateIndianMobile('0123456789');
      expect(r2.isValid, isFalse);
      expect(r2.errorMessage, contains('without a leading 0'));

      final r3 = PhoneNumberUtils.parseAndValidateIndianMobile('+910900000000');
      expect(r3.isValid, isFalse);
      expect(r3.errorMessage, contains('without a leading 0'));
    });

    test('6. Numbers shorter than 10 digits are rejected', () {
      expect(
        PhoneNumberUtils.parseAndValidateIndianMobile('987654').isValid,
        isFalse,
      );
      expect(
        PhoneNumberUtils.parseAndValidateIndianMobile('987654321').isValid,
        isFalse,
      );
      expect(
        PhoneNumberUtils.parseAndValidateIndianMobile('+91987654321').isValid,
        isFalse,
      );
    });

    test(
      '7. Numbers longer than accepted format are rejected, not silently altered',
      () {
        final r1 = PhoneNumberUtils.parseAndValidateIndianMobile('90000000001');
        expect(r1.isValid, isFalse);
        expect(r1.errorMessage, contains('too long'));

        final r2 = PhoneNumberUtils.parseAndValidateIndianMobile(
          '123456789012',
        );
        expect(r2.isValid, isFalse);
        expect(r2.errorMessage, contains('too long'));

        final r3 = PhoneNumberUtils.parseAndValidateIndianMobile(
          '+9190000000001',
        );
        expect(r3.isValid, isFalse);
        expect(r3.errorMessage, contains('too long'));
      },
    );

    test('8. Mixed characters and formatted pasted input are normalized', () {
      const formatter = IndianMobileInputFormatter();
      final formatted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '+91 98765-43210'),
      );
      expect(formatted.text, '9876543210');
      expect(
        PhoneNumberUtils.parseAndValidateIndianMobile(
          '+91 98765-43210',
        ).normalizedNumber,
        '9876543210',
      );

      final mixed = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '98ab76cd54'),
      );
      expect(mixed.text, '987654');
    });

    test('9. Repeated edits and selection replacement work cleanly', () {
      const formatter = IndianMobileInputFormatter();
      final step1 = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '919000000000'),
      );
      expect(step1.text, '9000000000');

      // Replace selected text with a formatted +91 number
      final step2 = formatter.formatEditUpdate(
        step1,
        const TextEditingValue(
          text: '+91 98765 43210',
          selection: TextSelection.collapsed(offset: 15),
        ),
      );
      expect(step2.text, '9876543210');
      expect(step2.selection.baseOffset, 10);
    });
  });

  group('DEF-001: Login & Register Screen Consistency Widget Tests', () {
    testWidgets(
      '10a. LoginScreen normalizes +919000000000 to 9000000000 and sends 10-digit number to OTP',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeAuth = _RecordingAuthRepo();
        Object? otpArgs;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuth),
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const LoginScreen(),
              onGenerateRoute: (settings) {
                if (settings.name == RouteNames.otpVerification) {
                  otpArgs = settings.arguments;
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

        await tester.enterText(find.byType(TextFormField), '+919000000000');
        await tester.pump();
        expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField))
              .controller!
              .text,
          '9000000000',
        );

        await tester.tap(find.byKey(const Key('continueButton')));
        await tester.pumpAndSettle();

        expect(fakeAuth.sentMobiles, ['9000000000']);
        expect(otpArgs, {'mobile': '9000000000', 'isRegistration': false});
      },
    );

    testWidgets(
      '10b. RegisterScreen normalizes 919000000000 to 9000000000, rejects invalid +44, and blocks double-tap',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeAuth = _RecordingAuthRepo()
          ..requestOtpCompleter = Completer<void>();
        int otpPushCount = 0;
        Object? otpArgs;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuth),
              tokenStorageProvider.overrideWithValue(_MemTokenStorage()),
              draftStorageProvider.overrideWithValue(_MemDraftStorage()),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const RegisterScreen(),
              onGenerateRoute: (settings) {
                if (settings.name == RouteNames.otpVerification) {
                  otpPushCount += 1;
                  otpArgs = settings.arguments;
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

        final field = find.byKey(const Key('registerMobileInput'));
        final btn = find.byKey(const Key('registerSendOtpButton'));

        // Invalid country code prefix must be rejected
        await tester.enterText(field, '+449000000000');
        await tester.tap(btn);
        await tester.pump();
        expect(find.textContaining('Invalid country code'), findsOneWidget);
        expect(fakeAuth.sentMobiles, isEmpty);

        // Leading zero must be rejected
        await tester.enterText(field, '09000000000');
        await tester.tap(btn);
        await tester.pump();
        expect(find.textContaining('without a leading 0'), findsOneWidget);
        expect(fakeAuth.sentMobiles, isEmpty);

        // Valid 91-prefixed number normalizes to 9000000000 and guards double-tap
        await tester.enterText(field, '919000000000');
        await tester.pump();
        expect(
          tester.widget<TextFormField>(field).controller!.text,
          '9000000000',
        );

        await tester.tap(btn);
        await tester.pump();
        await tester.tap(btn, warnIfMissed: false);
        await tester.pump();

        expect(fakeAuth.sentMobiles, ['9000000000']);

        fakeAuth.requestOtpCompleter!.complete();
        await tester.pumpAndSettle();

        expect(otpPushCount, 1);
        expect(otpArgs, {'mobile': '9000000000', 'isRegistration': true});
      },
    );
  });
}
