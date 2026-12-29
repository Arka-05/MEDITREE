import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/hospital_models.dart';
import 'package:emergency_app/screens/hospital_profile_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/hospital_service.dart';

HospitalProfile _profile({
  String name = 'City Care Hospital',
  String hospitalType = 'Private',
  int totalBeds = 120,
  int availableBeds = 30,
  int fee = 500,
  List<String> slots = const ['09:00 AM', '10:30 AM'],
  bool acceptingPatients = true,
}) {
  return HospitalProfile(
    uid: 'hospital-1',
    name: name,
    hospitalType: hospitalType,
    contactName: 'Hospital Administrator',
    phone: '+91 9876543210',
    address: '45 Health Road, Kolkata',
    bio: 'Multi-speciality care with 24x7 emergency support.',
    facilities: const ['Emergency', 'ICU'],
    specialties: const ['Cardiology'],
    totalBeds: totalBeds,
    availableBeds: availableBeds,
    emergencyAvailable: true,
    consultationFee: fee,
    availableSlots: slots,
    acceptingPatients: acceptingPatients,
    verified: true,
    email: 'hospital@example.com',
    registrationNumber: 'REG-12345',
  );
}

HospitalAppointment _appointment({
  String id = 'apt-1',
  String status = 'upcoming',
}) {
  return HospitalAppointment(
    id: id,
    patientName: 'Patient One',
    patientPhone: '+91 9876543210',
    patientAddress: '24 Park Street',
    title: 'City Care Hospital',
    subtitle: 'Private hospital',
    date: '2026-12-30',
    time: '10:30 AM',
    location: 'City Care Hospital - 45 Health Road',
    price: 'Rs. 500',
    status: status,
  );
}

class FakeHospitalProfileService implements HospitalService {
  FakeHospitalProfileService({
    HospitalProfile? profile,
    List<HospitalAppointment>? appointments,
    this.loadFailure,
  }) : profile = profile ?? _profile(),
       appointments = appointments ?? [_appointment()];

  HospitalProfile profile;
  List<HospitalAppointment> appointments;
  Object? loadFailure;
  final List<HospitalProfileUpdate> updates = [];
  final List<(String, String)> statusUpdates = [];

  @override
  Future<List<HospitalProfile>> listHospitals({
    String? query,
    String? hospitalType,
  }) async => [];

  @override
  Future<HospitalProfile> getHospital(String uid) async => profile;

  @override
  Future<HospitalProfile> getMyProfile() async {
    if (loadFailure != null) throw loadFailure!;
    return profile;
  }

  @override
  Future<HospitalProfile> updateMyProfile(HospitalProfileUpdate update) async {
    updates.add(update);
    profile = HospitalProfile(
      uid: profile.uid,
      name: update.name,
      hospitalType: update.hospitalType,
      contactName: update.contactName,
      phone: update.phone,
      address: update.address,
      bio: update.bio,
      facilities: update.facilities,
      specialties: update.specialties,
      totalBeds: update.totalBeds,
      availableBeds: update.availableBeds,
      emergencyAvailable: update.emergencyAvailable,
      consultationFee: update.consultationFee,
      availableSlots: update.availableSlots,
      acceptingPatients: update.acceptingPatients,
      verified: true,
      email: profile.email,
      registrationNumber: profile.registrationNumber,
    );
    return profile;
  }

  @override
  Future<List<HospitalAppointment>> listMyAppointments() async => appointments;

  @override
  Future<HospitalAppointment> updateMyAppointmentStatus(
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
    FakeHospitalProfileService service,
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
        home: HospitalProfileScreen(service: service),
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

  testWidgets('loads profile, validates beds and saves updates', (
    tester,
  ) async {
    final service = FakeHospitalProfileService();
    await pumpProfile(tester, service);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('hospital-profile-name')))
          .controller
          ?.text,
      'City Care Hospital',
    );

    await tester.enterText(
      find.byKey(const Key('hospital-profile-available-beds')),
      '200',
    );
    await scrollToBottom(tester);
    await tester.tap(find.byKey(const Key('hospital-profile-save')));
    await tester.pumpAndSettle();
    expect(
      find.text('Available beds cannot exceed total beds.'),
      findsOneWidget,
    );
    expect(service.updates, isEmpty);

    await tester.enterText(
      find.byKey(const Key('hospital-profile-available-beds')),
      '42',
    );
    await tester.enterText(
      find.byKey(const Key('hospital-profile-fee')),
      '650',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hospital-type-Trust')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hospital-type-Trust')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('hospital-slot-toggle-05:00 PM')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hospital-slot-toggle-05:00 PM')));
    await tester.pumpAndSettle();
    await scrollToBottom(tester);
    await tester.tap(find.byKey(const Key('hospital-profile-save')));
    await tester.pumpAndSettle();

    expect(service.updates, hasLength(1));
    final update = service.updates.single;
    expect(update.hospitalType, 'Trust');
    expect(update.availableBeds, 42);
    expect(update.consultationFee, 650);
    expect(update.availableSlots, ['09:00 AM', '10:30 AM', '05:00 PM']);
    expect(find.text('Hospital profile updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks an appointment completed and cancels with confirmation', (
    tester,
  ) async {
    final service = FakeHospitalProfileService(
      appointments: [
        _appointment(id: 'apt-1'),
        _appointment(id: 'apt-2'),
      ],
    );
    await pumpProfile(tester, service);

    await scrollToBottom(tester);
    await tester.tap(
      find.byKey(const Key('hospital-appointment-complete-apt-1')),
    );
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [('apt-1', 'completed')]);
    expect(find.text('Completed'), findsOneWidget);

    await scrollToBottom(tester);
    await tester.tap(
      find.byKey(const Key('hospital-appointment-cancel-apt-2')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cancel appointment?'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('hospital-appointment-confirm-cancel')),
    );
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [
      ('apt-1', 'completed'),
      ('apt-2', 'cancelled'),
    ]);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows access error for unapproved or non-hospital accounts', (
    tester,
  ) async {
    final service = FakeHospitalProfileService(
      loadFailure: const ApiException(
        'Only approved hospitals can access the hospital workspace.',
        statusCode: 403,
      ),
    );
    await pumpProfile(tester, service);

    expect(find.byKey(const Key('hospital-profile-error')), findsOneWidget);
    expect(find.text('Hospital access required'), findsOneWidget);
    expect(
      find.text('Only approved hospitals can access the hospital workspace.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
