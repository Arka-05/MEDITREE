import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/marketplace_models.dart';
import 'api_service.dart';

abstract class MarketplaceRepository {
  Future<ProviderProfile?> fetchProviderProfile(String uid);
  Future<ProviderProfile> saveProviderProfile(ProviderProfile profile);
  Future<List<ProviderProfile>> listProviders();
  Future<ProviderProfile> updateProviderStatus({
    required String providerId,
    required VerificationStatus status,
    String? reason,
    String? actorUid,
  });
  Future<List<ServiceListing>> listListings({String? providerId});
  Future<ServiceListing> saveListing(ServiceListing listing);
  Future<void> deleteListing(String listingId);
  Future<List<OrderItem>> listOrders({String? providerId});
  Future<OrderItem> updateOrderStatus(String orderId, String status);
  Future<List<AdminAuditLog>> listAuditLogs();
  Future<void> addAuditLog(AdminAuditLog log);
}

class LocalMarketplaceStore {
  static const _key = 'marketplace_store_v1';
  Map<String, dynamic>? _cache;

  Future<Map<String, dynamic>> _read() async {
    if (_cache != null) return _cache!;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      _cache = _seed();
      await _write(_cache!);
      return _cache!;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _cache = decoded;
        return _cache!;
      }
    } catch (_) {}
    _cache = _seed();
    await _write(_cache!);
    return _cache!;
  }

  Future<void> _write(Map<String, dynamic> data) async {
    _cache = data;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }

  Map<String, dynamic> _seed() {
    final now = DateTime.now();
    return {
      'providers': <Map<String, dynamic>>[
        ProviderProfile(
          id: 'prov_seed_1',
          ownerUid: 'seed_doctor',
          ownerEmail: 'doctor@meditree.demo',
          ownerName: 'Dr. Demo Provider',
          providerType: ProviderType.doctor,
          displayName: 'City Care Clinic',
          phone: '+91 90000 00001',
          address: 'MEDTREE Healthcare Center',
          status: VerificationStatus.pending,
          submittedAt: now.subtract(const Duration(days: 1)),
        ).toJson(),
      ],
      'listings': <Map<String, dynamic>>[
        ServiceListing(
          id: 'listing_seed_1',
          providerId: 'prov_seed_1',
          providerType: ProviderType.doctor,
          title: 'General Consultation',
          description: 'OPD consultation',
          price: 'Rs. 499',
          active: true,
        ).toJson(),
      ],
      'orders': <Map<String, dynamic>>[
        OrderItem(
          id: 'ord_seed_1',
          type: 'appointment',
          patientName: 'Aritra Sen',
          patientPhone: '+91 98765 43210',
          providerId: 'prov_seed_1',
          status: 'new',
          createdAt: now.subtract(const Duration(hours: 3)),
          serviceTitle: 'General Consultation',
          amount: 'Rs. 499',
        ).toJson(),
      ],
      'auditLogs': <Map<String, dynamic>>[],
    };
  }

  List<Map<String, dynamic>> _list(Map<String, dynamic> data, String key) {
    final raw = data[key];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return <Map<String, dynamic>>[];
  }

  Future<List<ProviderProfile>> listProviders() async {
    final data = await _read();
    return _list(data, 'providers').map(ProviderProfile.fromJson).toList();
  }

  Future<ProviderProfile?> fetchProviderProfile(String uid) async {
    final providers = await listProviders();
    for (final p in providers) {
      if (p.ownerUid == uid) return p;
    }
    return null;
  }

  Future<ProviderProfile> saveProviderProfile(ProviderProfile profile) async {
    final data = await _read();
    final providers = _list(data, 'providers');
    final idx = providers.indexWhere((p) => p['id'] == profile.id || p['ownerUid'] == profile.ownerUid);
    final json = profile.toJson();
    if (idx >= 0) {
      providers[idx] = json;
    } else {
      providers.add(json);
    }
    data['providers'] = providers;
    await _write(data);
    return profile;
  }

  Future<ProviderProfile> updateProviderStatus({
    required String providerId,
    required VerificationStatus status,
    String? reason,
    String? actorUid,
  }) async {
    final data = await _read();
    final providers = _list(data, 'providers');
    final idx = providers.indexWhere((p) => p['id'] == providerId);
    if (idx < 0) throw Exception('Provider not found');
    final current = ProviderProfile.fromJson(providers[idx]);
    final updated = current.copyWith(
      status: status,
      verifiedAt: status == VerificationStatus.verified ? DateTime.now() : null,
      clearVerifiedAt: status != VerificationStatus.verified,
      rejectionReason: reason,
      clearRejectionReason: reason == null || reason.isEmpty,
    );
    providers[idx] = updated.toJson();
    data['providers'] = providers;
    await _write(data);
    return updated;
  }

  Future<List<ServiceListing>> listListings({String? providerId}) async {
    final data = await _read();
    var items = _list(data, 'listings').map(ServiceListing.fromJson).toList();
    if (providerId != null) items = items.where((e) => e.providerId == providerId).toList();
    return items;
  }

  Future<ServiceListing> saveListing(ServiceListing listing) async {
    final data = await _read();
    final items = _list(data, 'listings');
    final idx = items.indexWhere((e) => e['id'] == listing.id);
    final json = listing.toJson();
    if (idx >= 0) {
      items[idx] = json;
    } else {
      items.add(json);
    }
    data['listings'] = items;
    await _write(data);
    return listing;
  }

  Future<void> deleteListing(String listingId) async {
    final data = await _read();
    final items = _list(data, 'listings')..removeWhere((e) => e['id'] == listingId);
    data['listings'] = items;
    await _write(data);
  }

  Future<List<OrderItem>> listOrders({String? providerId}) async {
    final data = await _read();
    var items = _list(data, 'orders').map(OrderItem.fromJson).toList();
    if (providerId != null) items = items.where((e) => e.providerId == providerId).toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<OrderItem> updateOrderStatus(String orderId, String status) async {
    final data = await _read();
    final items = _list(data, 'orders');
    final idx = items.indexWhere((e) => e['id'] == orderId);
    if (idx < 0) throw Exception('Order not found');
    final updated = OrderItem.fromJson(items[idx]).copyWith(status: status);
    items[idx] = updated.toJson();
    data['orders'] = items;
    await _write(data);
    return updated;
  }

  Future<List<AdminAuditLog>> listAuditLogs() async {
    final data = await _read();
    final items = _list(data, 'auditLogs').map(AdminAuditLog.fromJson).toList();
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return items;
  }

  Future<void> addAuditLog(AdminAuditLog log) async {
    final data = await _read();
    final items = _list(data, 'auditLogs');
    items.add(log.toJson());
    data['auditLogs'] = items;
    await _write(data);
  }
}

class ApiMarketplaceRepository implements MarketplaceRepository {
  ApiMarketplaceRepository(this._local);

  final LocalMarketplaceStore _local;

  bool _isFallbackError(Object e) {
    if (e is ApiException) {
      final code = e.statusCode;
      return code == null || code == 404 || code == 405 || code >= 500;
    }
    return true;
  }

  @override
  Future<ProviderProfile?> fetchProviderProfile(String uid) async {
    try {
      final data = await ApiService.getMap('/api/providers/me');
      if (data.isEmpty) return _local.fetchProviderProfile(uid);
      return ProviderProfile.fromJson(data);
    } catch (e) {
      if (_isFallbackError(e)) return _local.fetchProviderProfile(uid);
      rethrow;
    }
  }

  @override
  Future<ProviderProfile> saveProviderProfile(ProviderProfile profile) async {
    try {
      final data = await ApiService.postJson('/api/providers/me', profile.toJson());
      return ProviderProfile.fromJson(data);
    } catch (e) {
      if (_isFallbackError(e)) return _local.saveProviderProfile(profile);
      rethrow;
    }
  }

  @override
  Future<List<ProviderProfile>> listProviders() async {
    try {
      final data = await ApiService.getList('/api/admin/providers');
      return data.map(ProviderProfile.fromJson).toList();
    } catch (e) {
      if (_isFallbackError(e)) return _local.listProviders();
      rethrow;
    }
  }

  @override
  Future<ProviderProfile> updateProviderStatus({
    required String providerId,
    required VerificationStatus status,
    String? reason,
    String? actorUid,
  }) async {
    try {
      final data = await ApiService.postJson('/api/admin/providers/$providerId/status', {
        'status': status.name,
        'reason': reason,
      });
      return ProviderProfile.fromJson(data);
    } catch (e) {
      if (_isFallbackError(e)) {
        return _local.updateProviderStatus(
          providerId: providerId,
          status: status,
          reason: reason,
          actorUid: actorUid,
        );
      }
      rethrow;
    }
  }

  @override
  Future<List<ServiceListing>> listListings({String? providerId}) async {
    try {
      final path = providerId == null ? '/api/listings' : '/api/providers/$providerId/listings';
      final data = await ApiService.getList(path);
      return data.map(ServiceListing.fromJson).toList();
    } catch (e) {
      if (_isFallbackError(e)) return _local.listListings(providerId: providerId);
      rethrow;
    }
  }

  @override
  Future<ServiceListing> saveListing(ServiceListing listing) async {
    try {
      final data = await ApiService.postJson('/api/providers/${listing.providerId}/listings', listing.toJson());
      return ServiceListing.fromJson(data);
    } catch (e) {
      if (_isFallbackError(e)) return _local.saveListing(listing);
      rethrow;
    }
  }

  @override
  Future<void> deleteListing(String listingId) async {
    try {
      await ApiService.deleteJson('/api/listings/$listingId');
    } catch (e) {
      if (_isFallbackError(e)) {
        await _local.deleteListing(listingId);
        return;
      }
      rethrow;
    }
  }

  @override
  Future<List<OrderItem>> listOrders({String? providerId}) async {
    try {
      final path = providerId == null ? '/api/admin/orders' : '/api/providers/$providerId/orders';
      final data = await ApiService.getList(path);
      return data.map(OrderItem.fromJson).toList();
    } catch (e) {
      if (_isFallbackError(e)) return _local.listOrders(providerId: providerId);
      rethrow;
    }
  }

  @override
  Future<OrderItem> updateOrderStatus(String orderId, String status) async {
    try {
      final data = await ApiService.postJson('/api/orders/$orderId/status', {'status': status});
      return OrderItem.fromJson(data);
    } catch (e) {
      if (_isFallbackError(e)) return _local.updateOrderStatus(orderId, status);
      rethrow;
    }
  }

  @override
  Future<List<AdminAuditLog>> listAuditLogs() async {
    try {
      final data = await ApiService.getList('/api/admin/audit-logs');
      return data.map(AdminAuditLog.fromJson).toList();
    } catch (e) {
      if (_isFallbackError(e)) return _local.listAuditLogs();
      rethrow;
    }
  }

  @override
  Future<void> addAuditLog(AdminAuditLog log) async {
    try {
      await ApiService.postJson('/api/admin/audit-logs', log.toJson());
    } catch (e) {
      if (_isFallbackError(e)) {
        await _local.addAuditLog(log);
        return;
      }
      rethrow;
    }
  }
}
