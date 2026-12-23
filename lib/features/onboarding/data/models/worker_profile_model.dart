import 'package:sevanest_worker_app/core/constants/category_engagement_config.dart';
import 'package:sevanest_worker_app/core/utils/charge_basis.dart';

class WorkerProfileModel {
  const WorkerProfileModel({
    required this.name,
    this.id,
    this.mobile,
    this.dateOfBirth,
    this.gender,
    this.onboardingStatus,
    this.experienceMonths,
    this.expectedSalary,
    this.salaryPeriod,
    this.languages = const [],
    this.address,
    this.emergencyContact,
    this.previousEmployer,
    this.missingForSubmission = const [],
    this.categoryIds = const [],
    this.categoryNames = const [],
    this.categoryExperienceMonths = const {},
    this.categoryPreferences = const [],
    this.criminalDeclaration,
    this.applicationReference,
    this.status,
    this.createdAt,
    this.hasProfilePhoto = false,
  });

  final String? id;
  final String name;
  final String? mobile;
  final String? dateOfBirth; // Format: YYYY-MM-DD
  final String? gender; // 'MALE', 'FEMALE', 'OTHER', 'PREFER_NOT_TO_SAY'
  final String? onboardingStatus; // 'DRAFT', 'SUBMITTED'
  final int? experienceMonths;
  final dynamic expectedSalary;
  final String? salaryPeriod;
  final List<String> languages;
  final WorkerAddressModel? address;
  final EmergencyContactModel? emergencyContact;
  final PreviousEmployerModel? previousEmployer;
  final List<String> missingForSubmission;
  final List<String> categoryIds;
  final List<String> categoryNames;
  final Map<String, int> categoryExperienceMonths;
  final List<CategoryEngagementPreference> categoryPreferences;
  final CriminalDeclarationModel? criminalDeclaration;
  final String? applicationReference;
  final String? status;
  final String? createdAt;
  final bool hasProfilePhoto;

  bool get hasBackendCategoryPreferences => categoryPreferences.isNotEmpty;

  ChargeBasis? get chargeBasis => ChargeBasis.tryParse(salaryPeriod);

  factory WorkerProfileModel.fromJson(Map<String, dynamic> rawJson) {
    final json = (rawJson['data'] is Map<String, dynamic>)
        ? rawJson['data'] as Map<String, dynamic>
        : rawJson;
    final parsedCategoryIds = <String>[];
    final parsedCategoryNames = <String>[];
    final parsedCategoryExpMonths = <String, int>{};

    final rawCategories = json['categories'];
    if (rawCategories is List) {
      for (final item in rawCategories) {
        if (item is Map) {
          final id = (item['id'] ?? item['categoryId'] ?? '').toString().trim();
          final name = (item['name'] ?? item['label'] ?? '').toString().trim();
          final rawExp = item['experienceMonths'];
          final expMonths = rawExp is num
              ? rawExp.toInt()
              : int.tryParse(rawExp?.toString() ?? '');
          if (id.isNotEmpty) {
            parsedCategoryIds.add(id);
            if (expMonths != null && expMonths >= 0) {
              parsedCategoryExpMonths[id] = expMonths;
            }
          }
          if (name.isNotEmpty) {
            parsedCategoryNames.add(name);
            if (expMonths != null && expMonths >= 0 && id.isEmpty) {
              parsedCategoryExpMonths[name] = expMonths;
            }
          }
        } else if (item != null && item.toString().trim().isNotEmpty) {
          parsedCategoryIds.add(item.toString().trim());
        }
      }
    }
    if (parsedCategoryIds.isEmpty && json['categoryIds'] is List) {
      for (final item in json['categoryIds'] as List) {
        final id = item?.toString().trim() ?? '';
        if (id.isNotEmpty) parsedCategoryIds.add(id);
      }
    }

    return WorkerProfileModel(
      id: json['id']?.toString(),
      name: (json['name'] ?? json['fullName'] ?? json['workerName'] ?? '')
          .toString(),
      mobile: json['mobile']?.toString(),
      dateOfBirth: (json['dateOfBirth'] ?? json['dob'])?.toString(),
      gender: json['gender']?.toString(),
      onboardingStatus: json['onboardingStatus']?.toString(),
      experienceMonths: (json['experienceMonths'] as num?)?.toInt(),
      expectedSalary: json['expectedSalary'],
      salaryPeriod: ChargeBasis.fromJson(json)?.apiValue,
      languages:
          (json['languages'] as List<dynamic>?)
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .toList() ??
          [],
      address: json['address'] is Map
          ? WorkerAddressModel.fromJson(
              Map<String, dynamic>.from(json['address'] as Map),
            )
          : null,
      emergencyContact: json['emergencyContact'] is Map
          ? EmergencyContactModel.fromJson(
              Map<String, dynamic>.from(json['emergencyContact'] as Map),
            )
          : null,
      previousEmployer: json['previousEmployer'] is Map
          ? PreviousEmployerModel.fromJson(
              Map<String, dynamic>.from(json['previousEmployer'] as Map),
            )
          : null,
      missingForSubmission:
          (json['missingForSubmission'] as List<dynamic>?)
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .toList() ??
          [],
      categoryIds: parsedCategoryIds,
      categoryNames: parsedCategoryNames,
      categoryExperienceMonths: Map.unmodifiable(parsedCategoryExpMonths),
      categoryPreferences: CategoryEngagementPreference.parseList(
        json['categoryPreferences'] ??
            json['categoryEngagementPreferences'] ??
            (json['availability'] is Map
                ? (json['availability'] as Map)['categoryPreferences']
                : null),
      ),
      criminalDeclaration: json['criminalDeclaration'] is Map
          ? CriminalDeclarationModel.fromJson(
              Map<String, dynamic>.from(json['criminalDeclaration'] as Map),
            )
          : null,
      applicationReference: json['applicationReference']?.toString(),
      status: json['status']?.toString(),
      createdAt: (json['createdAt'] ?? json['created_at'])?.toString(),
      hasProfilePhoto: (json['hasProfilePhoto'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'name': name,
    if (mobile != null) 'mobile': mobile,
    if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
    if (gender != null) 'gender': gender,
    if (onboardingStatus != null) 'onboardingStatus': onboardingStatus,
    if (experienceMonths != null) 'experienceMonths': experienceMonths,
    if (expectedSalary != null) 'expectedSalary': expectedSalary,
    if (salaryPeriod != null) 'salaryPeriod': salaryPeriod,
    'languages': languages,
    if (address != null) 'address': address!.toJson(),
    if (emergencyContact != null)
      'emergencyContact': emergencyContact!.toJson(),
    if (previousEmployer != null)
      'previousEmployer': previousEmployer!.toJson(),
    if (criminalDeclaration != null)
      'criminalDeclaration': criminalDeclaration!.toJson(),
    if (missingForSubmission.isNotEmpty)
      'missingForSubmission': missingForSubmission,
    if (categoryIds.isNotEmpty) 'categoryIds': categoryIds,
    if (categoryNames.isNotEmpty) 'categoryNames': categoryNames,
    if (categoryExperienceMonths.isNotEmpty)
      'categoryExperienceMonths': categoryExperienceMonths,
    if (categoryPreferences.isNotEmpty)
      'categoryPreferences': CategoryEngagementPreference.serializeList(
        categoryPreferences,
      ),
    if (applicationReference != null)
      'applicationReference': applicationReference,
    if (status != null) 'status': status,
    if (createdAt != null) 'createdAt': createdAt,
  };

  WorkerProfileModel copyWith({
    String? id,
    String? name,
    String? mobile,
    String? dateOfBirth,
    String? gender,
    String? onboardingStatus,
    int? experienceMonths,
    dynamic expectedSalary,
    String? salaryPeriod,
    List<String>? languages,
    WorkerAddressModel? address,
    EmergencyContactModel? emergencyContact,
    PreviousEmployerModel? previousEmployer,
    List<String>? missingForSubmission,
    List<String>? categoryIds,
    List<String>? categoryNames,
    Map<String, int>? categoryExperienceMonths,
    List<CategoryEngagementPreference>? categoryPreferences,
    CriminalDeclarationModel? criminalDeclaration,
    String? applicationReference,
    String? status,
    String? createdAt,
    bool? hasProfilePhoto,
  }) {
    return WorkerProfileModel(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      onboardingStatus: onboardingStatus ?? this.onboardingStatus,
      experienceMonths: experienceMonths ?? this.experienceMonths,
      expectedSalary: expectedSalary ?? this.expectedSalary,
      salaryPeriod: salaryPeriod ?? this.salaryPeriod,
      languages: languages ?? this.languages,
      address: address ?? this.address,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      previousEmployer: previousEmployer ?? this.previousEmployer,
      missingForSubmission: missingForSubmission ?? this.missingForSubmission,
      categoryIds: categoryIds ?? this.categoryIds,
      categoryNames: categoryNames ?? this.categoryNames,
      categoryExperienceMonths:
          categoryExperienceMonths ?? this.categoryExperienceMonths,
      categoryPreferences: categoryPreferences ?? this.categoryPreferences,
      criminalDeclaration: criminalDeclaration ?? this.criminalDeclaration,
      applicationReference: applicationReference ?? this.applicationReference,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      hasProfilePhoto: hasProfilePhoto ?? this.hasProfilePhoto,
    );
  }
}

class WorkerAddressModel {
  const WorkerAddressModel({
    required this.line,
    required this.area,
    required this.city,
    required this.pincode,
  });

  final String line;
  final String area;
  final String city;
  final String pincode;

  factory WorkerAddressModel.fromJson(Map<String, dynamic> json) {
    return WorkerAddressModel(
      line: (json['line'] ?? json['line1'] ?? '').toString(),
      area: (json['area'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      pincode: (json['pincode'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'line': line,
    'area': area,
    'city': city,
    'pincode': pincode,
  };
}

class EmergencyContactModel {
  const EmergencyContactModel({
    required this.name,
    required this.mobile,
    this.relationship,
  });

  final String name;
  final String mobile;
  final String? relationship;

  factory EmergencyContactModel.fromJson(Map<String, dynamic> json) {
    final rawRelationship = json['relationship']?.toString().trim();
    return EmergencyContactModel(
      name: (json['name'] ?? '') as String,
      mobile: (json['mobile'] ?? '') as String,
      relationship: (rawRelationship != null && rawRelationship.isNotEmpty)
          ? rawRelationship
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'mobile': mobile,
    if (relationship != null && relationship!.trim().isNotEmpty)
      'relationship': relationship!.trim(),
  };
}

class PreviousEmployerModel {
  const PreviousEmployerModel({required this.name, required this.mobile});

  final String name;
  final String mobile;

  factory PreviousEmployerModel.fromJson(Map<String, dynamic> json) {
    return PreviousEmployerModel(
      name: (json['name'] ?? '') as String,
      mobile: (json['mobile'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'mobile': mobile};
}

class CriminalDeclarationModel {
  const CriminalDeclarationModel({
    required this.hasCriminalRecord,
    this.details,
    required this.acceptedAt,
  });

  final bool hasCriminalRecord;
  final String? details;
  final String acceptedAt;

  factory CriminalDeclarationModel.fromJson(Map<String, dynamic> json) {
    return CriminalDeclarationModel(
      hasCriminalRecord: (json['hasCriminalRecord'] as bool?) ?? false,
      details: json['details'] as String?,
      acceptedAt: (json['acceptedAt'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'hasCriminalRecord': hasCriminalRecord,
    if (details != null) 'details': details,
    'acceptedAt': acceptedAt,
  };
}
