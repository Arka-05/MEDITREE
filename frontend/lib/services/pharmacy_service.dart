import '../core/pharmacy_models.dart';
import 'api_service.dart';

abstract class PharmacyService {
  Future<List<PharmacyProfile>> listPharmacies({String? query});

  Future<PharmacyDetail> getPharmacy(String uid);

  Future<PharmacyProfile> getMyProfile();

  Future<PharmacyProfile> updateMyProfile(PharmacyProfileUpdate update);

  Future<List<PharmacyMedicine>> listMyMedicines();

  Future<PharmacyMedicine> addMyMedicine(PharmacyMedicineUpdate update);

  Future<PharmacyMedicine> updateMyMedicine(
    String id,
    PharmacyMedicineUpdate update,
  );

  Future<void> deleteMyMedicine(String id);

  Future<List<PharmacyOrder>> listMyOrders({String? status});

  Future<PharmacyOrder> updateMyOrderStatus(String id, String status);
}

class ApiPharmacyService implements PharmacyService {
  const ApiPharmacyService();

  @override
  Future<List<PharmacyProfile>> listPharmacies({String? query}) async {
    final items = await ApiService.getPharmacies(query: query);
    return items.map(PharmacyProfile.fromJson).toList();
  }

  @override
  Future<PharmacyDetail> getPharmacy(String uid) async {
    return PharmacyDetail.fromJson(await ApiService.getPharmacy(uid));
  }

  @override
  Future<PharmacyProfile> getMyProfile() async {
    return PharmacyProfile.fromJson(await ApiService.getMyPharmacyProfile());
  }

  @override
  Future<PharmacyProfile> updateMyProfile(PharmacyProfileUpdate update) async {
    final data = await ApiService.updateMyPharmacyProfile(update.toJson());
    return PharmacyProfile.fromJson(data);
  }

  @override
  Future<List<PharmacyMedicine>> listMyMedicines() async {
    final items = await ApiService.getMyPharmacyMedicines();
    return items.map(PharmacyMedicine.fromJson).toList();
  }

  @override
  Future<PharmacyMedicine> addMyMedicine(PharmacyMedicineUpdate update) async {
    final data = await ApiService.createMyPharmacyMedicine(update.toJson());
    return PharmacyMedicine.fromJson(data);
  }

  @override
  Future<PharmacyMedicine> updateMyMedicine(
    String id,
    PharmacyMedicineUpdate update,
  ) async {
    final data = await ApiService.updateMyPharmacyMedicine(id, update.toJson());
    return PharmacyMedicine.fromJson(data);
  }

  @override
  Future<void> deleteMyMedicine(String id) async {
    await ApiService.deleteMyPharmacyMedicine(id);
  }

  @override
  Future<List<PharmacyOrder>> listMyOrders({String? status}) async {
    final items = await ApiService.getMyPharmacyOrders(status: status);
    return items.map(PharmacyOrder.fromJson).toList();
  }

  @override
  Future<PharmacyOrder> updateMyOrderStatus(String id, String status) async {
    final data = await ApiService.updateMyPharmacyOrderStatus(id, status);
    return PharmacyOrder.fromJson(data);
  }
}
