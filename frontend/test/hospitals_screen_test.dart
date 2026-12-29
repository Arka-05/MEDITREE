import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/hospital_models.dart';
import 'package:emergency_app/screens/booking_screen.dart';
import 'package:emergency_app/screens/hospitals_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/hospital_service.dart';

HospitalProfile _hospital({
  String uid = 'hosp-1',
  String name = 'City Care Hospital',
  String hospitalType = 'Private',
  String address = '12 Park Street, Kolkata',
  List<String> slots = const ['09:00 AM', '10:30 AM'],
  List<String> facilities = const ['Emergency', 'ICU'],
  bool acceptingPatients = true,
  bool emergencyAvailable = true,
}) {
  return HospitalProfile(
    uid: uid,
    name: name,
    hospitalType: hospitalType,
    contactName: 'Hospital Admin',
    phone: '+91 33 4000 1122',
    address: address,
    bio: 'Multi-speciality hospital with 24x7 emergency support.',
    facilities: facilities,
    specialties: const ['Cardiology', 'Orthopedics'],
    totalBeds: 120,
    availableBeds: 30,
    emergencyAvailable: emergencyAvailable,
    consultationFee: 500,
    availableSlots: slots,
    acceptingPatients: acceptingPatients,
    verified: true,
  );
}

class FakeHospitalService implements HospitalService {
  FakeHospitalService({
    List<HospitalProfile>? hospitals,
    this.failuresBeforeSuccess = 0,
  }) : hospitals = hospitals ?? [];

  List<HospitalProfile> hospitals;
  int failuresBeforeSuccess;
  int listCalls = 0;

  @override
  Future<List<HospitalProfile>> listHospitals({
    String? query,
    String? hospitalType,
  }) async {
    listCalls += 1;
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess -= 1;
      throw const ApiException('Network unavailable.');
    }
    return List.of(hospitals);
  }

  @override
  Future<HospitalProfile> getHospital(String uid) async {
    return hospitals.firstWhere((hospital) => hospital.uid == uid);
  }

  @override
  Future<HospitalProfile> getMyProfile() async => hospitals.first;

  @override
  Future<HospitalProfile> updateMyProfile(HospitalProfileUpdate update) async {
    throw UnimplementedError();
  }

  @override
  Future<List<HospitalAppointment>> listMyAppointments() async => [];

  @override
  Future<HospitalAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    throw UnimplementedError();
  }
}

void main() {
  Future<void> pumpHospitals(
    WidgetTester tester,
    FakeHospitalService service,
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
          home: HospitalsScreen(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists verified hospitals and filters by search and type', (
    tester,
  ) async {
    final service = FakeHospitalService(
      hospitals: [
        _hospital(),
        _hospital(
          uid: 'hosp-2',
          name: 'LifeLine Government Hospital',
          hospitalType: 'Government',
          address: 'NH-12, Bidhannagar',
          slots: const [],
          emergencyAvailable: false,
        ),
      ],
    );
    await pumpHospitals(tester, service);

    expect(find.byKey(const Key('hospital-card-hosp-1')), findsOneWidget);
    expect(find.byKey(const Key('hospital-card-hosp-2')), findsOneWidget);
    expect(find.text('2 verified hospitals'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('hospitals-search')),
      'lifeline',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hospital-card-hosp-1')), findsNothing);
    expect(find.byKey(const Key('hospital-card-hosp-2')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('hospitals-search')), '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('hospitals-filter-Government')),
    );
    await tester.tap(find.byKey(const Key('hospitals-filter-Government')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hospital-card-hosp-1')), findsNothing);
    expect(find.byKey(const Key('hospital-card-hosp-2')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows honest empty state when no verified hospitals exist', (
    tester,
  ) async {
    final service = FakeHospitalService(hospitals: []);
    await pumpHospitals(tester, service);

    expect(find.byKey(const Key('hospitals-empty')), findsOneWidget);
    expect(find.text('No verified hospitals yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows error then retries successfully', (tester) async {
    final service = FakeHospitalService(
      hospitals: [_hospital()],
      failuresBeforeSuccess: 1,
    );
    await pumpHospitals(tester, service);

    expect(find.byKey(const Key('hospitals-error')), findsOneWidget);
    expect(find.text('Network unavailable.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hospitals-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hospital-card-hosp-1')), findsOneWidget);
    expect(service.listCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'opens hospital details and requests appointment with provider id',
    (tester) async {
      final service = FakeHospitalService(hospitals: [_hospital()]);
      await pumpHospitals(tester, service);

      await tester.tap(find.byKey(const Key('hospital-card-hosp-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hospital-detail-sheet')), findsOneWidget);
      expect(find.text('City Care Hospital'), findsWidgets);
      expect(find.text('12 Park Street, Kolkata'), findsWidgets);
      expect(find.text('30 of 120 beds available'), findsWidgets);
      expect(find.text('ICU'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('hospital-slot-10:30 AM')),
      );
      await tester.tap(find.byKey(const Key('hospital-slot-10:30 AM')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('hospital-book')));
      await tester.tap(find.byKey(const Key('hospital-book')));
      await tester.pumpAndSettle();

      final booking = tester.widget<BookingScreen>(find.byType(BookingScreen));
      expect(booking.providerId, 'hosp-1');
      expect(booking.title, 'City Care Hospital');
      expect(booking.initialTime, '10:30 AM');
      expect(booking.availableSlots, ['09:00 AM', '10:30 AM']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disables booking when hospital has no published slots', (
    tester,
  ) async {
    final service = FakeHospitalService(
      hospitals: [_hospital(slots: const [])],
    );
    await pumpHospitals(tester, service);

    await tester.tap(find.byKey(const Key('hospital-card-hosp-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hospital-book')));
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('hospital-book')),
    );
    expect(button.onPressed, isNull);
    expect(
      find.text('This hospital has not published appointment slots yet.'),
      findsOneWidget,
    );
    expect(
      find.text('Booking opens once the hospital publishes availability.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('disables booking when hospital is not accepting requests', (
    tester,
  ) async {
    final service = FakeHospitalService(
      hospitals: [_hospital(acceptingPatients: false)],
    );
    await pumpHospitals(tester, service);

    await tester.tap(find.byKey(const Key('hospital-card-hosp-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hospital-book')));
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('hospital-book')),
    );
    expect(button.onPressed, isNull);
    expect(
      find.text(
        'This hospital is not accepting new appointment requests right now.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
