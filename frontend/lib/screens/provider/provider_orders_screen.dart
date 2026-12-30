import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../state/marketplace_controller.dart';

class ProviderOrdersScreen extends StatelessWidget {
  const ProviderOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Orders / Requests', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        if (c.orders.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No orders yet.'))),
        for (final order in c.orders)
          Card(
            child: ListTile(
              title: Text(order.serviceTitle.isEmpty ? order.type : order.serviceTitle),
              subtitle: Text('${order.patientName} • ${order.patientPhone}\nStatus: ${order.status}'),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (v) => c.updateOrderStatus(order.id, v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'accepted', child: Text('Accept')),
                  PopupMenuItem(value: 'completed', child: Text('Complete')),
                  PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
