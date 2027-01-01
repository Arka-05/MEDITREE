import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../../widgets/document_helper.dart';
import '../../widgets/payment_widgets.dart';

class ProviderOrdersScreen extends StatefulWidget {
  const ProviderOrdersScreen({super.key});
  @override
  State<ProviderOrdersScreen> createState() => _ProviderOrdersScreenState();
}

class _ProviderOrdersScreenState extends State<ProviderOrdersScreen> {
  bool _loading = false;
  String? _uploadingOrderId;
  String? _viewingPrescriptionId;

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

  String _statusLabel(String status, {bool ambulance = false}) {
    if (ambulance) {
      switch (status.toLowerCase()) {
        case 'pending': return 'Waiting for Driver';
        case 'accepted': return 'Request Accepted';
        case 'in_progress': return 'On the Way';
        case 'ready': return 'Arrived';
        case 'completed': return 'Completed';
        case 'cancelled': return 'Cancelled';
        case 'rejected': return 'Rejected';
      }
    }
    switch (status.toLowerCase()) {
      case 'pending': return 'Pending';
      case 'accepted': return 'Accepted';
      case 'in_progress': return 'In Progress';
      case 'ready': return 'Ready';
      case 'completed': return 'Completed';
      case 'cancelled': return 'Cancelled';
      case 'rejected': return 'Rejected';
      default: return status;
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

  Future<void> _uploadReport(OrderItem order) async {
    if (_uploadingOrderId != null) return;
    final picked = await pickDocumentFile(context);
    if (picked == null || !mounted) return;
    setState(() => _uploadingOrderId = order.id);
    try {
      await MarketplaceScope.of(context).uploadOrderReport(
        order.id,
        bytes: picked.bytes,
        fileName: picked.fileName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report uploaded successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _uploadingOrderId = null);
    }
  }

  Future<void> _viewPrescription(OrderItem order) async {
    if (_viewingPrescriptionId != null) return;
    setState(() => _viewingPrescriptionId = order.id);
    try {
      final link = await MarketplaceScope.of(context).getOrderPrescriptionLink(order.id);
      if (!mounted) return;
      await openSignedDocument(
        context,
        link,
        title: 'Prescription • ${order.patientName}',
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _viewingPrescriptionId = null);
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.serviceTitle.isEmpty ? order.type : order.serviceTitle,
                                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${order.patientName} • ${order.patientPhone}\nStatus: ${order.status}${order.notes.isNotEmpty ? '\nNotes: ${order.notes}' : ''}',
                                style: const TextStyle(color: AppColors.mutedNavy, height: 1.35),
                              ),
                              const SizedBox(height: 8),
                              PaymentStatusBadge(order: order),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) => _updateStatus(order.id, v),
                          itemBuilder: (_) {
                            final isAmbulance = order.type == 'ambulance';
                            final items = <String>[
                              'accepted',
                              'in_progress',
                              'ready',
                              'completed',
                              'rejected',
                              'cancelled',
                            ];
                            return [
                              for (final v in items)
                                PopupMenuItem(
                                  value: v,
                                  child: Text(_statusLabel(v, ambulance: isAmbulance)),
                                ),
                            ];
                          },
                        ),
                      ],
                    ),
                    if (order.hasReport || order.hasPrescription) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (order.hasReport)
                            Chip(
                              avatar: const Icon(Icons.assignment_turned_in_outlined, size: 16, color: AppColors.emerald),
                              label: Text(
                                order.reportFileName?.isNotEmpty == true
                                    ? 'Report: ${order.reportFileName}'
                                    : 'Report uploaded',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          if (order.hasPrescription)
                            Chip(
                              avatar: const Icon(Icons.medication_outlined, size: 16, color: AppColors.royal),
                              label: Text(
                                order.prescriptionFileName?.isNotEmpty == true
                                    ? 'Rx: ${order.prescriptionFileName}'
                                    : 'Prescription attached',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: Key('provider-upload-report-${order.id}'),
                          onPressed: _uploadingOrderId == order.id ? null : () => _uploadReport(order),
                          icon: _uploadingOrderId == order.id
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.upload_file_rounded, size: 17),
                          label: Text(
                            _uploadingOrderId == order.id
                                ? 'Uploading...'
                                : (order.hasReport ? 'Replace Report' : 'Upload Report (PDF/Image)'),
                          ),
                        ),
                        if (order.hasPrescription)
                          FilledButton.tonalIcon(
                            key: Key('provider-view-rx-${order.id}'),
                            onPressed: _viewingPrescriptionId == order.id
                                ? null
                                : () => _viewPrescription(order),
                            icon: _viewingPrescriptionId == order.id
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.visibility_outlined, size: 17),
                            label: const Text('View Prescription'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
