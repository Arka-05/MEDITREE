import 'dart:typed_data';

import '../models/marketplace_models.dart';
import 'api_service.dart';

class MarketplaceRepository {
  const MarketplaceRepository();

  Future<MeProfile> fetchMe() async {
    final data = await ApiService.getMe();
    return MeProfile.fromJson(data);
  }

  Future<ProviderProfile?> fetchMyProviderProfile() async {
    final data = await ApiService.getMyProviderProfile();
    if (data == null) return null;
    return ProviderProfile.fromJson(data);
  }

  Future<ProviderProfile> upsertMyProviderProfile(Map<String, dynamic> body) async {
    final data = await ApiService.upsertMyProviderProfile(body);
    return ProviderProfile.fromJson(data);
  }

  Future<List<ServiceListing>> getMyListings() async {
    final data = await ApiService.getMyListings();
    return data.map(ServiceListing.fromJson).toList();
  }

  Future<ServiceListing> createMyListing(Map<String, dynamic> body) async {
    final data = await ApiService.createMyListing(body);
    return ServiceListing.fromJson(data);
  }

  Future<ServiceListing> patchMyListing(String listingId, Map<String, dynamic> body) async {
    final data = await ApiService.patchMyListing(listingId, body);
    return ServiceListing.fromJson(data);
  }

  Future<List<OrderItem>> getProviderOrders() async {
    final data = await ApiService.getProviderOrders();
    return data.map(OrderItem.fromJson).toList();
  }

  Future<OrderItem> patchProviderOrderStatus(
    String orderId, {
    required String status,
    String? notes,
  }) async {
    final data = await ApiService.patchProviderOrderStatus(orderId, status: status, notes: notes);
    return OrderItem.fromJson(data);
  }

  Future<List<ServiceListing>> getMarketplaceListings({String? type}) async {
    final data = await ApiService.getMarketplaceListings(type: type);
    return data.map(ServiceListing.fromJson).toList();
  }

  Future<OrderItem> createOrder(Map<String, dynamic> body) async {
    final data = await ApiService.createMarketplaceOrder(body);
    return OrderItem.fromJson(data);
  }

  Future<List<OrderItem>> getMyOrders() async {
    final data = await ApiService.getMyOrders();
    return data.map(OrderItem.fromJson).toList();
  }

  Future<OrderItem> cancelMyOrder(String orderId) async {
    final data = await ApiService.cancelMyOrder(orderId);
    return OrderItem.fromJson(data);
  }

  Future<PaymentInitiateResponse> initiateOrderPayment(
    String orderId, {
    required String method,
  }) async {
    final data = await ApiService.initiateOrderPayment(orderId, method: method);
    return PaymentInitiateResponse.fromJson(data);
  }

  Future<OrderItem> verifyOrderPayment(
    String orderId, {
    required String paymentOrderId,
    required String signature,
    required String method,
    String? payerRef,
    bool simulateFailure = false,
  }) async {
    final data = await ApiService.verifyOrderPayment(
      orderId,
      paymentOrderId: paymentOrderId,
      signature: signature,
      method: method,
      payerRef: payerRef,
      simulateFailure: simulateFailure,
    );
    return OrderItem.fromJson(data);
  }

  Future<ProviderProfile> purgeProviderKyc(String providerId) async {
    final data = await ApiService.purgeProviderKyc(providerId);
    return ProviderProfile.fromJson(data);
  }

  Future<List<ProviderProfile>> getAdminProviders({String? status}) async {
    final data = await ApiService.getAdminProviders(status: status);
    return data.map(ProviderProfile.fromJson).toList();
  }

  Future<ProviderProfile> verifyProvider(String providerId) async {
    final data = await ApiService.verifyProvider(providerId);
    return ProviderProfile.fromJson(data);
  }

  Future<ProviderProfile> rejectProvider(String providerId, {required String rejectionReason}) async {
    final data = await ApiService.rejectProvider(providerId, rejectionReason: rejectionReason);
    return ProviderProfile.fromJson(data);
  }

  Future<List<AdminUserRecord>> getAdminUsers() async {
    final data = await ApiService.getAdminUsers();
    return data.map(AdminUserRecord.fromJson).toList();
  }

  Future<Map<String, dynamic>> banAdminUser(String uid, {String? reason}) =>
      ApiService.banAdminUser(uid, reason: reason);

  Future<Map<String, dynamic>> unbanAdminUser(String uid) =>
      ApiService.unbanAdminUser(uid);

  Future<Map<String, dynamic>> deleteAdminUser(String uid) =>
      ApiService.deleteAdminUser(uid);

  Future<AdminOperationsSummary> getAdminOperations() async {
    final data = await ApiService.getAdminOperations();
    return AdminOperationsSummary.fromJson(data);
  }

  Future<List<AdminAuditLog>> getAdminAuditLogs() async {
    final data = await ApiService.getAdminAuditLogs();
    return data.map(AdminAuditLog.fromJson).toList();
  }

  // Phase 4: Document uploads & signed document URLs
  Future<Map<String, dynamic>> uploadMyKycDocument({
    required Uint8List bytes,
    required String fileName,
  }) =>
      ApiService.uploadMyKycDocument(bytes: bytes, fileName: fileName);

  Future<SignedDocumentLink> getProviderKycUrl(String providerId) async {
    final data = await ApiService.getProviderKycUrl(providerId);
    return SignedDocumentLink.fromJson(data);
  }

  Future<Map<String, dynamic>> uploadOrderReport(
    String orderId, {
    required Uint8List bytes,
    required String fileName,
  }) =>
      ApiService.uploadOrderReport(orderId, bytes: bytes, fileName: fileName);

  Future<SignedDocumentLink> getOrderReportUrl(
    String orderId, {
    bool download = false,
  }) async {
    final data = await ApiService.getOrderReportUrl(orderId, download: download);
    return SignedDocumentLink.fromJson(data);
  }

  Future<Map<String, dynamic>> uploadOrderPrescription(
    String orderId, {
    required Uint8List bytes,
    required String fileName,
  }) =>
      ApiService.uploadOrderPrescription(orderId, bytes: bytes, fileName: fileName);

  Future<SignedDocumentLink> getOrderPrescriptionUrl(String orderId) async {
    final data = await ApiService.getOrderPrescriptionUrl(orderId);
    return SignedDocumentLink.fromJson(data);
  }
}
