const hospitalTypeOptions = <String>[
  'Private',
  'Government',
  'Trust',
  'Clinic',
];

const hospitalFacilitySuggestions = <String>[
  '24x7 Emergency',
  'ICU',
  'NICU',
  'Operation Theatre',
  'Maternity',
  'Pediatrics',
  'Cardiology',
  'Orthopedics',
  'Neurology',
  'Oncology',
  'Dialysis',
  'Blood Bank',
  'Pharmacy',
  'Diagnostics',
  'Ambulance',
];

const hospitalSpecialtySuggestions = <String>[
  'General Medicine',
  'Cardiology',
  'Orthopedics',
  'Pediatrics',
  'Gynecology',
  'Neurology',
  'Oncology',
  'Nephrology',
  'ENT',
  'Ophthalmology',
  'Dermatology',
  'Psychiatry',
  'Dentistry',
];

const hospitalSlotOptions = <String>[
  '08:00 AM',
  '08:30 AM',
  '09:00 AM',
  '09:30 AM',
  '10:00 AM',
  '10:30 AM',
  '11:00 AM',
  '11:30 AM',
  '12:00 PM',
  '04:00 PM',
  '04:30 PM',
  '05:00 PM',
  '05:30 PM',
  '06:00 PM',
  '06:30 PM',
  '07:00 PM',
];

String hospitalAppointmentStatusLabel(String status) {
  switch (status) {
    case 'completed':
      return 'Completed';
    case 'cancelled':
      return 'Cancelled';
    case 'upcoming':
    default:
      return 'Upcoming';
  }
}

class HospitalProfile {
  const HospitalProfile({
    required this.uid,
    required this.name,
    required this.hospitalType,
    required this.contactName,
    required this.phone,
    required this.address,
    required this.bio,
    required this.facilities,
    required this.specialties,
    required this.totalBeds,
    required this.availableBeds,
    required this.emergencyAvailable,
    required this.consultationFee,
    required this.availableSlots,
    required this.acceptingPatients,
    required this.verified,
    this.email = '',
    this.registrationNumber = '',
  });

  final String uid;
  final String name;
  final String hospitalType;
  final String contactName;
  final String phone;
  final String address;
  final String bio;
  final List<String> facilities;
  final List<String> specialties;
  final int totalBeds;
  final int availableBeds;
  final bool emergencyAvailable;
  final int consultationFee;
  final List<String> availableSlots;
  final bool acceptingPatients;
  final bool verified;
  final String email;
  final String registrationNumber;

  bool get canBeBooked => acceptingPatients && availableSlots.isNotEmpty;

  String get displayName => name.trim().isEmpty ? 'Hospital' : name.trim();

  String get feeLabel =>
      consultationFee > 0 ? 'Rs. $consultationFee' : 'Fee not listed';

  String get bedsLabel {
    if (totalBeds <= 0) return 'Bed count not listed';
    return '$availableBeds of $totalBeds beds available';
  }

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'H';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    final letters = parts.first.substring(0, 1) + parts[1].substring(0, 1);
    return letters.toUpperCase();
  }

  factory HospitalProfile.fromJson(Map<String, dynamic> json) {
    final rawFacilities = json['facilities'];
    final rawSpecialties = json['specialties'];
    final rawSlots = json['availableSlots'];
    return HospitalProfile(
      uid: (json['uid'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['businessName'] ?? '').toString(),
      hospitalType: (json['hospitalType'] ?? 'Private').toString(),
      contactName: (json['contactName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      facilities: rawFacilities is List
          ? rawFacilities
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      specialties: rawSpecialties is List
          ? rawSpecialties
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      totalBeds: (json['totalBeds'] as num?)?.toInt() ?? 0,
      availableBeds: (json['availableBeds'] as num?)?.toInt() ?? 0,
      emergencyAvailable: json['emergencyAvailable'] == true,
      consultationFee: (json['consultationFee'] as num?)?.toInt() ?? 0,
      availableSlots: rawSlots is List
          ? rawSlots
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      acceptingPatients: json['acceptingPatients'] != false,
      verified: json['verified'] == true,
      email: (json['email'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
    );
  }
}

class HospitalProfileUpdate {
  const HospitalProfileUpdate({
    required this.name,
    required this.hospitalType,
    required this.contactName,
    required this.phone,
    required this.address,
    required this.bio,
    required this.facilities,
    required this.specialties,
    required this.totalBeds,
    required this.availableBeds,
    required this.emergencyAvailable,
    required this.consultationFee,
    required this.availableSlots,
    required this.acceptingPatients,
  });

  final String name;
  final String hospitalType;
  final String contactName;
  final String phone;
  final String address;
  final String bio;
  final List<String> facilities;
  final List<String> specialties;
  final int totalBeds;
  final int availableBeds;
  final bool emergencyAvailable;
  final int consultationFee;
  final List<String> availableSlots;
  final bool acceptingPatients;

  Map<String, dynamic> toJson() => {
    'name': name,
    'hospitalType': hospitalType,
    'contactName': contactName,
    'phone': phone,
    'address': address,
    'bio': bio,
    'facilities': facilities,
    'specialties': specialties,
    'totalBeds': totalBeds,
    'availableBeds': availableBeds,
    'emergencyAvailable': emergencyAvailable,
    'consultationFee': consultationFee,
    'availableSlots': availableSlots,
    'acceptingPatients': acceptingPatients,
  };
}

class HospitalAppointment {
  const HospitalAppointment({
    required this.id,
    required this.patientName,
    required this.patientPhone,
    required this.patientAddress,
    required this.title,
    required this.subtitle,
    required this.date,
    required this.time,
    required this.location,
    required this.price,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String patientName;
  final String patientPhone;
  final String patientAddress;
  final String title;
  final String subtitle;
  final String date;
  final String time;
  final String location;
  final String price;
  final String status;
  final String? createdAt;

  bool get isUpcoming => status == 'upcoming';

  HospitalAppointment copyWith({String? status}) {
    return HospitalAppointment(
      id: id,
      patientName: patientName,
      patientPhone: patientPhone,
      patientAddress: patientAddress,
      title: title,
      subtitle: subtitle,
      date: date,
      time: time,
      location: location,
      price: price,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  factory HospitalAppointment.fromJson(Map<String, dynamic> json) {
    return HospitalAppointment(
      id: (json['id'] ?? '').toString(),
      patientName: (json['patientName'] ?? '').toString(),
      patientPhone: (json['patientPhone'] ?? '').toString(),
      patientAddress: (json['patientAddress'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      price: (json['price'] ?? '').toString(),
      status: (json['status'] ?? 'upcoming').toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }
}

DateTime? parseHospitalDate(String raw) {
  final direct = DateTime.tryParse(raw.trim());
  if (direct != null) return direct;
  final parts = raw.trim().toUpperCase().split(RegExp(r'[- /]'));
  if (parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final year = int.tryParse(parts[2]);
  if (day == null || month == null || year == null) return null;
  return DateTime(year, month, day);
}

String prettyHospitalDate(String raw) {
  final date = parseHospitalDate(raw);
  if (date == null) return raw;
  const months = [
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
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
