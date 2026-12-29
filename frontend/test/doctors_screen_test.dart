import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/doctor_models.dart';
import 'package:emergency_app/screens/booking_screen.dart';
import 'package:emergency_app/screens/doctors_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/doctor_service.dart';

DoctorProfile _doctor({
  String uid = 'doc-1',
  String name = 'Dr Ananya Sharma',
  String clinicName = 'Heart Care Clinic',
  String specialization = 'Cardiology',
  List<String> slots = const ['09:00 AM', '10:30 AM'],
  bool acceptingPatients = true,
  int fee = 650,
}) {
  return DoctorProfile(
    uid: uid,
    name: name,
    clinicName: clinicName,
    specialization: specialization,
    qualification: 'MBBS, MD (Cardiology)',
    experienceYears: 12,
    consultationFee: fee,
    bio: 'Preventive heart care and follow-up consultations.',
    languages: const ['English', 'Hindi'],
    clinicAddress: '12 Park Street, Kolkata',
    phone: '+91 9876543210',
    availableSlots: slots,
    acceptingPatients: acceptingPatients,
    verified: true,
  );
}

class FakeDoctorService implements DoctorService {
  FakeDoctorService({
    List<DoctorProfile>? doctors,
    this.failuresBeforeSuccess = 0,
  }) : doctors = doctors ?? [];

  List<DoctorProfile> doctors;
  int failuresBeforeSuccess;
  int listCalls = 0;
  bool hideSuspended = false;

  @override
  Future<List<DoctorProfile>> listDoctors({
    String? query,
    String? specialization,
  }) async {
    listCalls += 1;
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess -= 1;
      throw const ApiException('Network unavailable.');
    }
    if (hideSuspended) return [];
    return List.of(doctors);
  }

  @override
  Future<DoctorProfile> getDoctor(String uid) async {
    return doctors.firstWhere((doctor) => doctor.uid == uid);
  }

  @override
  Future<DoctorProfile> getMyProfile() async => doctors.first;

  @override
  Future<DoctorProfile> updateMyProfile(DoctorProfileUpdate update) async {
    throw UnimplementedError();
  }

  @override
  Future<List<DoctorAppointment>> listMyAppointments() async => [];

  @override
  Future<DoctorAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    throw UnimplementedError();
  }
}

void main() {
  Future<void> pumpDoctors(
    WidgetTester tester,
    FakeDoctorService service,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: DoctorsScreen(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists verified doctors and filters by search and speciality', (
    tester,
  ) async {
    final service = FakeDoctorService(
      doctors: [
        _doctor(),
        _doctor(
          uid: 'doc-2',
          name: 'Dr Rohan Mehta',
          clinicName: 'Skin & Care',
          specialization: 'Dermatology',
          fee: 500,
        ),
      ],
    );
    await pumpDoctors(tester, service);

    expect(find.byKey(const Key('doctor-card-doc-1')), findsOneWidget);
    expect(find.byKey(const Key('doctor-card-doc-2')), findsOneWidget);
    expect(find.text('2 verified doctors'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('doctors-search')), 'rohan');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('doctor-card-doc-1')), findsNothing);
    expect(find.byKey(const Key('doctor-card-doc-2')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('doctors-search')), '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('doctors-filter-Cardiology')),
    );
    await tester.tap(find.byKey(const Key('doctors-filter-Cardiology')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('doctor-card-doc-1')), findsOneWidget);
    expect(find.byKey(const Key('doctor-card-doc-2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows honest empty state when no verified doctors exist', (
    tester,
  ) async {
    final service = FakeDoctorService(doctors: []);
    await pumpDoctors(tester, service);

    expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
    expect(find.text('No verified doctors yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows error then retries successfully', (tester) async {
    final service = FakeDoctorService(
      doctors: [_doctor()],
      failuresBeforeSuccess: 1,
    );
    await pumpDoctors(tester, service);

    expect(find.byKey(const Key('doctors-error')), findsOneWidget);
    expect(find.text('Network unavailable.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('doctors-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('doctor-card-doc-1')), findsOneWidget);
    expect(service.listCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens doctor details and books with provider id and slot', (
    tester,
  ) async {
    final service = FakeDoctorService(doctors: [_doctor()]);
    await pumpDoctors(tester, service);

    await tester.tap(find.byKey(const Key('doctor-card-doc-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('doctor-detail-sheet')), findsOneWidget);
    expect(find.text('Dr Ananya Sharma'), findsWidgets);
    expect(find.text('12 Park Street, Kolkata'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('doctor-slot-10:30 AM')));
    await tester.tap(find.byKey(const Key('doctor-slot-10:30 AM')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('doctor-book')));
    await tester.tap(find.byKey(const Key('doctor-book')));
    await tester.pumpAndSettle();

    final booking = tester.widget<BookingScreen>(find.byType(BookingScreen));
    expect(booking.providerId, 'doc-1');
    expect(booking.title, 'Dr Ananya Sharma');
    expect(booking.initialTime, '10:30 AM');
    expect(booking.availableSlots, ['09:00 AM', '10:30 AM']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disables booking when doctor has no published slots', (
    tester,
  ) async {
    final service = FakeDoctorService(doctors: [_doctor(slots: const [])]);
    await pumpDoctors(tester, service);

    await tester.tap(find.byKey(const Key('doctor-card-doc-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('doctor-book')));
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('doctor-book')),
    );
    expect(button.onPressed, isNull);
    expect(
      find.text('This doctor has not published appointment slots yet.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
