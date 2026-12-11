import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/network/api_client.dart';
import 'package:sevanest_worker_app/core/utils/display_formatters.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/domain/repositories/work_profile_repository.dart';

final workProfileRepositoryProvider = Provider<WorkProfileRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return WorkProfileRepositoryImpl(apiClient: apiClient);
});

class WorkProfileRepositoryImpl
    implements
        WorkProfileRepository,
        CategoryPreferencesAvailabilityRepository {
  WorkProfileRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  @override
  Future<WorkProfileModel> getWorkProfile() async {
    final res = await apiClient.get('/api/v1/workers/me', requiresAuth: true);
    WorkProfileModel profile = const WorkProfileModel();
    if (res is Map<String, dynamic>) {
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      profile = WorkProfileModel.fromJson(data);
    }
    try {
      final availability = await getAvailability();
      if (availability != null) {
        profile = profile.mergeAvailabilityJson(availability);
      }
    } catch (_) {
      // Preserve /workers/me data when /availability is unavailable
    }
    return profile;
  }

  @override
  Future<Map<String, dynamic>?> getAvailability() async {
    final res = await apiClient.get(
      '/api/v1/workers/me/availability',
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) {
      return res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
    }
    return null;
  }

  @override
  Future<void> updateRoles(List<String> categoryIds) async {
    await apiClient.put(
      '/api/v1/workers/me/categories',
      body: {'categoryIds': categoryIds},
      requiresAuth: true,
    );
  }

  @override
  Future<void> updateAvailability({
    required String engagementPreference,
    required List<String> areaIds,
    required List<Map<String, dynamic>> timeWindows,
  }) => updateCategoryAvailability(
    engagementPreference: engagementPreference,
    areaIds: areaIds,
    timeWindows: timeWindows,
  );

  @override
  Future<void> updateCategoryAvailability({
    String? engagementPreference,
    List<CategoryEngagementPreference>? categoryPreferences,
    List<String>? areaIds,
    List<Map<String, dynamic>>? timeWindows,
  }) async {
    final validCatPrefs =
        (categoryPreferences ?? const <CategoryEngagementPreference>[])
            .where(
              (c) =>
                  c.categoryId.trim().isNotEmpty &&
                  c.engagementTypes.isNotEmpty,
            )
            .toList(growable: false);
    final body = <String, dynamic>{
      if (engagementPreference != null && engagementPreference.isNotEmpty)
        'engagementPreference': engagementPreference,
      if (validCatPrefs.isNotEmpty)
        'categoryPreferences': CategoryEngagementPreference.serializeList(
          validCatPrefs,
        ),
      'areaIds': ?areaIds,
      'timeWindows': ?timeWindows,
    };
    await apiClient.patch(
      '/api/v1/workers/me/availability',
      body: body,
      requiresAuth: true,
    );
  }

  @override
  Future<void> updateProfile({
    required int experienceYears,
    required List<String> languages,
    required int expectedSalary,
  }) async {
    final expMonths = experienceYears * 12;
    final encodedLanguages = languages
        .map(DisplayFormatters.toLanguageCode)
        .where((l) => l.isNotEmpty)
        .toSet()
        .toList();
    await apiClient.patch(
      '/api/v1/workers/me',
      body: {
        'experienceMonths': expMonths,
        'languages': encodedLanguages,
        'expectedSalary': expectedSalary,
      },
      requiresAuth: true,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getServiceCategories() async {
    final res = await apiClient.get(
      '/api/v1/service-categories',
      queryParams: {'limit': 50},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic> && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getServiceAreas() async {
    final res = await apiClient.get(
      '/api/v1/service-areas',
      queryParams: {'limit': 50},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic> && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }
}
