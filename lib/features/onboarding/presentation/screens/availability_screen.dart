import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/constants/app_colors.dart';
import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/theme/app_theme.dart';
import 'package:sevanest_worker_app/core/utils/charge_basis.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/shared/widgets/sn_ui.dart';

class _ServiceSlot {
  const _ServiceSlot({
    required this.key,
    required this.displayName,
    required this.engagements,
    this.categoryId,
  });

  final String key;
  final String displayName;
  final String? categoryId;
  final Set<String> engagements;

  bool get isLiveIn => engagements.contains('LIVE_IN');
  bool get isHourlyOnly =>
      engagements.length == 1 && engagements.contains('HOURLY');
}

class _EngagementRateDraft {
  _EngagementRateDraft({
    this.selectedBasis,
    Map<ChargeBasis, String>? amountsByBasis,
    this.salaryText = '',
  }) : amountsByBasis = amountsByBasis ?? <ChargeBasis, String>{};

  ChargeBasis? selectedBasis;
  final Map<ChargeBasis, String> amountsByBasis;
  String salaryText;

  factory _EngagementRateDraft.fromJson(Map<String, dynamic> json) {
    final basis = ChargeBasis.tryParse(
      json['salaryPeriod'] ?? json['salaryCadence'],
    );
    final salary = json['expectedSalary']?.toString().trim() ?? '';
    final amounts = <ChargeBasis, String>{};
    if (basis != null && salary.isNotEmpty) {
      amounts[basis] = salary;
    }
    return _EngagementRateDraft(
      selectedBasis: basis,
      amountsByBasis: amounts,
      salaryText: salary,
    );
  }

  Map<String, dynamic> toJson() => {
    if (selectedBasis != null) 'salaryPeriod': selectedBasis!.apiValue,
    if (selectedBasis != null) 'salaryCadence': selectedBasis!.cadenceLabel,
    if (ChargeBasis.parsePositiveRupeeAmount(salaryText) != null)
      'expectedSalary': ChargeBasis.parsePositiveRupeeAmount(salaryText),
  };
}

class _ServiceAvailabilityDraft {
  _ServiceAvailabilityDraft({
    Set<String>? selectedShifts,
    Set<String>? selectedDays,
    List<Map<String, String>>? customTimeWindows,
    this.selectedBasis,
    Map<ChargeBasis, String>? amountsByBasis,
    this.salaryText = '',
  }) : selectedShifts = selectedShifts ?? <String>{},
       selectedDays = selectedDays ?? <String>{},
       customTimeWindows = customTimeWindows ?? <Map<String, String>>[],
       amountsByBasis = amountsByBasis ?? <ChargeBasis, String>{};

  final Set<String> selectedShifts;
  final Set<String> selectedDays;
  final List<Map<String, String>> customTimeWindows;
  ChargeBasis? selectedBasis;
  final Map<ChargeBasis, String> amountsByBasis;
  String salaryText;

  factory _ServiceAvailabilityDraft.fromJson(Map<String, dynamic> json) {
    final shifts =
        (json['shifts'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet() ??
        <String>{};
    final days =
        (json['days'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet() ??
        <String>{};
    final customWindows = <Map<String, String>>[];
    if (json['customTimeWindows'] is List) {
      for (final item in json['customTimeWindows'] as List) {
        if (item is! Map) continue;
        final s = item['start']?.toString().trim() ?? '';
        final e = item['end']?.toString().trim() ?? '';
        if (CategoryEngagementConfig.validateTimeRange(s, e) == null) {
          customWindows.add({'start': s, 'end': e});
        }
      }
    }
    final basis = ChargeBasis.tryParse(
      json['salaryPeriod'] ?? json['salaryCadence'],
    );
    final salary = json['expectedSalary']?.toString().trim() ?? '';
    final amounts = <ChargeBasis, String>{};
    if (basis != null && salary.isNotEmpty) {
      amounts[basis] = salary;
    }
    return _ServiceAvailabilityDraft(
      selectedShifts: shifts,
      selectedDays: days,
      customTimeWindows: customWindows,
      selectedBasis: basis,
      amountsByBasis: amounts,
      salaryText: salary,
    );
  }

  Map<String, dynamic> toJson({
    required List<Map<String, dynamic>> windows,
    _EngagementRateDraft? rateDraft,
  }) => {
    'shifts': selectedShifts.toList(growable: false),
    'days': selectedDays.toList(growable: false),
    'customTimeWindows': customTimeWindows,
    if ((rateDraft?.selectedBasis ?? selectedBasis) != null)
      'salaryPeriod': (rateDraft?.selectedBasis ?? selectedBasis)!.apiValue,
    if ((rateDraft?.selectedBasis ?? selectedBasis) != null)
      'salaryCadence':
          (rateDraft?.selectedBasis ?? selectedBasis)!.cadenceLabel,
    if (ChargeBasis.parsePositiveRupeeAmount(
          rateDraft?.salaryText ?? salaryText,
        ) !=
        null)
      'expectedSalary': ChargeBasis.parsePositiveRupeeAmount(
        rateDraft?.salaryText ?? salaryText,
      ),
    'timeWindows': windows,
  };
}

/// Worker onboarding step 9: availability and expected pay.
/// Ported from `SevaNest-Worker-App/src/screens/AvailabilityEarningsScreen.tsx`.
class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  ConsumerState<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends ConsumerState<AvailabilityScreen> {
  static const _days = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final Map<String, _ServiceAvailabilityDraft> _serviceDrafts = {};
  final Map<String, _EngagementRateDraft> _rateDrafts = {};
  List<_ServiceSlot> _services = const [];
  String _activeServiceKey = '__default__';
  List<Map<String, dynamic>> _backendCategories = const [];
  final _salaryController = TextEditingController();
  final _shiftsKey = GlobalKey();
  final _daysKey = GlobalKey();
  final _salaryKey = GlobalKey();
  String? _shiftsError;
  String? _daysError;
  String? _cadenceError;
  String? _salaryError;
  bool _saving = false;
  bool _showCustomSlotPicker = false;
  String _customStart = '08:00';
  String _customEnd = '12:00';
  String? _customTimeError;

  @override
  void initState() {
    super.initState();
    final obState = ref.read(onboardingStateProvider);
    _syncServices(obState);
    if (_services.every(
      (s) => s.key == '__default__' || s.categoryId != null,
    )) {
      _loadCategoryNames();
    }
  }

  @override
  void dispose() {
    _salaryController.dispose();
    super.dispose();
  }

  _ServiceSlot get _activeService => _services.firstWhere(
    (s) => s.key == _activeServiceKey,
    orElse: () => _services.isNotEmpty
        ? _services.first
        : const _ServiceSlot(
            key: '__default__',
            displayName: '',
            engagements: {},
          ),
  );

  _ServiceAvailabilityDraft get _activeDraft =>
      _serviceDrafts.putIfAbsent(_activeService.key, () {
        return _createInitialDraftForService(
          _activeService,
          ref.read(onboardingStateProvider),
        );
      });

  List<_ServiceSlot> _resolveServices(OnboardingWizardState obState) {
    final draft = obState.draftData;
    final roleNames =
        (draft['roles'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false) ??
        const <String>[];
    final draftIds =
        (draft['roleCategoryIds'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false) ??
        const <String>[];
    final roleIds = draftIds.isNotEmpty
        ? draftIds
        : (obState.profile?.categoryIds ?? const <String>[]);
    final profileCatNames =
        (obState.profile?.categoryPreferences ??
                const <CategoryEngagementPreference>[])
            .map((p) => (p.categoryName ?? '').trim())
            .where((n) => n.isNotEmpty)
            .toList(growable: false);
    final resolvedNames = CategoryEngagementConfig.resolveRoleNames(
      categoryIds: roleIds,
      categoryNames: roleNames.isNotEmpty ? roleNames : profileCatNames,
      categories: _backendCategories,
    );

    final globalEngagements = <String>{
      ...CategoryEngagementPreference.extractLegacyEngagements(
        Map<String, dynamic>.from(draft),
      ),
    };

    if (resolvedNames.isEmpty && roleIds.isEmpty) {
      return [
        _ServiceSlot(
          key: '__default__',
          displayName: '',
          engagements: globalEngagements,
        ),
      ];
    }

    final slots = <_ServiceSlot>[];
    final seen = <String>{};
    final itemCount = resolvedNames.isNotEmpty
        ? resolvedNames.length
        : roleIds.length;
    for (var i = 0; i < itemCount; i++) {
      final name = i < resolvedNames.length ? resolvedNames[i] : roleIds[i];
      final id = i < roleIds.length ? roleIds[i] : null;
      final cfg = CategoryEngagementConfig.resolveMany([
        name,
      ], backendCategories: _backendCategories);
      final canonicalKey = name.trim().isNotEmpty
          ? name.trim()
          : cfg.categoryName;
      if (!seen.add(canonicalKey.toLowerCase())) continue;

      final catAllowed = cfg.allowedEngagements.map((e) => e.value).toSet();
      final svcEngagements = _resolveEngagementsForService(
        serviceName: canonicalKey,
        categoryId: id,
        allowed: catAllowed,
        obState: obState,
        globalFallback: globalEngagements,
        defaultFirst: cfg.allowedEngagements.isNotEmpty
            ? cfg.allowedEngagements.first.value
            : null,
      );
      slots.add(
        _ServiceSlot(
          key: canonicalKey,
          displayName: canonicalKey,
          categoryId: id,
          engagements: svcEngagements,
        ),
      );
    }
    return slots.isEmpty
        ? [
            _ServiceSlot(
              key: '__default__',
              displayName: '',
              engagements: globalEngagements,
            ),
          ]
        : slots;
  }

  Set<String> _resolveEngagementsForService({
    required String serviceName,
    required String? categoryId,
    required Set<String> allowed,
    required OnboardingWizardState obState,
    required Set<String> globalFallback,
    String? defaultFirst,
  }) {
    bool matchesPref(CategoryEngagementPreference pref) {
      if (categoryId != null &&
          categoryId.isNotEmpty &&
          pref.categoryId == categoryId) {
        return true;
      }
      final pName = pref.categoryName?.trim().toLowerCase() ?? '';
      return pName.isNotEmpty && pName == serviceName.trim().toLowerCase();
    }

    for (final pref
        in obState.profile?.categoryPreferences ??
            const <CategoryEngagementPreference>[]) {
      if (matchesPref(pref)) {
        final matched = pref.engagementTypes
            .map((e) => e.trim().toUpperCase())
            .where(allowed.contains)
            .toSet();
        if (matched.isNotEmpty) return matched;
      }
    }

    final draftPrefs = CategoryEngagementPreference.parseList(
      obState.draftData['categoryPreferences'],
    );
    for (final pref in draftPrefs) {
      if (matchesPref(pref)) {
        final matched = pref.engagementTypes
            .map((e) => e.trim().toUpperCase())
            .where(allowed.contains)
            .toSet();
        if (matched.isNotEmpty) return matched;
      }
    }

    final rawByCat = obState.draftData['engagementPreferencesByCategory'];
    if (rawByCat is Map) {
      for (final entry in rawByCat.entries) {
        final k = entry.key.toString().trim().toLowerCase();
        if (k == serviceName.trim().toLowerCase() ||
            CategoryEngagementConfig.resolve(k).categoryName.toLowerCase() ==
                serviceName.trim().toLowerCase()) {
          if (entry.value is List) {
            final matched = (entry.value as List)
                .map((e) => e.toString().trim().toUpperCase())
                .where(allowed.contains)
                .toSet();
            if (matched.isNotEmpty) return matched;
          }
        }
      }
    }

    final filteredGlobal = globalFallback.where(allowed.contains).toSet();
    if (filteredGlobal.isNotEmpty) return filteredGlobal;
    return defaultFirst != null ? {defaultFirst} : <String>{};
  }

  _ServiceAvailabilityDraft _createInitialDraftForService(
    _ServiceSlot svc,
    OnboardingWizardState obState,
  ) {
    final draft = obState.draftData;
    final perServiceDraft = draft['availabilityByService'];
    if (perServiceDraft is Map && perServiceDraft[svc.key] is Map) {
      final restored = _ServiceAvailabilityDraft.fromJson(
        Map<String, dynamic>.from(perServiceDraft[svc.key] as Map),
      );
      if (restored.selectedDays.isEmpty) {
        restored.selectedDays.addAll(_days);
      }
      if (svc.isLiveIn && restored.selectedShifts.isEmpty) {
        restored.selectedShifts.add('Full-day / On-premise');
      }
      if (svc.isLiveIn) {
        restored.selectedBasis ??= ChargeBasis.monthly;
      } else if (svc.isHourlyOnly) {
        restored.selectedBasis ??= ChargeBasis.hourly;
      }
      return restored;
    }

    final result = _ServiceAvailabilityDraft();
    result.selectedDays.addAll(_days);

    // Preserve legacy flat draft hydration when configuring a single service.
    if (_services.length <= 1) {
      final shifts =
          (draft['shifts'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[];
      final days =
          (draft['days'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[];
      if (days.isNotEmpty) {
        result.selectedDays
          ..clear()
          ..addAll(days);
      }
      result.selectedShifts.addAll(shifts);
      _hydrateCustomWindowsIntoDraft(result, svc, draft['timeWindows']);

      result.selectedBasis = ChargeBasis.tryParse(
        draft['salaryPeriod'] ??
            draft['salaryCadence'] ??
            obState.profile?.salaryPeriod,
      );
      final salary = draft['expectedSalary'] ?? obState.profile?.expectedSalary;
      if (salary != null && salary.toString().trim().isNotEmpty) {
        result.salaryText = salary.toString().trim();
        if (result.selectedBasis != null) {
          result.amountsByBasis[result.selectedBasis!] = result.salaryText;
        }
      }
    }

    if (svc.isLiveIn && result.selectedShifts.isEmpty) {
      result.selectedShifts.add('Full-day / On-premise');
    }
    if (svc.isLiveIn) {
      result.selectedBasis ??= ChargeBasis.monthly;
    } else if (svc.isHourlyOnly) {
      result.selectedBasis ??= ChargeBasis.hourly;
    }
    return result;
  }

  void _hydrateCustomWindowsIntoDraft(
    _ServiceAvailabilityDraft target,
    _ServiceSlot svc,
    dynamic rawWindows,
  ) {
    if (rawWindows is! List) return;
    final activeShifts = _shiftsForService(svc);
    final activeKeys = activeShifts.map((s) => s.timeKey).toSet();
    for (final entry in rawWindows) {
      if (entry is! Map) continue;
      final start = entry['start']?.toString().trim() ?? '';
      final end = entry['end']?.toString().trim() ?? '';
      if (CategoryEngagementConfig.validateTimeRange(start, end) != null) {
        continue;
      }
      final key = '$start-$end';
      if (!activeKeys.contains(key)) {
        final alreadyAdded = target.customTimeWindows.any(
          (w) => '${w['start']}-${w['end']}' == key,
        );
        if (!alreadyAdded) {
          target.customTimeWindows.add({'start': start, 'end': end});
        }
      } else {
        final matching = activeShifts.where((s) => s.timeKey == key).first;
        target.selectedShifts.add(matching.label);
      }
    }
  }

  String _rateKeyForService(_ServiceSlot svc) {
    if (svc.engagements.isEmpty) return '__default__';
    final sorted = svc.engagements.toList()..sort();
    return sorted.first;
  }

  _EngagementRateDraft _rateDraftFor(
    _ServiceSlot svc,
    _ServiceAvailabilityDraft svcDraft,
  ) {
    final key = _rateKeyForService(svc);
    return _rateDrafts.putIfAbsent(key, () {
      final obState = ref.read(onboardingStateProvider);
      final ratesDraft = obState.draftData['ratesByEngagement'];
      if (ratesDraft is Map && ratesDraft[key] is Map) {
        final restored = _EngagementRateDraft.fromJson(
          Map<String, dynamic>.from(ratesDraft[key] as Map),
        );
        if (svc.isLiveIn) {
          restored.selectedBasis ??= ChargeBasis.monthly;
        } else if (svc.isHourlyOnly) {
          restored.selectedBasis ??= ChargeBasis.hourly;
        }
        return restored;
      }
      final copied = _EngagementRateDraft(
        selectedBasis: svcDraft.selectedBasis,
        amountsByBasis: Map<ChargeBasis, String>.from(svcDraft.amountsByBasis),
        salaryText: svcDraft.salaryText,
      );
      if (svc.isLiveIn) {
        copied.selectedBasis ??= ChargeBasis.monthly;
      } else if (svc.isHourlyOnly) {
        copied.selectedBasis ??= ChargeBasis.hourly;
      }
      return copied;
    });
  }

  _EngagementRateDraft get _activeRateDraft =>
      _rateDraftFor(_activeService, _activeDraft);

  void _syncServices(
    OnboardingWizardState obState, {
    bool callSetState = false,
  }) {
    final resolved = _resolveServices(obState);
    void applySync() {
      _services = resolved;
      final validKeys = resolved.map((s) => s.key).toSet();
      _serviceDrafts.removeWhere((key, _) => !validKeys.contains(key));
      for (final svc in resolved) {
        final svcDraft = _serviceDrafts.putIfAbsent(
          svc.key,
          () => _createInitialDraftForService(svc, obState),
        );
        _rateDraftFor(svc, svcDraft);
      }
      if (!validKeys.contains(_activeServiceKey)) {
        _activeServiceKey = resolved.first.key;
        _salaryController.text = _activeRateDraft.salaryText;
      } else if (!callSetState) {
        _salaryController.text = _activeRateDraft.salaryText;
      }
    }

    if (callSetState && mounted) {
      setState(applySync);
    } else {
      applySync();
    }
  }

  Future<void> _loadCategoryNames() async {
    try {
      final cats = await ref
          .read(onboardingRepositoryProvider)
          .getServiceCategories();
      if (!mounted || cats.isEmpty) return;
      _backendCategories = cats;
      _syncServices(ref.read(onboardingStateProvider), callSetState: true);
    } catch (_) {
      // Leave role resolution graceful if category lookup is unavailable.
    }
  }

  List<AvailabilityTimeSlot> _shiftsForService(_ServiceSlot svc) =>
      CategoryEngagementConfig.recommendedTimeSlotsForRoles(
        svc.displayName.isEmpty ? const [] : [svc.displayName],
        roleCategoryIds: svc.categoryId != null ? [svc.categoryId!] : const [],
        categories: _backendCategories,
      );

  static IconData _iconForSlot(AvailabilityTimeSlot slot) {
    final lower = slot.label.toLowerCase();
    if (lower.contains('evening') ||
        lower.contains('night') ||
        lower.contains('dinner') ||
        lower.contains('late')) {
      return Icons.nights_stay_outlined;
    }
    if (lower.contains('afternoon') || lower.contains('midday')) {
      return Icons.wb_sunny_outlined;
    }
    if (lower.contains('flexible') ||
        lower.contains('full') ||
        lower.contains('extended')) {
      return Icons.autorenew_rounded;
    }
    return Icons.wb_twilight_rounded;
  }

  void _switchToService(String targetKey) {
    if (targetKey == _activeServiceKey) return;
    _persistSalaryControllerToActiveDraft();
    setState(() {
      _activeServiceKey = targetKey;
      final nextRateDraft = _activeRateDraft;
      _salaryController.text = nextRateDraft.salaryText;
      _salaryController.selection = TextSelection.collapsed(
        offset: _salaryController.text.length,
      );
      _shiftsError = null;
      _daysError = null;
      _cadenceError = null;
      _salaryError = null;
      _customTimeError = null;
      _showCustomSlotPicker = false;
    });
  }

  void _persistSalaryControllerToActiveDraft() {
    final svcDraft = _activeDraft;
    final rateDraft = _activeRateDraft;
    final trimmed = _salaryController.text.trim();
    rateDraft.salaryText = trimmed;
    svcDraft.salaryText = trimmed;
    if (rateDraft.selectedBasis != null) {
      rateDraft.amountsByBasis[rateDraft.selectedBasis!] = trimmed;
      svcDraft.selectedBasis = rateDraft.selectedBasis;
      svcDraft.amountsByBasis[rateDraft.selectedBasis!] = trimmed;
    }
  }

  void _selectBasis(ChargeBasis newBasis) {
    final svcDraft = _activeDraft;
    final rateDraft = _activeRateDraft;
    final previousBasis = rateDraft.selectedBasis;
    if (previousBasis == newBasis) {
      if (_cadenceError != null) {
        setState(() => _cadenceError = null);
      }
      return;
    }

    setState(() {
      if (previousBasis != null) {
        rateDraft.amountsByBasis[previousBasis] = _salaryController.text.trim();
        final restored = rateDraft.amountsByBasis[newBasis] ?? '';
        _salaryController.text = restored;
        rateDraft.salaryText = restored;
        svcDraft.salaryText = restored;
        _salaryController.selection = TextSelection.collapsed(
          offset: _salaryController.text.length,
        );
      }
      rateDraft.selectedBasis = newBasis;
      svcDraft.selectedBasis = newBasis;
      _cadenceError = null;
      _salaryError = null;
    });
    ref.read(onboardingStateProvider.notifier).clearFieldError('salaryPeriod');
    ref
        .read(onboardingStateProvider.notifier)
        .clearFieldError('expectedSalary');
  }

  List<Map<String, dynamic>> _windowsForService(
    _ServiceSlot svc,
    _ServiceAvailabilityDraft draft,
  ) {
    final activeShifts = _shiftsForService(svc);
    final daysList = draft.selectedDays.toList(growable: false);
    final windows = <Map<String, dynamic>>[];
    final seen = <String>{};

    if (svc.isLiveIn &&
        draft.selectedShifts.contains('Full-day / On-premise')) {
      seen.add('06:00-22:00');
      windows.add({'start': '06:00', 'end': '22:00', 'days': daysList});
    }

    for (final label in draft.selectedShifts) {
      final matches = activeShifts.where((s) => s.label == label);
      if (matches.isEmpty) continue;
      final shift = matches.first;
      if (seen.add(shift.timeKey)) {
        windows.add({'start': shift.start, 'end': shift.end, 'days': daysList});
      }
    }

    for (final custom in draft.customTimeWindows) {
      final start = custom['start']!;
      final end = custom['end']!;
      final key = '$start-$end';
      if (seen.add(key)) {
        windows.add({'start': start, 'end': end, 'days': daysList});
      }
    }
    return windows;
  }

  bool _isServiceValid(_ServiceSlot svc, _ServiceAvailabilityDraft draft) {
    final rateDraft = _rateDraftFor(svc, draft);
    if (!svc.isLiveIn &&
        draft.selectedShifts.isEmpty &&
        draft.customTimeWindows.isEmpty) {
      return false;
    }
    final overlapErr = CategoryEngagementConfig.validateNonOverlappingWindows(
      _windowsForService(svc, draft),
    );
    if (overlapErr != null) return false;
    if (draft.selectedDays.isEmpty) return false;
    if (rateDraft.selectedBasis == null) return false;
    if (ChargeBasis.validateAmount(
          basis: rateDraft.selectedBasis,
          rawAmount: rateDraft.salaryText,
        ) !=
        null) {
      return false;
    }
    return true;
  }

  bool _validateService(_ServiceSlot svc, _ServiceAvailabilityDraft draft) {
    final rateDraft = _rateDraftFor(svc, draft);
    if (!svc.isLiveIn &&
        draft.selectedShifts.isEmpty &&
        draft.customTimeWindows.isEmpty) {
      _shiftsError = 'Please select at least one shift or add custom hours';
    } else {
      _shiftsError = CategoryEngagementConfig.validateNonOverlappingWindows(
        _windowsForService(svc, draft),
      );
    }

    if (draft.selectedDays.isEmpty) {
      _daysError = 'Please select at least one working day';
    } else {
      _daysError = null;
    }

    if (rateDraft.selectedBasis == null) {
      _cadenceError = 'Please select Daily, Hourly, or Monthly basis';
    } else {
      _cadenceError = null;
    }

    _salaryError = ChargeBasis.validateAmount(
      basis: rateDraft.selectedBasis,
      rawAmount: rateDraft.salaryText,
    );

    return _shiftsError == null &&
        _daysError == null &&
        _cadenceError == null &&
        _salaryError == null;
  }

  bool _validateAllServices() {
    _persistSalaryControllerToActiveDraft();

    // Validate the currently visible service first; then every remaining service.
    final ordered = <_ServiceSlot>[
      _activeService,
      ..._services.where((s) => s.key != _activeService.key),
    ];

    for (final svc in ordered) {
      final draft = _serviceDrafts.putIfAbsent(
        svc.key,
        () => _createInitialDraftForService(
          svc,
          ref.read(onboardingStateProvider),
        ),
      );
      if (!_validateService(svc, draft)) {
        _activeServiceKey = svc.key;
        final failingRate = _rateDraftFor(svc, draft);
        _salaryController.text = failingRate.salaryText;
        _salaryController.selection = TextSelection.collapsed(
          offset: _salaryController.text.length,
        );
        return false;
      }
    }
    return true;
  }

  void _scrollToFirstError() {
    GlobalKey? target;
    if (_shiftsError != null) {
      target = _shiftsKey;
    } else if (_daysError != null) {
      target = _daysKey;
    } else if (_cadenceError != null || _salaryError != null) {
      target = _salaryKey;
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
      if (key.contains('shift') || key.contains('window')) {
        _shiftsError = msg.toLowerCase().contains('overlap')
            ? CategoryEngagementConfig.overlappingTimeWindowsMessage
            : msg;
      } else if (key.contains('day')) {
        _daysError = msg;
      } else if (key.contains('period') ||
          key.contains('basis') ||
          key.contains('cadence')) {
        _cadenceError = msg;
      } else if (key.contains('salary') || key.contains('payout')) {
        _salaryError = msg;
      }
    }
  }

  void _addCustomTimeWindow() {
    final err = CategoryEngagementConfig.validateTimeRange(
      _customStart,
      _customEnd,
    );
    if (err != null) {
      setState(() => _customTimeError = err);
      return;
    }

    final svc = _activeService;
    final draft = _activeDraft;
    final existingWindows = _windowsForService(svc, draft);
    final key = '$_customStart-$_customEnd';
    final alreadyExists = draft.customTimeWindows.any(
      (w) => '${w['start']}-${w['end']}' == key,
    );
    if (!alreadyExists) {
      final overlapErr = CategoryEngagementConfig.validateNonOverlappingWindows(
        existingWindows,
        candidateStart: _customStart,
        candidateEnd: _customEnd,
      );
      if (overlapErr != null) {
        setState(() => _customTimeError = overlapErr);
        return;
      }
    }

    setState(() {
      if (!alreadyExists) {
        draft.customTimeWindows.add({'start': _customStart, 'end': _customEnd});
      }
      _customTimeError = null;
      _shiftsError = null;
      _showCustomSlotPicker = false;
    });
    ref.read(onboardingStateProvider.notifier).clearFieldError('shifts');
  }

  List<Map<String, dynamic>> _buildCombinedTimeWindows() {
    final windows = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final svc in _services) {
      final draft = _serviceDrafts[svc.key];
      if (draft == null) continue;
      for (final w in _windowsForService(svc, draft)) {
        final key = '${w['start']}-${w['end']}';
        if (seen.add(key)) {
          windows.add(w);
        }
      }
    }
    return windows;
  }

  Future<void> _continue() async {
    if (_saving) return;
    if (!_validateAllServices()) {
      setState(() {});
      _scrollToFirstError();
      return;
    }

    final primaryRateDraft = _activeRateDraft;
    final selectedBasis = primaryRateDraft.selectedBasis!;
    final validatedAmount = ChargeBasis.parsePositiveRupeeAmount(
      primaryRateDraft.salaryText,
    )!;

    setState(() => _saving = true);

    final serializedByService = <String, dynamic>{
      for (final svc in _services)
        if (_serviceDrafts[svc.key] != null)
          svc.key: _serviceDrafts[svc.key]!.toJson(
            windows: _windowsForService(svc, _serviceDrafts[svc.key]!),
            rateDraft: _rateDraftFor(svc, _serviceDrafts[svc.key]!),
          ),
    };
    final serializedRates = <String, dynamic>{
      for (final entry in _rateDrafts.entries)
        if (entry.value.toJson().isNotEmpty) entry.key: entry.value.toJson(),
    };

    final combinedShifts = <String>{};
    final combinedDays = <String>{};
    for (final svc in _services) {
      final d = _serviceDrafts[svc.key];
      if (d == null) continue;
      combinedShifts.addAll(d.selectedShifts);
      combinedShifts.addAll(
        d.customTimeWindows.map((w) => '${w['start']} - ${w['end']}'),
      );
      combinedDays.addAll(d.selectedDays);
    }

    final ok = await ref
        .read(onboardingStateProvider.notifier)
        .saveAvailability(
          shifts: combinedShifts.toList(growable: false),
          days: combinedDays.toList(growable: false),
          salaryCadence: selectedBasis.apiValue,
          expectedSalary: validatedAmount,
          timeWindows: _buildCombinedTimeWindows(),
          availabilityByService: serializedByService,
          ratesByEngagement: serializedRates,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pushNamed(RouteNames.kycUpload);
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
            error ?? 'Could not save your availability. Please retry.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<OnboardingWizardState>(onboardingStateProvider, (prev, next) {
      final nextServices = _resolveServices(next);
      final prevKeys = _services.map((s) => s.key).toList();
      final nextKeys = nextServices.map((s) => s.key).toList();
      if (prevKeys.length != nextKeys.length ||
          !List.generate(
            prevKeys.length,
            (i) => prevKeys[i] == nextKeys[i],
          ).every((e) => e)) {
        _syncServices(next, callSetState: true);
      }
    });

    final svc = _activeService;
    final draft = _activeDraft;
    final rateDraft = _activeRateDraft;
    final activeShifts = _shiftsForService(svc);
    final activeIndex = _services.indexWhere((s) => s.key == svc.key);
    final safeIndex = activeIndex < 0 ? 0 : activeIndex;
    final isMultiService = _services.length > 1;
    final remainingServices = _services
        .where(
          (s) =>
              _serviceDrafts[s.key] == null ||
              !_isServiceValid(s, _serviceDrafts[s.key]!),
        )
        .map((s) => s.displayName)
        .toList(growable: false);
    final dayNames = draft.selectedDays.isEmpty
        ? 'No days selected'
        : draft.selectedDays.join(', ');

    final engagementLabels = svc.engagements
        .map(CategoryEngagementConfig.labelForEngagement)
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    return OnboardingShell(
      stepId: 'availability',
      onBack: () {
        _persistSalaryControllerToActiveDraft();
        final serializedByService = <String, dynamic>{
          for (final item in _services)
            if (_serviceDrafts[item.key] != null)
              item.key: _serviceDrafts[item.key]!.toJson(
                windows: _windowsForService(item, _serviceDrafts[item.key]!),
                rateDraft: _rateDraftFor(item, _serviceDrafts[item.key]!),
              ),
        };
        final serializedRates = <String, dynamic>{
          for (final entry in _rateDrafts.entries)
            if (entry.value.toJson().isNotEmpty)
              entry.key: entry.value.toJson(),
        };
        ref.read(onboardingStateProvider.notifier).saveStepDraft({
          if (serializedByService.isNotEmpty)
            'availabilityByService': serializedByService,
          if (serializedRates.isNotEmpty) 'ratesByEngagement': serializedRates,
        });
        Navigator.of(context).pushReplacementNamed(RouteNames.workPreferences);
      },
      title: 'Availability & expected pay',
      subtitle:
          'Set realistic hours and a fair payout so the right jobs reach you.',
      footer: SnPrimaryButton(
        label: 'Continue',
        isLoading: _saving,
        enabled: !_saving,
        onPressed: _continue,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMultiService) ...[
            Container(
              key: const Key('availabilityStepIndicator'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryBgTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Service ${safeIndex + 1} of ${_services.length}: ${svc.displayName}',
                          style: const TextStyle(
                            fontFamily: AppTheme.sans,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      Text(
                        '${_services.length - remainingServices.length}/${_services.length} set',
                        style: TextStyle(
                          fontFamily: AppTheme.sans,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: remainingServices.isEmpty
                              ? AppColors.success
                              : AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  if (engagementLabels.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Engagement: ${engagementLabels.join(', ')}',
                      style: const TextStyle(
                        fontFamily: AppTheme.sans,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    remainingServices.isEmpty
                        ? 'All services configured.'
                        : 'Remaining (${remainingServices.length}): ${remainingServices.join(', ')}',
                    style: const TextStyle(
                      fontFamily: AppTheme.sans,
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _services.map((item) {
                      final isSelected = item.key == svc.key;
                      final itemDraft = _serviceDrafts[item.key];
                      final isConfigured =
                          itemDraft != null && _isServiceValid(item, itemDraft);
                      final label = isConfigured
                          ? '${item.displayName} (Done)'
                          : item.displayName;
                      return ChoiceChip(
                        key: ValueKey('availabilityServiceChip_${item.key}'),
                        label: Text(
                          label,
                          style: TextStyle(
                            fontFamily: AppTheme.sans,
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected ? Colors.white : AppColors.navy,
                          ),
                        ),
                        selected: isSelected,
                        showCheckmark: true,
                        checkmarkColor: Colors.white,
                        selectedColor: AppColors.primaryLight,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primaryLight
                              : AppColors.lineStrong,
                        ),
                        onSelected: (selected) {
                          if (selected) _switchToService(item.key);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
          KeyedSubtree(
            key: _shiftsKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: SnSectionLabel('Preferred shifts')),
                    if (svc.displayName.isNotEmpty)
                      Flexible(
                        child: Text(
                          'For: ${svc.displayName}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.sans,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (svc.isLiveIn) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBgTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primaryLight),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.home_work_outlined,
                          color: AppColors.primaryDark,
                          size: 24,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Live-in Arrangement (On-premise Stay)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Full-time residential stay arrangement with designated daily rest periods and weekly offs.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textBody,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final useSingleColumn = constraints.maxWidth < 280;
                      Widget cardFor(int index) {
                        final shift = activeShifts[index];
                        final selected = draft.selectedShifts.contains(
                          shift.label,
                        );
                        return SnSelectionCard(
                          label: shift.label,
                          subtitle: '${shift.start} - ${shift.end}',
                          icon: _iconForSlot(shift),
                          selected: selected,
                          onTap: () {
                            setState(() {
                              if (selected) {
                                draft.selectedShifts.remove(shift.label);
                              } else {
                                final overlapErr =
                                    CategoryEngagementConfig.validateNonOverlappingWindows(
                                      _windowsForService(svc, draft),
                                      candidateStart: shift.start,
                                      candidateEnd: shift.end,
                                    );
                                if (overlapErr != null) {
                                  _shiftsError = overlapErr;
                                  return;
                                }
                                draft.selectedShifts.add(shift.label);
                              }
                              _shiftsError =
                                  (draft.selectedShifts.isNotEmpty ||
                                      draft.customTimeWindows.isNotEmpty)
                                  ? CategoryEngagementConfig.validateNonOverlappingWindows(
                                      _windowsForService(svc, draft),
                                    )
                                  : null;
                            });
                            ref
                                .read(onboardingStateProvider.notifier)
                                .clearFieldError('shifts');
                          },
                        );
                      }

                      if (useSingleColumn) {
                        return Column(
                          children: [
                            for (var i = 0; i < activeShifts.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              cardFor(i),
                            ],
                          ],
                        );
                      }

                      return Column(
                        children: [
                          for (var i = 0; i < activeShifts.length; i += 2) ...[
                            if (i > 0) const SizedBox(height: 10),
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: cardFor(i)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: i + 1 < activeShifts.length
                                        ? cardFor(i + 1)
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  if (draft.customTimeWindows.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: draft.customTimeWindows.map((w) {
                        final start = w['start']!;
                        final end = w['end']!;
                        return InputChip(
                          key: Key('onboardingCustomSlot_${start}_$end'),
                          label: Text('Custom ($start - $end)'),
                          selected: true,
                          selectedColor: AppColors.primaryLight,
                          showCheckmark: false,
                          onDeleted: () {
                            setState(() {
                              draft.customTimeWindows.removeWhere(
                                (item) =>
                                    item['start'] == start &&
                                    item['end'] == end,
                              );
                              _shiftsError =
                                  CategoryEngagementConfig.validateNonOverlappingWindows(
                                    _windowsForService(svc, draft),
                                  );
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('onboardingAddCustomTimeButton'),
                      onPressed: () {
                        setState(() {
                          _showCustomSlotPicker = !_showCustomSlotPicker;
                          _customTimeError = null;
                        });
                      },
                      icon: Icon(
                        _showCustomSlotPicker
                            ? Icons.close_rounded
                            : Icons.add_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _showCustomSlotPicker
                            ? 'Hide Custom Time Picker'
                            : 'Add Custom Hours',
                      ),
                    ),
                  ),
                  if (_showCustomSlotPicker)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: const Key('onboardingCustomStart'),
                                  initialValue: _customStart,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Start',
                                    isDense: true,
                                  ),
                                  items: CategoryEngagementConfig
                                      .timePickerOptions
                                      .where((t) => t != '24:00')
                                      .map(
                                        (t) => DropdownMenuItem(
                                          value: t,
                                          child: Text(t),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val == null) return;
                                    setState(() {
                                      _customStart = val;
                                      _customTimeError = null;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: const Key('onboardingCustomEnd'),
                                  initialValue: _customEnd,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'End',
                                    isDense: true,
                                  ),
                                  items: CategoryEngagementConfig
                                      .timePickerOptions
                                      .where((t) => t != '00:00')
                                      .map(
                                        (t) => DropdownMenuItem(
                                          value: t,
                                          child: Text(t),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val == null) return;
                                    setState(() {
                                      _customEnd = val;
                                      _customTimeError = null;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (_customTimeError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _customTimeError!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          OutlinedButton(
                            key: const Key('onboardingConfirmCustomTimeButton'),
                            onPressed: _addCustomTimeWindow,
                            child: const Text('Add Slot'),
                          ),
                        ],
                      ),
                    ),
                ],
                if (_shiftsError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _shiftsError!,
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
          const SizedBox(height: 20),
          KeyedSubtree(
            key: _daysKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SnSectionLabel('Working days'),
                const SizedBox(height: 4),
                Text(
                  dayNames,
                  style: const TextStyle(
                    fontFamily: AppTheme.sans,
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: _days.map((day) {
                    final selected = draft.selectedDays.contains(day);
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: day == _days.last ? 0 : 6,
                        ),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              if (selected) {
                                draft.selectedDays.remove(day);
                              } else {
                                draft.selectedDays.add(day);
                              }
                              if (draft.selectedDays.isNotEmpty) {
                                _daysError = null;
                              }
                            });
                            ref
                                .read(onboardingStateProvider.notifier)
                                .clearFieldError('days');
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            constraints: const BoxConstraints(minHeight: 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 8,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected ? AppColors.navy : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppColors.navy
                                    : AppColors.borderLight,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                day,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontFamily: AppTheme.sans,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.navy,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (_daysError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _daysError!,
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
          const SizedBox(height: 20),
          KeyedSubtree(
            key: _salaryKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SnSectionLabel('Fixing charge basis & amount'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ChargeBasis.workerSelectable
                      .map(
                        (basis) => SnChip(
                          label: basis.label,
                          selected: rateDraft.selectedBasis == basis,
                          onTap: () => _selectBasis(basis),
                        ),
                      )
                      .toList(),
                ),
                if (_cadenceError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _cadenceError!,
                      style: const TextStyle(
                        fontFamily: AppTheme.sans,
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _salaryController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (value) {
                    final trimmed = value.trim();
                    rateDraft.salaryText = trimmed;
                    draft.salaryText = trimmed;
                    final activeBasis = rateDraft.selectedBasis;
                    if (activeBasis != null) {
                      rateDraft.amountsByBasis[activeBasis] = trimmed;
                      draft.amountsByBasis[activeBasis] = trimmed;
                    }
                    if (_salaryError != null) {
                      setState(() => _salaryError = null);
                      ref
                          .read(onboardingStateProvider.notifier)
                          .clearFieldError('expectedSalary');
                    } else {
                      setState(() {});
                    }
                  },
                  decoration: InputDecoration(
                    hintText:
                        rateDraft.selectedBasis?.exampleHint ??
                        'Select basis & enter ₹',
                    prefixText: '₹ ',
                    suffixText: rateDraft.selectedBasis?.shortUnit,
                    errorText: _salaryError,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter your expected rate for the selected billing basis.',
                  style: TextStyle(
                    fontFamily: AppTheme.sans,
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (isMultiService) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (safeIndex > 0)
                  Flexible(
                    child: TextButton.icon(
                      key: const Key('availabilityPrevServiceButton'),
                      onPressed: () =>
                          _switchToService(_services[safeIndex - 1].key),
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text(
                        'Previous Service',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                if (safeIndex < _services.length - 1)
                  Flexible(
                    child: TextButton.icon(
                      key: const Key('availabilityNextServiceButton'),
                      onPressed: () {
                        _persistSalaryControllerToActiveDraft();
                        if (!_validateService(svc, draft)) {
                          setState(() {});
                          _scrollToFirstError();
                          return;
                        }
                        _switchToService(_services[safeIndex + 1].key);
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: Text(
                        'Next: ${_services[safeIndex + 1].displayName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.infoTint,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 20,
                  color: AppColors.navy,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'You can update your availability and payout any time from your profile.',
                    style: TextStyle(
                      fontFamily: AppTheme.sans,
                      fontSize: 12.5,
                      color: AppColors.textBody,
                      height: 1.4,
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
