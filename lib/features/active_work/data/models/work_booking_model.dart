import 'package:sevanest_worker_app/core/utils/charge_basis.dart';
import 'package:sevanest_worker_app/core/utils/display_formatters.dart';

class WorkBookingModel {
  final String id;
  final String referenceId;
  final String title;
  final String customerName;
  final String area;
  final String scheduleTime;
  final String dateDescription;
  final int monthlyRetainer;
  final String? budgetPeriod;
  final String
  status; // 'UPCOMING', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'CONFIRMED', 'ACTIVE', etc.
  final bool? isEscrowProtected;
  final String? prepNote;
  final String? customerNote;
  final double distanceKm;
  final String? customerAddress;
  final double? latitude;
  final double? longitude;

  const WorkBookingModel({
    required this.id,
    required this.referenceId,
    required this.title,
    required this.customerName,
    required this.area,
    required this.scheduleTime,
    required this.dateDescription,
    required this.monthlyRetainer,
    required this.status,
    this.budgetPeriod,
    this.isEscrowProtected,
    this.prepNote,
    this.customerNote,
    this.distanceKm = 0.0,
    this.customerAddress,
    this.latitude,
    this.longitude,
  });

  bool get hasKnownEscrowStatus => isEscrowProtected != null;

  String get escrowStatusLabel => isEscrowProtected == null
      ? 'Protection status unavailable'
      : (isEscrowProtected! ? 'Escrow Protected' : 'Not Escrow Protected');

  ChargeBasis? get chargeBasis => ChargeBasis.tryParse(budgetPeriod);

  String get rateShortUnit => chargeBasis?.shortUnit ?? '';

  String get rateLongUnit => chargeBasis?.longUnit ?? 'agreed rate';

  String get rateTitle => chargeBasis?.rateTitle ?? 'Agreed Rate';

  String get formattedRate =>
      ChargeBasis.formatAmount(amount: monthlyRetainer, basis: chargeBasis);

  bool get isUpcoming {
    final s = status.toUpperCase();
    return s == 'UPCOMING' ||
        s == 'CONFIRMED' ||
        s == 'PENDING_PAYMENT' ||
        s == 'INTERVIEW_TRIAL_SCHEDULED' ||
        s == 'INTERVIEW_SET' ||
        s == 'TRIAL_SCHEDULED' ||
        s == 'INTERVIEW_SCHEDULED' ||
        s == 'MATCHED';
  }

  bool get isConfirmedByHousehold {
    final s = status.toUpperCase();
    return s == 'CONFIRMED' || s == 'UPCOMING' || isInProgress;
  }

  bool get isInProgress {
    final s = status.toUpperCase();
    return s == 'IN_PROGRESS' || s == 'ACTIVE' || s == 'WORKING';
  }

  bool get isCompleted {
    final s = status.toUpperCase();
    return s == 'COMPLETED' || s == 'FINISHED';
  }

  bool get isCancelledOrClosed {
    final s = status.toUpperCase();
    return s == 'CANCELLED' || s == 'DECLINED' || s == 'REPLACED';
  }

  String get displayStatusLabel =>
      DisplayFormatters.formatBookingStatus(status, hasWorkerResponded: true);

  factory WorkBookingModel.fromJson(Map<String, dynamic> json) {
    String title = 'Household Service';
    if (json['title'] != null) {
      title = json['title'].toString();
    } else if (json['category'] is Map) {
      title =
          (json['category'] as Map)['name']?.toString() ?? 'Household Service';
    } else if (json['category'] != null) {
      title = json['category'].toString();
    }

    String areaName = 'Hyderabad';
    if (json['area'] is Map) {
      areaName = (json['area'] as Map)['name']?.toString() ?? 'Hyderabad';
    } else if (json['area'] != null) {
      areaName = json['area'].toString();
    }

    int retainer = 0;
    if (json['monthlyRetainer'] is num) {
      retainer = (json['monthlyRetainer'] as num).toInt();
    } else if (json['agreedRate'] is num) {
      retainer = (json['agreedRate'] as num).toInt();
    } else if (json['budgetMinMinor'] is num) {
      retainer = ((json['budgetMinMinor'] as num) / 100).round();
    } else if (json['budgetMaxMinor'] is num) {
      retainer = ((json['budgetMaxMinor'] as num) / 100).round();
    }

    final resolvedBudgetPeriod =
        ChargeBasis.tryParse(
          json['budgetPeriod'] ??
              json['ratePeriod'] ??
              json['chargeBasis'] ??
              json['salaryPeriod'],
        )?.apiValue ??
        (json['monthlyRetainer'] != null ? ChargeBasis.monthly.apiValue : null);

    String scheduleTime = 'Regular Shift';
    if (json['scheduleTime'] != null &&
        json['scheduleTime'].toString().trim().isNotEmpty) {
      scheduleTime = json['scheduleTime'].toString().trim();
    } else {
      final rawStart = json['startTime'] ?? json['availableFrom'];
      final rawEnd = json['endTime'] ?? json['availableTo'];
      final startFormatted = _formatTimeValue(rawStart);
      final endFormatted = _formatTimeValue(rawEnd);
      if (startFormatted.isNotEmpty && endFormatted.isNotEmpty) {
        scheduleTime = '$startFormatted – $endFormatted';
      } else if (startFormatted.isNotEmpty) {
        scheduleTime = startFormatted;
      }
    }

    String dateDesc = 'Active Assignment';
    if (json['dateDescription'] != null &&
        json['dateDescription'].toString().trim().isNotEmpty) {
      dateDesc = json['dateDescription'].toString().trim();
    } else if (json['startDate'] != null &&
        json['startDate'].toString().trim().isNotEmpty) {
      final formattedDate = _formatDateValue(json['startDate']);
      if (formattedDate.isNotEmpty) {
        dateDesc = 'Starts: $formattedDate';
      }
    } else if (json['scheduledAt'] != null &&
        json['scheduledAt'].toString().trim().isNotEmpty) {
      final formattedDate = _formatDateValue(json['scheduledAt']);
      if (formattedDate.isNotEmpty) {
        dateDesc = formattedDate;
      }
    }

    String? customerAddress =
        json['customerAddress']?.toString() ??
        json['address']?.toString() ??
        json['serviceAddress']?.toString() ??
        json['formattedAddress']?.toString();
    if (json['address'] is Map) {
      final addrMap = json['address'] as Map;
      customerAddress =
          addrMap['formattedAddress']?.toString() ??
          addrMap['fullAddress']?.toString() ??
          addrMap['streetAddress']?.toString();
    }

    double? latitude =
        (json['latitude'] as num?)?.toDouble() ??
        (json['lat'] as num?)?.toDouble();
    double? longitude =
        (json['longitude'] as num?)?.toDouble() ??
        (json['lng'] as num?)?.toDouble();
    if (json['address'] is Map && json['address']['coordinates'] is Map) {
      final coords = json['address']['coordinates'] as Map;
      latitude ??= (coords['lat'] as num?)?.toDouble();
      longitude ??= (coords['lng'] as num?)?.toDouble();
    }

    return WorkBookingModel(
      id: json['id'] as String? ?? '',
      referenceId: DisplayFormatters.formatBookingReference(
        json['id']?.toString(),
        backendRef: json['referenceId'] as String?,
      ),
      title: title,
      customerName:
          json['customerName'] as String? ?? 'Household Client (Protected)',
      area: areaName,
      scheduleTime: scheduleTime,
      dateDescription: dateDesc,
      monthlyRetainer: retainer,
      budgetPeriod: resolvedBudgetPeriod,
      status: json['status'] as String? ?? 'UPCOMING',
      isEscrowProtected: json['isEscrowProtected'] as bool?,
      prepNote:
          json['prepNote'] as String? ?? json['requirementNote'] as String?,
      customerNote: json['customerNote'] as String?,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0.0,
      customerAddress: customerAddress,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'referenceId': referenceId,
      'title': title,
      'customerName': customerName,
      'area': area,
      'scheduleTime': scheduleTime,
      'dateDescription': dateDescription,
      'monthlyRetainer': monthlyRetainer,
      if (budgetPeriod != null) 'budgetPeriod': budgetPeriod,
      'status': status,
      if (isEscrowProtected != null) 'isEscrowProtected': isEscrowProtected,
      'prepNote': prepNote,
      'customerNote': customerNote,
      'distanceKm': distanceKm,
      'customerAddress': customerAddress,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static final RegExp _isoDateTimePattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}[T\s]\d{2}:\d{2}',
  );

  static final RegExp _isoDateOnlyPattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})$',
  );

  static String _formatTimeValue(dynamic raw) {
    if (raw == null) return '';
    final text = raw.toString().trim();
    if (text.isEmpty) return '';
    if (_isoDateTimePattern.hasMatch(text)) {
      final parsed = DateTime.tryParse(text);
      if (parsed != null) {
        final local = parsed.toLocal();
        final hour = local.hour > 12
            ? local.hour - 12
            : (local.hour == 0 ? 12 : local.hour);
        final minute = local.minute.toString().padLeft(2, '0');
        final ampm = local.hour >= 12 ? 'PM' : 'AM';
        return '$hour:$minute $ampm';
      }
    }
    return text;
  }

  static String _formatDateValue(dynamic raw) {
    if (raw == null) return '';
    final text = raw.toString().trim();
    if (text.isEmpty) return '';
    final dateOnlyMatch = _isoDateOnlyPattern.firstMatch(text);
    if (dateOnlyMatch != null) {
      final year = int.tryParse(dateOnlyMatch.group(1)!);
      final month = int.tryParse(dateOnlyMatch.group(2)!);
      final day = int.tryParse(dateOnlyMatch.group(3)!);
      if (year != null &&
          month != null &&
          day != null &&
          month >= 1 &&
          month <= 12) {
        return '$day ${_months[month - 1]} $year';
      }
    }
    if (_isoDateTimePattern.hasMatch(text)) {
      final parsed = DateTime.tryParse(text);
      if (parsed != null) {
        final local = parsed.toLocal();
        return '${local.day} ${_months[local.month - 1]} ${local.year}';
      }
    }
    return text;
  }

  WorkBookingModel copyWith({
    String? id,
    String? referenceId,
    String? title,
    String? customerName,
    String? area,
    String? scheduleTime,
    String? dateDescription,
    int? monthlyRetainer,
    String? budgetPeriod,
    String? status,
    bool? isEscrowProtected,
    String? prepNote,
    String? customerNote,
    double? distanceKm,
    String? customerAddress,
    double? latitude,
    double? longitude,
  }) {
    return WorkBookingModel(
      id: id ?? this.id,
      referenceId: referenceId ?? this.referenceId,
      title: title ?? this.title,
      customerName: customerName ?? this.customerName,
      area: area ?? this.area,
      scheduleTime: scheduleTime ?? this.scheduleTime,
      dateDescription: dateDescription ?? this.dateDescription,
      monthlyRetainer: monthlyRetainer ?? this.monthlyRetainer,
      budgetPeriod: budgetPeriod ?? this.budgetPeriod,
      status: status ?? this.status,
      isEscrowProtected: isEscrowProtected ?? this.isEscrowProtected,
      prepNote: prepNote ?? this.prepNote,
      customerNote: customerNote ?? this.customerNote,
      distanceKm: distanceKm ?? this.distanceKm,
      customerAddress: customerAddress ?? this.customerAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}
