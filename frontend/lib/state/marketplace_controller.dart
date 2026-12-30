import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/auth_preferences.dart';
import '../models/marketplace_models.dart';
import '../services/marketplace_repository.dart';

class MarketplaceController extends ChangeNotifier {
  MarketplaceController({MarketplaceRepository? repository})
      : _repository = repository ?? ApiMarketplaceRepository(LocalMarketplaceStore());

  final MarketplaceRepository _repository;

  UserRole _role = UserRole.patient;
  ProviderType? _providerType;
  VerificationStatus _verificationStatus = VerificationStatus.pending;
  ProviderProfile? _providerProfile;
  bool _isLoading = false;
  bool _isResolvingRole = false;
  String? _activeUid;
  int _sessionToken = 0;

  List<ProviderProfile> _providers = const [];
  List<ServiceListing> _listings = const [];
  List<OrderItem> _orders = const [];
  List<AdminAuditLog> _auditLogs = const [];

  UserRole get role => _role;
  ProviderType? get providerType => _providerType;
  VerificationStatus get verificationStatus => _verificationStatus;
  ProviderProfile? get providerProfile => _providerProfile;
  bool get isLoading => _isLoading;
  bool get isResolvingRole => _isResolvingRole;
  List<ProviderProfile> get providers => List.unmodifiable(_providers);
  List<ServiceListing> get listings => List.unmodifiable(_listings);
  List<OrderItem> get orders => List.unmodifiable(_orders);
  List<AdminAuditLog> get auditLogs => List.unmodifiable(_auditLogs);

  bool get isProviderVerified => _role == UserRole.provider && _verificationStatus == VerificationStatus.verified;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  bool _isStale(int token, String? uid) => token != _sessionToken || uid != _activeUid;

  Future<void> resolveRoleForCurrentUser({
    UserRole? selectedRole,
    ProviderType? selectedProviderType,
    User? user,
    String? uidOverride,
    Map<String, dynamic>? claimsOverride,
  }) async {
    final current = user ?? FirebaseAuth.instance.currentUser;
    final uid = uidOverride ?? current?.uid;
    final token = ++_sessionToken;
    _activeUid = uid;
    _isResolvingRole = true;
    notifyListeners();
    try {
      if (uid == null) {
        _role = UserRole.patient;
        _providerType = null;
        _providerProfile = null;
        _verificationStatus = VerificationStatus.pending;
        return;
      }

      UserRole resolvedRole = selectedRole ?? UserRole.fromValue(await AuthPreferences.savedRole());
      ProviderType? resolvedProviderType = selectedProviderType ??
          (resolvedRole == UserRole.provider
              ? ProviderType.fromValue(await AuthPreferences.savedProviderType())
              : null);

      // Dev/demo selector is used only until backend-verified custom claims are
      // configured; claims override local selection in production.
      try {
        final claims = claimsOverride ?? (await current?.getIdTokenResult())?.claims ?? const <String, dynamic>{};
        final claimRole = claims['role']?.toString();
        final claimProviderType = (claims['provider_type'] ?? claims['providerType'])?.toString();
        if (claimRole != null && claimRole.isNotEmpty) {
          resolvedRole = UserRole.fromValue(claimRole);
        }
        if (resolvedRole == UserRole.provider && claimProviderType != null && claimProviderType.isNotEmpty) {
          resolvedProviderType = ProviderType.fromValue(claimProviderType);
        }
      } catch (_) {
        // Keep local/dev-selected role when claims are unavailable.
      }

      if (_isStale(token, uid)) return;
      _role = resolvedRole;
      _providerType = resolvedRole == UserRole.provider ? (resolvedProviderType ?? ProviderType.doctor) : null;
      await AuthPreferences.saveRole(role: _role.value, providerType: _providerType?.apiValue);

      if (_role == UserRole.provider) {
        final profile = await _repository.fetchProviderProfile(uid);
        if (_isStale(token, uid)) return;
        _providerProfile = profile;
        _verificationStatus = profile?.status ?? VerificationStatus.pending;
        if (profile?.providerType != null) _providerType = profile!.providerType;
        await AuthPreferences.saveProviderVerificationStatus(_verificationStatus.name);
      } else {
        _providerProfile = null;
        _verificationStatus = VerificationStatus.pending;
      }
    } finally {
      if (!_isStale(token, uid)) {
        _isResolvingRole = false;
        notifyListeners();
      }
    }
  }

  String? _currentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return _activeUid;
    }
  }

  Future<void> refreshForCurrentRole() async {
    final uid = _currentUid();
    if (uid == null) return;
    final token = _sessionToken;
    _setLoading(true);
    try {
      if (_role == UserRole.admin) {
        final providers = await _repository.listProviders();
        final orders = await _repository.listOrders();
        final logs = await _repository.listAuditLogs();
        final listings = await _repository.listListings();
        if (_isStale(token, uid)) return;
        _providers = providers;
        _orders = orders;
        _auditLogs = logs;
        _listings = listings;
      } else if (_role == UserRole.provider) {
        final profile = _providerProfile ?? await _repository.fetchProviderProfile(uid);
        if (_isStale(token, uid)) return;
        _providerProfile = profile;
        _verificationStatus = profile?.status ?? _verificationStatus;
        if (profile != null) {
          final listings = await _repository.listListings(providerId: profile.id);
          final orders = await _repository.listOrders(providerId: profile.id);
          if (_isStale(token, uid)) return;
          _listings = listings;
          _orders = orders;
        } else {
          _listings = const [];
          _orders = const [];
        }
      }
    } finally {
      if (!_isStale(token, uid)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<ProviderProfile> submitProviderProfile({
    required ProviderType providerType,
    required String displayName,
    required String phone,
    required String address,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Not signed in');
    final existing = _providerProfile;
    final profile = ProviderProfile(
      id: existing?.id ?? 'prov_${user.uid}',
      ownerUid: user.uid,
      ownerEmail: user.email ?? '',
      ownerName: user.displayName ?? displayName,
      providerType: providerType,
      displayName: displayName,
      phone: phone,
      address: address,
      status: VerificationStatus.pending,
      submittedAt: existing?.submittedAt ?? DateTime.now(),
      verifiedAt: null,
      rejectionReason: null,
    );
    final saved = await _repository.saveProviderProfile(profile);
    _providerProfile = saved;
    _providerType = saved.providerType;
    _verificationStatus = saved.status;
    await AuthPreferences.saveProviderVerificationStatus(saved.status.name);
    await AuthPreferences.saveRole(role: UserRole.provider.value, providerType: saved.providerType.apiValue);
    notifyListeners();
    return saved;
  }

  Future<void> approveProvider(String providerId, {String? actorUid}) async {
    await _repository.updateProviderStatus(providerId: providerId, status: VerificationStatus.verified, actorUid: actorUid);
    String? actor;
    try { actor = actorUid ?? FirebaseAuth.instance.currentUser?.uid; } catch (_) { actor = actorUid; }
    await _repository.addAuditLog(AdminAuditLog(
      id: 'audit_${DateTime.now().millisecondsSinceEpoch}',
      actorUid: actor ?? 'admin',
      action: 'provider_approved',
      targetType: 'provider',
      targetId: providerId,
      timestamp: DateTime.now(),
      details: 'Provider approved',
    ));
    await refreshForCurrentRole();
  }

  Future<void> rejectProvider(String providerId, {required String reason, String? actorUid}) async {
    await _repository.updateProviderStatus(providerId: providerId, status: VerificationStatus.rejected, reason: reason, actorUid: actorUid);
    String? actor;
    try { actor = actorUid ?? FirebaseAuth.instance.currentUser?.uid; } catch (_) { actor = actorUid; }
    await _repository.addAuditLog(AdminAuditLog(
      id: 'audit_${DateTime.now().millisecondsSinceEpoch}',
      actorUid: actor ?? 'admin',
      action: 'provider_rejected',
      targetType: 'provider',
      targetId: providerId,
      timestamp: DateTime.now(),
      details: reason,
    ));
    await refreshForCurrentRole();
  }

  Future<void> saveListing(ServiceListing listing) async {
    await _repository.saveListing(listing);
    await refreshForCurrentRole();
  }

  Future<void> deleteListing(String listingId) async {
    await _repository.deleteListing(listingId);
    await refreshForCurrentRole();
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    await _repository.updateOrderStatus(orderId, status);
    await refreshForCurrentRole();
  }

  Future<void> clearSession() async {
    _sessionToken++;
    _activeUid = null;
    _role = UserRole.patient;
    _providerType = null;
    _providerProfile = null;
    _verificationStatus = VerificationStatus.pending;
    _providers = const [];
    _listings = const [];
    _orders = const [];
    _auditLogs = const [];
    _isLoading = false;
    _isResolvingRole = false;
    await AuthPreferences.clearSession();
    notifyListeners();
  }
}

class MarketplaceScope extends InheritedNotifier<MarketplaceController> {
  const MarketplaceScope({super.key, required MarketplaceController controller, required super.child})
      : super(notifier: controller);

  static MarketplaceController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MarketplaceScope>();
    assert(scope != null, 'MarketplaceScope not found');
    return scope!.notifier!;
  }

  static MarketplaceController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MarketplaceScope>()?.notifier;
  }
}
