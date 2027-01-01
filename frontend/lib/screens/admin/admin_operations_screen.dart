import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../../widgets/payment_widgets.dart';

class AdminOperationsScreen extends StatefulWidget {
  const AdminOperationsScreen({super.key});
  @override
  State<AdminOperationsScreen> createState() => _AdminOperationsScreenState();
}

class _AdminOperationsScreenState extends State<AdminOperationsScreen> {
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadAdminOperations();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final op = c.operations;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Operations', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (op == null && !_loading) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No operations data.'))),
          if (op != null) ...[
            Wrap(spacing: 12, runSpacing: 12, children: [
              _metric('Total users', op.totalUsers),
              _metric('Providers', op.totalProviders),
              _metric('Pending', op.pendingProviders),
              _metric('Verified', op.verifiedProviders),
              _metric('Listings', op.totalListings),
              _metric('Active listings', op.activeListings),
              _metric('Orders', op.totalOrders),
              _metric('Active orders', op.activeOrdersCount),
            ]),
            const SizedBox(height: 16),
            const Text('Payment Ledger (Sandbox)', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _textMetric('Gross Volume (₹)', formatInr(op.grossVolumeInr), accent: AppColors.deepTeal),
              _textMetric('Provider Payouts (₹)', formatInr(op.providerPayoutsInr), accent: AppColors.emerald),
              _textMetric('Platform Revenue (₹)', formatInr(op.platformRevenueInr), accent: AppColors.royal),
              _metric('Paid', op.paidOrdersCount),
              _metric('COD', op.codOrdersCount),
              _metric('Refunded', op.refundedOrdersCount),
            ]),
            const SizedBox(height: 16),
            const Text('Orders by status', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 8),
            if (op.ordersByStatus.isEmpty) const Text('No status data.', style: TextStyle(color: AppColors.muted)),
            for (final e in op.ordersByStatus.entries)
              Card(child: ListTile(title: Text(e.key), trailing: Text('${e.value}'))),
            const SizedBox(height: 12),
            const Text('Recent orders', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 8),
            for (final o in op.recentOrders)
              Card(child: ListTile(title: Text(o.serviceTitle.isEmpty ? o.type : o.serviceTitle), subtitle: Text('${o.patientName} • ${o.status} • ${o.providerId}'))),
          ],
        ],
      ),
    );
  }

  Widget _metric(String label, int value) => SizedBox(width: 160, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)), const SizedBox(height: 4), Text('$value', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink))]))));

  Widget _textMetric(String label, String value, {Color accent = AppColors.ink}) => SizedBox(
        width: 160,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 4),
                Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: accent)),
              ],
            ),
          ),
        ),
      );
}
