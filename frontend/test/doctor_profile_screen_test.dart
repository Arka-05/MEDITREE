import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/doctor_models.dart';
import 'package:emergency_app/screens/doctor_profile_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/doctor_service.dart';

DoctorProfile _profile({
  String name = 'Dr Ananya Sharma',
  String specialization = 'Cardiology',
  int fee = 650,
  List<String> slots = const ['09:00 AM', '10:30 AM'],
}) {
  return DoctorProfile(
    uid: 'doctor-1',
    name: name,
    clinicName: 'Heart Care Clinic',
    specialization: specialization,
    qualification: 'MBBS, MD (Cardiology)',
    experienceYears: 12,
    consultationFee: fee,
    bio: 'Preventive heart care.',
    languages: const ['English', 'Hindi'],
    clinicAddress: '12 Park Street, Kolkata',
    phone: '+91 9876543210',
    email: 'doctor@example.com',
    registrationNumber: 'REG-12345',
    availableSlots: slots,
    acceptingPatients: true,
    verified: true,
  );
}

DoctorAppointment _appointment({
  String id = 'apt-1',
  String status = 'upcoming',
}) {
  return DoctorAppointment(
    id: id,
    patientName: 'Patient One',
    patientPhone: '+91 9876543210',
    patientAddress: '24 Park Street',
    title: 'Dr Ananya Sharma',
    subtitle: 'Cardiology',
    date: '2026-12-30',
    time: '10:30 AM',
    location: 'In-clinic - 24 Park Street',
    price: 'Rs. 650',
    status: status,
  );
}

class FakeDoctorProfileService implements DoctorService {
  FakeDoctorProfileService({
    DoctorProfile? profile,
    List<DoctorAppointment>? appointments,
    this.loadFailure,
  }) : profile = profile ?? _profile(),
       appointments = appointments ?? [_appointment()];

  DoctorProfile profile;
  List<DoctorAppointment> appointments;
  Object? loadFailure;
  final List<DoctorProfileUpdate> updates = [];
  final List<(String, String)> statusUpdates = [];

  @override
  Future<List<DoctorProfile>> listDoctors({
    String? query,
    String? specialization,
  }) async => [];

  @override
  Future<DoctorProfile> getDoctor(String uid) async => profile;

  @override
  Future<DoctorProfile> getMyProfile() async {
    if (loadFailure != null) throw loadFailure!;
    return profile;
  }

  @override
  Future<DoctorProfile> updateMyProfile(DoctorProfileUpdate update) async {
    updates.add(update);
    profile = DoctorProfile(
      uid: profile.uid,
      name: update.name,
      clinicName: update.clinicName,
      specialization: update.specialization,
      qualification: update.qualification,
      experienceYears: update.experienceYears,
      consultationFee: update.consultationFee,
      bio: update.bio,
      languages: update.languages,
      clinicAddress: update.clinicAddress,
      phone: profile.phone,
      email: profile.email,
      registrationNumber: profile.registrationNumber,
      availableSlots: update.availableSlots,
      acceptingPatients: update.acceptingPatients,
      verified: true,
    );
    return profile;
  }

  @override
  Future<List<DoctorAppointment>> listMyAppointments() async => appointments;

  @override
  Future<DoctorAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    statusUpdates.add((id, status));
    final index = appointments.indexWhere((item) => item.id == id);
    final updated = appointments[index].copyWith(status: status);
    appointments[index] = updated;
    return updated;
  }
}

void main() {
  Future<void> pumpProfile(
    WidgetTester tester,
    FakeDoctorProfileService service,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: DoctorProfileScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollToBottom(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  testWidgets('loads profile, validates required fields and saves updates', (
    tester,
  ) async {
    final service = FakeDoctorProfileService();
    await pumpProfile(tester, service);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('doctor-profile-name')))
          .controller
          ?.text,
      'Dr Ananya Sharma',
    );

    await tester.enterText(
      find.byKey(const Key('doctor-profile-specialization')),
      '',
    );
    await scrollToBottom(tester);
    await tester.tap(find.byKey(const Key('doctor-profile-save')));
    await tester.pumpAndSettle();
    expect(find.text('Specialization is required'), findsOneWidget);
    expect(service.updates, isEmpty);

    await tester.enterText(
      find.byKey(const Key('doctor-profile-specialization')),
      'Cardiology',
    );
    await tester.enterText(find.byKey(const Key('doctor-profile-fee')), '750');
    await tester.enterText(
      find.byKey(const Key('doctor-profile-languages')),
      'English, Bengali, english',
    );
    await scrollToBottom(tester);
    await tester.tap(find.byKey(const Key('doctor-slot-toggle-05:00 PM')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('doctor-profile-save')));
    await tester.pumpAndSettle();

    expect(service.updates, hasLength(1));
    final update = service.updates.single;
    expect(update.consultationFee, 750);
    expect(update.languages, ['English', 'Bengali']);
    expect(update.availableSlots, ['09:00 AM', '10:30 AM', '05:00 PM']);
    expect(find.text('Doctor profile updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks an appointment completed and cancels with confirmation', (
    tester,
  ) async {
    final service = FakeDoctorProfileService(
      appointments: [
        _appointment(id: 'apt-1'),
        _appointment(id: 'apt-2'),
      ],
    );
    await pumpProfile(tester, service);

    await scrollToBottom(tester);
    await tester.tap(
      find.byKey(const Key('doctor-appointment-complete-apt-1')),
    );
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [('apt-1', 'completed')]);
    expect(find.text('Completed'), findsOneWidget);

    await scrollToBottom(tester);
    await tester.tap(find.byKey(const Key('doctor-appointment-cancel-apt-2')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel appointment?'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('doctor-appointment-confirm-cancel')),
    );
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [
      ('apt-1', 'completed'),
      ('apt-2', 'cancelled'),
    ]);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows access error for unapproved or non-doctor accounts', (
    tester,
  ) async {
    final service = FakeDoctorProfileService(
      loadFailure: const ApiException(
        'Only approved doctors can access the doctor workspace.',
        statusCode: 403,
      ),
    );
    await pumpProfile(tester, service);

    expect(find.byKey(const Key('doctor-profile-error')), findsOneWidget);
    expect(find.text('Doctor access required'), findsOneWidget);
    expect(
      find.text('Only approved doctors can access the doctor workspace.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
