const doctorSlotOptions = <String>[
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

const doctorSpecializationSuggestions = <String>[
  'General Medicine',
  'Cardiology',
  'Pediatrics',
  'Orthopedics',
  'Dermatology',
  'Gynecology',
  'Neurology',
  'ENT',
  'Ophthalmology',
  'Psychiatry',
  'Dentistry',
];

String doctorAppointmentStatusLabel(String status) {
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

class DoctorProfile {
  const DoctorProfile({
    required this.uid,
    required this.name,
    required this.clinicName,
    required this.specialization,
    required this.qualification,
    required this.experienceYears,
    required this.consultationFee,
    required this.bio,
    required this.languages,
    required this.clinicAddress,
    required this.phone,
    required this.availableSlots,
    required this.acceptingPatients,
    required this.verified,
    this.email = '',
    this.registrationNumber = '',
  });

  final String uid;
  final String name;
  final String clinicName;
  final String specialization;
  final String qualification;
  final int experienceYears;
  final int consultationFee;
  final String bio;
  final List<String> languages;
  final String clinicAddress;
  final String phone;
  final String email;
  final String registrationNumber;
  final List<String> availableSlots;
  final bool acceptingPatients;
  final bool verified;

  bool get canBeBooked => acceptingPatients && availableSlots.isNotEmpty;

  String get displayName => name.trim().isEmpty ? 'Doctor' : name.trim();

  String get feeLabel =>
      consultationFee > 0 ? 'Rs. $consultationFee' : 'Fee not listed';

  String get experienceLabel => experienceYears == 1
      ? '1 year experience'
      : '$experienceYears years experience';

  String get initials {
    final parts = displayName
        .replaceFirst(RegExp(r'^Dr\.?\s+', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'DR';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  factory DoctorProfile.fromJson(Map<String, dynamic> json) {
    final rawLanguages = json['languages'];
    final rawSlots = json['availableSlots'];
    return DoctorProfile(
      uid: (json['uid'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['contactName'] ?? '').toString(),
      clinicName: (json['clinicName'] ?? json['businessName'] ?? '').toString(),
      specialization: (json['specialization'] ?? '').toString(),
      qualification: (json['qualification'] ?? '').toString(),
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      consultationFee: (json['consultationFee'] as num?)?.toInt() ?? 0,
      bio: (json['bio'] ?? '').toString(),
      languages: rawLanguages is List
          ? rawLanguages
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      clinicAddress: (json['clinicAddress'] ?? json['address'] ?? '')
          .toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
      availableSlots: rawSlots is List
          ? rawSlots
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      acceptingPatients: json['acceptingPatients'] != false,
      verified: json['verified'] == true,
    );
  }

  Map<String, dynamic> toUpdateJson() => {
    'name': name,
    'clinicName': clinicName,
    'specialization': specialization,
    'qualification': qualification,
    'experienceYears': experienceYears,
    'consultationFee': consultationFee,
    'bio': bio,
    'languages': languages,
    'clinicAddress': clinicAddress,
    'availableSlots': availableSlots,
    'acceptingPatients': acceptingPatients,
  };
}

class DoctorProfileUpdate {
  const DoctorProfileUpdate({
    required this.name,
    required this.clinicName,
    required this.specialization,
    required this.qualification,
    required this.experienceYears,
    required this.consultationFee,
    required this.bio,
    required this.languages,
    required this.clinicAddress,
    required this.availableSlots,
    required this.acceptingPatients,
  });

  final String name;
  final String clinicName;
  final String specialization;
  final String qualification;
  final int experienceYears;
  final int consultationFee;
  final String bio;
  final List<String> languages;
  final String clinicAddress;
  final List<String> availableSlots;
  final bool acceptingPatients;

  Map<String, dynamic> toJson() => {
    'name': name,
    'clinicName': clinicName,
    'specialization': specialization,
    'qualification': qualification,
    'experienceYears': experienceYears,
    'consultationFee': consultationFee,
    'bio': bio,
    'languages': languages,
    'clinicAddress': clinicAddress,
    'availableSlots': availableSlots,
    'acceptingPatients': acceptingPatients,
  };
}

class DoctorAppointment {
  const DoctorAppointment({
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

  DoctorAppointment copyWith({String? status}) {
    return DoctorAppointment(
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

  factory DoctorAppointment.fromJson(Map<String, dynamic> json) {
    return DoctorAppointment(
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

DateTime? parseDoctorDate(String raw) {
  final direct = DateTime.tryParse(raw.trim());
  if (direct != null) return direct;
  final normalized = raw.trim().toUpperCase();
  final parts = normalized.split(RegExp(r'[- /]'));
  if (parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final year = int.tryParse(parts[2]);
  if (day == null || month == null || year == null) return null;
  return DateTime(year, month, day);
}

String prettyDoctorDate(String raw) {
  final date = parseDoctorDate(raw);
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

String decodeDoctorLanguages(Iterable<String> languages) => languages
    .map((item) => item.trim())
    .where((item) => item.isNotEmpty)
    .join(', ');

List<String> encodeDoctorLanguages(String raw) {
  final seen = <String>{};
  final result = <String>[];
  for (final part in raw.split(RegExp(r'[,\n]'))) {
    final cleaned = part.trim();
    if (cleaned.isEmpty) continue;
    final key = cleaned.toLowerCase();
    if (seen.add(key)) result.add(cleaned);
  }
  return result;
}
