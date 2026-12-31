import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class ProviderOrdersScreen extends StatefulWidget {
  const ProviderOrdersScreen({super.key});
  @override
  State<ProviderOrdersScreen> createState() => _ProviderOrdersScreenState();
}

class _ProviderOrdersScreenState extends State<ProviderOrdersScreen> {
  bool _loading = false;

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadProviderWorkspaceData();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(String orderId, String status) async {
    final notesController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update to $status'),
        content: TextField(controller: notesController, decoration: const InputDecoration(labelText: 'Notes (optional)'), maxLines: 2),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
        ],
      ),
    );
    final notes = notesController.text.trim();
    notesController.dispose();
    if (ok != true || !mounted) return;
    try {
      await MarketplaceScope.of(context).updateOrderStatus(orderId, status, notes: notes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Order updated to $status.')));
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Orders / Requests', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (c.orders.isEmpty && !_loading) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No orders yet.'))),
          for (final order in c.orders)
            Card(
              child: ListTile(
                title: Text(order.serviceTitle.isEmpty ? order.type : order.serviceTitle),
                subtitle: Text('${order.patientName} • ${order.patientPhone}\nStatus: ${order.status}${order.notes.isNotEmpty ? '\nNotes: ${order.notes}' : ''}'),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (v) => _updateStatus(order.id, v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'accepted', child: Text('Accept')),
                    PopupMenuItem(value: 'in_progress', child: Text('In progress')),
                    PopupMenuItem(value: 'ready', child: Text('Ready')),
                    PopupMenuItem(value: 'completed', child: Text('Complete')),
                    PopupMenuItem(value: 'rejected', child: Text('Reject')),
                    PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
