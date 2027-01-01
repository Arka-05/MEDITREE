import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/marketplace_models.dart';
import '../services/api_service.dart';
import '../state/marketplace_controller.dart';
import '../widgets/document_helper.dart';
import '../widgets/payment_widgets.dart';

class MarketplaceOrdersScreen extends StatefulWidget {
  const MarketplaceOrdersScreen({super.key});
  @override
  State<MarketplaceOrdersScreen> createState() => _MarketplaceOrdersScreenState();
}

class _MarketplaceOrdersScreenState extends State<MarketplaceOrdersScreen> {
  bool _loading = true;
  String? _error;
  String? _busyReportOrderId;
  String? _busyPrescriptionOrderId;
  String? _uploadingRxOrderId;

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

  Future<void> _openReport(OrderItem order, {required bool download}) async {
    if (_busyReportOrderId != null) return;
    setState(() => _busyReportOrderId = order.id);
    try {
      final link = await MarketplaceScope.of(context).getOrderReportLink(
        order.id,
        download: download,
      );
      if (!mounted) return;
      await openSignedDocument(
        context,
        link,
        title: 'Lab Report • ${order.serviceTitle.isEmpty ? order.type : order.serviceTitle}',
        forceExternal: download,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busyReportOrderId = null);
    }
  }

  Future<void> _uploadPrescription(OrderItem order) async {
    if (_uploadingRxOrderId != null) return;
    final picked = await pickDocumentFile(context);
    if (picked == null || !mounted) return;
    setState(() => _uploadingRxOrderId = order.id);
    try {
      await MarketplaceScope.of(context).uploadOrderPrescription(
        order.id,
        bytes: picked.bytes,
        fileName: picked.fileName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prescription attached successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _uploadingRxOrderId = null);
    }
  }

  Future<void> _viewPrescription(OrderItem order) async {
    if (_busyPrescriptionOrderId != null) return;
    setState(() => _busyPrescriptionOrderId = order.id);
    try {
      final link = await MarketplaceScope.of(context).getOrderPrescriptionLink(order.id);
      if (!mounted) return;
      await openSignedDocument(
        context,
        link,
        title: 'Prescription • ${order.serviceTitle.isEmpty ? order.type : order.serviceTitle}',
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busyPrescriptionOrderId = null);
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
                            final isMedicineOrder =
                                o.type.toLowerCase() == 'medicine' || o.type.toLowerCase() == 'pharmacy';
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
                                  const SizedBox(height: 8),
                                  PaymentStatusBadge(order: o),
                                  if (o.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(o.notes, style: const TextStyle(color: AppColors.muted, fontSize: 11.5))),
                                  if (o.hasReport || o.hasPrescription) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (o.hasReport)
                                          Chip(
                                            avatar: const Icon(Icons.assignment_turned_in_outlined, size: 16, color: AppColors.emerald),
                                            label: Text(
                                              o.reportFileName?.isNotEmpty == true
                                                  ? 'Report: ${o.reportFileName}'
                                                  : 'Report ready',
                                              style: const TextStyle(fontSize: 11.5),
                                            ),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        if (o.hasPrescription)
                                          Chip(
                                            avatar: const Icon(Icons.medication_outlined, size: 16, color: AppColors.royal),
                                            label: Text(
                                              o.prescriptionFileName?.isNotEmpty == true
                                                  ? 'Rx: ${o.prescriptionFileName}'
                                                  : 'Prescription attached',
                                              style: const TextStyle(fontSize: 11.5),
                                            ),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                      ],
                                    ),
                                  ],
                                  if (o.hasReport || isMedicineOrder || o.hasPrescription) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (o.hasReport) ...[
                                          FilledButton.tonalIcon(
                                            key: Key('patient-view-report-${o.id}'),
                                            onPressed: _busyReportOrderId == o.id
                                                ? null
                                                : () => _openReport(o, download: false),
                                            icon: _busyReportOrderId == o.id
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child: CircularProgressIndicator(strokeWidth: 2),
                                                  )
                                                : const Icon(Icons.visibility_outlined, size: 17),
                                            label: const Text('View / Download Report'),
                                          ),
                                          OutlinedButton.icon(
                                            key: Key('patient-download-report-${o.id}'),
                                            onPressed: _busyReportOrderId == o.id
                                                ? null
                                                : () => _openReport(o, download: true),
                                            icon: const Icon(Icons.download_rounded, size: 17),
                                            label: const Text('Download'),
                                          ),
                                        ],
                                        if (isMedicineOrder)
                                          OutlinedButton.icon(
                                            key: Key('patient-upload-rx-${o.id}'),
                                            onPressed: _uploadingRxOrderId == o.id
                                                ? null
                                                : () => _uploadPrescription(o),
                                            icon: _uploadingRxOrderId == o.id
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child: CircularProgressIndicator(strokeWidth: 2),
                                                  )
                                                : const Icon(Icons.upload_file_rounded, size: 17),
                                            label: Text(
                                              _uploadingRxOrderId == o.id
                                                  ? 'Uploading...'
                                                  : (o.hasPrescription
                                                      ? 'Replace Prescription'
                                                      : 'Attach Prescription'),
                                            ),
                                          ),
                                        if (o.hasPrescription)
                                          TextButton.icon(
                                            key: Key('patient-view-rx-${o.id}'),
                                            onPressed: _busyPrescriptionOrderId == o.id
                                                ? null
                                                : () => _viewPrescription(o),
                                            icon: _busyPrescriptionOrderId == o.id
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child: CircularProgressIndicator(strokeWidth: 2),
                                                  )
                                                : const Icon(Icons.description_outlined, size: 17),
                                            label: const Text('View Prescription'),
                                          ),
                                      ],
                                    ),
                                  ],
                                  if (canCancel ||
                                      ((o.paymentStatus == 'unpaid' ||
                                              o.paymentStatus == 'failed' ||
                                              o.paymentStatus == 'pending_verification') &&
                                          o.status != 'cancelled' &&
                                          o.status != 'rejected')) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if ((o.paymentStatus == 'unpaid' ||
                                                o.paymentStatus == 'failed' ||
                                                o.paymentStatus == 'pending_verification') &&
                                            o.status != 'cancelled' &&
                                            o.status != 'rejected') ...[
                                          FilledButton.icon(
                                            key: Key('patient-pay-now-${o.id}'),
                                            onPressed: () async {
                                              await showSandboxCheckoutSheet(
                                                context,
                                                order: o,
                                              );
                                              if (mounted) _load();
                                            },
                                            icon: const Icon(
                                              Icons.payments_outlined,
                                              size: 16,
                                            ),
                                            label: Text(
                                              o.type.toLowerCase() == 'ambulance'
                                                  ? 'Pay Online Now'
                                                  : 'Pay Now',
                                            ),
                                            style: FilledButton.styleFrom(
                                              backgroundColor: AppColors.deepTeal,
                                              foregroundColor: Colors.white,
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 8,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        if (canCancel)
                                          TextButton(
                                            onPressed: () => _cancel(o.id),
                                            style: TextButton.styleFrom(
                                              foregroundColor: AppColors.danger,
                                            ),
                                            child: const Text('Cancel order'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
