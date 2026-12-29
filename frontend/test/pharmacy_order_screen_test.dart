import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/pharmacy_models.dart';
import 'package:emergency_app/screens/pharmacy_order_screen.dart';

void main() {
  testWidgets('requires a verified prescription before ordering Rx medicine', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    const pharmacy = PharmacyProfile(
      uid: 'pharm-1',
      name: 'Wellness Pharmacy',
      phone: '+91 9876543210',
      address: '18 Market Road, Kolkata',
      bio: 'Trusted pharmacy.',
      deliveryAvailable: true,
      deliveryRadiusKm: 5,
      openingHours: '24x7',
      acceptingOrders: true,
      verified: true,
      medicineCount: 1,
      inStockMedicineCount: 1,
    );
    const medicine = PharmacyMedicine(
      id: 'med-rx',
      name: 'Amoxicillin 500 mg',
      description: 'Antibiotic capsule',
      category: 'Antibiotics',
      priceRupees: 95,
      inStock: true,
      requiresPrescription: true,
      unitLabel: 'strip',
    );
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(
          home: PharmacyOrderScreen(pharmacy: pharmacy, medicine: medicine),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Wellness Pharmacy'), findsOneWidget);
    expect(find.text('Amoxicillin 500 mg'), findsOneWidget);
    expect(
      find.text('Prescription required for this medicine.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Patient One',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone number'),
      '+91 9876543210',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Delivery address'),
      '24 Park Street, Kolkata',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Place order'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Place order'));
    await tester.pump();
    expect(
      find.text('Upload and verify a valid prescription before ordering.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
