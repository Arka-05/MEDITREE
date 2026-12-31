import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final c = MarketplaceScope.of(context);
      await Future.wait([c.loadAdminOperations(), c.loadAdminProviders(status: 'pending')]);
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
          const Text('Admin Panel', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          const Text('Verify providers and monitor MediTree operations.', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          if (_loading) const LinearProgressIndicator(),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _Card(label: 'Users', value: '${op?.totalUsers ?? '-'}'),
            _Card(label: 'Providers', value: '${op?.totalProviders ?? '-'}'),
            _Card(label: 'Pending verification', value: '${op?.pendingProviders ?? '-'}'),
            _Card(label: 'Active orders', value: '${op?.activeOrdersCount ?? '-'}'),
            _Card(label: 'Listings', value: '${op?.totalListings ?? '-'}'),
          ]),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.label, required this.value});
  final String label; final String value;
  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 180, child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)), const SizedBox(height: 6), Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink))]))));
  }
}
