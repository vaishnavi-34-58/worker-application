import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/config/support_contact_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/security/token_storage.dart';
import 'package:sevanest_worker_app/features/active_work/data/repositories/work_booking_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:sevanest_worker_app/features/ratings/domain/repositories/ratings_repository.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/state/ratings_state.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_screen.dart';
import 'package:sevanest_worker_app/features/support/presentation/state/support_state.dart';

class _FakeTokenStorage implements TokenStorage {
  @override
  Future<void> clearTokens() async {}

  @override
  Future<String?> getAccessToken() async => 'fake_token';

  @override
  Future<String?> getRefreshToken() async => 'fake_refresh';

  @override
  Future<String?> getWorkerId() async => 'worker_1';

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    String? workerId,
  }) async {}
}

class _FakeBookingApiClient extends ApiClient {
  _FakeBookingApiClient()
    : super(tokenStorage: _FakeTokenStorage(), httpClient: null);

  dynamic mockResponse;
  Object? throwError;

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
  }) async {
    if (throwError != null) throw throwError!;
    return mockResponse;
  }
}

class _FakeRatingsRepository implements RatingsRepository {
  Object? errorToThrow;
  RatingSummaryModel summary = const RatingSummaryModel();
  List<RatingItemModel> list = const [];

  @override
  Future<RatingSummaryModel> getRatingSummary() async {
    if (errorToThrow != null) throw errorToThrow!;
    return summary;
  }

  @override
  Future<List<RatingItemModel>> getRatingsList({
    int page = 1,
    int limit = 20,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return list;
  }

  @override
  Future<RatingItemModel?> getRatingForBooking(String bookingId) async => null;
}

class _NoopSupportNotifier extends SupportNotifier {
  @override
  SupportState build() => const SupportState();

  @override
  Future<void> loadTickets({String? tab}) async {}
}

void main() {
  group('AUD-RAT-001: Ratings error handling', () {
    test('loads ratings successfully without error', () async {
      final fakeRepo = _FakeRatingsRepository()
        ..summary = const RatingSummaryModel(
          overallScore: 4.8,
          totalReviews: 12,
        );
      final container = ProviderContainer(
        overrides: [ratingsRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);

      await container.read(ratingsStateProvider.notifier).loadRatings();
      final state = container.read(ratingsStateProvider);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNull);
      expect(state.summary.overallScore, 4.8);
      expect(state.summary.totalReviews, 12);
    });

    test(
      'sanitizes raw JSON and technical exception strings into clear English',
      () async {
        final fakeRepo = _FakeRatingsRepository()
          ..errorToThrow = Exception(
            '{"statusCode":500,"error":"Internal Server Error","message":"DB timeout"}',
          );
        final container = ProviderContainer(
          overrides: [ratingsRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container.read(ratingsStateProvider.notifier).loadRatings();
        final state = container.read(ratingsStateProvider);
        expect(state.isLoading, isFalse);
        expect(state.errorMessage, isNotNull);
        expect(state.errorMessage, isNot(contains('{')));
        expect(state.errorMessage, isNot(contains('Exception:')));
        expect(state.errorMessage, isNot(contains('Unable to load ratings:')));
      },
    );

    test('sanitizes network failures cleanly', () async {
      final fakeRepo = _FakeRatingsRepository()
        ..errorToThrow = Exception(
          'SocketException: Failed host lookup: api.sevanest.in',
        );
      final container = ProviderContainer(
        overrides: [ratingsRepositoryProvider.overrideWithValue(fakeRepo)],
      );
      addTearDown(container.dispose);

      await container.read(ratingsStateProvider.notifier).loadRatings();
      final state = container.read(ratingsStateProvider);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNotNull);
      expect(state.errorMessage, isNot(contains('SocketException')));
      expect(state.errorMessage, isNot(contains('api.sevanest.in')));
    });
  });

  group('AUD-JOB-001: WorkBookingRepositoryImpl.getBookingById', () {
    final bookingJson = <String, dynamic>{
      'id': 'bk-101',
      'bookingCode': 'BK-101',
      'status': 'ACTIVE',
      'serviceCategory': 'COOKING',
      'customerName': 'Asha',
      'locality': 'Jubilee Hills',
    };

    test('returns booking model on API success', () async {
      final apiClient = _FakeBookingApiClient()
        ..mockResponse = {'data': bookingJson};
      final repo = WorkBookingRepositoryImpl(apiClient);

      final result = await repo.getBookingById('bk-101');
      expect(result, isNotNull);
      expect(result!.id, 'bk-101');
      expect(result.status, 'ACTIVE');
    });

    test(
      'returns null on genuine 404 NotFoundFailure even if booking was cached',
      () async {
        final apiClient = _FakeBookingApiClient()
          ..mockResponse = {
            'data': [bookingJson],
          };
        final repo = WorkBookingRepositoryImpl(apiClient);
        await repo.getBookings();

        apiClient.throwError = const NotFoundFailure(
          message: 'Booking not found',
          statusCode: 404,
        );
        final result = await repo.getBookingById('bk-101');
        expect(result, isNull);
      },
    );

    test(
      'falls back to cached booking on NetworkFailure when offline cache exists',
      () async {
        final apiClient = _FakeBookingApiClient()
          ..mockResponse = {
            'data': [bookingJson],
          };
        final repo = WorkBookingRepositoryImpl(apiClient);
        await repo.getBookings();

        apiClient.throwError = const NetworkFailure();
        final result = await repo.getBookingById('bk-101');
        expect(result, isNotNull);
        expect(result!.id, 'bk-101');
      },
    );

    test(
      'rethrows NetworkFailure and ServerFailure when booking is not cached',
      () async {
        final apiClient = _FakeBookingApiClient()
          ..throwError = const NetworkFailure();
        final repo = WorkBookingRepositoryImpl(apiClient);

        await expectLater(
          () => repo.getBookingById('bk-101'),
          throwsA(isA<NetworkFailure>()),
        );

        apiClient.throwError = const ServerFailure(
          message: 'Server error',
          statusCode: 500,
        );
        await expectLater(
          () => repo.getBookingById('bk-101'),
          throwsA(isA<ServerFailure>()),
        );
      },
    );

    test('rethrows UnauthorizedFailure even when booking is cached', () async {
      final apiClient = _FakeBookingApiClient()
        ..mockResponse = {
          'data': [bookingJson],
        };
      final repo = WorkBookingRepositoryImpl(apiClient);
      await repo.getBookings();

      apiClient.throwError = const UnauthorizedFailure();
      await expectLater(
        () => repo.getBookingById('bk-101'),
        throwsA(isA<UnauthorizedFailure>()),
      );
    });
  });

  group('AUD-SUP-001: SupportScreen helpline integration', () {
    testWidgets(
      'displays backend helpline number and launches tel URI on Call tap',
      (tester) async {
        Uri? launchedUri;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportStateProvider.overrideWith(() => _NoopSupportNotifier()),
              supportContactProvider.overrideWith(
                (ref) async =>
                    const SupportContactConfig(phone: '+919876543210'),
              ),
              phoneCallLauncherProvider.overrideWithValue((uri) async {
                launchedUri = uri;
                return true;
              }),
            ],
            child: const MaterialApp(home: SupportScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('supportHelplineCard')), findsOneWidget);
        expect(find.text('Support Helpline'), findsOneWidget);
        expect(find.text('+919876543210'), findsOneWidget);
        final callButton = find.byKey(const Key('supportHelplineCallButton'));
        expect(callButton, findsOneWidget);

        await tester.tap(callButton);
        await tester.pumpAndSettle();

        expect(launchedUri, Uri(scheme: 'tel', path: '+919876543210'));
      },
    );

    testWidgets(
      'hides Call button and shows unavailable message when phone is null or empty',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportStateProvider.overrideWith(() => _NoopSupportNotifier()),
              supportContactProvider.overrideWith(
                (ref) async => const SupportContactConfig(phone: ''),
              ),
            ],
            child: const MaterialApp(home: SupportScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('supportHelplineCard')), findsOneWidget);
        expect(
          find.text(
            'Helpline number currently unavailable. Please create a support request above.',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('supportHelplineCallButton')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'hides Call button and shows unavailable message when app-config API fails',
      (tester) async {
        final failingApiClient = _FakeBookingApiClient()
          ..throwError = const NetworkFailure();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              supportStateProvider.overrideWith(() => _NoopSupportNotifier()),
              apiClientProvider.overrideWithValue(failingApiClient),
            ],
            child: const MaterialApp(home: SupportScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('supportHelplineCard')), findsOneWidget);
        expect(
          find.text(
            'Helpline number currently unavailable. Please create a support request above.',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('supportHelplineCallButton')),
          findsNothing,
        );
      },
    );
  });
}
