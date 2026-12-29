import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/pharmacy_models.dart';
import 'package:emergency_app/screens/pharmacies_screen.dart';
import 'package:emergency_app/screens/pharmacy_order_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/pharmacy_service.dart';

PharmacyProfile _pharmacy({
  String uid = 'pharm-1',
  String name = 'Wellness Pharmacy',
  String address = '18 Market Road, Kolkata',
  bool acceptingOrders = true,
  bool deliveryAvailable = true,
}) {
  return PharmacyProfile(
    uid: uid,
    name: name,
    phone: '+91 9876543210',
    address: address,
    bio: 'Neighbourhood pharmacy with home delivery.',
    deliveryAvailable: deliveryAvailable,
    deliveryRadiusKm: 5,
    openingHours: '08:00 AM - 10:00 PM',
    acceptingOrders: acceptingOrders,
    verified: true,
    medicineCount: 2,
    inStockMedicineCount: 1,
  );
}

PharmacyMedicine _medicine({
  String id = 'med-1',
  String name = 'Paracetamol 650 mg',
  int priceRupees = 35,
  bool inStock = true,
  bool requiresPrescription = false,
}) {
  return PharmacyMedicine(
    id: id,
    name: name,
    description: 'Fever and pain relief',
    category: 'Fever & Pain',
    priceRupees: priceRupees,
    inStock: inStock,
    requiresPrescription: requiresPrescription,
    unitLabel: 'strip',
  );
}

class FakePharmacyListService implements PharmacyService {
  FakePharmacyListService({
    List<PharmacyProfile>? pharmacies,
    Map<String, PharmacyDetail>? details,
    this.failuresBeforeSuccess = 0,
  }) : pharmacies = pharmacies ?? [],
       details = details ?? {};

  List<PharmacyProfile> pharmacies;
  Map<String, PharmacyDetail> details;
  int failuresBeforeSuccess;
  int listCalls = 0;

  @override
  Future<List<PharmacyProfile>> listPharmacies({String? query}) async {
    listCalls += 1;
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess -= 1;
      throw const ApiException('Network unavailable.');
    }
    return List.of(pharmacies);
  }

  @override
  Future<PharmacyDetail> getPharmacy(String uid) async {
    return details[uid] ??
        PharmacyDetail(pharmacy: pharmacies.first, medicines: []);
  }

  @override
  Future<PharmacyProfile> getMyProfile() async => pharmacies.first;

  @override
  Future<PharmacyProfile> updateMyProfile(PharmacyProfileUpdate update) async {
    throw UnimplementedError();
  }

  @override
  Future<List<PharmacyMedicine>> listMyMedicines() async => [];

  @override
  Future<PharmacyMedicine> addMyMedicine(PharmacyMedicineUpdate update) async {
    throw UnimplementedError();
  }

  @override
  Future<PharmacyMedicine> updateMyMedicine(
    String id,
    PharmacyMedicineUpdate update,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteMyMedicine(String id) async {
    throw UnimplementedError();
  }

  @override
  Future<List<PharmacyOrder>> listMyOrders({String? status}) async => [];

  @override
  Future<PharmacyOrder> updateMyOrderStatus(String id, String status) async {
    throw UnimplementedError();
  }
}

void main() {
  Future<void> pumpPharmacies(
    WidgetTester tester,
    FakePharmacyListService service,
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
          home: PharmaciesScreen(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists verified pharmacies and filters by search', (
    tester,
  ) async {
    final service = FakePharmacyListService(
      pharmacies: [
        _pharmacy(),
        _pharmacy(
          uid: 'pharm-2',
          name: 'LifeLine Chemist',
          address: 'NH-12, Bidhannagar',
          acceptingOrders: false,
          deliveryAvailable: false,
        ),
      ],
    );
    await pumpPharmacies(tester, service);

    expect(find.byKey(const Key('pharmacy-card-pharm-1')), findsOneWidget);
    expect(find.byKey(const Key('pharmacy-card-pharm-2')), findsOneWidget);
    expect(find.text('2 verified pharmacies'), findsOneWidget);
    expect(find.text('Store pickup only'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pharmacies-search')),
      'lifeline',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-card-pharm-1')), findsNothing);
    expect(find.byKey(const Key('pharmacy-card-pharm-2')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pharmacies-search')),
      'no such place',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacies-no-match')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pharmacies-clear-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-card-pharm-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows honest empty state when no verified pharmacies exist', (
    tester,
  ) async {
    final service = FakePharmacyListService(pharmacies: []);
    await pumpPharmacies(tester, service);

    expect(find.byKey(const Key('pharmacies-empty')), findsOneWidget);
    expect(find.text('No verified pharmacies yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows error then retries successfully', (tester) async {
    final service = FakePharmacyListService(
      pharmacies: [_pharmacy()],
      failuresBeforeSuccess: 1,
    );
    await pumpPharmacies(tester, service);

    expect(find.byKey(const Key('pharmacies-error')), findsOneWidget);
    expect(find.text('Network unavailable.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacies-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pharmacy-card-pharm-1')), findsOneWidget);
    expect(service.listCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens pharmacy details, filters medicines and starts order', (
    tester,
  ) async {
    final pharmacy = _pharmacy();
    final inStock = _medicine();
    final outOfStock = _medicine(
      id: 'med-2',
      name: 'Amoxicillin 500 mg',
      inStock: false,
      requiresPrescription: true,
    );
    final service = FakePharmacyListService(
      pharmacies: [pharmacy],
      details: {
        'pharm-1': PharmacyDetail(
          pharmacy: pharmacy,
          medicines: [inStock, outOfStock],
        ),
      },
    );
    await pumpPharmacies(tester, service);

    await tester.tap(find.byKey(const Key('pharmacy-card-pharm-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-detail-sheet')), findsOneWidget);
    expect(find.text('Wellness Pharmacy'), findsWidgets);
    expect(find.text('Paracetamol 650 mg'), findsOneWidget);
    expect(find.text('Amoxicillin 500 mg'), findsOneWidget);
    expect(find.text('Out of stock'), findsOneWidget);
    expect(find.text('Prescription required'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pharmacy-medicines-search')),
      'paracetamol',
    );
    await tester.pumpAndSettle();
    expect(find.text('Paracetamol 650 mg'), findsOneWidget);
    expect(find.text('Amoxicillin 500 mg'), findsNothing);

    await tester.tap(find.byKey(const Key('medicine-card-med-1')));
    await tester.pumpAndSettle();

    final orderScreen = tester.widget<PharmacyOrderScreen>(
      find.byType(PharmacyOrderScreen),
    );
    expect(orderScreen.pharmacy.uid, 'pharm-1');
    expect(orderScreen.medicine.id, 'med-1');
    expect(find.text('Place medicine order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disables ordering when pharmacy is not accepting orders', (
    tester,
  ) async {
    final pharmacy = _pharmacy(acceptingOrders: false);
    final service = FakePharmacyListService(
      pharmacies: [pharmacy],
      details: {
        'pharm-1': PharmacyDetail(pharmacy: pharmacy, medicines: [_medicine()]),
      },
    );
    await pumpPharmacies(tester, service);

    await tester.tap(find.byKey(const Key('pharmacy-card-pharm-1')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This pharmacy is not accepting new medicine orders right now.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('medicine-card-med-1')));
    await tester.pumpAndSettle();
    expect(find.byType(PharmacyOrderScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
