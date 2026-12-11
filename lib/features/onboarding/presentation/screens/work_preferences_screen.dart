import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/constants/app_colors.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/shared/widgets/sn_ui.dart';

/// Worker onboarding step 8: work preferences and preferred areas.
/// Ported from `SevaNest-Worker-App/src/screens/WorkPreferencesScreen.tsx`.
class WorkPreferencesScreen extends ConsumerStatefulWidget {
  const WorkPreferencesScreen({super.key});

  @override
  ConsumerState<WorkPreferencesScreen> createState() =>
      _WorkPreferencesScreenState();
}

class _EngagementOption {
  const _EngagementOption(this.value, this.label, this.hint, this.icon);

  final String value;
  final String label;
  final String hint;
  final IconData icon;
}

class _WorkPreferencesScreenState extends ConsumerState<WorkPreferencesScreen> {
  static const _engagements = <_EngagementOption>[
    _EngagementOption(
      'FULL_TIME',
      'Full-time',
      'Regular monthly work',
      Icons.work_history_outlined,
    ),
    _EngagementOption(
      'PART_TIME',
      'Part-time',
      'Fixed hours per week',
      Icons.schedule_outlined,
    ),
    _EngagementOption(
      'HOURLY',
      'Hourly',
      'Flexible hourly work',
      Icons.more_time_outlined,
    ),
    _EngagementOption(
      'LIVE_IN',
      'Live-in',
      'Stay at the workplace',
      Icons.home_work_outlined,
    ),
    _EngagementOption(
      'DAILY',
      'Daily',
      'Day-to-day engagement',
      Icons.calendar_today_outlined,
    ),
    _EngagementOption(
      'MONTHLY',
      'Monthly',
      'Dedicated monthly contract',
      Icons.calendar_month_outlined,
    ),
    _EngagementOption(
      'SHIFT',
      'Shift',
      'Designated shift hours',
      Icons.timelapse_outlined,
    ),
    _EngagementOption(
      'ONE_TIME',
      'One-time',
      'Single task or visit',
      Icons.task_alt_outlined,
    ),
  ];

  static const _fallbackAreas = <Map<String, String>>[
    {'id': 'indiranagar', 'name': 'Indiranagar'},
    {'id': 'koramangala', 'name': 'Koramangala'},
    {'id': 'hsr-layout', 'name': 'HSR Layout'},
    {'id': 'whitefield', 'name': 'Whitefield'},
    {'id': 'jayanagar', 'name': 'Jayanagar'},
    {'id': 'malleshwaram', 'name': 'Malleshwaram'},
    {'id': 'marathahalli', 'name': 'Marathahalli'},
    {'id': 'electronic-city', 'name': 'Electronic City'},
  ];

  String _engagement = '';
  final Set<String> _selectedEngagements = {};
  final Map<String, Set<String>> _engagementsByCategory = {};
  List<Map<String, String>> _areas = _fallbackAreas;
  List<Map<String, dynamic>> _backendCategories = const [];
  final Set<String> _selectedAreaIds = {};
  final Map<String, String> _areaNames = {};
  final _engagementKey = GlobalKey();
  final _areasKey = GlobalKey();
  String? _engagementError;
  String? _areasError;
  bool _loadingAreas = true;
  bool _saving = false;
  bool _areasFallback = false;
  bool _hasUserEditedEngagements = false;

  List<String> _selectedCategoryKeys(
    Map<String, dynamic> draft,
    List<String>? profileCategoryIds, [
    List<String>? profileCategoryNames,
  ]) {
    final roleNames =
        (draft['roles'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (roleNames.isNotEmpty) return roleNames;
    final roleIds =
        (draft['roleCategoryIds'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (roleIds.isNotEmpty) return roleIds;
    final pNames = (profileCategoryNames ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (pNames.isNotEmpty) return pNames;
    return profileCategoryIds ?? const <String>[];
  }

  List<String> _profileCategoryNames(OnboardingWizardState obState) =>
      (obState.profile?.categoryPreferences ??
              const <CategoryEngagementPreference>[])
          .map((p) => (p.categoryName ?? '').trim())
          .where((n) => n.isNotEmpty)
          .toList(growable: false);

  List<CategoryEngagementConfig> _resolveCategoryConfigs(
    List<String> selectedRoles,
  ) {
    if (selectedRoles.isEmpty) {
      return [CategoryEngagementConfig.all.first];
    }
    final configs = <CategoryEngagementConfig>[];
    final seenNames = <String>{};
    for (final raw in selectedRoles) {
      final cfg = CategoryEngagementConfig.resolveMany([
        raw,
      ], backendCategories: _backendCategories);
      if (seenNames.add(cfg.categoryName)) {
        configs.add(cfg);
      }
    }
    return configs.isEmpty ? [CategoryEngagementConfig.all.first] : configs;
  }

  void _syncAggregatedEngagements(List<CategoryEngagementConfig> configs) {
    _selectedEngagements.clear();
    for (final cfg in configs) {
      final allowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      final current = _engagementsByCategory[cfg.categoryName] ?? <String>{};
      final valid = current.where(allowed.contains).toSet();
      if (valid.isEmpty && cfg.allowedEngagements.isNotEmpty) {
        valid.add(cfg.allowedEngagements.first.value);
      }
      _engagementsByCategory[cfg.categoryName] = valid;
      _selectedEngagements.addAll(valid);
    }
    _engagement = _selectedEngagements.isNotEmpty
        ? _selectedEngagements.first
        : '';
  }

  void _hydrateEngagementsFromState(OnboardingWizardState obState) {
    final draft = obState.draftData;
    final selectedRoles = _selectedCategoryKeys(
      draft,
      obState.profile?.categoryIds,
      _profileCategoryNames(obState),
    );
    final perCategoryConfigs = _resolveCategoryConfigs(selectedRoles);
    _engagementsByCategory.clear();

    final serverCatPrefs =
        obState.profile?.categoryPreferences ??
        const <CategoryEngagementPreference>[];
    for (final pref in serverCatPrefs) {
      final cfg = CategoryEngagementConfig.resolveMany([
        pref.categoryName ?? pref.categoryId,
      ], backendCategories: _backendCategories);
      final allowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      final matched = pref.engagementTypes.where(allowed.contains).toSet();
      if (matched.isNotEmpty) {
        _engagementsByCategory[cfg.categoryName] = matched;
      }
    }

    final parsedDraftCatPrefs = CategoryEngagementPreference.parseList(
      draft['categoryPreferences'],
    );
    for (final pref in parsedDraftCatPrefs) {
      final cfg = CategoryEngagementConfig.resolveMany([
        pref.categoryName ?? pref.categoryId,
      ], backendCategories: _backendCategories);
      final allowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      final matched = pref.engagementTypes.where(allowed.contains).toSet();
      if (matched.isNotEmpty &&
          (_engagementsByCategory[cfg.categoryName]?.isEmpty ?? true)) {
        _engagementsByCategory[cfg.categoryName] = matched;
      }
    }

    final rawByCat = draft['engagementPreferencesByCategory'];
    if (rawByCat is Map) {
      for (final entry in rawByCat.entries) {
        final cfg = CategoryEngagementConfig.resolveMany([
          entry.key.toString(),
        ], backendCategories: _backendCategories);
        if (entry.value is List &&
            (_engagementsByCategory[cfg.categoryName]?.isEmpty ?? true)) {
          _engagementsByCategory[cfg.categoryName] = (entry.value as List)
              .map((e) => e.toString())
              .toSet();
        }
      }
    }

    final config = CategoryEngagementConfig.resolveMany(
      selectedRoles,
      backendCategories: _backendCategories,
    );
    final allowedValues = config.allowedEngagements.map((e) => e.value).toSet();

    final rawLegacy = CategoryEngagementPreference.extractLegacyEngagements(
      Map<String, dynamic>.from(draft),
    );
    final fallbackValues = rawLegacy.where(allowedValues.contains).toSet();

    for (final cfg in perCategoryConfigs) {
      final existing = _engagementsByCategory[cfg.categoryName];
      final catAllowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      if (existing == null || existing.where(catAllowed.contains).isEmpty) {
        if (cfg.allowedEngagements.isEmpty) {
          _engagementsByCategory[cfg.categoryName] = <String>{};
          continue;
        }
        final matchedFallback = fallbackValues
            .where(catAllowed.contains)
            .toSet();
        _engagementsByCategory[cfg.categoryName] = matchedFallback.isNotEmpty
            ? matchedFallback
            : {cfg.allowedEngagements.first.value};
      }
    }
    _syncAggregatedEngagements(perCategoryConfigs);
  }

  @override
  void initState() {
    super.initState();
    final obState = ref.read(onboardingStateProvider);
    final draft = obState.draftData;
    _hydrateEngagementsFromState(obState);
    final draftIds =
        (draft['areaIds'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final draftNames =
        (draft['areas'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    _selectedAreaIds.addAll(draftIds);
    for (var i = 0; i < draftIds.length; i++) {
      if (i < draftNames.length) _areaNames[draftIds[i]] = draftNames[i];
    }
    _loadAreas();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await ref
          .read(onboardingRepositoryProvider)
          .getServiceCategories();
      if (!mounted || cats.isEmpty) return;
      final obState = ref.read(onboardingStateProvider);
      final selectedRoles = _selectedCategoryKeys(
        obState.draftData,
        obState.profile?.categoryIds,
        _profileCategoryNames(obState),
      );
      setState(() {
        _backendCategories = cats;
        if (!_hasUserEditedEngagements) {
          _hydrateEngagementsFromState(obState);
        } else {
          _syncAggregatedEngagements(_resolveCategoryConfigs(selectedRoles));
        }
      });
    } catch (_) {}
  }

  Future<void> _loadAreas() async {
    if (mounted) {
      setState(() {
        _loadingAreas = true;
        _areasFallback = false;
      });
    }
    try {
      final areas = await ref
          .read(onboardingRepositoryProvider)
          .getServiceAreas();
      if (!mounted) return;
      if (areas.isNotEmpty) {
        final mapped = areas.map((item) {
          final id = (item['id'] ?? item['code'] ?? item['name'] ?? '')
              .toString();
          final name = (item['name'] ?? item['label'] ?? id).toString();
          return {'id': id, 'name': name};
        }).toList();
        setState(() {
          _areas = mapped;
          for (final area in mapped) {
            _areaNames.putIfAbsent(area['id']!, () => area['name']!);
          }
          _areasFallback = false;
          _loadingAreas = false;
        });
        return;
      }
    } catch (_) {
      // Curated areas remain available when the catalogue cannot be loaded.
    }
    if (mounted) {
      setState(() {
        _areasFallback = true;
        _loadingAreas = false;
      });
    }
  }

  bool _validateAll() {
    final obState = ref.read(onboardingStateProvider);
    final selectedRoles = _selectedCategoryKeys(
      obState.draftData,
      obState.profile?.categoryIds,
      _profileCategoryNames(obState),
    );
    final perCategoryConfigs = _resolveCategoryConfigs(selectedRoles);
    final invalidCategory = perCategoryConfigs.any((cfg) {
      final allowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      final picked =
          _engagementsByCategory[cfg.categoryName] ?? const <String>{};
      return picked.where(allowed.contains).isEmpty;
    });
    if (_selectedEngagements.isEmpty || invalidCategory) {
      _engagementError =
          'Please choose at least one valid engagement type for each selected category';
    } else {
      _engagementError = null;
    }

    if (_selectedAreaIds.isEmpty) {
      _areasError = 'Please select at least one work area';
    } else {
      _areasError = null;
    }

    return _engagementError == null && _areasError == null;
  }

  void _scrollToFirstError() {
    GlobalKey? target;
    if (_engagementError != null) {
      target = _engagementKey;
    } else if (_areasError != null) {
      target = _areasKey;
    }

    if (target != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (target?.currentContext != null) {
          Scrollable.ensureVisible(
            target!.currentContext!,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: 0.1,
          );
        }
      });
    }
  }

  void _mapBackendFieldErrors(Map<String, String> fieldErrors) {
    for (final entry in fieldErrors.entries) {
      final key = entry.key.toLowerCase();
      final msg = entry.value;
      if (key.contains('engagement')) {
        _engagementError = msg;
      } else if (key.contains('area')) {
        _areasError = msg;
      }
    }
  }

  List<CategoryEngagementPreference> _buildCategoryPreferencesPayload(
    Map<String, dynamic> obDraft,
  ) {
    final roleNames =
        (obDraft['roles'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final roleIds =
        (obDraft['roleCategoryIds'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final profileCategoryIds =
        ref.read(onboardingStateProvider).profile?.categoryIds ??
        const <String>[];
    final categoryPreferences = <CategoryEngagementPreference>[];
    for (final entry in _engagementsByCategory.entries) {
      String? resolvedId;
      for (final cat in _backendCategories) {
        final name = (cat['name'] ?? cat['label'] ?? '').toString().trim();
        if (name.toLowerCase() == entry.key.trim().toLowerCase()) {
          resolvedId = cat['id']?.toString();
          break;
        }
      }
      if (resolvedId == null || resolvedId.isEmpty) {
        final idx = roleNames.indexWhere(
          (n) => n.trim().toLowerCase() == entry.key.trim().toLowerCase(),
        );
        if (idx >= 0 && idx < roleIds.length) {
          resolvedId = roleIds[idx];
        } else if (idx >= 0 && idx < profileCategoryIds.length) {
          resolvedId = profileCategoryIds[idx];
        }
      }
      categoryPreferences.add(
        CategoryEngagementPreference(
          categoryId: (resolvedId != null && resolvedId.isNotEmpty)
              ? resolvedId
              : entry.key,
          categoryName: entry.key,
          engagementTypes: entry.value.toList(growable: false),
        ),
      );
    }
    return categoryPreferences;
  }

  Future<void> _continue() async {
    if (_saving) return;
    if (!_validateAll()) {
      setState(() {});
      _scrollToFirstError();
      return;
    }
    setState(() => _saving = true);
    _engagement = _selectedEngagements.first;
    final obDraftBefore = ref.read(onboardingStateProvider).draftData;
    final categoryPreferencesPayload = _buildCategoryPreferencesPayload(
      obDraftBefore,
    );
    final ok = await ref
        .read(onboardingStateProvider.notifier)
        .saveWorkPreferences(
          engagementPreference: _engagement,
          categoryPreferences: categoryPreferencesPayload,
          areaIds: _selectedAreaIds.toList(growable: false),
          areaNames: _selectedAreaIds
              .map((id) => _areaNames[id] ?? id)
              .toList(growable: false),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      final serializedByCat = <String, List<String>>{
        for (final entry in _engagementsByCategory.entries)
          entry.key: entry.value.toList(),
      };
      await ref.read(onboardingStateProvider.notifier).saveStepDraft({
        'engagementPreference': _engagement,
        'engagementPreferences': _selectedEngagements.toList(),
        'engagementPreferencesByCategory': serializedByCat,
        'categoryPreferences': CategoryEngagementPreference.serializeDraftList(
          categoryPreferencesPayload,
        ),
      });
      if (!mounted) return;
      // Shift selection is required for all four engagement types (FULL_TIME, LIVE_IN, PART_TIME, HOURLY)
      Navigator.of(context).pushNamed(RouteNames.availability);
    } else {
      final obState = ref.read(onboardingStateProvider);
      if (obState.fieldErrors.isNotEmpty) {
        setState(() {
          _mapBackendFieldErrors(obState.fieldErrors);
        });
        _scrollToFirstError();
      }
      final error = obState.errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ?? 'Could not save your preferences. Please retry.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingShell(
      stepId: 'work-preferences',
      onBack: () =>
          Navigator.of(context).pushReplacementNamed(RouteNames.workExperience),
      title: 'How do you like to work?',
      subtitle: 'Tell us the kind of engagement and areas that suit you best.',
      footer: SnPrimaryButton(
        label: 'Continue',
        isLoading: _saving,
        enabled: !_saving,
        onPressed: _continue,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyedSubtree(
            key: _engagementKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) {
                    final obState = ref.watch(onboardingStateProvider);
                    final selectedRoles = _selectedCategoryKeys(
                      obState.draftData,
                      obState.profile?.categoryIds,
                      _profileCategoryNames(obState),
                    );
                    final perCategoryConfigs = _resolveCategoryConfigs(
                      selectedRoles,
                    );
                    final config = CategoryEngagementConfig.resolveMany(
                      selectedRoles,
                      backendCategories: _backendCategories,
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SnSectionLabel(
                          'Engagement type — ${config.categoryName}',
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBgTint,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.primaryLight),
                          ),
                          child: Text(
                            'Example Requirement: ${config.exampleRequirement}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        ...perCategoryConfigs.map((catCfg) {
                          final catOptions = catCfg.allowedEngagements
                              .map((eng) {
                                for (final o in _engagements) {
                                  if (o.value == eng.value) {
                                    return _EngagementOption(
                                      eng.value,
                                      eng.label,
                                      o.hint,
                                      o.icon,
                                    );
                                  }
                                }
                                return _EngagementOption(
                                  eng.value,
                                  eng.label,
                                  'Available work arrangement',
                                  Icons.work_outline_rounded,
                                );
                              })
                              .toList(growable: false);
                          final selectedForCat =
                              _engagementsByCategory[catCfg.categoryName] ??
                              <String>{};

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (perCategoryConfigs.length > 1) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    catCfg.categoryName,
                                    style: const TextStyle(
                                      fontFamily: AppTheme.sans,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textNavy,
                                    ),
                                  ),
                                ),
                              ],
                              if (catOptions.isEmpty)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceSoft,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.borderLight,
                                    ),
                                  ),
                                  child: Text(
                                    'No engagement options are configured for ${catCfg.categoryName}.',
                                    style: const TextStyle(
                                      fontFamily: AppTheme.sans,
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ...catOptions.map((option) {
                                final isSelected = selectedForCat.contains(
                                  option.value,
                                );
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: SnSelectionCard(
                                    label: option.label,
                                    subtitle: option.hint,
                                    icon: option.icon,
                                    selected: isSelected,
                                    onTap: () {
                                      setState(() {
                                        _hasUserEditedEngagements = true;
                                        final currentSet = Set<String>.from(
                                          selectedForCat,
                                        );
                                        if (currentSet.contains(option.value)) {
                                          if (currentSet.length > 1) {
                                            currentSet.remove(option.value);
                                          }
                                        } else {
                                          currentSet.add(option.value);
                                        }
                                        _engagementsByCategory[catCfg
                                                .categoryName] =
                                            currentSet;
                                        _syncAggregatedEngagements(
                                          perCategoryConfigs,
                                        );
                                        _engagementError = null;
                                      });
                                      ref
                                          .read(
                                            onboardingStateProvider.notifier,
                                          )
                                          .clearFieldError(
                                            'engagementPreference',
                                          );
                                    },
                                  ),
                                );
                              }),
                            ],
                          );
                        }),
                        if (perCategoryConfigs.length > 1)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'Each category stores its own engagement preferences independently.',
                              style: TextStyle(
                                fontFamily: AppTheme.sans,
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (_engagementError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _engagementError!,
                      style: const TextStyle(
                        fontFamily: AppTheme.sans,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          KeyedSubtree(
            key: _areasKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SnSectionLabel('Preferred work areas'),
                const SizedBox(height: 4),
                const Text(
                  'Select the neighbourhoods you can travel to.',
                  style: TextStyle(
                    fontFamily: AppTheme.sans,
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                if (_loadingAreas)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  if (_areasFallback) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.infoTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 16,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Showing default service areas.',
                              style: TextStyle(
                                fontFamily: AppTheme.sans,
                                fontSize: 12,
                                color: AppColors.textBody,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _loadAreas,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _areas.map((area) {
                      final id = area['id'] ?? '';
                      final name = area['name'] ?? id;
                      final selected = _selectedAreaIds.contains(id);
                      return SnChip(
                        label: name,
                        selected: selected,
                        onTap: () {
                          setState(() {
                            if (selected) {
                              _selectedAreaIds.remove(id);
                            } else {
                              _selectedAreaIds.add(id);
                              _areaNames[id] = name;
                              _areasError = null;
                            }
                          });
                          ref
                              .read(onboardingStateProvider.notifier)
                              .clearFieldError('areaIds');
                        },
                      );
                    }).toList(),
                  ),
                ],
                if (_areasError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _areasError!,
                      style: const TextStyle(
                        fontFamily: AppTheme.sans,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
