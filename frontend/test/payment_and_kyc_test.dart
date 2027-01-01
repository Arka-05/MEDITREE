import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/models/marketplace_models.dart';
import 'package:emergency_app/screens/admin/admin_operations_screen.dart';
import 'package:emergency_app/screens/admin/admin_provider_verification_screen.dart';
import 'package:emergency_app/screens/provider/provider_onboarding_screen.dart';
import 'package:emergency_app/services/api_service.dart';
import 'package:emergency_app/services/marketplace_repository.dart';
import 'package:emergency_app/state/marketplace_controller.dart';
import 'package:emergency_app/widgets/payment_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMarketplaceRepository extends MarketplaceRepository {
  _FakeMarketplaceRepository({
    this.providers = const [],
    this.operations,
  });

  List<ProviderProfile> providers;
  AdminOperationsSummary? operations;
  final List<OrderItem> orders = const [];

  String? lastInitiatedMethod;
  String? lastPayerRef;
  bool? lastSimulateFailure;
  String? purgedProviderId;

  @override
  Future<PaymentInitiateResponse> initiateOrderPayment(
    String orderId, {
    required String method,
  }) async {
    lastInitiatedMethod = method;
    return PaymentInitiateResponse(
      orderId: orderId,
      paymentOrderId: 'payord_test123',
      amount: 500,
      amountPaise: 50000,
      currency: 'INR',
      method: method,
      signature: 'sig_hmac_abc',
      platformFee: method == 'cod' ? 0 : 25,
      providerPayout: method == 'cod' ? 500 : 475,
    );
  }

  @override
  Future<OrderItem> verifyOrderPayment(
    String orderId, {
    required String paymentOrderId,
    required String signature,
    required String method,
    String? payerRef,
    bool simulateFailure = false,
  }) async {
    lastPayerRef = payerRef;
    lastSimulateFailure = simulateFailure;
    if (simulateFailure) {
      throw const ApiException(
        'Sandbox payment declined (simulated failure). Please retry or choose another method.',
        statusCode: 402,
      );
    }
    final isCod = method == 'cod';
    return OrderItem(
      id: orderId,
      type: 'lab',
      patientName: 'Aritra',
      patientPhone: '+91 9812345678',
      providerId: 'prov-1',
      status: 'pending',
      createdAt: DateTime(2027, 1, 1),
      serviceTitle: 'CBC Blood Test',
      amount: '500',
      paymentStatus: isCod ? 'cod_pending' : 'paid',
      paymentMethod: method,
      transactionId: isCod ? 'COD-TEST123456' : 'MTX-TEST123456',
      paidAt: isCod ? null : '2027-01-01T12:00:00Z',
      platformFee: 25,
      providerPayout: 475,
    );
  }

  @override
  Future<List<OrderItem>> getMyOrders() async => orders;

  @override
  Future<AdminOperationsSummary> getAdminOperations() async {
    return operations!;
  }

  @override
  Future<List<ProviderProfile>> getAdminProviders({String? status}) async {
    if (status == null) return providers;
    return providers.where((p) => p.status.name == status).toList();
  }

  @override
  Future<ProviderProfile> purgeProviderKyc(String providerId) async {
    purgedProviderId = providerId;
    providers = providers
        .map(
          (p) => p.id == providerId
              ? p.copyWith(
                  hasKycDocument: false,
                  kycStatus: 'verified_and_purged',
                  kycPurgedAt: '2027-01-01T12:00:00Z',
                )
              : p,
        )
        .toList();
    return providers.firstWhere((p) => p.id == providerId);
  }
}

void main() {
  group('Payment & KYC model parsing', () {
    test('OrderItem defaults paymentStatus to unpaid and parses new fields', () {
      final minimal = OrderItem.fromJson({'id': 'o1', 'status': 'pending'});
      expect(minimal.paymentStatus, 'unpaid');
      expect(minimal.paymentMethod, isNull);
      expect(minimal.platformFee, isNull);

      final full = OrderItem.fromJson({
        'id': 'o2',
        'type': 'pharmacy',
        'status': 'cancelled',
        'amount': '500',
        'paymentStatus': 'refunded',
        'paymentMethod': 'upi',
        'transactionId': 'MTX-123',
        'paidAt': '2027-01-01T10:00:00Z',
        'refundId': 'RFD-456',
        'refundedAt': '2027-01-01T11:00:00Z',
        'platformFee': 25,
        'providerPayout': 475.0,
      });
      expect(full.paymentStatus, 'refunded');
      expect(full.paymentMethod, 'upi');
      expect(full.transactionId, 'MTX-123');
      expect(full.refundId, 'RFD-456');
      expect(full.platformFee, 25.0);
      expect(full.providerPayout, 475.0);
    });

    test('ProviderProfile parses kycStatus and kycPurgedAt', () {
      final profile = ProviderProfile.fromJson({
        'id': 'p1',
        'status': 'verified',
        'kycStatus': 'verified_and_purged',
        'kycPurgedAt': '2027-01-01T12:00:00Z',
        'hasKycDocument': false,
      });
      expect(profile.kycStatus, 'verified_and_purged');
      expect(profile.kycPurgedAt, '2027-01-01T12:00:00Z');
      expect(profile.hasKycDocument, isFalse);
    });
  });

  group('Payment widgets', () {
    testWidgets('PaymentStatusBadge renders paid, cod_pending, refunded, failed',
        (tester) async {
      final base = OrderItem(
        id: '1',
        type: 'pharmacy',
        patientName: 'A',
        patientPhone: '999',
        providerId: 'p',
        status: 'pending',
        createdAt: DateTime(2027, 1, 1),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PaymentStatusBadge(
                  order: base.copyWith(
                    paymentStatus: 'paid',
                    paymentMethod: 'upi',
                    transactionId: 'MTX-001',
                  ),
                ),
                PaymentStatusBadge(
                  order: base.copyWith(paymentStatus: 'cod_pending'),
                ),
                PaymentStatusBadge(
                  order: base.copyWith(
                    paymentStatus: 'refunded',
                    refundId: 'RFD-009',
                  ),
                ),
                PaymentStatusBadge(
                  order: base.copyWith(paymentStatus: 'failed'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Paid (UPI)'), findsOneWidget);
      expect(find.text('MTX-001'), findsOneWidget);
      expect(find.text('Pay on Delivery'), findsOneWidget);
      expect(find.text('Refunded'), findsOneWidget);
      expect(find.text('RFD-009'), findsOneWidget);
      expect(find.text('Payment Failed'), findsOneWidget);
    });

    testWidgets('SandboxCheckoutSheet completes UPI payment and shows receipt',
        (tester) async {
      final repo = _FakeMarketplaceRepository();
      final controller = MarketplaceController(repository: repo);
      final order = OrderItem(
        id: 'ord-1',
        type: 'lab',
        patientName: 'Aritra',
        patientPhone: '+91 9812345678',
        providerId: 'prov-1',
        status: 'pending',
        createdAt: DateTime(2027, 1, 1),
        serviceTitle: 'CBC Blood Test',
        amount: '500',
        platformFee: 25,
        providerPayout: 475,
      );

      await tester.pumpWidget(
        MarketplaceScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: SandboxCheckoutSheet(order: order)),
          ),
        ),
      );

      expect(find.text('MediTree Pay • Sandbox Mode'), findsOneWidget);
      expect(find.textContaining('Provider payout ₹475'), findsOneWidget);
      expect(find.textContaining('Platform fee ₹25'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('checkout-upi-input')),
        'aritra@oksbi',
      );
      await tester.tap(find.byKey(const Key('checkout-pay-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(repo.lastInitiatedMethod, 'upi');
      expect(repo.lastPayerRef, 'aritra@oksbi');
      expect(repo.lastSimulateFailure, isFalse);
      expect(find.text('Payment Successful'), findsOneWidget);
      expect(find.text('MTX-TEST123456'), findsOneWidget);
    });

    testWidgets('SandboxCheckoutSheet ambulance defaults to COD with 0% fee badge',
        (tester) async {
      final repo = _FakeMarketplaceRepository();
      final controller = MarketplaceController(repository: repo);
      final ambulanceOrder = OrderItem(
        id: 'amb-1',
        type: 'ambulance',
        patientName: 'Aritra',
        patientPhone: '+91 9812345678',
        providerId: 'prov-amb',
        status: 'pending',
        createdAt: DateTime(2027, 1, 1),
        serviceTitle: 'ALS Ambulance',
        amount: '1200',
      );

      await tester.pumpWidget(
        MarketplaceScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SandboxCheckoutSheet(
                order: ambulanceOrder,
                isPostOrder: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('0% Platform Fee • Emergency Priority'), findsOneWidget);
      expect(find.text('Confirm Pay After Arrival'), findsOneWidget);
      expect(find.text('Pay Online Now (Optional)'), findsOneWidget);

      final failLink = find.byKey(const Key('checkout-simulate-failure'));
      await tester.ensureVisible(failLink);
      await tester.pumpAndSettle();
      await tester.tap(failLink);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(repo.lastSimulateFailure, isTrue);
      expect(find.textContaining('simulated failure'), findsOneWidget);
    });
  });

  group('Admin ledger & KYC auto-purge UI', () {
    testWidgets('AdminOperationsScreen shows sandbox ledger metrics',
        (tester) async {
      final repo = _FakeMarketplaceRepository(
        operations: const AdminOperationsSummary(
          totalUsers: 12,
          totalProviders: 4,
          pendingProviders: 1,
          verifiedProviders: 3,
          rejectedProviders: 0,
          totalListings: 10,
          activeListings: 8,
          totalOrders: 6,
          activeOrdersCount: 2,
          ordersByStatus: {'pending': 2},
          recentOrders: [],
          paidOrdersCount: 3,
          codOrdersCount: 2,
          refundedOrdersCount: 1,
          grossVolumeInr: 2500,
          providerPayoutsInr: 2375,
          platformRevenueInr: 125,
        ),
      );
      final controller = MarketplaceController(repository: repo);

      await tester.pumpWidget(
        MarketplaceScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: AdminOperationsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gross Volume (₹)'), findsOneWidget);
      expect(find.text('₹2500'), findsOneWidget);
      expect(find.text('Provider Payouts (₹)'), findsOneWidget);
      expect(find.text('₹2375'), findsOneWidget);
      expect(find.text('Platform Revenue (₹)'), findsOneWidget);
      expect(find.text('₹125'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('COD'), findsOneWidget);
      expect(find.text('Refunded'), findsOneWidget);
    });

    testWidgets('ProviderOnboardingScreen displays KYC privacy guarantee',
        (tester) async {
      final controller = MarketplaceController(
        repository: _FakeMarketplaceRepository(),
      );
      await tester.pumpWidget(
        MarketplaceScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: ProviderOnboardingScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Privacy Guarantee: Your KYC document is stored privately and permanently deleted immediately after admin verification.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'AdminProviderVerificationScreen renders purged badge and Purge KYC Now',
      (tester) async {
        final repo = _FakeMarketplaceRepository(
          providers: [
            ProviderProfile(
              id: 'p-purged',
              ownerUid: 'u1',
              ownerEmail: 'one@meditree.app',
              ownerName: 'One',
              providerType: ProviderType.doctor,
              displayName: 'Dr. Purged Clinic',
              phone: '999',
              address: 'Kolkata',
              status: VerificationStatus.verified,
              submittedAt: DateTime(2027, 1, 1),
              hasKycDocument: false,
              kycStatus: 'verified_and_purged',
            ),
            ProviderProfile(
              id: 'p-legacy',
              ownerUid: 'u2',
              ownerEmail: 'two@meditree.app',
              ownerName: 'Two',
              providerType: ProviderType.hospital,
              displayName: 'Legacy Hospital',
              phone: '888',
              address: 'Kolkata',
              status: VerificationStatus.verified,
              submittedAt: DateTime(2027, 1, 1),
              hasKycDocument: true,
              kycFileName: 'license.pdf',
              kycStatus: 'uploaded',
            ),
          ],
        );
        final controller = MarketplaceController(repository: repo);

        await tester.pumpWidget(
          MarketplaceScope(
            controller: controller,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: AdminProviderVerificationScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('verified'));
        await tester.pumpAndSettle();

        expect(find.text('KYC Verified & Auto-Purged'), findsOneWidget);
        expect(find.byKey(const Key('admin-view-kyc-p-purged')), findsNothing);
        expect(find.byKey(const Key('admin-purge-kyc-p-legacy')), findsOneWidget);

        await tester.tap(find.byKey(const Key('admin-purge-kyc-p-legacy')));
        await tester.pumpAndSettle();

        expect(repo.purgedProviderId, 'p-legacy');
        expect(find.text('KYC Verified & Auto-Purged'), findsNWidgets(2));
        expect(find.byKey(const Key('admin-purge-kyc-p-legacy')), findsNothing);
      },
    );
  });
}
