enum EmergencyContactRequestStatus {
  submitted,
  inReview,
  approved,
  rejected,
  completed,
  unknown;

  static EmergencyContactRequestStatus fromRaw(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'SUBMITTED':
        return EmergencyContactRequestStatus.submitted;
      case 'IN_REVIEW':
        return EmergencyContactRequestStatus.inReview;
      case 'APPROVED':
        return EmergencyContactRequestStatus.approved;
      case 'REJECTED':
        return EmergencyContactRequestStatus.rejected;
      case 'COMPLETED':
        return EmergencyContactRequestStatus.completed;
      default:
        return EmergencyContactRequestStatus.unknown;
    }
  }

  bool get isSubmitted => this == EmergencyContactRequestStatus.submitted;
  bool get isInReview => this == EmergencyContactRequestStatus.inReview;
  bool get isPending => isSubmitted || isInReview;
  bool get isApproved => this == EmergencyContactRequestStatus.approved;
  bool get isRejected => this == EmergencyContactRequestStatus.rejected;
  bool get isCompleted => this == EmergencyContactRequestStatus.completed;

  String get apiValue {
    switch (this) {
      case EmergencyContactRequestStatus.submitted:
        return 'SUBMITTED';
      case EmergencyContactRequestStatus.inReview:
        return 'IN_REVIEW';
      case EmergencyContactRequestStatus.approved:
        return 'APPROVED';
      case EmergencyContactRequestStatus.rejected:
        return 'REJECTED';
      case EmergencyContactRequestStatus.completed:
        return 'COMPLETED';
      case EmergencyContactRequestStatus.unknown:
        return 'UNKNOWN';
    }
  }

  String get displayLabel {
    switch (this) {
      case EmergencyContactRequestStatus.submitted:
        return 'Submitted';
      case EmergencyContactRequestStatus.inReview:
        return 'In Review';
      case EmergencyContactRequestStatus.approved:
        return 'Approved';
      case EmergencyContactRequestStatus.rejected:
        return 'Rejected';
      case EmergencyContactRequestStatus.completed:
        return 'Completed';
      case EmergencyContactRequestStatus.unknown:
        return 'Pending';
    }
  }
}

class EmergencyContactRequestModel {
  const EmergencyContactRequestModel({
    required this.id,
    required this.status,
    required this.rawStatus,
    required this.name,
    required this.mobile,
    this.relationship,
    this.reason,
    this.adminRemarks,
    this.rejectionReason,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
  });

  final String id;
  final EmergencyContactRequestStatus status;
  final String rawStatus;
  final String name;
  final String mobile;
  final String? relationship;
  final String? reason;
  final String? adminRemarks;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;

  bool get isPending => status.isPending;
  bool get isApproved => status.isApproved;
  bool get isRejected => status.isRejected;
  bool get isCompleted => status.isCompleted;

  String get displayStatus => status == EmergencyContactRequestStatus.unknown
      ? (rawStatus.isNotEmpty ? rawStatus : status.displayLabel)
      : status.displayLabel;

  factory EmergencyContactRequestModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? '').toString().trim();
    final parsedStatus = EmergencyContactRequestStatus.fromRaw(rawStatus);
    String? nonEmpty(dynamic v) {
      final s = v?.toString().trim();
      return (s != null && s.isNotEmpty) ? s : null;
    }

    DateTime? parseDt(dynamic v) =>
        v != null ? DateTime.tryParse(v.toString()) : null;

    return EmergencyContactRequestModel(
      id: (json['id'] ?? json['requestId'] ?? '').toString(),
      status: parsedStatus,
      rawStatus: rawStatus,
      name: (json['name'] ?? json['proposedName'] ?? json['contactName'] ?? '')
          .toString()
          .trim(),
      mobile:
          (json['mobile'] ??
                  json['proposedMobile'] ??
                  json['contactMobile'] ??
                  '')
              .toString()
              .trim(),
      relationship: nonEmpty(json['relationship']),
      reason: nonEmpty(json['reason']),
      adminRemarks: nonEmpty(
        json['adminRemarks'] ?? json['remarks'] ?? json['reviewerRemarks'],
      ),
      rejectionReason: nonEmpty(
        json['rejectionReason'] ?? json['rejectedReason'],
      ),
      createdAt: parseDt(json['createdAt']),
      updatedAt: parseDt(json['updatedAt']),
      completedAt: parseDt(json['completedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'status': rawStatus.isNotEmpty ? rawStatus : status.apiValue,
    'name': name,
    'mobile': mobile,
    if (relationship != null) 'relationship': relationship,
    if (reason != null) 'reason': reason,
    if (adminRemarks != null) 'adminRemarks': adminRemarks,
    if (rejectionReason != null) 'rejectionReason': rejectionReason,
    if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    if (completedAt != null)
      'completedAt': completedAt!.toUtc().toIso8601String(),
  };
}
