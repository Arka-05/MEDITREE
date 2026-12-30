
enum UserRole {
  patient,
  provider,
  admin;

  String get label {
    switch (this) {
      case UserRole.patient:
        return 'Patient';
      case UserRole.provider:
        return 'Provider';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get value => name;

  static UserRole fromValue(String? value) {
    for (final role in UserRole.values) {
      if (role.name == value) return role;
    }
    return UserRole.patient;
  }
}

enum ProviderType {
  doctor,
  hospital,
  pharmacy,
  ambulanceOwner,
  nurse,
  diagnosticCentre;

  String get label {
    switch (this) {
      case ProviderType.doctor:
        return 'Doctor';
      case ProviderType.hospital:
        return 'Hospital';
      case ProviderType.pharmacy:
        return 'Pharmacy';
      case ProviderType.ambulanceOwner:
        return 'Ambulance Owner';
      case ProviderType.nurse:
        return 'Nurse';
      case ProviderType.diagnosticCentre:
        return 'Diagnostic Centre';
    }
  }

  String get apiValue {
    switch (this) {
      case ProviderType.ambulanceOwner:
        return 'ambulance_owner';
      case ProviderType.diagnosticCentre:
        return 'diagnostic_centre';
      default:
        return name;
    }
  }

  static ProviderType fromValue(String? value) {
    for (final type in ProviderType.values) {
      if (type.name == value || type.apiValue == value) return type;
    }
    return ProviderType.doctor;
  }
}

enum VerificationStatus {
  pending,
  verified,
  rejected;

  String get label {
    switch (this) {
      case VerificationStatus.pending:
        return 'Pending';
      case VerificationStatus.verified:
        return 'Verified';
      case VerificationStatus.rejected:
        return 'Rejected';
    }
  }

  static VerificationStatus fromValue(String? value) {
    for (final status in VerificationStatus.values) {
      if (status.name == value) return status;
    }
    return VerificationStatus.pending;
  }
}
class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.ownerUid,
    required this.ownerEmail,
    required this.ownerName,
    required this.providerType,
    required this.displayName,
    required this.phone,
    required this.address,
    required this.status,
    required this.submittedAt,
    this.verifiedAt,
    this.rejectionReason,
  });

  final String id;
  final String ownerUid;
  final String ownerEmail;
  final String ownerName;
  final ProviderType providerType;
  final String displayName;
  final String phone;
  final String address;
  final VerificationStatus status;
  final DateTime submittedAt;
  final DateTime? verifiedAt;
  final String? rejectionReason;

  ProviderProfile copyWith({
    String? id,
    String? ownerUid,
    String? ownerEmail,
    String? ownerName,
    ProviderType? providerType,
    String? displayName,
    String? phone,
    String? address,
    VerificationStatus? status,
    DateTime? submittedAt,
    DateTime? verifiedAt,
    bool clearVerifiedAt = false,
    String? rejectionReason,
    bool clearRejectionReason = false,
  }) {
    return ProviderProfile(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      ownerEmail: ownerEmail ?? this.ownerEmail,
      ownerName: ownerName ?? this.ownerName,
      providerType: providerType ?? this.providerType,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedAt: clearVerifiedAt ? null : (verifiedAt ?? this.verifiedAt),
      rejectionReason: clearRejectionReason ? null : (rejectionReason ?? this.rejectionReason),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerUid': ownerUid,
        'ownerEmail': ownerEmail,
        'ownerName': ownerName,
        'providerType': providerType.apiValue,
        'displayName': displayName,
        'phone': phone,
        'address': address,
        'status': status.name,
        'submittedAt': submittedAt.toIso8601String(),
        'verifiedAt': verifiedAt?.toIso8601String(),
        'rejectionReason': rejectionReason,
      };

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    return ProviderProfile(
      id: (json['id'] ?? '').toString(),
      ownerUid: (json['ownerUid'] ?? '').toString(),
      ownerEmail: (json['ownerEmail'] ?? '').toString(),
      ownerName: (json['ownerName'] ?? '').toString(),
      providerType: ProviderType.fromValue(json['providerType']?.toString()),
      displayName: (json['displayName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      status: VerificationStatus.fromValue(json['status']?.toString()),
      submittedAt: DateTime.tryParse((json['submittedAt'] ?? '').toString()) ?? DateTime.now(),
      verifiedAt: DateTime.tryParse((json['verifiedAt'] ?? '').toString()),
      rejectionReason: json['rejectionReason']?.toString(),
    );
  }
}

class ServiceListing {
  const ServiceListing({
    required this.id,
    required this.providerId,
    required this.providerType,
    required this.title,
    required this.description,
    required this.price,
    required this.active,
    this.metadata = const {},
  });

  final String id;
  final String providerId;
  final ProviderType providerType;
  final String title;
  final String description;
  final String price;
  final bool active;
  final Map<String, dynamic> metadata;

  ServiceListing copyWith({
    String? id,
    String? providerId,
    ProviderType? providerType,
    String? title,
    String? description,
    String? price,
    bool? active,
    Map<String, dynamic>? metadata,
  }) {
    return ServiceListing(
      id: id ?? this.id,
      providerId: providerId ?? this.providerId,
      providerType: providerType ?? this.providerType,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      active: active ?? this.active,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'providerId': providerId,
        'providerType': providerType.apiValue,
        'title': title,
        'description': description,
        'price': price,
        'active': active,
        'metadata': metadata,
      };

  factory ServiceListing.fromJson(Map<String, dynamic> json) {
    return ServiceListing(
      id: (json['id'] ?? '').toString(),
      providerId: (json['providerId'] ?? '').toString(),
      providerType: ProviderType.fromValue(json['providerType']?.toString()),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: (json['price'] ?? '').toString(),
      active: json['active'] != false,
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const {},
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.type,
    required this.patientName,
    required this.patientPhone,
    required this.providerId,
    required this.status,
    required this.createdAt,
    this.serviceTitle = '',
    this.amount = '',
    this.notes = '',
  });

  final String id;
  final String type;
  final String patientName;
  final String patientPhone;
  final String providerId;
  final String status;
  final DateTime createdAt;
  final String serviceTitle;
  final String amount;
  final String notes;

  OrderItem copyWith({String? status}) {
    return OrderItem(
      id: id,
      type: type,
      patientName: patientName,
      patientPhone: patientPhone,
      providerId: providerId,
      status: status ?? this.status,
      createdAt: createdAt,
      serviceTitle: serviceTitle,
      amount: amount,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'patientName': patientName,
        'patientPhone': patientPhone,
        'providerId': providerId,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
        'serviceTitle': serviceTitle,
        'amount': amount,
        'notes': notes,
      };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      patientName: (json['patientName'] ?? '').toString(),
      patientPhone: (json['patientPhone'] ?? '').toString(),
      providerId: (json['providerId'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      serviceTitle: (json['serviceTitle'] ?? '').toString(),
      amount: (json['amount'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class AdminAuditLog {
  const AdminAuditLog({
    required this.id,
    required this.actorUid,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.timestamp,
    this.details = '',
  });

  final String id;
  final String actorUid;
  final String action;
  final String targetType;
  final String targetId;
  final DateTime timestamp;
  final String details;

  Map<String, dynamic> toJson() => {
        'id': id,
        'actorUid': actorUid,
        'action': action,
        'targetType': targetType,
        'targetId': targetId,
        'timestamp': timestamp.toIso8601String(),
        'details': details,
      };

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    return AdminAuditLog(
      id: (json['id'] ?? '').toString(),
      actorUid: (json['actorUid'] ?? '').toString(),
      action: (json['action'] ?? '').toString(),
      targetType: (json['targetType'] ?? '').toString(),
      targetId: (json['targetId'] ?? '').toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ?? DateTime.now(),
      details: (json['details'] ?? '').toString(),
    );
  }
}
