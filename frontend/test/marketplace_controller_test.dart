import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emergency_app/core/auth_preferences.dart';
import 'package:emergency_app/models/marketplace_models.dart';
import 'package:emergency_app/services/marketplace_repository.dart';
import 'package:emergency_app/state/marketplace_controller.dart';

class FakeMarketplaceRepository implements MarketplaceRepository {
  FakeMarketplaceRepository({this.profile});

  ProviderProfile? profile;
  final List<AdminAuditLog> logs = [];
  final List<ProviderProfile> providers = [];

  @override
  Future<void> addAuditLog(AdminAuditLog log) async { logs.add(log); }

  @override
  Future<void> deleteListing(String listingId) async {}

  @override
  Future<ProviderProfile?> fetchProviderProfile(String uid) async {
    if (profile?.ownerUid == uid) return profile;
    for (final p in providers) { if (p.ownerUid == uid) return p; }
    return null;
  }

  @override
  Future<List<AdminAuditLog>> listAuditLogs() async => List.unmodifiable(logs);

  @override
  Future<List<ServiceListing>> listListings({String? providerId}) async => const [];

  @override
  Future<List<OrderItem>> listOrders({String? providerId}) async => const [];

  @override
  Future<List<ProviderProfile>> listProviders() async => List.unmodifiable(providers);

  @override
  Future<ServiceListing> saveListing(ServiceListing listing) async => listing;

  @override
  Future<ProviderProfile> saveProviderProfile(ProviderProfile profile) async { this.profile = profile; return profile; }

  @override
  Future<OrderItem> updateOrderStatus(String orderId, String status) async => throw UnimplementedError();

  @override
  Future<ProviderProfile> updateProviderStatus({required String providerId, required VerificationStatus status, String? reason, String? actorUid}) async {
    final idx = providers.indexWhere((p) => p.id == providerId);
    final base = idx >= 0 ? providers[idx] : profile!;
    final updated = base.copyWith(status: status, rejectionReason: reason, clearRejectionReason: reason == null || reason.isEmpty);
    if (idx >= 0) providers[idx] = updated;
    if (profile?.id == providerId) profile = updated;
    return updated;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('resolveRoleForCurrentUser falls back to selected/local role and defaults to patient', () async {
    final c = MarketplaceController(repository: FakeMarketplaceRepository());
    await c.resolveRoleForCurrentUser(uidOverride: 'u1');
    expect(c.role, UserRole.patient);

    await c.resolveRoleForCurrentUser(uidOverride: 'u2', selectedRole: UserRole.admin);
    expect(c.role, UserRole.admin);

    final c2 = MarketplaceController(repository: FakeMarketplaceRepository());
    await c2.resolveRoleForCurrentUser(uidOverride: 'u2');
    expect(c2.role, UserRole.admin);
  });

  test('approve/reject updates provider status and writes audit log', () async {
    final repo = FakeMarketplaceRepository();
    final provider = ProviderProfile(
      id: 'p1', ownerUid: 'owner1', ownerEmail: 'p@x.com', ownerName: 'P', providerType: ProviderType.doctor,
      displayName: 'Clinic', phone: '1234567890', address: 'MEDTREE Healthcare Center', status: VerificationStatus.pending, submittedAt: DateTime(2026,1,1),
    );
    repo.providers.add(provider);
    final c = MarketplaceController(repository: repo);
    await c.resolveRoleForCurrentUser(uidOverride: 'admin1', selectedRole: UserRole.admin);
    await c.approveProvider('p1', actorUid: 'admin1');
    expect(repo.providers.single.status, VerificationStatus.verified);
    expect(repo.logs.last.action, 'provider_approved');

    await c.rejectProvider('p1', reason: 'Missing license', actorUid: 'admin1');
    expect(repo.providers.single.status, VerificationStatus.rejected);
    expect(repo.providers.single.rejectionReason, 'Missing license');
    expect(repo.logs.last.action, 'provider_rejected');
    expect(repo.logs.last.details, 'Missing license');
  });

  test('clearSession clears role session keys but preserves marketplace store records', () async {
    final store = LocalMarketplaceStore();
    final repo = ApiMarketplaceRepository(store);
    await store.saveProviderProfile(ProviderProfile(
      id: 'p_store', ownerUid: 'owner2', ownerEmail: 'p2@x.com', ownerName: 'P2', providerType: ProviderType.pharmacy,
      displayName: 'Pharm', phone: '9999999999', address: 'Addr', status: VerificationStatus.pending, submittedAt: DateTime(2026,1,2),
    ));
    final c = MarketplaceController(repository: repo);
    await c.resolveRoleForCurrentUser(uidOverride: 'owner2', selectedRole: UserRole.provider, selectedProviderType: ProviderType.pharmacy);
    expect(await AuthPreferences.savedRole(), 'provider');

    await c.clearSession();

    expect(await AuthPreferences.savedRole(), isNull);
    expect(await AuthPreferences.savedProviderType(), isNull);
    expect(await AuthPreferences.savedProviderVerificationStatus(), isNull);
    final providers = await store.listProviders();
    expect(providers.any((p) => p.id == 'p_store'), isTrue);
  });
}
