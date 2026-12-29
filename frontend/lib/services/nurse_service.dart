import '../core/nurse_models.dart';
import 'api_service.dart';

abstract class NurseService {
  Future<List<NurseProfile>> listNurses({String? query, String? service});

  Future<NurseProfile> getNurse(String uid);

  Future<NurseProfile> getMyProfile();

  Future<NurseProfile> updateMyProfile(NurseProfileUpdate update);

  Future<List<NurseAppointment>> listMyAppointments();

  Future<NurseAppointment> updateMyAppointmentStatus(String id, String status);
}

class ApiNurseService implements NurseService {
  const ApiNurseService();

  @override
  Future<List<NurseProfile>> listNurses({
    String? query,
    String? service,
  }) async {
    final items = await ApiService.getNurses(query: query, service: service);
    return items.map(NurseProfile.fromJson).toList();
  }

  @override
  Future<NurseProfile> getNurse(String uid) async {
    return NurseProfile.fromJson(await ApiService.getNurse(uid));
  }

  @override
  Future<NurseProfile> getMyProfile() async {
    return NurseProfile.fromJson(await ApiService.getMyNurseProfile());
  }

  @override
  Future<NurseProfile> updateMyProfile(NurseProfileUpdate update) async {
    final data = await ApiService.updateMyNurseProfile(update.toJson());
    return NurseProfile.fromJson(data);
  }

  @override
  Future<List<NurseAppointment>> listMyAppointments() async {
    final items = await ApiService.getNurseAppointments();
    return items.map(NurseAppointment.fromJson).toList();
  }

  @override
  Future<NurseAppointment> updateMyAppointmentStatus(
    String id,
    String status,
  ) async {
    final data = await ApiService.updateNurseAppointmentStatus(id, status);
    return NurseAppointment.fromJson(data);
  }
}
