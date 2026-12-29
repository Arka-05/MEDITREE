import 'package:flutter/material.dart';

import 'app_models.dart';
import 'app_theme.dart';

const sampleUser = UserProfile(
  name: 'Aritra Sen',
  email: 'aritra.sen@email.com',
  phone: '+91 98765 43210',
  address: '24, Palm Grove Residency, Salt Lake, Kolkata',
  bloodGroup: 'O+',
  memberSince: 'Member since 2022',
);

const serviceItems = <ServiceItem>[
  ServiceItem(
    type: ServiceType.ambulance,
    title: 'Ambulance',
    description: '24/7 rapid response with live tracking',
    primary: AppColors.ambulanceRed,
    secondary: Color(0xFFFF6B73),
  ),
  ServiceItem(
    type: ServiceType.doctors,
    title: 'Doctors',
    description: 'Emergency & routine doctor visits',
    primary: AppColors.doctorPurple,
    secondary: Color(0xFFA694F2),
  ),
  ServiceItem(
    type: ServiceType.hospitals,
    title: 'Hospitals',
    description: 'Nearby beds, distance & hospital type',
    primary: AppColors.hospitalBlue,
    secondary: Color(0xFF67C9F2),
  ),
  ServiceItem(
    type: ServiceType.pharmacy,
    title: 'Pharmacy',
    description: 'Medicines delivered to your doorstep',
    primary: AppColors.pharmacyGreen,
    secondary: Color(0xFF5DD9B3),
  ),
  ServiceItem(
    type: ServiceType.nurses,
    title: 'Nurses (Aya)',
    description: 'Trusted home care & assistance',
    primary: AppColors.doctorPurple,
    secondary: AppColors.purpleLight,
  ),
  ServiceItem(
    type: ServiceType.tests,
    title: 'Medical Tests & Diagnostics',
    description: 'Lab tests with home sample collection',
    primary: Color(0xFFF43F5E),
    secondary: Color(0xFFFB7185),
  ),
];

const benefits = <Benefit>[
  Benefit(
    title: 'Quick Booking',
    description: 'Care in a few taps',
    icon: Icons.bolt_rounded,
    color: Color(0xFFF59E0B),
  ),
  Benefit(
    title: 'Verified Doctors',
    description: 'Trusted specialists',
    icon: Icons.verified_user_rounded,
    color: AppColors.hospitalBlue,
  ),
  Benefit(
    title: 'Secure Reports',
    description: 'Encrypted & private',
    icon: Icons.lock_rounded,
    color: AppColors.emerald,
  ),
  Benefit(
    title: '24x7 Support',
    description: 'Always by your side',
    icon: Icons.support_agent_rounded,
    color: AppColors.doctorPurple,
  ),
];

List<Appointment> seedAppointments() {
  final now = DateTime.now();
  return [
    Appointment(
      id: 'APT-1001',
      service: ServiceType.doctors,
      title: 'Cardiology Follow-up',
      subtitle: 'Dr. Ananya Sharma',
      date: now.add(const Duration(days: 1)),
      time: '10:30 AM',
      location: 'MediTree Heart Centre, Sector 5',
      price: 'Rs. 499',
    ),
    Appointment(
      id: 'APT-1002',
      service: ServiceType.tests,
      title: 'Full Body Health Checkup',
      subtitle: 'CityCare Diagnostics',
      date: now.subtract(const Duration(days: 26)),
      time: '08:00 AM',
      location: 'Home sample collection',
      price: 'Rs. 1,499',
      status: AppointmentStatus.completed,
    ),
    Appointment(
      id: 'APT-1003',
      service: ServiceType.nurses,
      title: 'Post-surgery Care',
      subtitle: 'Sunita Devi - Senior Aya',
      date: now.subtract(const Duration(days: 63)),
      time: '07:00 PM',
      location: 'Home visit',
      price: 'Rs. 899',
      status: AppointmentStatus.completed,
    ),
  ];
}

List<MedicalReport> seedReports() {
  return const [
    MedicalReport(
      id: 'RPT-2031',
      title: 'Full Body Health Checkup',
      lab: 'CityCare Diagnostics',
      category: 'Pathology',
      date: '12 Nov 2026',
      status: 'Ready',
      summary: 'Your overall health indicators are within the healthy range. Vitamin D is slightly low and can be improved with sunlight exposure and a prescribed supplement.',
      parameters: [
        ReportParameter(
          name: 'Hemoglobin',
          value: '14.2 g/dL',
          reference: '13.0 - 17.0 g/dL',
        ),
        ReportParameter(
          name: 'Fasting Glucose',
          value: '92 mg/dL',
          reference: '70 - 100 mg/dL',
        ),
        ReportParameter(
          name: 'Total Cholesterol',
          value: '196 mg/dL',
          reference: '125 - 200 mg/dL',
        ),
        ReportParameter(
          name: 'Vitamin D',
          value: '18 ng/mL',
          reference: '30 - 100 ng/mL',
          flag: ReportFlag.low,
        ),
        ReportParameter(
          name: 'Creatinine',
          value: '0.9 mg/dL',
          reference: '0.7 - 1.3 mg/dL',
        ),
      ],
    ),
    MedicalReport(
      id: 'RPT-2028',
      title: 'Lipid Profile',
      lab: 'Nova Pathology Lab',
      category: 'Pathology',
      date: '28 Oct 2026',
      status: 'Ready',
      summary: 'Cholesterol levels are well controlled. Continue your current diet and activity routine.',
      parameters: [
        ReportParameter(
          name: 'LDL Cholesterol',
          value: '104 mg/dL',
          reference: '0 - 130 mg/dL',
        ),
        ReportParameter(
          name: 'HDL Cholesterol',
          value: '48 mg/dL',
          reference: '40 - 60 mg/dL',
        ),
        ReportParameter(
          name: 'Triglycerides',
          value: '142 mg/dL',
          reference: '0 - 150 mg/dL',
        ),
      ],
    ),
    MedicalReport(
      id: 'RPT-2044',
      title: 'Thyroid Profile',
      lab: 'MediTree Labs',
      category: 'Hormones',
      date: '09 Dec 2026',
      status: 'Pending',
      summary: 'Your sample has been received and is being processed. The report will be available within 12 hours.',
      parameters: [],
    ),
    MedicalReport(
      id: 'RPT-2019',
      title: 'Chest X-Ray',
      lab: 'MediTree Imaging',
      category: 'Radiology',
      date: '02 Sep 2026',
      status: 'Ready',
      summary: 'Lungs are clear with no signs of infection. Heart size appears normal.',
      parameters: [],
    ),
  ];
}

List<AppNotification> seedNotifications() {
  return const [
    AppNotification(
      id: 'NTF-1',
      title: 'Appointment confirmed',
      message: 'Your cardiology follow-up with Dr. Ananya Sharma is confirmed for tomorrow at 10:30 AM.',
      time: '12 min ago',
      type: AppNotificationType.appointment,
    ),
    AppNotification(
      id: 'NTF-2',
      title: 'Report is ready',
      message: 'Your Full Body Health Checkup report is now available to view.',
      time: '2 hours ago',
      type: AppNotificationType.report,
    ),
    AppNotification(
      id: 'NTF-3',
      title: '20% off on lab tests',
      message: 'Book any full body checkup this week and save 20%. Home collection included.',
      time: 'Yesterday',
      type: AppNotificationType.offer,
    ),
    AppNotification(
      id: 'NTF-4',
      title: 'Stay protected this season',
      message: 'Flu shots are now available at all MediTree partner clinics.',
      time: '2 days ago',
      type: AppNotificationType.system,
      read: true,
    ),
  ];
}

const testCatalog = ServiceCatalogConfig(
  type: ServiceType.tests,
  title: 'Medical Tests & Diagnostics',
  tagline: 'Lab quality, from home',
  description: 'Book diagnostic tests with free home sample collection and secure digital reports.',
  primary: Color(0xFFF43F5E),
  secondary: Color(0xFFFB7185),
  filters: ['All', 'Popular', 'Fasting', 'Home collection'],
  actionLabel: 'Book test',
  entries: [
    CatalogEntry(
      title: 'Full Body Health Checkup',
      subtitle: '68 tests - reports in 24 hours',
      icon: Icons.health_and_safety_rounded,
      price: 'Rs. 1,499',
      badge: 'Most popular',
      tags: ['Popular', 'Fasting', 'Home collection'],
      rating: 4.9,
      availableLabs: [
        'CityCare Diagnostics',
        'Nova Pathology Lab',
        'MediTree Labs',
      ],
      homeCollectionAvailable: true,
      medicineInfo: 'Comprehensive health screening with 68 parameters.',
    ),
    CatalogEntry(
      title: 'Diabetes Care Panel',
      subtitle: '12 tests - reports in 12 hours',
      icon: Icons.bloodtype_rounded,
      price: 'Rs. 499',
      badge: 'Save 30%',
      tags: ['Popular', 'Fasting'],
      rating: 4.8,
      availableLabs: ['CityCare Diagnostics', 'MediTree Labs'],
      homeCollectionAvailable: false,
      medicineInfo:
          'Glucose and diabetes markers for monitoring and diagnosis support.',
    ),
    CatalogEntry(
      title: 'Thyroid Profile',
      subtitle: '5 tests - reports in 12 hours',
      icon: Icons.science_rounded,
      price: 'Rs. 349',
      badge: 'Home collection',
      tags: ['Home collection'],
      rating: 4.7,
      availableLabs: ['Nova Pathology Lab', 'MediTree Labs'],
      homeCollectionAvailable: true,
      medicineInfo: 'TSH, T3 and T4 profile for thyroid function assessment.',
    ),
    CatalogEntry(
      title: 'Vitamin & Mineral Panel',
      subtitle: '8 tests - reports in 24 hours',
      icon: Icons.wb_sunny_rounded,
      price: 'Rs. 899',
      badge: 'Wellness',
      tags: ['Home collection'],
      rating: 4.8,
      availableLabs: ['CityCare Diagnostics', 'Nova Pathology Lab'],
      homeCollectionAvailable: true,
      medicineInfo:
          'Checks key vitamins and minerals including Vitamin D and B12.',
    ),
  ],
);

ServiceCatalogConfig? catalogFor(ServiceType type) {
  switch (type) {
    case ServiceType.doctors:
    case ServiceType.hospitals:
    case ServiceType.pharmacy:
    case ServiceType.nurses:
      return null;
    case ServiceType.tests:
      return testCatalog;
    case ServiceType.ambulance:
      return null;
  }
}

List<Color> serviceGradient(ServiceType type) {
  final item = serviceItems.firstWhere(
    (element) => element.type == type,
    orElse: () => serviceItems.first,
  );
  return [item.primary, item.secondary];
}

const emergencyTips = <String, String>{
  'CPR basics':
      'Place the heel of your hand at the centre of the chest, '
      'push hard and fast at 100-120 compressions per minute until help arrives.',
  'Control bleeding':
      'Apply firm, direct pressure with a clean cloth. '
      'Keep the injured area elevated and do not remove the cloth if it soaks through.',
  'Burns first aid':
      'Cool the burn under running water for 20 minutes. '
      'Cover with a clean, non-stick dressing and avoid ice or home remedies.',
};

const bookingTimeSlots = [
  '09:00 AM',
  '10:30 AM',
  '12:00 PM',
  '02:30 PM',
  '04:00 PM',
  '06:30 PM',
];

Color serviceColor(ServiceType type) => serviceGradient(type).first;

Color softColor(Color color, [double alpha = 0.12]) =>
    color.withValues(alpha: alpha);

const royalGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.royal, Color(0xFF2563EB), AppColors.sky],
);

const homeBackgroundGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFE8FFF7), Color(0xFFDDF8EE)],
);

const headerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFCFF5E8), Color(0xFFB8F3E5)],
);
