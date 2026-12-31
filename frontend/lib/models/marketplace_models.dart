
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

enum AppWorkspace {
  patient,
  provider,
  admin;

  String get label {
    switch (this) {
      case AppWorkspace.patient:
        return 'Patient App';
      case AppWorkspace.provider:
        return 'Provider Portal';
      case AppWorkspace.admin:
        return 'Admin Panel';
    }
  }

  String get shortLabel {
    switch (this) {
      case AppWorkspace.patient:
        return 'Patient';
      case AppWorkspace.provider:
        return 'Provider';
      case AppWorkspace.admin:
        return 'Admin';
    }
  }

  String get subtitle {
    switch (this) {
      case AppWorkspace.patient:
        return 'Book care & view reports';
      case AppWorkspace.provider:
        return 'Manage listings & orders';
      case AppWorkspace.admin:
        return 'Verify providers & monitor ops';
    }
  }

  static AppWorkspace defaultForRole(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return AppWorkspace.admin;
      case UserRole.provider:
        return AppWorkspace.provider;
      case UserRole.patient:
        return AppWorkspace.patient;
    }
  }

  static List<AppWorkspace> allowedForRole(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return const [
          AppWorkspace.admin,
          AppWorkspace.provider,
          AppWorkspace.patient,
        ];
      case UserRole.provider:
        return const [
          AppWorkspace.provider,
          AppWorkspace.patient,
        ];
      case UserRole.patient:
        return const [AppWorkspace.patient];
    }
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
String _asString(dynamic value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is num) {
    if (value is int) return value.toString();
    final d = value.toDouble();
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toString();
  }
  if (value is bool) return value ? 'true' : 'false';
  return value.toString();
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final s = _asString(value).trim();
  return s.isEmpty ? null : s;
}

DateTime _asDateTime(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  return DateTime.now();
}

DateTime? _asNullableDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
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
    this.licenseNumber = '',
    this.verifiedAt,
    this.rejectionReason,
    this.kycDocumentUrl,
    this.kycFileName,
    this.hasKycDocument = false,
  });

  final String id;
  final String ownerUid;
  final String ownerEmail;
  final String ownerName;
  final ProviderType providerType;
  final String displayName;
  final String phone;
  final String address;
  final String licenseNumber;
  final VerificationStatus status;
  final DateTime submittedAt;
  final DateTime? verifiedAt;
  final String? rejectionReason;
  final String? kycDocumentUrl;
  final String? kycFileName;
  final bool hasKycDocument;

  ProviderProfile copyWith({
    String? id,
    String? ownerUid,
    String? ownerEmail,
    String? ownerName,
    ProviderType? providerType,
    String? displayName,
    String? phone,
    String? address,
    String? licenseNumber,
    VerificationStatus? status,
    DateTime? submittedAt,
    DateTime? verifiedAt,
    bool clearVerifiedAt = false,
    String? rejectionReason,
    bool clearRejectionReason = false,
    String? kycDocumentUrl,
    String? kycFileName,
    bool? hasKycDocument,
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
      licenseNumber: licenseNumber ?? this.licenseNumber,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedAt: clearVerifiedAt ? null : (verifiedAt ?? this.verifiedAt),
      rejectionReason:
          clearRejectionReason ? null : (rejectionReason ?? this.rejectionReason),
      kycDocumentUrl: kycDocumentUrl ?? this.kycDocumentUrl,
      kycFileName: kycFileName ?? this.kycFileName,
      hasKycDocument: hasKycDocument ?? this.hasKycDocument,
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
        'licenseNumber': licenseNumber,
        'status': status.name,
        'submittedAt': submittedAt.toIso8601String(),
        'verifiedAt': verifiedAt?.toIso8601String(),
        'rejectionReason': rejectionReason,
        'kycDocumentUrl': kycDocumentUrl,
        'kycFileName': kycFileName,
        'hasKycDocument': hasKycDocument,
      };

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    return ProviderProfile(
      id: _asString(json['id']),
      ownerUid: _asString(json['ownerUid']),
      ownerEmail: _asString(json['ownerEmail']),
      ownerName: _asString(json['ownerName']),
      providerType: ProviderType.fromValue(json['providerType']?.toString()),
      displayName: _asString(json['displayName']),
      phone: _asString(json['phone']),
      address: _asString(json['address']),
      licenseNumber: _asString(json['licenseNumber']),
      status: VerificationStatus.fromValue(json['status']?.toString()),
      submittedAt: _asDateTime(json['submittedAt']),
      verifiedAt: _asNullableDateTime(json['verifiedAt']),
      rejectionReason: _asNullableString(json['rejectionReason']),
      kycDocumentUrl: _asNullableString(json['kycDocumentUrl']),
      kycFileName: _asNullableString(json['kycFileName']),
      hasKycDocument: json['hasKycDocument'] == true,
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
      id: _asString(json['id']),
      providerId: _asString(json['providerId']),
      providerType: ProviderType.fromValue(json['providerType']?.toString()),
      title: _asString(json['title']),
      description: _asString(json['description']),
      price: _asString(json['price']),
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
    this.serviceId = '',
    this.serviceTitle = '',
    this.amount = '',
    this.notes = '',
    this.reportUrl,
    this.reportFileName,
    this.hasReport = false,
    this.prescriptionUrl,
    this.prescriptionFileName,
    this.hasPrescription = false,
  });

  final String id;
  final String type;
  final String patientName;
  final String patientPhone;
  final String providerId;
  final String status;
  final DateTime createdAt;
  final String serviceId;
  final String serviceTitle;
  final String amount;
  final String notes;
  final String? reportUrl;
  final String? reportFileName;
  final bool hasReport;
  final String? prescriptionUrl;
  final String? prescriptionFileName;
  final bool hasPrescription;

  OrderItem copyWith({
    String? status,
    String? reportUrl,
    String? reportFileName,
    bool? hasReport,
    String? prescriptionUrl,
    String? prescriptionFileName,
    bool? hasPrescription,
  }) {
    return OrderItem(
      id: id,
      type: type,
      patientName: patientName,
      patientPhone: patientPhone,
      providerId: providerId,
      status: status ?? this.status,
      createdAt: createdAt,
      serviceId: serviceId,
      serviceTitle: serviceTitle,
      amount: amount,
      notes: notes,
      reportUrl: reportUrl ?? this.reportUrl,
      reportFileName: reportFileName ?? this.reportFileName,
      hasReport: hasReport ?? this.hasReport,
      prescriptionUrl: prescriptionUrl ?? this.prescriptionUrl,
      prescriptionFileName: prescriptionFileName ?? this.prescriptionFileName,
      hasPrescription: hasPrescription ?? this.hasPrescription,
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
        'serviceId': serviceId,
        'serviceTitle': serviceTitle,
        'amount': amount,
        'notes': notes,
        'reportUrl': reportUrl,
        'reportFileName': reportFileName,
        'hasReport': hasReport,
        'prescriptionUrl': prescriptionUrl,
        'prescriptionFileName': prescriptionFileName,
        'hasPrescription': hasPrescription,
      };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: _asString(json['id']),
      type: _asString(json['type']),
      patientName: _asString(json['patientName']),
      patientPhone: _asString(json['patientPhone']),
      providerId: _asString(json['providerId']),
      status: _asString(json['status']),
      createdAt: _asDateTime(json['createdAt']),
      serviceId: _asString(json['serviceId']),
      serviceTitle: _asString(json['serviceTitle']),
      amount: _asString(json['amount']),
      notes: _asString(json['notes']),
      reportUrl: _asNullableString(json['reportUrl']),
      reportFileName: _asNullableString(json['reportFileName']),
      hasReport: json['hasReport'] == true,
      prescriptionUrl: _asNullableString(json['prescriptionUrl']),
      prescriptionFileName: _asNullableString(json['prescriptionFileName']),
      hasPrescription: json['hasPrescription'] == true,
    );
  }
}

class SignedDocumentLink {
  const SignedDocumentLink({
    required this.url,
    this.fileName,
    this.contentType,
  });

  final String url;
  final String? fileName;
  final String? contentType;

  factory SignedDocumentLink.fromJson(Map<String, dynamic> json) {
    return SignedDocumentLink(
      url: _asString(json['url'] ?? json['signedUrl']),
      fileName: _asNullableString(json['fileName'] ?? json['filename']),
      contentType: _asNullableString(json['contentType'] ?? json['mimeType']),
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
    final rawDetails = json['details'];
    final details = rawDetails is Map || rawDetails is List
        ? rawDetails.toString()
        : _asString(rawDetails);
    return AdminAuditLog(
      id: _asString(json['id']),
      actorUid: _asString(json['actorUid']),
      action: _asString(json['action']),
      targetType: _asString(json['targetType']),
      targetId: _asString(json['targetId']),
      timestamp: _asDateTime(json['timestamp']),
      details: details,
    );
  }
}

class AdminUserRecord {
  const AdminUserRecord({
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.role,
    this.providerType,
    this.providerStatus,
    this.disabled = false,
    this.banReason,
    this.bannedAt,
  });

  final String uid;
  final String email;
  final String name;
  final String phone;
  final String role;
  final String? providerType;
  final String? providerStatus;
  final bool disabled;
  final String? banReason;
  final String? bannedAt;

  factory AdminUserRecord.fromJson(Map<String, dynamic> json) {
    return AdminUserRecord(
      uid: _asString(json['uid']),
      email: _asString(json['email']),
      name: _asString(json['name']),
      phone: _asString(json['phone']),
      role: _asString(json['role']),
      providerType: _asNullableString(json['providerType']),
      providerStatus: _asNullableString(json['providerStatus']),
      disabled: json['disabled'] == true,
      banReason: _asNullableString(json['banReason']),
      bannedAt: _asNullableString(json['bannedAt']),
    );
  }
}

class AdminOperationsSummary {
  const AdminOperationsSummary({
    required this.totalUsers,
    required this.totalProviders,
    required this.pendingProviders,
    required this.verifiedProviders,
    required this.rejectedProviders,
    required this.totalListings,
    required this.activeListings,
    required this.totalOrders,
    required this.activeOrdersCount,
    required this.ordersByStatus,
    required this.recentOrders,
  });

  final int totalUsers;
  final int totalProviders;
  final int pendingProviders;
  final int verifiedProviders;
  final int rejectedProviders;
  final int totalListings;
  final int activeListings;
  final int totalOrders;
  final int activeOrdersCount;
  final Map<String, int> ordersByStatus;
  final List<OrderItem> recentOrders;

  factory AdminOperationsSummary.fromJson(Map<String, dynamic> json) {
    final rawOrdersByStatus = json['ordersByStatus'];
    final ordersByStatus = <String, int>{};
    if (rawOrdersByStatus is Map) {
      for (final entry in rawOrdersByStatus.entries) {
        ordersByStatus[entry.key.toString()] =
            int.tryParse(_asString(entry.value)) ?? 0;
      }
    }
    final rawRecent = json['recentOrders'];
    final recentOrders = rawRecent is List
        ? rawRecent
            .whereType<Map>()
            .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <OrderItem>[];
    int asInt(dynamic v) => int.tryParse(_asString(v)) ?? 0;
    return AdminOperationsSummary(
      totalUsers: asInt(json['totalUsers']),
      totalProviders: asInt(json['totalProviders']),
      pendingProviders: asInt(json['pendingProviders']),
      verifiedProviders: asInt(json['verifiedProviders']),
      rejectedProviders: asInt(json['rejectedProviders']),
      totalListings: asInt(json['totalListings']),
      activeListings: asInt(json['activeListings']),
      totalOrders: asInt(json['totalOrders']),
      activeOrdersCount: asInt(json['activeOrdersCount']),
      ordersByStatus: ordersByStatus,
      recentOrders: recentOrders,
    );
  }
}

class MeProfile {
  const MeProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.role,
    this.providerType,
    this.providerStatus,
    this.providerProfile,
    this.createdAt,
  });

  final String uid;
  final String email;
  final String name;
  final String phone;
  final UserRole role;
  final ProviderType? providerType;
  final VerificationStatus? providerStatus;
  final ProviderProfile? providerProfile;
  final DateTime? createdAt;

  factory MeProfile.fromJson(Map<String, dynamic> json) {
    final rawProfile = json['providerProfile'];
    ProviderProfile? profile;
    if (rawProfile is Map) {
      profile = ProviderProfile.fromJson(Map<String, dynamic>.from(rawProfile));
    }
    final providerTypeRaw = json['providerType']?.toString();
    final providerStatusRaw = json['providerStatus']?.toString();
    return MeProfile(
      uid: _asString(json['uid']),
      email: _asString(json['email']),
      name: _asString(json['name']),
      phone: _asString(json['phone']),
      role: UserRole.fromValue(json['role']?.toString()),
      providerType:
          providerTypeRaw == null || providerTypeRaw.isEmpty ? null : ProviderType.fromValue(providerTypeRaw),
      providerStatus: providerStatusRaw == null || providerStatusRaw.isEmpty
          ? null
          : VerificationStatus.fromValue(providerStatusRaw),
      providerProfile: profile,
      createdAt: _asNullableDateTime(json['createdAt']),
    );
  }
}
