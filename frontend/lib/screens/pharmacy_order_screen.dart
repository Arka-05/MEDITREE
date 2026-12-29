import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_models.dart';
import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/pharmacy_models.dart';
import '../services/api_service.dart';

class PharmacyOrderScreen extends StatefulWidget {
  const PharmacyOrderScreen({
    super.key,
    required this.pharmacy,
    required this.medicine,
  });

  final PharmacyProfile pharmacy;
  final PharmacyMedicine medicine;

  @override
  State<PharmacyOrderScreen> createState() => _PharmacyOrderScreenState();
}

class _PharmacyOrderScreenState extends State<PharmacyOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  int _qty = 1;
  bool _prefilled = false;
  bool _isPlacing = false;
  bool _analyzingPrescription = false;
  String? _prescriptionName;
  String? _prescriptionPath;
  String? _prescriptionError;
  Map<String, dynamic>? _prescriptionResult;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    final user = AppScope.of(context).user;
    _name.text = user.name;
    _phone.text = user.phone;
    _address.text = user.address;
    _prefilled = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickPrescription() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 80);
      if (picked == null || !mounted) return;
      setState(() {
        _prescriptionName = picked.name;
        _prescriptionPath = null;
        _prescriptionResult = null;
        _prescriptionError = null;
        _analyzingPrescription = true;
      });

      final result = await ApiService.analyzePrescription(
        picked.path,
        widget.medicine.name,
      );
      if (!mounted) return;
      setState(() {
        _prescriptionResult = result;
        _prescriptionName = (result['prescription_name'] ?? picked.name)
            .toString();
        _prescriptionPath = (result['storage_path'] ?? '').toString().isEmpty
            ? null
            : result['storage_path'].toString();
      });
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException
          ? e.message
          : e.toString().replaceFirst('Exception: ', '');
      setState(() => _prescriptionError = message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _analyzingPrescription = false);
    }
  }

  Future<void> _placeOrder() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final isValidPrescription =
        _prescriptionResult?['is_valid_prescription'] == true &&
        _prescriptionPath != null;
    if (widget.medicine.requiresPrescription && !isValidPrescription) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Upload and verify a valid prescription before ordering.',
          ),
        ),
      );
      return;
    }
    if (!widget.medicine.inStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This item is currently out of stock.')),
      );
      return;
    }
    if (!widget.pharmacy.acceptingOrders) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This pharmacy is not accepting new orders right now.'),
        ),
      );
      return;
    }
    final order = MedicineOrder(
      id: '',
      medicineName: widget.medicine.name,
      price: widget.medicine.priceLabel,
      quantity: _qty,
      customerName: _name.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      date: DateTime.now(),
      status: MedicineOrderStatus.placed,
      providerId: widget.pharmacy.uid,
      providerName: widget.pharmacy.displayName,
      medicineId: widget.medicine.id,
      prescriptionName: isValidPrescription ? _prescriptionName : null,
      prescriptionPath: isValidPrescription ? _prescriptionPath : null,
      requiresPrescription: widget.medicine.requiresPrescription,
      notes: _notes.text.trim(),
    );
    setState(() => _isPlacing = true);
    try {
      final created = await AppScope.of(context).placeMedicineOrder(order);
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Order placed'),
          content: Text(
            '${created.medicineName} (x${created.quantity}) has been placed.\nOrder ID: ${created.id}',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pop(context);
                Navigator.push(
                  context,
                  premiumRoute(const PharmacyOrdersScreen()),
                );
              },
              child: const Text('Track order'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _isPlacing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pharmacy = widget.pharmacy;
    final medicine = widget.medicine;
    final canOrder = medicine.inStock && pharmacy.acceptingOrders;
    return Scaffold(
      appBar: AppBar(title: const Text('Place medicine order')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: AppColors.emerald,
                        size: 15,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          pharmacy.displayName,
                          style: const TextStyle(
                            color: AppColors.mutedNavy,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    medicine.name,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (medicine.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      medicine.description,
                      style: const TextStyle(
                        color: AppColors.mutedNavy,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${medicine.priceLabel} / ${medicine.unitLabel}',
                        style: const TextStyle(
                          color: AppColors.emerald,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        medicine.inStock ? 'In stock' : 'Out of stock',
                        style: TextStyle(
                          color: medicine.inStock
                              ? AppColors.emerald
                              : AppColors.danger,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if (medicine.requiresPrescription) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Prescription required for this medicine.',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (!pharmacy.acceptingOrders) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'This pharmacy is not accepting new orders right now.',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Quantity',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  '$_qty',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  onPressed: _qty < 10 ? () => setState(() => _qty++) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
              keyboardType: TextInputType.phone,
              validator: (v) => (v == null || v.trim().length < 10)
                  ? 'Enter valid phone'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Delivery address'),
              maxLines: 2,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _analyzingPrescription ? null : _pickPrescription,
              icon: _analyzingPrescription
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_rounded),
              label: Text(
                _analyzingPrescription
                    ? 'Analyzing prescription...'
                    : (_prescriptionName == null
                          ? 'Upload prescription (if required)'
                          : 'Prescription: $_prescriptionName'),
              ),
            ),
            if (_analyzingPrescription ||
                _prescriptionError != null ||
                _prescriptionResult != null) ...[
              const SizedBox(height: 10),
              _PrescriptionResultCard(
                isLoading: _analyzingPrescription,
                error: _prescriptionError,
                result: _prescriptionResult,
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.aquaMist,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'Medicine sales follow applicable prescription and pharmacy regulations. Prescription medicines are dispensed only against a valid prescription. No online payment is collected in the app.',
                style: TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 11,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: canOrder && !_isPlacing ? () => _placeOrder() : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emerald,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                _isPlacing
                    ? 'Placing order...'
                    : (canOrder ? 'Place order' : 'Ordering unavailable'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PharmacyOrdersScreen extends StatefulWidget {
  const PharmacyOrdersScreen({super.key});

  @override
  State<PharmacyOrdersScreen> createState() => _PharmacyOrdersScreenState();
}

class _PharmacyOrdersScreenState extends State<PharmacyOrdersScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AppScope.of(context).loadMedicineOrders();
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel(MedicineOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel medicine order?'),
        content: Text('Order for ${order.medicineName} will be cancelled.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await AppScope.of(context).cancelMedicineOrder(order.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = AppScope.of(context).medicineOrders;
    return Scaffold(
      appBar: AppBar(title: const Text('Medicine orders')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : orders.isEmpty
          ? const Center(
              child: Text(
                'No medicine orders yet.',
                style: TextStyle(color: AppColors.muted),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final o = orders[index];
                  final canCancel =
                      o.status != MedicineOrderStatus.delivered &&
                      o.status != MedicineOrderStatus.cancelled;
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.medicineName,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            _StatusChip(status: o.status),
                          ],
                        ),
                        if (o.providerName.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            o.providerName,
                            style: const TextStyle(
                              color: AppColors.emerald,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'Qty: ${o.quantity} • ${o.price} • ${o.id}',
                          style: const TextStyle(
                            color: AppColors.mutedNavy,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          o.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 10.5,
                          ),
                        ),
                        if (o.prescriptionName != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Prescription: ${o.prescriptionName}',
                            style: const TextStyle(
                              color: AppColors.emerald,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        _OrderTracker(status: o.status),
                        if (canCancel)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => _cancel(o),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger,
                              ),
                              child: const Text('Cancel order'),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _PrescriptionResultCard extends StatelessWidget {
  const _PrescriptionResultCard({
    required this.isLoading,
    required this.error,
    required this.result,
  });

  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? result;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Analyzing prescription...',
                style: TextStyle(color: AppColors.mutedNavy, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
        ),
        child: Text(
          error!,
          style: const TextStyle(
            color: AppColors.danger,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      );
    }

    final data = result;
    if (data == null) return const SizedBox.shrink();

    final isValid = data['is_valid_prescription'] == true;
    final matched = data['medicine_matched'] == true;
    final doctor = (data['doctor_or_clinic'] ?? '').toString().trim();
    final summary = (data['summary'] ?? '').toString().trim();
    final medsRaw = data['medicines_found'];
    final meds = medsRaw is List
        ? medsRaw
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList()
        : <String>[];
    final badgeColor = isValid ? AppColors.emerald : AppColors.warning;
    final badgeText = isValid ? 'Valid prescription' : 'Not verified';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                matched ? Icons.check_circle : Icons.info_outline,
                size: 16,
                color: matched ? AppColors.emerald : AppColors.warning,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  matched ? 'Medicine matched' : 'Medicine not matched',
                  style: TextStyle(
                    color: matched ? AppColors.emerald : AppColors.warning,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ResultRow(
            label: 'Doctor/clinic',
            value: doctor.isEmpty ? 'Not detected' : doctor,
          ),
          const SizedBox(height: 4),
          _ResultRow(
            label: 'Medicines found',
            value: meds.isEmpty ? 'None detected' : meds.join(', '),
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              summary,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(
          color: AppColors.mutedNavy,
          fontSize: 11,
          height: 1.35,
        ),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          TextSpan(text: value),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final MedicineOrderStatus status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      MedicineOrderStatus.delivered => AppColors.emerald,
      MedicineOrderStatus.cancelled => AppColors.danger,
      MedicineOrderStatus.outForDelivery => AppColors.hospitalBlue,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _OrderTracker extends StatelessWidget {
  const _OrderTracker({required this.status});
  final MedicineOrderStatus status;
  @override
  Widget build(BuildContext context) {
    const steps = [
      MedicineOrderStatus.placed,
      MedicineOrderStatus.confirmed,
      MedicineOrderStatus.packed,
      MedicineOrderStatus.outForDelivery,
      MedicineOrderStatus.delivered,
    ];
    final current = steps.indexOf(status);
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= current ? AppColors.emerald : AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  steps[i].label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    color: i <= current ? AppColors.ink : AppColors.subtle,
                    fontSize: 7.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (i != steps.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}
