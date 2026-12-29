const nurseSlotOptions = <String>[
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

const nurseServiceSuggestions = <String>[
  'Elder care',
  'Post-surgery care',
  'Night care',
  'Postnatal care',
  'Newborn support',
  'Medication support',
  'Mobility assistance',
  'Vitals monitoring',
  'Dementia care',
  'Physiotherapy support',
];

String nurseAppointmentStatusLabel(String status) {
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

class NurseProfile {
  const NurseProfile({
    required this.uid,
    required this.name,
    required this.agencyName,
    required this.qualification,
    required this.services,
    required this.experienceYears,
    required this.dailyRate,
    required this.bio,
    required this.languages,
    required this.serviceArea,
    required this.phone,
    required this.availableSlots,
    required this.acceptingPatients,
    required this.verified,
    this.email = '',
    this.registrationNumber = '',
  });

  final String uid;
  final String name;
  final String agencyName;
  final String qualification;
  final List<String> services;
  final int experienceYears;
  final int dailyRate;
  final String bio;
  final List<String> languages;
  final String serviceArea;
  final String phone;
  final String email;
  final String registrationNumber;
  final List<String> availableSlots;
  final bool acceptingPatients;
  final bool verified;

  bool get canBeBooked => acceptingPatients && availableSlots.isNotEmpty;

  String get displayName => name.trim().isEmpty ? 'Nurse' : name.trim();

  String get rateLabel =>
      dailyRate > 0 ? 'Rs. $dailyRate / day' : 'Rate not listed';

  String get experienceLabel => experienceYears == 1
      ? '1 year experience'
      : '$experienceYears years experience';

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'N';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  factory NurseProfile.fromJson(Map<String, dynamic> json) {
    final rawServices = json['services'];
    final rawLanguages = json['languages'];
    final rawSlots = json['availableSlots'];
    return NurseProfile(
      uid: (json['uid'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['contactName'] ?? '').toString(),
      agencyName: (json['agencyName'] ?? json['businessName'] ?? '').toString(),
      qualification: (json['qualification'] ?? '').toString(),
      services: rawServices is List
          ? rawServices
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      dailyRate: (json['dailyRate'] as num?)?.toInt() ?? 0,
      bio: (json['bio'] ?? '').toString(),
      languages: rawLanguages is List
          ? rawLanguages
                .map((item) => item.toString().trim())
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      serviceArea: (json['serviceArea'] ?? json['address'] ?? '').toString(),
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
}

class NurseProfileUpdate {
  const NurseProfileUpdate({
    required this.name,
    required this.agencyName,
    required this.qualification,
    required this.services,
    required this.experienceYears,
    required this.dailyRate,
    required this.bio,
    required this.languages,
    required this.serviceArea,
    required this.availableSlots,
    required this.acceptingPatients,
  });

  final String name;
  final String agencyName;
  final String qualification;
  final List<String> services;
  final int experienceYears;
  final int dailyRate;
  final String bio;
  final List<String> languages;
  final String serviceArea;
  final List<String> availableSlots;
  final bool acceptingPatients;

  Map<String, dynamic> toJson() => {
    'name': name,
    'agencyName': agencyName,
    'qualification': qualification,
    'services': services,
    'experienceYears': experienceYears,
    'dailyRate': dailyRate,
    'bio': bio,
    'languages': languages,
    'serviceArea': serviceArea,
    'availableSlots': availableSlots,
    'acceptingPatients': acceptingPatients,
  };
}

class NurseAppointment {
  const NurseAppointment({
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

  NurseAppointment copyWith({String? status}) {
    return NurseAppointment(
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

  factory NurseAppointment.fromJson(Map<String, dynamic> json) {
    return NurseAppointment(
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

DateTime? parseNurseDate(String raw) {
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

String prettyNurseDate(String raw) {
  final date = parseNurseDate(raw);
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

List<String> encodeNurseLanguages(String raw) {
  final seen = <String>{};
  final result = <String>[];
  for (final part in raw.split(RegExp(r'[,/]'))) {
    final value = part.trim();
    if (value.isEmpty) continue;
    if (seen.add(value.toLowerCase())) result.add(value);
  }
  return result;
}
