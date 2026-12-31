import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../services/api_service.dart';
import '../state/marketplace_controller.dart';

class MarketplaceOrdersScreen extends StatefulWidget {
  const MarketplaceOrdersScreen({super.key});
  @override
  State<MarketplaceOrdersScreen> createState() => _MarketplaceOrdersScreenState();
}

class _MarketplaceOrdersScreenState extends State<MarketplaceOrdersScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      await MarketplaceScope.of(context).loadMyOrders();
    } catch (e) {
      _error = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel(String id) async {
    try {
      await MarketplaceScope.of(context).cancelMyOrder(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order cancelled.')));
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final orders = c.myOrders;
    return Scaffold(
      appBar: AppBar(title: const Text('My Orders')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: _load, child: const Text('Retry'))])))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: orders.isEmpty
                      ? ListView(children: const [SizedBox(height: 200), Center(child: Text('No orders yet.', style: TextStyle(color: AppColors.muted)))])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                          itemCount: orders.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final o = orders[i];
                            final canCancel = o.status != 'cancelled' && o.status != 'completed' && o.status != 'rejected';
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(children: [
                                    Expanded(child: Text(o.serviceTitle.isEmpty ? o.type : o.serviceTitle, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800))),
                                    Text(o.status, style: const TextStyle(color: AppColors.mutedNavy, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ]),
                                  const SizedBox(height: 4),
                                  Text('Amount: ${o.amount.isEmpty ? '-' : o.amount} • ${o.type}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                                  if (o.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(o.notes, style: const TextStyle(color: AppColors.muted, fontSize: 11.5))),
                                  if (canCancel)
                                    Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _cancel(o.id), style: TextButton.styleFrom(foregroundColor: AppColors.danger), child: const Text('Cancel order'))),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
