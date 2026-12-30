import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_models.dart';
import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/screens/booking_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/widgets/gradient_button.dart';

class _FakeAppState extends AppState {
  _FakeAppState({required super.initialUser});

  final List<Appointment> submitted = [];
  Completer<Appointment>? pendingCompleter;
  Object? errorToThrow;

  @override
  Future<Appointment> addAppointment(Appointment appointment) async {
    submitted.add(appointment);
    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return appointment;
  }
}

UserProfile _testUser({
  String name = 'Aritra Mondal',
  String phone = '9876543210',
  String address = '12 Park Street, Kolkata',
}) {
  return UserProfile(
    name: name,
    email: 'aritra@example.com',
    phone: phone,
    address: address,
    bloodGroup: 'O+',
    memberSince: '2026',
  );
}

void main() {
  group('Appointment visitType serialization', () {
    test('omits visitType when null and includes it when set', () {
      final date = DateTime(2026, 12, 31);
      final withoutVisitType = Appointment(
        id: 'APT-1',
        service: ServiceType.doctors,
        title: 'General Consultation',
        subtitle: 'Dr. Sen',
        date: date,
        time: '10:00 AM',
        location: 'City Clinic',
        price: 'Rs. 499',
      );
      expect(withoutVisitType.toApiJson().containsKey('visitType'), isFalse);

      final withVisitType = Appointment(
        id: 'APT-2',
        service: ServiceType.tests,
        title: 'CBC Test',
        subtitle: 'Blood panel',
        date: date,
        time: '08:00 AM',
        location: 'CityCare Diagnostics',
        visitType: 'Home Sample Collection',
        price: 'Rs. 299',
      );
      final json = withVisitType.toApiJson();
      expect(json['visitType'], 'Home Sample Collection');
      expect(json['location'], 'CityCare Diagnostics');

      final parsed = Appointment.fromApiJson({
        ...json,
        'id': 'APT-2',
        'status': 'upcoming',
      });
      expect(parsed.visitType, 'Home Sample Collection');
      expect(
        parsed.copyWith(status: AppointmentStatus.cancelled).visitType,
        'Home Sample Collection',
      );
    });
  });

  group('GradientButton loading state', () {
    testWidgets('shows spinner and disables tap while loading', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: GradientButton(
              label: 'Confirming...',
              loading: true,
              onPressed: () => taps++,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(GradientButton));
      await tester.pump();
      expect(taps, 0);
    });
  });

  group('BookingScreen test booking flow', () {
    Future<void> openBooking(
      WidgetTester tester, {
      required _FakeAppState state,
      required BookingScreen screen,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => screen),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows validation snackbar when patient name is missing', (
      tester,
    ) async {
      final state = _FakeAppState(initialUser: _testUser(name: ''));
      await openBooking(
        tester,
        state: state,
        screen: const BookingScreen(
          serviceType: ServiceType.tests,
          title: 'CBC Test',
          subtitle: 'Blood panel',
          price: 'Rs. 299',
          labOptions: ['CityCare Diagnostics'],
        ),
      );

      await tester.tap(find.text('Confirm booking'));
      await tester.pump();

      expect(find.text('Please enter the patient name'), findsWidgets);
      expect(state.submitted, isEmpty);
    });

    testWidgets('blocks test booking when no laboratory is available', (
      tester,
    ) async {
      final state = _FakeAppState(initialUser: _testUser());
      await openBooking(
        tester,
        state: state,
        screen: const BookingScreen(
          serviceType: ServiceType.tests,
          title: 'CBC Test',
          subtitle: 'Blood panel',
          price: 'Rs. 299',
        ),
      );

      await tester.tap(find.text('Confirm booking'));
      await tester.pump();

      expect(find.text('Please select a laboratory'), findsOneWidget);
      expect(state.submitted, isEmpty);
    });

    testWidgets('submits exact test payload, shows loading, and pops on success', (
      tester,
    ) async {
      final state = _FakeAppState(initialUser: _testUser());
      final completer = Completer<Appointment>();
      state.pendingCompleter = completer;

      await openBooking(
        tester,
        state: state,
        screen: const BookingScreen(
          serviceType: ServiceType.tests,
          title: 'CBC Test',
          subtitle: 'Blood panel',
          price: 'Rs. 299',
          labOptions: ['CityCare Diagnostics', 'MediTree Labs'],
        ),
      );

      await tester.tap(find.text('MediTree Labs'));
      await tester.pump();
      await tester.tap(find.text('Visit Centre'));
      await tester.pump();

      await tester.tap(find.text('Confirm booking'));
      await tester.pump();

      expect(find.text('Confirming...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(state.submitted, hasLength(1));

      final sent = state.submitted.single;
      expect(sent.service, ServiceType.tests);
      expect(sent.location, 'MediTree Labs');
      expect(sent.visitType, 'Visit Centre');
      expect(sent.toApiJson()['visitType'], 'Visit Centre');
      expect(sent.toApiJson()['location'], 'MediTree Labs');

      completer.complete(sent);
      await tester.pumpAndSettle();

      expect(find.text('Open'), findsOneWidget);
      expect(find.textContaining('Booking confirmed: CBC Test'), findsOneWidget);
    });

    testWidgets('shows API error and stays on screen when booking fails', (
      tester,
    ) async {
      final state = _FakeAppState(initialUser: _testUser())
        ..errorToThrow = const ApiException('Server unavailable', statusCode: 503);

      await openBooking(
        tester,
        state: state,
        screen: const BookingScreen(
          serviceType: ServiceType.tests,
          title: 'CBC Test',
          subtitle: 'Blood panel',
          price: 'Rs. 299',
          labOptions: ['CityCare Diagnostics'],
        ),
      );

      await tester.tap(find.text('Confirm booking'));
      await tester.pumpAndSettle();

      expect(find.text('Server unavailable'), findsOneWidget);
      expect(find.text('Confirm booking'), findsOneWidget);
      expect(find.byType(BookingScreen), findsOneWidget);
    });
  });
}
