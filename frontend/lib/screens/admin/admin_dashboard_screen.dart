import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../state/marketplace_controller.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final pending = c.providers.where((p) => p.status == VerificationStatus.pending).length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Admin Panel', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 6),
        const Text('Verify providers and monitor MediTree operations.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _Card(label: 'Providers', value: '${c.providers.length}'),
          _Card(label: 'Pending verification', value: '$pending'),
          _Card(label: 'Orders/requests', value: '${c.orders.length}'),
          _Card(label: 'Audit logs', value: '${c.auditLogs.length}'),
        ]),
      ],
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
