import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/utils/charge_basis.dart';

class WorkProfileModel {
  const WorkProfileModel({
    this.id,
    this.name = '',
    this.categoryIds = const [],
    this.categoryNames = const [],
    this.experienceYears = 0,
    this.languages = const [],
    this.areaIds = const [],
    this.areaNames = const [],
    this.expectedSalary = 0,
    this.salaryPeriod,
    this.timeWindows = const [],
    this.engagementPreference = 'FULL_TIME',
    this.legacyEngagementPreferences = const [],
    this.categoryPreferences = const [],
    this.createdAt,
  });

  final String? id;
  final String name;
  final List<String> categoryIds;
  final List<String> categoryNames;
  final int experienceYears;
  final List<String> languages;
  final List<String> areaIds;
  final List<String> areaNames;
  final int expectedSalary;

  /// Backend-returned charge basis token (`DAY`, `HOUR`, `MONTH`), or `null`
  /// when the backend omits it. Never defaults silently to `MONTH`.
  final String? salaryPeriod;
  final List<Map<String, dynamic>> timeWindows;
  final String engagementPreference;

  /// Legacy multi-value preferences parsed from `engagementPreferences`,
  /// `arrangements`, or `engagementPreference`.
  final List<String> legacyEngagementPreferences;

  /// Backend-returned per-category engagement preferences (`categoryPreferences`).
  final List<CategoryEngagementPreference> categoryPreferences;
  final String? createdAt;

  bool get hasBackendCategoryPreferences => categoryPreferences.isNotEmpty;

  /// Effective unique engagement preference tokens ordered with
  /// per-category `categoryPreferences` taking precedence over legacy values.
  List<String> get effectiveEngagementTypes {
    final seen = <String>{};
    final out = <String>[];
    for (final cat in categoryPreferences) {
      for (final raw in cat.engagementTypes) {
        final norm = raw.trim().toUpperCase();
        if (norm.isNotEmpty && seen.add(norm)) {
          out.add(norm);
        }
      }
    }
    if (out.isNotEmpty) return out;
    for (final raw in legacyEngagementPreferences) {
      final norm = raw.trim().toUpperCase();
      if (norm.isNotEmpty && seen.add(norm)) {
        out.add(norm);
      }
    }
    if (out.isNotEmpty) return out;
    if (engagementPreference.trim().isNotEmpty) {
      return [engagementPreference.trim().toUpperCase()];
    }
    return const [];
  }

  ChargeBasis? get chargeBasis => ChargeBasis.tryParse(salaryPeriod);

  String get formattedExpectedCharge =>
      ChargeBasis.formatAmount(amount: expectedSalary, basis: chargeBasis);

  String get expectedChargeLabel =>
      chargeBasis?.expectedLabel ?? 'Expected Charge';

  WorkProfileModel copyWith({
    String? id,
    String? name,
    List<String>? categoryIds,
    List<String>? categoryNames,
    int? experienceYears,
    List<String>? languages,
    List<String>? areaIds,
    List<String>? areaNames,
    int? expectedSalary,
    String? salaryPeriod,
    List<Map<String, dynamic>>? timeWindows,
    String? engagementPreference,
    List<String>? legacyEngagementPreferences,
    List<CategoryEngagementPreference>? categoryPreferences,
    String? createdAt,
  }) {
    return WorkProfileModel(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryIds: categoryIds ?? this.categoryIds,
      categoryNames: categoryNames ?? this.categoryNames,
      experienceYears: experienceYears ?? this.experienceYears,
      languages: languages ?? this.languages,
      areaIds: areaIds ?? this.areaIds,
      areaNames: areaNames ?? this.areaNames,
      expectedSalary: expectedSalary ?? this.expectedSalary,
      salaryPeriod: salaryPeriod ?? this.salaryPeriod,
      timeWindows: timeWindows ?? this.timeWindows,
      engagementPreference: engagementPreference ?? this.engagementPreference,
      legacyEngagementPreferences:
          legacyEngagementPreferences ?? this.legacyEngagementPreferences,
      categoryPreferences: categoryPreferences ?? this.categoryPreferences,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Merges the payload from `GET /api/v1/workers/me/availability` into this model.
  WorkProfileModel mergeAvailabilityJson(Map<String, dynamic> json) {
    final availability = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final parsedCatPrefs = CategoryEngagementPreference.parseList(
      availability['categoryPreferences'] ??
          availability['categoryEngagementPreferences'],
    );
    final legacyPrefs = CategoryEngagementPreference.extractLegacyEngagements(
      availability,
    );
    final rawAreas =
        availability['areas'] ??
        availability['areaIds'] ??
        availability['serviceAreas'];
    final parsedAreas = _parseAreas(rawAreas);
    final mergedAreaIds = parsedAreas.ids;
    final mergedAreaNames = parsedAreas.names;
    final rawWindows = availability['timeWindows'];
    final mergedWindows = <Map<String, dynamic>>[];
    if (rawWindows is List) {
      for (final w in rawWindows) {
        if (w is Map<String, dynamic>) {
          mergedWindows.add(w);
        } else if (w is Map) {
          mergedWindows.add(Map<String, dynamic>.from(w));
        }
      }
    }
    final catPrimary = parsedCatPrefs.isNotEmpty
        ? parsedCatPrefs.first.primaryEngagement
        : null;
    final primaryEngagement = (catPrimary != null && catPrimary.isNotEmpty)
        ? catPrimary
        : (legacyPrefs.isNotEmpty ? legacyPrefs.first : engagementPreference);

    return copyWith(
      areaIds: mergedAreaIds.isNotEmpty ? mergedAreaIds : areaIds,
      areaNames: mergedAreaNames.isNotEmpty ? mergedAreaNames : areaNames,
      timeWindows: mergedWindows.isNotEmpty ? mergedWindows : timeWindows,
      engagementPreference: primaryEngagement,
      legacyEngagementPreferences: legacyPrefs.isNotEmpty
          ? legacyPrefs
          : legacyEngagementPreferences,
      categoryPreferences: parsedCatPrefs.isNotEmpty
          ? parsedCatPrefs
          : categoryPreferences,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'name': name,
    'categoryIds': categoryIds,
    'categoryNames': categoryNames,
    'experienceYears': experienceYears,
    'languages': languages,
    'areaIds': areaIds,
    'areaNames': areaNames,
    'expectedSalary': expectedSalary,
    if (salaryPeriod != null) 'salaryPeriod': salaryPeriod,
    'timeWindows': timeWindows,
    'engagementPreference': engagementPreference,
    if (legacyEngagementPreferences.isNotEmpty)
      'engagementPreferences': legacyEngagementPreferences,
    if (categoryPreferences.isNotEmpty)
      'categoryPreferences': CategoryEngagementPreference.serializeList(
        categoryPreferences,
      ),
    if (createdAt != null) 'createdAt': createdAt,
  };

  factory WorkProfileModel.fromJson(Map<String, dynamic> json) {
    final exp =
        json['experienceYears'] ??
        ((json['experienceMonths'] is num)
            ? ((json['experienceMonths'] as num) / 12).round()
            : ((json['experience'] is num)
                  ? ((json['experience'] as num) / 12).round()
                  : 0));

    final rawCats = json['categories'] ?? json['categoryIds'] ?? [];
    final categoryIds = <String>[];
    final categoryNames = <String>[];
    if (rawCats is List) {
      for (final c in rawCats) {
        if (c is Map) {
          if (c['id'] != null) categoryIds.add(c['id'].toString());
          if (c['name'] != null) categoryNames.add(c['name'].toString());
        } else if (c != null) {
          categoryIds.add(c.toString());
        }
      }
    }

    final rawAreas =
        json['areas'] ?? json['areaIds'] ?? json['serviceAreas'] ?? [];
    final parsedAreas = _parseAreas(rawAreas);
    final areaIds = parsedAreas.ids;
    final areaNames = parsedAreas.names;

    final rawLangs = json['languages'];
    final languages = <String>[];
    if (rawLangs is List) {
      for (final l in rawLangs) {
        if (l != null) languages.add(l.toString());
      }
    }

    final rawWindows = json['timeWindows'];
    final timeWindows = <Map<String, dynamic>>[];
    if (rawWindows is List) {
      for (final w in rawWindows) {
        if (w is Map<String, dynamic>) {
          timeWindows.add(w);
        } else if (w is Map) {
          timeWindows.add(Map<String, dynamic>.from(w));
        }
      }
    }

    final salary = json['expectedSalary'] is num
        ? (json['expectedSalary'] as num).toInt()
        : (int.tryParse(json['expectedSalary']?.toString() ?? '') ?? 0);

    final nestedAvailability = json['availability'] is Map
        ? Map<String, dynamic>.from(json['availability'] as Map)
        : const <String, dynamic>{};
    final parsedCatPrefs = CategoryEngagementPreference.parseList(
      json['categoryPreferences'] ??
          json['categoryEngagementPreferences'] ??
          nestedAvailability['categoryPreferences'],
    );
    final legacyPrefs = CategoryEngagementPreference.extractLegacyEngagements({
      ...nestedAvailability,
      ...json,
    });
    final catPrimary = parsedCatPrefs.isNotEmpty
        ? parsedCatPrefs.first.primaryEngagement
        : null;
    final effectiveEngagement = (catPrimary != null && catPrimary.isNotEmpty)
        ? catPrimary
        : (legacyPrefs.isNotEmpty ? legacyPrefs.first : 'FULL_TIME');

    return WorkProfileModel(
      id: json['id']?.toString() ?? json['workerId']?.toString(),
      name:
          json['name']?.toString() ??
          json['fullName']?.toString() ??
          json['workerName']?.toString() ??
          '',
      categoryIds: categoryIds,
      categoryNames: categoryNames,
      experienceYears: exp is num
          ? exp.toInt()
          : (int.tryParse(exp.toString()) ?? 0),
      languages: languages,
      areaIds: areaIds,
      areaNames: areaNames,
      expectedSalary: salary,
      salaryPeriod: ChargeBasis.fromJson(json)?.apiValue,
      timeWindows: timeWindows,
      engagementPreference: effectiveEngagement,
      legacyEngagementPreferences: legacyPrefs,
      categoryPreferences: parsedCatPrefs,
      createdAt:
          json['createdAt']?.toString() ??
          json['created_at']?.toString() ??
          json['joinedDate']?.toString(),
    );
  }

  static ({List<String> ids, List<String> names}) _parseAreas(
    dynamic rawAreas,
  ) {
    final ids = <String>[];
    final names = <String>[];
    if (rawAreas is List) {
      for (final a in rawAreas) {
        if (a is Map) {
          final nested = a['area'] is Map ? a['area'] as Map : null;
          final rawId = a['id'] ?? a['areaId'] ?? nested?['id'];
          final rawName =
              a['name'] ?? a['areaName'] ?? a['label'] ?? nested?['name'];
          if (rawId != null && rawId.toString().trim().isNotEmpty) {
            ids.add(rawId.toString().trim());
          }
          if (rawName != null && rawName.toString().trim().isNotEmpty) {
            names.add(rawName.toString().trim());
          }
        } else if (a != null && a.toString().trim().isNotEmpty) {
          ids.add(a.toString().trim());
        }
      }
    }
    return (ids: ids, names: names);
  }
}
