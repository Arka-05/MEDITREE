import 'dart:typed_data';

class ProviderTypeOption {
  const ProviderTypeOption(this.value, this.label, this.description);

  final String value;
  final String label;
  final String description;
}

const providerTypeOptions = <ProviderTypeOption>[
  ProviderTypeOption(
    'doctor',
    'Doctor',
    'Clinics and independent medical practitioners',
  ),
  ProviderTypeOption(
    'hospital',
    'Hospital',
    'Hospitals, nursing homes and multi-speciality centres',
  ),
  ProviderTypeOption(
    'pharmacy',
    'Pharmacy',
    'Licensed medicine retailers and delivery pharmacies',
  ),
  ProviderTypeOption(
    'nurse',
    'Nurse / Attendant',
    'Home nursing and patient care professionals',
  ),
  ProviderTypeOption(
    'ambulance_provider',
    'Ambulance Provider',
    'Ambulance operators and emergency transport fleets',
  ),
  ProviderTypeOption(
    'diagnostic_centre',
    'Diagnostic Centre',
    'Pathology labs and medical imaging centres',
  ),
];

const documentTypeOptions = <String, String>{
  'registration_certificate': 'Registration certificate',
  'licence': 'Licence',
  'identity_proof': 'Identity proof',
  'qualification': 'Qualification',
  'other': 'Other document',
};

String providerTypeLabel(String? value) {
  for (final option in providerTypeOptions) {
    if (option.value == value) return option.label;
  }
  if (value == 'admin') return 'Administrator';
  if (value == 'patient') return 'Patient';
  return 'Provider';
}

String providerStatusLabel(String? status) {
  switch (status) {
    case 'pending':
      return 'Under review';
    case 'approved':
      return 'Verified';
    case 'rejected':
      return 'Needs changes';
    case 'suspended':
      return 'Suspended';
    default:
      return 'Not registered';
  }
}

class AdminDocument {
  const AdminDocument({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;

  bool get isImage => contentType.toLowerCase().startsWith('image/');
}

class ProviderDocumentUpload {
  const ProviderDocumentUpload({
    required this.name,
    required this.bytes,
    this.documentType = 'registration_certificate',
  });

  final String name;
  final Uint8List bytes;
  final String documentType;

  ProviderDocumentUpload copyWith({String? documentType}) {
    return ProviderDocumentUpload(
      name: name,
      bytes: bytes,
      documentType: documentType ?? this.documentType,
    );
  }
}

class ProviderApplicationDraft {
  const ProviderApplicationDraft({
    required this.providerType,
    required this.contactName,
    required this.businessName,
    required this.email,
    required this.phone,
    required this.address,
    required this.registrationNumber,
    required this.notes,
  });

  final String providerType;
  final String contactName;
  final String businessName;
  final String email;
  final String phone;
  final String address;
  final String registrationNumber;
  final String notes;
}

class ProviderApplicationDocument {
  const ProviderApplicationDocument({
    required this.id,
    required this.documentType,
    required this.originalName,
    required this.size,
    this.contentType = '',
  });

  final String id;
  final String documentType;
  final String originalName;
  final int size;
  final String contentType;

  bool get isPdf => contentType.toLowerCase().contains('pdf');

  factory ProviderApplicationDocument.fromJson(Map<String, dynamic> json) {
    return ProviderApplicationDocument(
      id: (json['id'] ?? '').toString(),
      documentType: (json['documentType'] ?? 'other').toString(),
      originalName: (json['originalName'] ?? 'document').toString(),
      size: (json['size'] as num?)?.toInt() ?? 0,
      contentType: (json['contentType'] ?? '').toString(),
    );
  }
}

class ProviderApplication {
  const ProviderApplication({
    required this.id,
    String? uid,
    required this.providerType,
    required this.status,
    required this.contactName,
    required this.businessName,
    required this.email,
    required this.phone,
    required this.address,
    required this.registrationNumber,
    required this.notes,
    required this.submittedAt,
    required this.documents,
    this.rejectionReason,
    this.reviewedAt,
  }) : uid = uid ?? id;

  final String id;
  final String uid;
  final String providerType;
  final String status;
  final String contactName;
  final String businessName;
  final String email;
  final String phone;
  final String address;
  final String registrationNumber;
  final String notes;
  final String submittedAt;
  final String? reviewedAt;
  final String? rejectionReason;
  final List<ProviderApplicationDocument> documents;

  ProviderApplication copyWith({String? status, String? rejectionReason}) {
    return ProviderApplication(
      id: id,
      uid: uid,
      providerType: providerType,
      status: status ?? this.status,
      contactName: contactName,
      businessName: businessName,
      email: email,
      phone: phone,
      address: address,
      registrationNumber: registrationNumber,
      notes: notes,
      submittedAt: submittedAt,
      reviewedAt: reviewedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      documents: documents,
    );
  }

  factory ProviderApplication.fromJson(Map<String, dynamic> json) {
    final rawDocuments = json['documents'];
    return ProviderApplication(
      id: (json['id'] ?? json['uid'] ?? '').toString(),
      uid: (json['uid'] ?? json['id'] ?? '').toString(),
      providerType: (json['providerType'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      contactName: (json['contactName'] ?? '').toString(),
      businessName: (json['businessName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      submittedAt: (json['submittedAt'] ?? '').toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      documents: rawDocuments is List
          ? rawDocuments
                .whereType<Map>()
                .map(
                  (item) => ProviderApplicationDocument.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class ProviderAccount {
  const ProviderAccount({
    required this.uid,
    required this.email,
    required this.role,
    required this.providerStatus,
    this.providerType,
    this.disabled = false,
  });

  final String uid;
  final String email;
  final String role;
  final String? providerType;
  final String providerStatus;
  final bool disabled;

  factory ProviderAccount.fromJson(Map<String, dynamic> json) {
    return ProviderAccount(
      uid: (json['uid'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'patient').toString(),
      providerType: json['providerType']?.toString(),
      providerStatus: (json['providerStatus'] ?? 'none').toString(),
      disabled: json['disabled'] == true,
    );
  }
}

class ProviderOverview {
  const ProviderOverview({required this.account, this.application});

  final ProviderAccount account;
  final ProviderApplication? application;

  factory ProviderOverview.fromJson(Map<String, dynamic> json) {
    final rawAccount = json['account'];
    final rawApplication = json['application'];
    return ProviderOverview(
      account: ProviderAccount.fromJson(
        rawAccount is Map
            ? Map<String, dynamic>.from(rawAccount)
            : const <String, dynamic>{},
      ),
      application: rawApplication is Map
          ? ProviderApplication.fromJson(
              Map<String, dynamic>.from(rawApplication),
            )
          : null,
    );
  }

  bool get isApprovedProvider =>
      account.providerStatus == 'approved' || application?.status == 'approved';

  bool get isPending =>
      application?.status == 'pending' ||
      (account.providerStatus == 'pending' && application?.status == null);
}
