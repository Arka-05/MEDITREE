import '../core/hospital_models.dart';
import 'api_service.dart';

abstract class HospitalService {
  Future<List<HospitalProfile>> listHospitals({
    String? query,
    String? hospitalType,
  });

  Future<HospitalProfile> getHospital(String uid);

  Future<HospitalProfile> getMyProfile();

  Future<HospitalProfile> updateMyProfile(HospitalProfileUpdate update);

  Future<List<HospitalAppointment>> listMyAppointments();

  Future<HospitalAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  );
}

class ApiHospitalService implements HospitalService {
  const ApiHospitalService();

  @override
  Future<List<HospitalProfile>> listHospitals({
    String? query,
    String? hospitalType,
  }) async {
    final items = await ApiService.getHospitals(
      query: query,
      hospitalType: hospitalType,
    );
    return items.map(HospitalProfile.fromJson).toList();
  }

  @override
  Future<HospitalProfile> getHospital(String uid) async {
    return HospitalProfile.fromJson(await ApiService.getHospital(uid));
  }

  @override
  Future<HospitalProfile> getMyProfile() async {
    return HospitalProfile.fromJson(await ApiService.getMyHospitalProfile());
  }

  @override
  Future<HospitalProfile> updateMyProfile(HospitalProfileUpdate update) async {
    final data = await ApiService.updateMyHospitalProfile(update.toJson());
    return HospitalProfile.fromJson(data);
  }

  @override
  Future<List<HospitalAppointment>> listMyAppointments() async {
    final items = await ApiService.getHospitalAppointments();
    return items.map(HospitalAppointment.fromJson).toList();
  }

  @override
  Future<HospitalAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await ApiService.updateHospitalAppointmentStatus(id, status);
    return HospitalAppointment.fromJson(data);
  }
}
