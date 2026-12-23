import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:sevanest_worker_app/app/router.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/core/storage/local_draft_storage.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/core/utils/document_validation_utils.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_success_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/screens/kyc_upload_screen.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/verification/data/models/verification_status_model.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/resubmit_document_screen.dart';
import 'package:sevanest_worker_app/features/verification/presentation/screens/verification_status_screen.dart';

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'jwt_test_token';

  @override
  Future<String?> getRefreshToken() async => 'refresh_test_token';

  @override
  Future<String?> getWorkerId() async => 'worker_test_1';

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

class _RecordedHttpClient extends http.BaseClient {
  _RecordedHttpClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest req) _handler;
  final List<({String method, Uri url, String body})> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = request is http.Request
        ? utf8.decode(request.bodyBytes, allowMalformed: true)
        : '';
    requests.add((method: request.method, url: request.url, body: body));
    final resp = await _handler(request);
    return http.StreamedResponse(
      Stream.value(resp.bodyBytes),
      resp.statusCode,
      headers: resp.headers,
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

List<int> _validPdfBytes([String extra = '']) =>
    utf8.encode('%PDF-1.4\n1 0 obj\n<<>>\n$extra\nendobj\n');

List<int> _validJpgBytes() => base64Decode(
  '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=',
);

List<int> _validPngBytes() => <int>[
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

Future<void> _pumpWithRealIo(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File aadhaarPdfFile;
  late File addressPngFile;
  late File dlPngFile;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('bugs_43_66_067_');
    aadhaarPdfFile = File('${tempDir.path}/aadhaar.pdf')
      ..writeAsBytesSync(_validPdfBytes());
    addressPngFile = File('${tempDir.path}/address.png')
      ..writeAsBytesSync(_validPngBytes());
    dlPngFile = File('${tempDir.path}/driving_licence.png')
      ..writeAsBytesSync(_validPngBytes());
  });

  tearDown(() {
    imageCache.clear();
    imageCache.clearLiveImages();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('BUG-43: Review Status screen header and system back navigation', () {
    testWidgets(
      'Tapping Review verification status opens VerificationStatusScreen with visible Back button; tapping Back returns to KycSuccessScreen preserving registration state without duplicate submit',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        int submitCount = 0;
        bool isSubmitted = false;
        final client = _RecordedHttpClient((req) async {
          final path = req.url.path;
          if (req.method == 'GET' && path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({
                'id': 'w1',
                'name': 'Ananya Rao',
                'dateOfBirth': '1995-05-10',
                'gender': 'FEMALE',
                'experienceMonths': 24,
                'languages': ['en'],
                'categories': [
                  {'id': 'cat-1', 'name': 'House Maid'},
                ],
                'address': {
                  'line1': '12 Main Rd',
                  'city': 'Hyderabad',
                  'state': 'Telangana',
                  'pincode': '500081',
                },
                'emergencyContact': {'name': 'Ravi', 'mobile': '9876543211'},
                'onboardingStatus': isSubmitted ? 'SUBMITTED' : 'DRAFT',
                'applicationReference': 'SEVA-REG-43',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.method == 'GET' &&
              path == '/api/v1/workers/me/verification') {
            return http.Response(
              jsonEncode({
                'applicationReference': 'SEVA-REG-43',
                'applicationStatus': isSubmitted ? 'SUBMITTED' : 'DRAFT',
                'level': 'IN_PROGRESS',
                'requiredChecks': ['IDENTITY', 'ADDRESS'],
                'checks': const [],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.method == 'POST' && path == '/api/v1/workers/me/submit') {
            submitCount++;
            isSubmitted = true;
            return http.Response('{}', 200);
          }
          return http.Response('{}', 200);
        });

        final tokenStorage = _MemTokenStorage();
        final draftStorage = _MemDraftStorage({
          'name': 'Ananya Rao',
          'areaIds': ['area-1'],
          'kycUploaded': true,
          'aadhaarFilePath': aadhaarPdfFile.path,
          'aadhaarFileName': 'aadhaar.pdf',
        });
        final apiClient = ApiClient(
          tokenStorage: tokenStorage,
          httpClient: client,
        );

        final container = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage),
            draftStorageProvider.overrideWithValue(draftStorage),
            apiClientProvider.overrideWithValue(apiClient),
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
              theme: AppTheme.light,
              onGenerateRoute: AppRouter.onGenerateRoute,
              home: const KycSuccessScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Documents ready'), findsOneWidget);
        await tester.tap(find.text('Review verification status'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(find.byType(VerificationStatusScreen), findsOneWidget);
        expect(submitCount, 1);

        final backBtn = find.byKey(const Key('verificationStatusBackButton'));
        expect(backBtn, findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);

        await tester.tap(backBtn);
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        // Returned to previous KycSuccessScreen with registration state intact & no duplicate submit
        expect(find.byType(KycSuccessScreen), findsOneWidget);
        expect(find.text('Documents ready'), findsOneWidget);
        expect(submitCount, 1);
        expect(
          container.read(onboardingStateProvider).profile?.name,
          'Ananya Rao',
        );

        // Re-open and test Android system back
        await tester.tap(find.text('Review verification status'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();
        expect(find.byType(VerificationStatusScreen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();
        expect(find.byType(KycSuccessScreen), findsOneWidget);
      },
    );
  });

  group('BUG-66: Rejected document resubmission validation', () {
    test(
      'DocumentValidationUtils blocks unchanged rejected files via SHA-256 digest or exact filename+size while allowing legitimate corrected replacements',
      () {
        final rejectedBytes = _validPngBytes();
        final rejectedDigest = DocumentValidationUtils.computeContentDigest(
          rejectedBytes,
        );
        final correctedBytes = _validJpgBytes();

        // Exact same bytes (even with a different filename) -> blocked
        expect(
          DocumentValidationUtils.isUnchangedRejectedDocument(
            selectedFileName: 'renamed_blurry.png',
            selectedBytes: rejectedBytes,
            rejectedFileName: 'address_blurry.png',
            rejectedSizeBytes: rejectedBytes.length,
            rejectedContentDigest: rejectedDigest,
          ),
          isTrue,
        );

        // Server filename + exact size match when no local digest exists -> blocked
        expect(
          DocumentValidationUtils.isUnchangedRejectedDocument(
            selectedFileName: 'address_blurry.png',
            selectedBytes: rejectedBytes,
            rejectedFileName: 'address_blurry.png',
            rejectedSizeBytes: rejectedBytes.length,
          ),
          isTrue,
        );

        // Corrected document bytes in same category & even same filename -> allowed
        expect(
          DocumentValidationUtils.isUnchangedRejectedDocument(
            selectedFileName: 'address_blurry.png',
            selectedBytes: correctedBytes,
            rejectedFileName: 'address_blurry.png',
            rejectedSizeBytes: rejectedBytes.length,
            rejectedContentDigest: rejectedDigest,
          ),
          isFalse,
        );
      },
    );

    testWidgets(
      '6-Point VerificationStatusScreen shows Action Required feedback, blocks unchanged rejected file on ResubmitDocumentScreen, rejects invalid/oversized files, and uploads corrected replacement',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final blurryFile = File('${tempDir.path}/blurry_bill.png')
          ..writeAsBytesSync(_validPngBytes());
        final clearFile = File(
          '${tempDir.path}/clear_bill.png',
        )..writeAsBytesSync(<int>[..._validPngBytes(), 0x00, 0x00, 0x00, 0x00]);
        final invalidExtFile = File('${tempDir.path}/bad.webp')
          ..writeAsBytesSync(_validPngBytes());
        final oversizedFile = File('${tempDir.path}/huge.png')
          ..writeAsBytesSync(
            List<int>.filled(10 * 1024 * 1024 + 8, 0x00)
              ..setRange(0, 4, const [0x89, 0x50, 0x4E, 0x47]),
          );

        final origPicker = ImagePickerPlatform.instance;
        final mockPicker = _MockImagePicker();
        ImagePickerPlatform.instance = mockPicker;
        addTearDown(() => ImagePickerPlatform.instance = origPicker);

        int uploadUrlRequests = 0;
        final client = _RecordedHttpClient((req) async {
          final path = req.url.path;
          if (req.method == 'GET' && path == '/api/v1/workers/me') {
            return http.Response(
              jsonEncode({
                'id': 'w1',
                'name': 'Kiran',
                'onboardingStatus': 'SUBMITTED',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.method == 'GET' &&
              path == '/api/v1/workers/me/verification') {
            return http.Response(
              jsonEncode({
                'applicationReference': 'SEVA-66',
                'applicationStatus': 'ACTION_REQUIRED',
                'level': 'IN_PROGRESS',
                'requiredChecks': [
                  'IDENTITY',
                  'ADDRESS',
                  'POLICE_VERIFICATION',
                ],
                'checks': [
                  {
                    'checkType': 'IDENTITY',
                    'status': 'APPROVED',
                    'required': true,
                    'documents': const [],
                  },
                  {
                    'checkType': 'ADDRESS',
                    'status': 'REJECTED',
                    'required': true,
                    'rejectionCode': 'BLURRY_IMAGE',
                    'rejectionMessage':
                        'Document image is blurry or unreadable. Please upload a clear, well-lit photo.',
                    'documents': [
                      {
                        'id': 'doc_addr_old',
                        'status': 'UPLOADED',
                        'fileName': 'blurry_bill.png',
                        'sizeBytes': blurryFile.lengthSync(),
                        'contentType': 'image/png',
                      },
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.method == 'POST' &&
              path ==
                  '/api/v1/workers/me/verification/checks/ADDRESS/documents') {
            uploadUrlRequests++;
            return http.Response(
              jsonEncode({
                'documentId': 'doc_addr_new',
                'checkType': 'ADDRESS',
                'upload': {
                  'url': 'https://storage.example.com/addr_new',
                  'method': 'PUT',
                  'contentType': 'image/png',
                  'maxBytes': 10485760,
                },
              }),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        });

        final tokenStorage = _MemTokenStorage();
        final draftStorage = _MemDraftStorage();
        final apiClient = ApiClient(
          tokenStorage: tokenStorage,
          httpClient: client,
        );
        final container = ProviderContainer(
          overrides: [
            tokenStorageProvider.overrideWithValue(tokenStorage),
            draftStorageProvider.overrideWithValue(draftStorage),
            apiClientProvider.overrideWithValue(apiClient),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const VerificationStatusScreen(),
            ),
          ),
        );
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(
          find.text('6-Point Trust & Verification Status'),
          findsOneWidget,
        );
        expect(find.text('Action Required'), findsAtLeastNWidgets(1));
        expect(
          find.text(
            'Document image is blurry or unreadable. Please upload a clear, well-lit photo.',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('3. Residential Address Proof'));
        await tester.tap(find.text('3. Residential Address Proof'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(find.byType(ResubmitDocumentScreen), findsOneWidget);
        expect(
          find.text(
            'Document image is blurry or unreadable. Please upload a clear, well-lit photo.',
          ),
          findsOneWidget,
        );

        // 1. Selecting unchanged rejected file -> blocked before upload
        mockPicker.returnPath = blurryFile.path;
        await tester.ensureVisible(find.text('Or choose from photo gallery'));
        await tester.tap(find.text('Or choose from photo gallery'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(
          find.text(DocumentValidationUtils.unchangedRejectedDocumentMessage),
          findsOneWidget,
        );
        expect(find.text('Photo Selected'), findsNothing);
        expect(uploadUrlRequests, 0);

        // 2. Selecting invalid file extension -> blocked before upload
        mockPicker.returnPath = invalidExtFile.path;
        await tester.ensureVisible(find.text('Or choose from photo gallery'));
        await tester.tap(find.text('Or choose from photo gallery'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(
          find.text(DocumentValidationUtils.unsupportedFileFormatMessage),
          findsOneWidget,
        );
        expect(uploadUrlRequests, 0);

        // 3. Selecting oversized file (>10MB) -> blocked before upload
        mockPicker.returnPath = oversizedFile.path;
        await tester.ensureVisible(find.text('Or choose from photo gallery'));
        await tester.tap(find.text('Or choose from photo gallery'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(find.textContaining('10MB limit'), findsOneWidget);
        expect(uploadUrlRequests, 0);

        // 4. Selecting corrected replacement file -> succeeds and uploads cleanly
        mockPicker.returnPath = clearFile.path;
        await tester.ensureVisible(find.text('Or choose from photo gallery'));
        await tester.tap(find.text('Or choose from photo gallery'));
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(find.text('Photo Selected'), findsOneWidget);

        await tester.ensureVisible(
          find.widgetWithText(ElevatedButton, 'Upload & Resubmit'),
        );
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Upload & Resubmit'),
        );
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        expect(uploadUrlRequests, 1);
      },
    );

    test(
      'DocumentViewModel parses backend sha256/contentHash/checksum digests for cross-session validation',
      () {
        final fromSha = DocumentViewModel.fromJson({
          'id': 'doc_1',
          'status': 'UPLOADED',
          'sha256': 'abc123digest',
        });
        expect(fromSha.contentDigest, 'abc123digest');
        expect(fromSha.toJson()['contentDigest'], 'abc123digest');

        final fromContentHash = DocumentViewModel.fromJson({
          'id': 'doc_2',
          'status': 'UPLOADED',
          'contentHash': '  def456digest  ',
        });
        expect(fromContentHash.contentDigest, 'def456digest');

        final fromEmpty = DocumentViewModel.fromJson({
          'id': 'doc_3',
          'status': 'UPLOADED',
          'checksum': '   ',
        });
        expect(fromEmpty.contentDigest, isNull);
      },
    );
  });

  group('BUG-067: Role-based Driving Licence visibility & submission gating', () {
    Future<void> mountStep10(
      WidgetTester tester, {
      required _MemDraftStorage draftStorage,
      required http.Client client,
      void Function(ProviderContainer)? onContainer,
    }) async {
      final tokenStorage = _MemTokenStorage();
      final apiClient = ApiClient(
        tokenStorage: tokenStorage,
        httpClient: client,
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(tokenStorage),
          draftStorageProvider.overrideWithValue(draftStorage),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);
      onContainer?.call(container);
      await container
          .read(onboardingStateProvider.notifier)
          .loadInitialProgress();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: const KycUploadScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    _RecordedHttpClient buildClient({
      List<Map<String, dynamic>>? backendCategories,
    }) {
      return _RecordedHttpClient((req) async {
        final path = req.url.path;
        if (req.method == 'GET' && path == '/api/v1/workers/me') {
          return http.Response(
            jsonEncode({
              'id': 'w1',
              'name': 'Sita',
              'onboardingStatus': 'DRAFT',
              'categories': ?backendCategories,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.method == 'GET' && path == '/api/v1/workers/me/verification') {
          return http.Response(
            jsonEncode({
              'applicationStatus': 'DRAFT',
              'level': 'NOT_STARTED',
              'requiredChecks': ['IDENTITY', 'ADDRESS'],
              'checks': const [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.method == 'POST' &&
            path.contains('/verification/checks/') &&
            path.endsWith('/documents')) {
          final ct = req.url.pathSegments[req.url.pathSegments.length - 2];
          return http.Response(
            jsonEncode({
              'documentId': 'doc_$ct',
              'checkType': ct,
              'upload': {
                'url': 'https://storage.example.com/$ct',
                'method': 'PUT',
                'contentType': ct == 'IDENTITY'
                    ? 'application/pdf'
                    : 'image/png',
                'maxBytes': 10485760,
              },
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
    }

    testWidgets(
      '1. Only Elderly Care Helper selected -> Driving Licence hidden',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await mountStep10(
          tester,
          draftStorage: _MemDraftStorage({
            'roles': ['Elderly Care Helper'],
            'roleCategoryIds': ['elderly-care-helper'],
          }),
          client: buildClient(),
        );

        expect(find.text('Driving Licence'), findsNothing);
      },
    );

    testWidgets('2. Only Helper selected -> Driving Licence hidden', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await mountStep10(
        tester,
        draftStorage: _MemDraftStorage({
          'roles': ['Cleaning Helper'],
          'roleCategoryIds': ['cleaning-helper'],
        }),
        client: buildClient(),
      );

      expect(find.text('Driving Licence'), findsNothing);
    });

    testWidgets('3. Driver selected -> Driving Licence displayed', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await mountStep10(
        tester,
        draftStorage: _MemDraftStorage({
          'roles': ['Driver'],
          'roleCategoryIds': ['driver'],
        }),
        client: buildClient(),
      );

      expect(find.text('Driving Licence'), findsOneWidget);
      expect(find.text('Mandatory for Driver Role'), findsOneWidget);
    });

    testWidgets(
      '4. Driver and another service selected -> Driving Licence displayed',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await mountStep10(
          tester,
          draftStorage: _MemDraftStorage({
            'roles': ['House Maid', 'Driver'],
            'roleCategoryIds': ['house-maid', 'driver'],
          }),
          client: buildClient(),
        );

        expect(find.text('Driving Licence'), findsOneWidget);
      },
    );

    testWidgets(
      '5 & 7. Driver selected then removed -> Driving Licence hidden and LICENSE payload excluded on submit',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final client = buildClient();
        late ProviderContainer container;
        final draftStorage = _MemDraftStorage({
          'roles': ['Driver'],
          'roleNames': ['Driver'],
          'roleCategoryIds': ['driver'],
          'aadhaarFilePath': aadhaarPdfFile.path,
          'aadhaarFileName': 'aadhaar.pdf',
          'addressProofPath': addressPngFile.path,
          'addressProofFileName': 'address.png',
          'drivingLicencePath': dlPngFile.path,
          'drivingLicenceFileName': 'driving_licence.png',
          'criminalConsentAccepted': true,
          'hasCriminalRecord': false,
          'isFirstTimeWorker': true,
        });

        await mountStep10(
          tester,
          draftStorage: draftStorage,
          client: client,
          onContainer: (c) => container = c,
        );
        expect(find.text('Driving Licence'), findsOneWidget);

        // User removes Driver and switches to Elderly Care Helper
        final ok = await container
            .read(onboardingStateProvider.notifier)
            .saveServiceRoles(
              roleCategoryIds: ['elderly-care-helper'],
              roleNames: ['Elderly Care Helper'],
            );
        expect(ok, isTrue);
        await tester.pumpAndSettle();

        expect(find.text('Driving Licence'), findsNothing);

        final submitBtn = find.text('Submit for Verification');
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await _pumpWithRealIo(tester);
        await tester.pumpAndSettle();

        final paths = client.requests
            .map((r) => '${r.method} ${r.url.path}')
            .toList();
        expect(paths.any((p) => p.contains('LICENSE')), isFalse);
        expect(
          paths,
          contains(
            'POST /api/v1/workers/me/verification/checks/IDENTITY/documents',
          ),
        );
        expect(
          paths,
          contains(
            'POST /api/v1/workers/me/verification/checks/ADDRESS/documents',
          ),
        );
      },
    );

    testWidgets(
      '6. Previously saved non-driver selection restored from backend profile -> Driving Licence hidden',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await mountStep10(
          tester,
          draftStorage: _MemDraftStorage(),
          client: buildClient(
            backendCategories: [
              {'id': 'uuid-elder', 'name': 'Elderly Care Helper'},
            ],
          ),
        );

        expect(find.text('Driving Licence'), findsNothing);
      },
    );

    testWidgets(
      '7. House Maid only hides Driving Licence, and subsequently selecting Driver makes Driving Licence visible',
      (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        late ProviderContainer container;
        await mountStep10(
          tester,
          draftStorage: _MemDraftStorage({
            'roles': ['House Maid'],
            'roleCategoryIds': ['house-maid'],
          }),
          client: buildClient(),
          onContainer: (c) => container = c,
        );

        expect(find.text('Driving Licence'), findsNothing);

        final ok = await container
            .read(onboardingStateProvider.notifier)
            .saveServiceRoles(
              roleCategoryIds: ['house-maid', 'driver'],
              roleNames: ['House Maid', 'Driver'],
            );
        expect(ok, isTrue);
        await tester.pumpAndSettle();

        expect(find.text('Driving Licence'), findsOneWidget);
        expect(find.text('Mandatory for Driver Role'), findsOneWidget);
      },
    );
  });
}
