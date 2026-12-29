import '../core/doctor_models.dart';
import 'api_service.dart';

abstract class DoctorService {
  Future<List<DoctorProfile>> listDoctors({
    String? query,
    String? specialization,
  });

  Future<DoctorProfile> getDoctor(String uid);

  Future<DoctorProfile> getMyProfile();

  Future<DoctorProfile> updateMyProfile(DoctorProfileUpdate update);

  Future<List<DoctorAppointment>> listMyAppointments();

  Future<DoctorAppointment> updateMyAppointmentStatus(String id, String status);
}

class ApiDoctorService implements DoctorService {
  const ApiDoctorService();

  @override
  Future<List<DoctorProfile>> listDoctors({
    String? query,
    String? specialization,
  }) async {
    final items = await ApiService.getDoctors(
      query: query,
      specialization: specialization,
    );
    return items.map(DoctorProfile.fromJson).toList();
  }

  @override
  Future<DoctorProfile> getDoctor(String uid) async {
    return DoctorProfile.fromJson(await ApiService.getDoctor(uid));
  }

  @override
  Future<DoctorProfile> getMyProfile() async {
    return DoctorProfile.fromJson(await ApiService.getMyDoctorProfile());
  }

  @override
  Future<DoctorProfile> updateMyProfile(DoctorProfileUpdate update) async {
    final data = await ApiService.updateMyDoctorProfile(update.toJson());
    return DoctorProfile.fromJson(data);
  }

  @override
  Future<List<DoctorAppointment>> listMyAppointments() async {
    final items = await ApiService.getDoctorAppointments();
    return items.map(DoctorAppointment.fromJson).toList();
  }

  @override
  Future<DoctorAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await ApiService.updateDoctorAppointmentStatus(id, status);
    return DoctorAppointment.fromJson(data);
  }
}
