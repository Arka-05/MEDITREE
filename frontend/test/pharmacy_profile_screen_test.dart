import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/core/pharmacy_models.dart';
import 'package:emergency_app/screens/pharmacy_profile_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/pharmacy_service.dart';

PharmacyProfile _profile({
  String name = 'Wellness Pharmacy',
  bool acceptingOrders = true,
}) {
  return PharmacyProfile(
    uid: 'pharmacy-1',
    name: name,
    phone: '+91 9876543210',
    address: '18 Market Road, Kolkata',
    bio: 'Trusted neighbourhood pharmacy.',
    deliveryAvailable: true,
    deliveryRadiusKm: 5,
    openingHours: '08:00 AM - 10:00 PM',
    acceptingOrders: acceptingOrders,
    verified: true,
    medicineCount: 2,
    inStockMedicineCount: 1,
    contactName: 'Pharmacy Manager',
    email: 'pharmacy@example.com',
    registrationNumber: 'REG-12345',
  );
}

PharmacyMedicine _medicine({
  String id = 'med-1',
  String name = 'Paracetamol 650 mg',
  int priceRupees = 35,
  int stock = 10,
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
    stock: stock,
  );
}

PharmacyOrder _order({
  String id = 'order-1',
  String status = 'placed',
  String medicineName = 'Paracetamol 650 mg',
}) {
  return PharmacyOrder(
    id: id,
    patientUid: 'patient-1',
    patientName: 'Patient One',
    patientPhone: '+91 9876543210',
    address: '24 Park Street, Kolkata',
    providerId: 'pharmacy-1',
    providerName: 'Wellness Pharmacy',
    medicineId: 'med-1',
    medicineName: medicineName,
    price: 'Rs. 35',
    quantity: 2,
    requiresPrescription: false,
    prescriptionName: null,
    notes: 'Call before delivery',
    status: status,
  );
}

class FakePharmacyProfileService implements PharmacyService {
  FakePharmacyProfileService({
    PharmacyProfile? profile,
    List<PharmacyMedicine>? medicines,
    List<PharmacyOrder>? orders,
    this.loadFailure,
  }) : profile = profile ?? _profile(),
       medicines =
           medicines ??
           [
             _medicine(),
             _medicine(
               id: 'med-2',
               name: 'Digital BP Monitor',
               stock: 0,
               inStock: false,
             ),
           ],
       orders = orders ?? [_order()];

  PharmacyProfile profile;
  List<PharmacyMedicine> medicines;
  List<PharmacyOrder> orders;
  Object? loadFailure;
  final List<PharmacyProfileUpdate> profileUpdates = [];
  final List<PharmacyMedicineUpdate> addedMedicines = [];
  final List<(String, PharmacyMedicineUpdate)> updatedMedicines = [];
  final List<String> deletedMedicines = [];
  final List<(String, String)> statusUpdates = [];

  @override
  Future<List<PharmacyProfile>> listPharmacies({String? query}) async => [];

  @override
  Future<PharmacyDetail> getPharmacy(String uid) async =>
      PharmacyDetail(pharmacy: profile, medicines: medicines);

  @override
  Future<PharmacyProfile> getMyProfile() async {
    if (loadFailure != null) throw loadFailure!;
    return profile;
  }

  @override
  Future<PharmacyProfile> updateMyProfile(PharmacyProfileUpdate update) async {
    profileUpdates.add(update);
    profile = PharmacyProfile(
      uid: profile.uid,
      name: update.name,
      phone: update.phone,
      address: update.address,
      bio: update.bio,
      deliveryAvailable: update.deliveryAvailable,
      deliveryRadiusKm: update.deliveryRadiusKm,
      openingHours: update.openingHours,
      acceptingOrders: update.acceptingOrders,
      verified: true,
      medicineCount: profile.medicineCount,
      inStockMedicineCount: profile.inStockMedicineCount,
      contactName: profile.contactName,
      email: profile.email,
      registrationNumber: profile.registrationNumber,
    );
    return profile;
  }

  @override
  Future<List<PharmacyMedicine>> listMyMedicines() async => List.of(medicines);

  @override
  Future<PharmacyMedicine> addMyMedicine(PharmacyMedicineUpdate update) async {
    addedMedicines.add(update);
    final created = PharmacyMedicine(
      id: 'med-new-${addedMedicines.length}',
      name: update.name,
      description: update.description,
      category: update.category,
      priceRupees: update.priceRupees,
      inStock: update.inStock,
      requiresPrescription: update.requiresPrescription,
      unitLabel: update.unitLabel,
      stock: update.stock,
    );
    medicines = [...medicines, created];
    return created;
  }

  @override
  Future<PharmacyMedicine> updateMyMedicine(
    String id,
    PharmacyMedicineUpdate update,
  ) async {
    updatedMedicines.add((id, update));
    final updated = PharmacyMedicine(
      id: id,
      name: update.name,
      description: update.description,
      category: update.category,
      priceRupees: update.priceRupees,
      inStock: update.inStock,
      requiresPrescription: update.requiresPrescription,
      unitLabel: update.unitLabel,
      stock: update.stock,
    );
    medicines = [for (final item in medicines) item.id == id ? updated : item];
    return updated;
  }

  @override
  Future<void> deleteMyMedicine(String id) async {
    deletedMedicines.add(id);
    medicines = medicines.where((item) => item.id != id).toList();
  }

  @override
  Future<List<PharmacyOrder>> listMyOrders({String? status}) async =>
      List.of(orders);

  @override
  Future<PharmacyOrder> updateMyOrderStatus(String id, String status) async {
    statusUpdates.add((id, status));
    final index = orders.indexWhere((item) => item.id == id);
    final updated = orders[index].copyWith(status: status);
    orders[index] = updated;
    return updated;
  }
}

void main() {
  Future<void> pumpProfile(
    WidgetTester tester,
    FakePharmacyProfileService service,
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
        home: PharmacyProfileScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();
  }

  ScrollableState mainScrollable(WidgetTester tester) {
    return tester.state<ScrollableState>(find.byType(Scrollable).first);
  }

  Future<void> scrollToTop(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    mainScrollable(tester).position.jumpTo(0);
    await tester.pumpAndSettle();
  }

  Future<void> scrollUntil(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      finder,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('loads profile, validates fields and saves updates', (
    tester,
  ) async {
    final service = FakePharmacyProfileService();
    await pumpProfile(tester, service);

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('pharmacy-profile-name')))
          .controller
          ?.text,
      'Wellness Pharmacy',
    );

    await tester.enterText(find.byKey(const Key('pharmacy-profile-name')), '');
    await scrollUntil(tester, find.byKey(const Key('pharmacy-profile-save')));
    await tester.tap(find.byKey(const Key('pharmacy-profile-save')));
    await tester.pumpAndSettle();
    expect(find.text('Pharmacy name is required'), findsOneWidget);
    expect(service.profileUpdates, isEmpty);

    await scrollToTop(tester);
    await tester.enterText(
      find.byKey(const Key('pharmacy-profile-name')),
      'CarePlus Pharmacy',
    );
    await tester.enterText(
      find.byKey(const Key('pharmacy-profile-radius')),
      '8',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await scrollUntil(
      tester,
      find.byKey(const Key('pharmacy-profile-accepting')),
    );
    await tester.tap(find.byKey(const Key('pharmacy-profile-accepting')));
    await tester.pumpAndSettle();
    await scrollUntil(tester, find.byKey(const Key('pharmacy-profile-save')));
    await tester.tap(find.byKey(const Key('pharmacy-profile-save')));
    await tester.pumpAndSettle();

    expect(service.profileUpdates, hasLength(1));
    final update = service.profileUpdates.single;
    expect(update.name, 'CarePlus Pharmacy');
    expect(update.deliveryRadiusKm, 8);
    expect(update.acceptingOrders, isFalse);
    expect(find.text('Pharmacy profile updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds, edits and removes medicines from inventory', (
    tester,
  ) async {
    final service = FakePharmacyProfileService();
    await pumpProfile(tester, service);

    final addButton = find.byKey(const Key('pharmacy-add-medicine'));
    await scrollUntil(tester, addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.text('Add medicine'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('medicine-name')),
      'Vitamin D3 60K',
    );
    await tester.enterText(
      find.byKey(const Key('medicine-description')),
      'Weekly bone health capsule',
    );
    await tester.enterText(find.byKey(const Key('medicine-price')), '120');
    await tester.enterText(find.byKey(const Key('medicine-stock')), '15');
    await tester.ensureVisible(find.byKey(const Key('medicine-save')));
    await tester.tap(find.byKey(const Key('medicine-save')));
    await tester.pumpAndSettle();

    expect(service.addedMedicines, hasLength(1));
    expect(service.addedMedicines.single.name, 'Vitamin D3 60K');
    expect(service.addedMedicines.single.priceRupees, 120);
    expect(service.addedMedicines.single.stock, 15);

    final editButton = find.byKey(const Key('medicine-edit-med-1'));
    await scrollUntil(tester, editButton);
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('medicine-price')), '55');
    await tester.enterText(find.byKey(const Key('medicine-stock')), '20');
    await tester.ensureVisible(find.byKey(const Key('medicine-save')));
    await tester.tap(find.byKey(const Key('medicine-save')));
    await tester.pumpAndSettle();

    expect(service.updatedMedicines, hasLength(1));
    expect(service.updatedMedicines.single.$1, 'med-1');
    expect(service.updatedMedicines.single.$2.priceRupees, 55);
    expect(service.updatedMedicines.single.$2.stock, 20);
    expect(find.textContaining('Rs. 55'), findsWidgets);

    final deleteButton = find.byKey(const Key('medicine-delete-med-2'));
    await scrollUntil(tester, deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text('Remove medicine?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('medicine-confirm-delete')));
    await tester.pumpAndSettle();

    expect(service.deletedMedicines, ['med-2']);
    expect(find.byKey(const Key('medicine-item-med-2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('advances order status and cancels with confirmation', (
    tester,
  ) async {
    final service = FakePharmacyProfileService(
      orders: [
        _order(id: 'order-1', status: 'placed'),
        _order(
          id: 'order-2',
          status: 'confirmed',
          medicineName: 'Digital BP Monitor',
        ),
      ],
    );
    await pumpProfile(tester, service);

    final nextOne = find.byKey(const Key('pharmacy-order-next-order-1'));
    await scrollUntil(tester, nextOne);
    await tester.tap(nextOne);
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [('order-1', 'confirmed')]);

    final cancelTwo = find.byKey(const Key('pharmacy-order-cancel-order-2'));
    await scrollUntil(tester, cancelTwo);
    await tester.tap(cancelTwo);
    await tester.pumpAndSettle();
    expect(find.text('Cancel order?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pharmacy-order-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(service.statusUpdates, [
      ('order-1', 'confirmed'),
      ('order-2', 'cancelled'),
    ]);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows access error for unapproved or non-pharmacy accounts', (
    tester,
  ) async {
    final service = FakePharmacyProfileService(
      loadFailure: const ApiException(
        'Only approved pharmacies can access the pharmacy workspace.',
        statusCode: 403,
      ),
    );
    await pumpProfile(tester, service);

    expect(find.byKey(const Key('pharmacy-profile-error')), findsOneWidget);
    expect(find.text('Pharmacy access required'), findsOneWidget);
    expect(
      find.text('Only approved pharmacies can access the pharmacy workspace.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
