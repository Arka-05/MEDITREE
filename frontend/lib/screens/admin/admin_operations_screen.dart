import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/app_theme.dart';
import '../../state/marketplace_controller.dart';

class AdminOperationsScreen extends StatelessWidget {
  const AdminOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Operations', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        Card(child: ListTile(title: const Text('Appointments'), subtitle: Text('${app.appointments.length} total in current session'))),
        Card(child: ListTile(title: const Text('Ambulance requests'), subtitle: Text('${app.ambulanceRequests.length} total in current session'))),
        Card(child: ListTile(title: const Text('Medicine orders'), subtitle: Text('${app.medicineOrders.length} total in current session'))),
        const SizedBox(height: 10),
        const Text('Marketplace orders', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        const SizedBox(height: 8),
        if (c.orders.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No marketplace orders.'))),
        for (final o in c.orders)
          Card(child: ListTile(title: Text(o.serviceTitle.isEmpty ? o.type : o.serviceTitle), subtitle: Text('${o.patientName} • ${o.status} • ${o.providerId}'))),
      ],
    );
  }
}
