const medicineCategoryOptions = <String>[
  'Fever & Pain',
  'Antibiotics',
  'Vitamins',
  'Devices',
  'Baby Care',
  'Diabetes Care',
  'Heart Care',
  'Skin Care',
  'Respiratory',
  'General',
];

const medicineUnitOptions = <String>[
  'strip',
  'tablet',
  'capsule',
  'bottle',
  'pack',
  'device',
  'kit',
];

const pharmacyOrderStatuses = <String>[
  'placed',
  'confirmed',
  'packed',
  'outForDelivery',
  'delivered',
  'cancelled',
];

String pharmacyOrderStatusLabel(String status) {
  switch (status) {
    case 'confirmed':
      return 'Confirmed';
    case 'packed':
      return 'Packed';
    case 'outForDelivery':
      return 'Out for delivery';
    case 'delivered':
      return 'Delivered';
    case 'cancelled':
      return 'Cancelled';
    case 'placed':
    default:
      return 'Placed';
  }
}

String? pharmacyOrderNextStatus(String status) {
  switch (status) {
    case 'placed':
      return 'confirmed';
    case 'confirmed':
      return 'packed';
    case 'packed':
      return 'outForDelivery';
    case 'outForDelivery':
      return 'delivered';
    default:
      return null;
  }
}

String pharmacyOrderNextActionLabel(String status) {
  switch (status) {
    case 'placed':
      return 'Confirm order';
    case 'confirmed':
      return 'Mark packed';
    case 'packed':
      return 'Out for delivery';
    case 'outForDelivery':
      return 'Mark delivered';
    default:
      return '';
  }
}

class PharmacyProfile {
  const PharmacyProfile({
    required this.uid,
    required this.name,
    required this.phone,
    required this.address,
    required this.bio,
    required this.deliveryAvailable,
    required this.deliveryRadiusKm,
    required this.openingHours,
    required this.acceptingOrders,
    required this.verified,
    required this.medicineCount,
    required this.inStockMedicineCount,
    this.contactName = '',
    this.email = '',
    this.registrationNumber = '',
  });

  final String uid;
  final String name;
  final String phone;
  final String address;
  final String bio;
  final bool deliveryAvailable;
  final int deliveryRadiusKm;
  final String openingHours;
  final bool acceptingOrders;
  final bool verified;
  final int medicineCount;
  final int inStockMedicineCount;
  final String contactName;
  final String email;
  final String registrationNumber;

  String get displayName => name.trim().isEmpty ? 'Pharmacy' : name.trim();

  String get deliveryLabel {
    if (!deliveryAvailable) return 'Store pickup only';
    if (deliveryRadiusKm > 0) {
      return 'Delivery within $deliveryRadiusKm km';
    }
    return 'Home delivery available';
  }

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  factory PharmacyProfile.fromJson(Map<String, dynamic> json) {
    return PharmacyProfile(
      uid: (json['uid'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['businessName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      deliveryAvailable: json['deliveryAvailable'] != false,
      deliveryRadiusKm: (json['deliveryRadiusKm'] as num?)?.toInt() ?? 0,
      openingHours: (json['openingHours'] ?? '').toString(),
      acceptingOrders: json['acceptingOrders'] != false,
      verified: json['verified'] == true,
      medicineCount: (json['medicineCount'] as num?)?.toInt() ?? 0,
      inStockMedicineCount:
          (json['inStockMedicineCount'] as num?)?.toInt() ?? 0,
      contactName: (json['contactName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
    );
  }
}

class PharmacyMedicine {
  const PharmacyMedicine({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.priceRupees,
    required this.inStock,
    required this.requiresPrescription,
    required this.unitLabel,
    this.stock = 0,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final int priceRupees;
  final bool inStock;
  final bool requiresPrescription;
  final String unitLabel;
  final int stock;

  String get priceLabel => 'Rs. $priceRupees';

  factory PharmacyMedicine.fromJson(Map<String, dynamic> json) {
    return PharmacyMedicine(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      priceRupees: (json['priceRupees'] as num?)?.toInt() ?? 0,
      inStock: json['inStock'] == true,
      requiresPrescription: json['requiresPrescription'] == true,
      unitLabel: (json['unitLabel'] ?? 'item').toString(),
      stock: (json['stock'] as num?)?.toInt() ?? 0,
    );
  }
}

class PharmacyDetail {
  const PharmacyDetail({required this.pharmacy, required this.medicines});

  final PharmacyProfile pharmacy;
  final List<PharmacyMedicine> medicines;

  factory PharmacyDetail.fromJson(Map<String, dynamic> json) {
    final rawMedicines = json['medicines'];
    return PharmacyDetail(
      pharmacy: PharmacyProfile.fromJson(json),
      medicines: rawMedicines is List
          ? rawMedicines
                .whereType<Map>()
                .map(
                  (item) => PharmacyMedicine.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class PharmacyProfileUpdate {
  const PharmacyProfileUpdate({
    required this.name,
    required this.phone,
    required this.address,
    required this.bio,
    required this.deliveryAvailable,
    required this.deliveryRadiusKm,
    required this.openingHours,
    required this.acceptingOrders,
  });

  final String name;
  final String phone;
  final String address;
  final String bio;
  final bool deliveryAvailable;
  final int deliveryRadiusKm;
  final String openingHours;
  final bool acceptingOrders;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'address': address,
    'bio': bio,
    'deliveryAvailable': deliveryAvailable,
    'deliveryRadiusKm': deliveryRadiusKm,
    'openingHours': openingHours,
    'acceptingOrders': acceptingOrders,
  };
}

class PharmacyMedicineUpdate {
  const PharmacyMedicineUpdate({
    required this.name,
    required this.description,
    required this.category,
    required this.priceRupees,
    required this.stock,
    required this.inStock,
    required this.requiresPrescription,
    required this.unitLabel,
  });

  final String name;
  final String description;
  final String category;
  final int priceRupees;
  final int stock;
  final bool inStock;
  final bool requiresPrescription;
  final String unitLabel;

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'category': category,
    'priceRupees': priceRupees,
    'stock': stock,
    'inStock': inStock,
    'requiresPrescription': requiresPrescription,
    'unitLabel': unitLabel,
  };
}

class PharmacyOrder {
  const PharmacyOrder({
    required this.id,
    required this.patientUid,
    required this.patientName,
    required this.patientPhone,
    required this.address,
    required this.providerId,
    required this.providerName,
    required this.medicineId,
    required this.medicineName,
    required this.price,
    required this.quantity,
    required this.requiresPrescription,
    required this.prescriptionName,
    required this.notes,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String patientUid;
  final String patientName;
  final String patientPhone;
  final String address;
  final String providerId;
  final String providerName;
  final String medicineId;
  final String medicineName;
  final String price;
  final int quantity;
  final bool requiresPrescription;
  final String? prescriptionName;
  final String notes;
  final String status;
  final String? createdAt;
  final String? updatedAt;

  bool get isActive => status != 'delivered' && status != 'cancelled';

  PharmacyOrder copyWith({String? status}) {
    return PharmacyOrder(
      id: id,
      patientUid: patientUid,
      patientName: patientName,
      patientPhone: patientPhone,
      address: address,
      providerId: providerId,
      providerName: providerName,
      medicineId: medicineId,
      medicineName: medicineName,
      price: price,
      quantity: quantity,
      requiresPrescription: requiresPrescription,
      prescriptionName: prescriptionName,
      notes: notes,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory PharmacyOrder.fromJson(Map<String, dynamic> json) {
    return PharmacyOrder(
      id: (json['id'] ?? json['orderId'] ?? '').toString(),
      patientUid: (json['patientUid'] ?? '').toString(),
      patientName: (json['patientName'] ?? '').toString(),
      patientPhone: (json['patientPhone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      providerId: (json['providerId'] ?? '').toString(),
      providerName: (json['providerName'] ?? '').toString(),
      medicineId: (json['medicineId'] ?? '').toString(),
      medicineName: (json['medicineName'] ?? '').toString(),
      price: (json['price'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      requiresPrescription: json['requiresPrescription'] == true,
      prescriptionName: json['prescriptionName']?.toString(),
      notes: (json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'placed').toString(),
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}
