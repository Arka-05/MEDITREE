import '../core/provider_models.dart';
import 'api_service.dart';

abstract class AdminService {
  Future<ProviderAccount> getAccount();

  Future<List<ProviderApplication>> listApplications({String? status});

  Future<AdminDocument> downloadDocument(String uid, String documentId);

  Future<ProviderApplication> approve(String uid);

  Future<ProviderApplication> reject(String uid, String reason);

  Future<void> suspendUser(String uid, String reason);
}

class ApiAdminService implements AdminService {
  const ApiAdminService();

  @override
  Future<ProviderAccount> getAccount() async {
    return ProviderAccount.fromJson(await ApiService.getAccount());
  }

  @override
  Future<List<ProviderApplication>> listApplications({String? status}) async {
    final items = await ApiService.getAdminProviderApplications(status: status);
    return items.map(ProviderApplication.fromJson).toList();
  }

  @override
  Future<AdminDocument> downloadDocument(String uid, String documentId) {
    return ApiService.downloadAdminDocument(uid, documentId);
  }

  @override
  Future<ProviderApplication> approve(String uid) async {
    final data = await ApiService.approveProviderApplication(uid);
    return _applicationFromResponse(data);
  }

  @override
  Future<ProviderApplication> reject(String uid, String reason) async {
    final data = await ApiService.rejectProviderApplication(uid, reason);
    return _applicationFromResponse(data);
  }

  @override
  Future<void> suspendUser(String uid, String reason) async {
    await ApiService.suspendUser(uid, reason);
  }

  ProviderApplication _applicationFromResponse(Map<String, dynamic> data) {
    final raw = data['application'];
    if (raw is Map) {
      return ProviderApplication.fromJson(Map<String, dynamic>.from(raw));
    }
    throw const ApiException('Unexpected response from server.');
  }
}
