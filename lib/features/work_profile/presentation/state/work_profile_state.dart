import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/core/config/core_providers.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/errors/failures.dart';
import 'package:sevanest_worker_app/core/utils/charge_basis.dart';
import 'package:sevanest_worker_app/core/utils/phone_number_utils.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/work_profile/data/models/work_profile_model.dart';
import 'package:sevanest_worker_app/features/work_profile/data/repositories/work_profile_repository_impl.dart';

class WorkProfileState {
  const WorkProfileState({
    this.profile = const WorkProfileModel(),
    this.availableCategories = const [],
    this.availableAreas = const [],
    this.localSelectedBasis,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
    this.successMessage,
  });

  final WorkProfileModel profile;
  final List<Map<String, dynamic>> availableCategories;
  final List<Map<String, dynamic>> availableAreas;

  /// Holds the worker's basis choice locally in the current session when the
  /// backend profile DTO does not yet persist `salaryPeriod`.
  final ChargeBasis? localSelectedBasis;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;
  final String? successMessage;

  ChargeBasis? get resolvedChargeBasis =>
      profile.chargeBasis ?? localSelectedBasis;

  bool get isChargeBasisPersistedOnBackend => profile.chargeBasis != null;

  WorkProfileState copyWith({
    WorkProfileModel? profile,
    List<Map<String, dynamic>>? availableCategories,
    List<Map<String, dynamic>>? availableAreas,
    ChargeBasis? localSelectedBasis,
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    String? successMessage,
    bool clearErrors = false,
  }) {
    return WorkProfileState(
      profile: profile ?? this.profile,
      availableCategories: availableCategories ?? this.availableCategories,
      availableAreas: availableAreas ?? this.availableAreas,
      localSelectedBasis: localSelectedBasis ?? this.localSelectedBasis,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearErrors ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearErrors
          ? null
          : (successMessage ?? this.successMessage),
    );
  }
}

class WorkProfileNotifier extends Notifier<WorkProfileState> {
  @override
  WorkProfileState build() {
    return const WorkProfileState();
  }

  Future<void> loadData() async {
    state = state.copyWith(isLoading: true, clearErrors: true);
    final repository = ref.read(workProfileRepositoryProvider);
    try {
      final profileFuture = repository.getWorkProfile();
      final catsFuture = repository.getServiceCategories();
      final areasFuture = repository.getServiceAreas();

      final results = await Future.wait([
        profileFuture,
        catsFuture,
        areasFuture,
      ]);
      final profile = results[0] as WorkProfileModel;
      final categories = (results[1] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final areas = (results[2] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      // Enrich category names if needed
      final catNames = <String>[];
      for (final id in profile.categoryIds) {
        final match = categories.firstWhere(
          (c) => c['id']?.toString() == id,
          orElse: () => <String, dynamic>{},
        );
        if (match['name'] != null) {
          catNames.add(match['name'].toString());
        }
      }

      final areaNames = <String>[];
      for (final id in profile.areaIds) {
        final match = areas.firstWhere(
          (a) => a['id']?.toString() == id,
          orElse: () => <String, dynamic>{},
        );
        if (match['name'] != null) {
          areaNames.add(match['name'].toString());
        }
      }

      final enriched = profile.copyWith(
        categoryNames: catNames.isNotEmpty ? catNames : profile.categoryNames,
        areaNames: areaNames.isNotEmpty ? areaNames : profile.areaNames,
      );

      ChargeBasis? savedBasis = profile.chargeBasis ?? state.localSelectedBasis;
      if (savedBasis == null) {
        try {
          final obState = ref.read(onboardingStateProvider);
          savedBasis =
              obState.profile?.chargeBasis ??
              ChargeBasis.tryParse(
                obState.draftData['salaryPeriod'] ??
                    obState.draftData['salaryCadence'],
              );
        } catch (_) {}
      }

      state = state.copyWith(
        isLoading: false,
        profile: enriched,
        availableCategories: categories,
        availableAreas: areas,
        localSelectedBasis: savedBasis ?? state.localSelectedBasis,
      );

      if (savedBasis == null) {
        unawaited(_hydrateSavedChargeBasisFromDraft());
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: PhoneNumberUtils.sanitizeErrorMessage(
          e.toString(),
          defaultMessage:
              'Unable to load work profile. Please check your connection and try again.',
        ),
      );
    }
  }

  Future<bool> updateRoles(List<String> categoryIds) async {
    if (state.isSaving) return false;
    final cleanedIds = categoryIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    if (cleanedIds.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Please select at least one service role.',
      );
      return false;
    }
    state = state.copyWith(isSaving: true, clearErrors: true);
    final updatedCats = <String>[];
    for (final id in cleanedIds) {
      final match = state.availableCategories.firstWhere(
        (c) => c['id']?.toString() == id,
        orElse: () => <String, dynamic>{},
      );
      if (match['name'] != null) updatedCats.add(match['name'].toString());
    }

    final repository = ref.read(workProfileRepositoryProvider);
    try {
      await repository.updateRoles(cleanedIds);
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        profile: state.profile.copyWith(
          categoryIds: cleanedIds,
          categoryNames: updatedCats,
        ),
        successMessage: 'Roles updated successfully',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessage: PhoneNumberUtils.sanitizeErrorMessage(
          e.toString(),
          defaultMessage: 'Failed to update roles. Please try again.',
        ),
      );
      return false;
    }
  }

  Future<bool> updateAvailability({
    required String engagementPreference,
    List<CategoryEngagementPreference>? categoryPreferences,
    required List<String> areaIds,
    required List<Map<String, dynamic>> timeWindows,
  }) async {
    state = state.copyWith(isSaving: true, clearErrors: true);
    final updatedAreaNames = <String>[];
    for (final id in areaIds) {
      final match = state.availableAreas.firstWhere(
        (a) => a['id']?.toString() == id,
        orElse: () => <String, dynamic>{},
      );
      if (match['name'] != null) {
        updatedAreaNames.add(match['name'].toString());
      }
    }

    final repository = ref.read(workProfileRepositoryProvider);
    try {
      if (repository is CategoryPreferencesAvailabilityRepository) {
        await (repository as CategoryPreferencesAvailabilityRepository)
            .updateCategoryAvailability(
              engagementPreference: engagementPreference,
              categoryPreferences: categoryPreferences,
              areaIds: areaIds,
              timeWindows: timeWindows,
            );
      } else {
        await repository.updateAvailability(
          engagementPreference: engagementPreference,
          areaIds: areaIds,
          timeWindows: timeWindows,
        );
      }
      if (!ref.mounted) return false;

      var refreshedProfile = state.profile.copyWith(
        engagementPreference: engagementPreference,
        categoryPreferences:
            categoryPreferences != null && categoryPreferences.isNotEmpty
            ? categoryPreferences
            : state.profile.categoryPreferences,
        areaIds: areaIds,
        areaNames: updatedAreaNames,
        timeWindows: timeWindows,
      );
      try {
        final fresh = await repository.getWorkProfile();
        if (!ref.mounted) return false;
        refreshedProfile = fresh.copyWith(
          categoryNames: fresh.categoryNames.isNotEmpty
              ? fresh.categoryNames
              : refreshedProfile.categoryNames,
          areaNames: fresh.areaNames.isNotEmpty
              ? fresh.areaNames
              : refreshedProfile.areaNames,
          areaIds: fresh.areaIds.isNotEmpty
              ? fresh.areaIds
              : refreshedProfile.areaIds,
          timeWindows: fresh.timeWindows.isNotEmpty
              ? fresh.timeWindows
              : refreshedProfile.timeWindows,
          categoryPreferences: fresh.categoryPreferences.isNotEmpty
              ? fresh.categoryPreferences
              : refreshedProfile.categoryPreferences,
        );
      } catch (_) {
        // Keep updated state when post-PATCH GET refresh fails transiently
      }

      state = state.copyWith(
        isSaving: false,
        profile: refreshedProfile,
        successMessage: 'Work preferences and areas updated successfully',
      );
      return true;
    } on ValidationFailure catch (e) {
      if (!ref.mounted) return false;
      final isNotOffered =
          (e.code ?? '').toUpperCase() == 'ENGAGEMENT_NOT_OFFERED' ||
          (e.statusCode == 422 &&
              e.message.toUpperCase().contains('ENGAGEMENT'));
      state = state.copyWith(
        isSaving: false,
        errorMessage: isNotOffered
            ? 'The selected engagement preference is not offered for this service category. Please choose another allowed option.'
            : PhoneNumberUtils.sanitizeErrorMessage(
                e.message,
                defaultMessage:
                    'Failed to update preferences. Please try again.',
              ),
      );
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessage: PhoneNumberUtils.sanitizeErrorMessage(
          e.toString(),
          defaultMessage: 'Failed to update preferences. Please try again.',
        ),
      );
      return false;
    }
  }

  Future<bool> updateProfileDetails({
    required int experienceYears,
    required List<String> languages,
    required int expectedSalary,
    String? salaryPeriod,
  }) async {
    if (state.isSaving) return false;
    if (expectedSalary <= 0 ||
        expectedSalary > ChargeBasis.maxReasonableRupees) {
      state = state.copyWith(
        errorMessage: expectedSalary <= 0
            ? 'Enter a valid positive charge amount in ₹.'
            : 'Entered amount exceeds maximum allowed limit (₹5,00,000).',
      );
      return false;
    }

    final parsedBasis = ChargeBasis.tryParse(salaryPeriod);
    state = state.copyWith(isSaving: true, clearErrors: true);
    final repository = ref.read(workProfileRepositoryProvider);
    try {
      await repository.updateProfile(
        experienceYears: experienceYears,
        languages: languages,
        expectedSalary: expectedSalary,
      );
      if (!ref.mounted) return false;

      WorkProfileModel refreshed = state.profile.copyWith(
        experienceYears: experienceYears,
        languages: languages,
        expectedSalary: expectedSalary,
      );
      try {
        final serverProfile = await repository.getWorkProfile();
        if (!ref.mounted) return false;
        refreshed = serverProfile.copyWith(
          categoryNames: serverProfile.categoryNames.isNotEmpty
              ? serverProfile.categoryNames
              : refreshed.categoryNames,
          areaNames: serverProfile.areaNames.isNotEmpty
              ? serverProfile.areaNames
              : refreshed.areaNames,
          languages: serverProfile.languages.isNotEmpty
              ? serverProfile.languages
              : languages,
          expectedSalary: serverProfile.expectedSalary > 0
              ? serverProfile.expectedSalary
              : expectedSalary,
        );
      } catch (_) {
        // Retain local profile update if immediate refresh fails
      }

      // Persist chosen charge basis locally when backend omits salaryPeriod.
      if (parsedBasis != null) {
        unawaited(_persistChargeBasisToDraft(parsedBasis));
      }

      // BUG-37 / BUG-47: Clean, user-friendly confirmation message without exposing internal backend schema details
      const notice = 'Languages and fixing charge updated successfully.';
      state = state.copyWith(
        isSaving: false,
        profile: refreshed,
        localSelectedBasis: parsedBasis ?? state.localSelectedBasis,
        successMessage: notice,
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessage: PhoneNumberUtils.sanitizeErrorMessage(
          e.toString(),
          defaultMessage:
              'Failed to update languages & salary. Please try again.',
        ),
      );
      return false;
    }
  }

  Future<void> _hydrateSavedChargeBasisFromDraft() async {
    try {
      final draft = await ref.read(draftStorageProvider).getOnboardingDraft();
      if (!ref.mounted || state.resolvedChargeBasis != null) return;
      final restored = ChargeBasis.tryParse(
        draft?['salaryPeriod'] ?? draft?['salaryCadence'],
      );
      if (restored != null) {
        state = state.copyWith(localSelectedBasis: restored);
      }
    } catch (_) {}
  }

  Future<void> _persistChargeBasisToDraft(ChargeBasis basis) async {
    try {
      final storage = ref.read(draftStorageProvider);
      final existing = await storage.getOnboardingDraft() ?? {};
      await storage.saveOnboardingDraft({
        ...existing,
        'salaryPeriod': basis.apiValue,
        'salaryCadence': basis.cadenceLabel,
      });
    } catch (_) {}
  }

  void clearMessages() {
    state = state.copyWith(clearErrors: true);
  }

  void reset() {
    state = const WorkProfileState();
  }
}

final workProfileStateProvider =
    NotifierProvider<WorkProfileNotifier, WorkProfileState>(
      WorkProfileNotifier.new,
    );
