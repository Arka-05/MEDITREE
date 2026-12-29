import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/pharmacy_models.dart';
import '../services/api_service.dart';
import '../services/pharmacy_service.dart';

class PharmacyProfileScreen extends StatefulWidget {
  const PharmacyProfileScreen({super.key, this.service});

  final PharmacyService? service;

  @override
  State<PharmacyProfileScreen> createState() => _PharmacyProfileScreenState();
}

class _PharmacyProfileScreenState extends State<PharmacyProfileScreen> {
  late final PharmacyService _service =
      widget.service ?? const ApiPharmacyService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _bioController = TextEditingController();
  final _openingHoursController = TextEditingController();
  final _deliveryRadiusController = TextEditingController();

  bool _deliveryAvailable = true;
  bool _acceptingOrders = true;

  bool _loading = true;
  bool _savingProfile = false;
  String? _loadError;
  String? _saveError;
  PharmacyProfile? _profile;
  List<PharmacyMedicine> _medicines = [];
  List<PharmacyOrder> _orders = [];
  String _orderFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _bioController.dispose();
    _openingHoursController.dispose();
    _deliveryRadiusController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await _service.getMyProfile();
      final medicines = await _service.listMyMedicines();
      final orders = await _service.listMyOrders();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _medicines = medicines;
        _orders = orders;
        _applyProfileToForm(profile);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is ApiException
            ? error.message
            : 'Unable to load your pharmacy workspace.';
      });
    }
  }

  void _applyProfileToForm(PharmacyProfile profile) {
    _nameController.text = profile.name;
    _phoneController.text = profile.phone;
    _addressController.text = profile.address;
    _bioController.text = profile.bio;
    _openingHoursController.text = profile.openingHours;
    _deliveryRadiusController.text = profile.deliveryRadiusKm.toString();
    _deliveryAvailable = profile.deliveryAvailable;
    _acceptingOrders = profile.acceptingOrders;
  }

  Future<void> _saveProfile() async {
    FocusScope.of(context).unfocus();
    if (_savingProfile || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final radius = int.tryParse(_deliveryRadiusController.text.trim()) ?? 0;
    setState(() {
      _savingProfile = true;
      _saveError = null;
    });
    try {
      final updated = await _service.updateMyProfile(
        PharmacyProfileUpdate(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          address: _addressController.text.trim(),
          bio: _bioController.text.trim(),
          deliveryAvailable: _deliveryAvailable,
          deliveryRadiusKm: radius,
          openingHours: _openingHoursController.text.trim(),
          acceptingOrders: _acceptingOrders,
        ),
      );
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _savingProfile = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Pharmacy profile updated.')),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingProfile = false;
        _saveError = error is ApiException
            ? error.message
            : 'Unable to save your profile. Please try again.';
      });
    }
  }

  Future<void> _addMedicine() async {
    final update = await showModalBottomSheet<PharmacyMedicineUpdate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => const _MedicineEditorSheet(),
    );
    if (update == null || !mounted) return;
    try {
      final created = await _service.addMyMedicine(update);
      if (!mounted) return;
      setState(() {
        _medicines = [
          ..._medicines,
          created,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _profile = _profile == null
            ? null
            : _copyProfileCounts(_profile!, delta: 1);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Medicine added.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Unable to add medicine. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _editMedicine(PharmacyMedicine medicine) async {
    final update = await showModalBottomSheet<PharmacyMedicineUpdate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _MedicineEditorSheet(initial: medicine),
    );
    if (update == null || !mounted) return;
    try {
      final updated = await _service.updateMyMedicine(medicine.id, update);
      if (!mounted) return;
      setState(() {
        final index = _medicines.indexWhere((item) => item.id == updated.id);
        if (index != -1) _medicines[index] = updated;
        _medicines.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        if (_profile != null) {
          final inStockCount = _medicines.where((item) => item.inStock).length;
          _profile = _copyProfileCounts(
            _profile!,
            inStockOverride: inStockCount,
          );
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Medicine updated.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Unable to update medicine. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _deleteMedicine(PharmacyMedicine medicine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove medicine?'),
        content: Text('${medicine.name} will be removed from your inventory.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            key: const Key('medicine-confirm-delete'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _service.deleteMyMedicine(medicine.id);
      if (!mounted) return;
      setState(() {
        _medicines = _medicines
            .where((item) => item.id != medicine.id)
            .toList();
        if (_profile != null) {
          _profile = _copyProfileCounts(_profile!, delta: -1);
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Medicine removed.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Unable to remove medicine. Please try again.',
          ),
        ),
      );
    }
  }

  PharmacyProfile _copyProfileCounts(
    PharmacyProfile profile, {
    int delta = 0,
    int? inStockOverride,
  }) {
    final count = profile.medicineCount + delta;
    final inStock = inStockOverride ?? profile.inStockMedicineCount;
    return PharmacyProfile(
      uid: profile.uid,
      name: _nameController.text.trim().isEmpty
          ? profile.name
          : _nameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty
          ? profile.phone
          : _phoneController.text.trim(),
      address: _addressController.text.trim().isEmpty
          ? profile.address
          : _addressController.text.trim(),
      bio: profile.bio,
      deliveryAvailable: _deliveryAvailable,
      deliveryRadiusKm:
          int.tryParse(_deliveryRadiusController.text.trim()) ??
          profile.deliveryRadiusKm,
      openingHours: _openingHoursController.text.trim(),
      acceptingOrders: _acceptingOrders,
      verified: profile.verified,
      medicineCount: count < 0 ? 0 : count,
      inStockMedicineCount: inStock < 0 ? 0 : inStock,
      contactName: profile.contactName,
      email: profile.email,
      registrationNumber: profile.registrationNumber,
    );
  }

  Future<void> _updateOrderStatus(PharmacyOrder order, String status) async {
    if (status == 'cancelled') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(
            'Cancel order?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Text(
            '${order.patientName.isEmpty ? 'The patient' : order.patientName} will be notified that the order for ${order.medicineName} was cancelled.',
            style: const TextStyle(fontSize: 12.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep order'),
            ),
            FilledButton(
              key: const Key('pharmacy-order-confirm-cancel'),
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Cancel order'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      final updated = await _service.updateMyOrderStatus(order.id, status);
      if (!mounted) return;
      setState(() {
        final index = _orders.indexWhere((item) => item.id == updated.id);
        if (index != -1) _orders[index] = updated;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              status == 'cancelled'
                  ? 'Order cancelled.'
                  : 'Order marked ${pharmacyOrderStatusLabel(status).toLowerCase()}.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : 'Unable to update this order.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pharmacy Dashboard',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          if (!_loading && _loadError == null)
            IconButton(
              key: const Key('pharmacy-profile-refresh'),
              onPressed: _loading ? null : _loadAll,
              tooltip: 'Refresh pharmacy workspace',
              icon: const Icon(Icons.refresh_rounded, color: AppColors.ink),
            ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return _MessageView(
        key: const Key('pharmacy-profile-error'),
        icon: Icons.lock_outline_rounded,
        title: 'Pharmacy access required',
        message: _loadError!,
        action: FilledButton(
          key: const Key('pharmacy-profile-retry'),
          onPressed: _loadAll,
          child: const Text('Try again'),
        ),
      );
    }
    final profile = _profile;
    if (profile == null) return const SizedBox.shrink();
    final filteredOrders = _orderFilter == 'all'
        ? _orders
        : _orders.where((order) => order.status == _orderFilter).toList();
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 34),
        children: [
          _HeaderCard(profile: profile),
          const SizedBox(height: 18),
          const _SectionTitle(
            title: 'Public profile',
            subtitle: 'These details are shown to patients in the verified pharmacy directory.',
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Field(
                  label: 'Pharmacy name',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-name'),
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Pharmacy or chemist name'),
                    validator: (value) => _required(value, 2, 'Pharmacy name'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Phone',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-phone'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('+91 98765 43210'),
                    validator: _validatePhone,
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Address',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-address'),
                    controller: _addressController,
                    minLines: 2,
                    maxLines: 3,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Street, area, city'),
                    validator: (value) => _required(value, 5, 'Address'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'About the pharmacy',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-bio'),
                    controller: _bioController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: _decoration(
                      'Services, delivery guidance, patient notes',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Opening hours',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-hours'),
                    controller: _openingHoursController,
                    decoration: _decoration('e.g. 08:00 AM - 10:00 PM'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Delivery radius (km)',
                  child: TextFormField(
                    key: const Key('pharmacy-profile-radius'),
                    controller: _deliveryRadiusController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _decoration('e.g. 5'),
                    validator: (value) => _numberValidator(
                      value,
                      label: 'Delivery radius',
                      min: 0,
                      max: 100,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _SwitchCard(
                  child: SwitchListTile.adaptive(
                    key: const Key('pharmacy-profile-delivery'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: _deliveryAvailable,
                    onChanged: _savingProfile
                        ? null
                        : (value) => setState(() => _deliveryAvailable = value),
                    activeTrackColor: AppColors.pharmacyGreen,
                    title: const Text(
                      'Home delivery available',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Shown as delivery availability in the pharmacy directory.',
                      style: TextStyle(
                        color: AppColors.mutedNavy,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _SwitchCard(
                  child: SwitchListTile.adaptive(
                    key: const Key('pharmacy-profile-accepting'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: _acceptingOrders,
                    onChanged: _savingProfile
                        ? null
                        : (value) => setState(() => _acceptingOrders = value),
                    activeTrackColor: AppColors.pharmacyGreen,
                    title: const Text(
                      'Accepting new medicine orders',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Turn off to keep your pharmacy listed while pausing new orders.',
                      style: TextStyle(
                        color: AppColors.mutedNavy,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
                if (_saveError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _saveError!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('pharmacy-profile-save'),
                  onPressed: _savingProfile ? null : _saveProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.pharmacyGreen,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _savingProfile ? 'Saving...' : 'Save profile',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _InventorySection(
            medicines: _medicines,
            onAdd: _addMedicine,
            onEdit: _editMedicine,
            onDelete: _deleteMedicine,
          ),
          const SizedBox(height: 28),
          _OrdersSection(
            orders: filteredOrders,
            selectedFilter: _orderFilter,
            onFilter: (value) => setState(() => _orderFilter = value),
            onNext: (order) {
              final next = pharmacyOrderNextStatus(order.status);
              if (next != null) _updateOrderStatus(order, next);
            },
            onCancel: (order) => _updateOrderStatus(order, 'cancelled'),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.pharmacyGreen,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
    );
  }

  String? _required(String? value, int minLength, String label) {
    final text = (value ?? '').trim();
    if (text.length < minLength) return '$label is required';
    return null;
  }

  String? _validatePhone(String? value) {
    final text = (value ?? '').trim();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (text.isEmpty) return 'Phone is required';
    if (!RegExp(r'^\+?[\d\s-]{7,20}$').hasMatch(text) || digits.length < 7) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  String? _numberValidator(
    String? value, {
    required String label,
    required int min,
    required int max,
  }) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label is required';
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < min || parsed > max) {
      return '$label must be between $min and $max';
    }
    return null;
  }
}

class _InventorySection extends StatelessWidget {
  const _InventorySection({
    required this.medicines,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final List<PharmacyMedicine> medicines;
  final VoidCallback onAdd;
  final ValueChanged<PharmacyMedicine> onEdit;
  final ValueChanged<PharmacyMedicine> onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: _SectionTitle(
                title: 'Medicine inventory',
                subtitle:
                    'Only medicines listed here can be ordered by patients.',
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key('pharmacy-add-medicine'),
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.pharmacyGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text(
                'Add',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (medicines.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              'No medicines listed yet. Add your first medicine so patients can order it.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          )
        else
          for (final medicine in medicines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                key: Key('medicine-item-${medicine.id}'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadows.card,
                ),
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
                                medicine.name,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${medicine.category} • ${medicine.priceLabel} / ${medicine.unitLabel}',
                                style: const TextStyle(
                                  color: AppColors.mutedNavy,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: Key('medicine-edit-${medicine.id}'),
                          onPressed: () => onEdit(medicine),
                          tooltip: 'Edit medicine',
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppColors.pharmacyGreen,
                            size: 19,
                          ),
                        ),
                        IconButton(
                          key: Key('medicine-delete-${medicine.id}'),
                          onPressed: () => onDelete(medicine),
                          tooltip: 'Remove medicine',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.danger,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                    if (medicine.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        medicine.description,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Pill(
                          label: 'Stock: ${medicine.stock}',
                          color: medicine.stock > 0
                              ? AppColors.deepTeal
                              : AppColors.danger,
                        ),
                        _Pill(
                          label: medicine.inStock ? 'In stock' : 'Out of stock',
                          color: medicine.inStock
                              ? AppColors.emerald
                              : AppColors.danger,
                        ),
                        if (medicine.requiresPrescription)
                          const _Pill(
                            label: 'Prescription required',
                            color: AppColors.danger,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _OrdersSection extends StatelessWidget {
  const _OrdersSection({
    required this.orders,
    required this.selectedFilter,
    required this.onFilter,
    required this.onNext,
    required this.onCancel,
  });

  final List<PharmacyOrder> orders;
  final String selectedFilter;
  final ValueChanged<String> onFilter;
  final ValueChanged<PharmacyOrder> onNext;
  final ValueChanged<PharmacyOrder> onCancel;

  @override
  Widget build(BuildContext context) {
    final filters = ['all', ...pharmacyOrderStatuses];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          title: 'Medicine orders',
          subtitle: 'Update fulfilment status and keep patients informed at each step.',
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final value = filters[index];
              final label = value == 'all'
                  ? 'All'
                  : pharmacyOrderStatusLabel(value);
              final selected = selectedFilter == value;
              return ChoiceChip(
                key: Key('pharmacy-order-filter-$value'),
                label: Text(label),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => onFilter(value),
                selectedColor: AppColors.pharmacyGreen,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: selected ? AppColors.pharmacyGreen : AppColors.border,
                ),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppColors.ink,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (orders.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              'No orders in this view yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.mutedNavy, fontSize: 11.5),
            ),
          )
        else
          for (final order in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OrderCard(
                key: Key('pharmacy-order-${order.id}'),
                order: order,
                onNext: () => onNext(order),
                onCancel: () => onCancel(order),
              ),
            ),
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    super.key,
    required this.order,
    required this.onNext,
    required this.onCancel,
  });

  final PharmacyOrder order;
  final VoidCallback onNext;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final nextStatus = pharmacyOrderNextStatus(order.status);
    final active = order.isActive;
    final statusColor = switch (order.status) {
      'delivered' => AppColors.emerald,
      'cancelled' => AppColors.danger,
      'outForDelivery' => AppColors.hospitalBlue,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${order.medicineName} × ${order.quantity}',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Pill(
                label: pharmacyOrderStatusLabel(order.status),
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${order.patientName.isEmpty ? 'Patient' : order.patientName} • ${order.patientPhone.isEmpty ? 'No phone' : order.patientPhone}',
            style: const TextStyle(
              color: AppColors.mutedNavy,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${order.price} • ${order.id}',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 4),
          Text(
            order.address.isEmpty ? 'No delivery address' : order.address,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
          if (order.requiresPrescription || order.prescriptionName != null) ...[
            const SizedBox(height: 5),
            Text(
              order.prescriptionName == null
                  ? 'Prescription required'
                  : 'Prescription: ${order.prescriptionName}',
              style: const TextStyle(
                color: AppColors.danger,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (order.notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Notes: ${order.notes}',
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
          ],
          if (active) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (nextStatus != null)
                  Expanded(
                    child: FilledButton(
                      key: Key('pharmacy-order-next-${order.id}'),
                      onPressed: onNext,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.pharmacyGreen,
                        minimumSize: const Size.fromHeight(40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        pharmacyOrderNextActionLabel(order.status),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                if (nextStatus != null) const SizedBox(width: 8),
                OutlinedButton(
                  key: Key('pharmacy-order-cancel-${order.id}'),
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MedicineEditorSheet extends StatefulWidget {
  const _MedicineEditorSheet({this.initial});

  final PharmacyMedicine? initial;

  @override
  State<_MedicineEditorSheet> createState() => _MedicineEditorSheetState();
}

class _MedicineEditorSheetState extends State<_MedicineEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late String _category;
  late String _unit;
  late bool _inStock;
  late bool _requiresPrescription;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _description = TextEditingController(text: initial?.description ?? '');
    _price = TextEditingController(
      text: initial == null ? '' : initial.priceRupees.toString(),
    );
    _stock = TextEditingController(
      text: initial == null ? '' : initial.stock.toString(),
    );
    _category =
        initial != null && medicineCategoryOptions.contains(initial.category)
        ? initial.category
        : medicineCategoryOptions.last;
    _unit = initial != null && medicineUnitOptions.contains(initial.unitLabel)
        ? initial.unitLabel
        : medicineUnitOptions.first;
    _inStock = initial?.inStock ?? true;
    _requiresPrescription = initial?.requiresPrescription ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(
      context,
      PharmacyMedicineUpdate(
        name: _name.text.trim(),
        description: _description.text.trim(),
        category: _category,
        priceRupees: int.tryParse(_price.text.trim()) ?? 0,
        stock: int.tryParse(_stock.text.trim()) ?? 0,
        inStock: _inStock,
        requiresPrescription: _requiresPrescription,
        unitLabel: _unit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          editing ? 'Edit medicine' : 'Add medicine',
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('medicine-name'),
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Medicine name',
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.length < 2) return 'Medicine name is required';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('medicine-description'),
                    controller: _description,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('medicine-category'),
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final category in medicineCategoryOptions)
                        DropdownMenuItem(
                          value: category,
                          child: Text(
                            category,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _category = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const Key('medicine-price'),
                          controller: _price,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Price (Rs.)',
                          ),
                          validator: (value) {
                            final parsed = int.tryParse((value ?? '').trim());
                            if (parsed == null || parsed < 1) {
                              return 'Enter a price of at least Rs. 1';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          key: const Key('medicine-stock'),
                          controller: _stock,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Stock quantity',
                          ),
                          validator: (value) {
                            final parsed = int.tryParse((value ?? '').trim());
                            if (parsed == null || parsed < 0) {
                              return 'Enter stock 0 or more';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('medicine-unit'),
                    initialValue: _unit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: [
                      for (final unit in medicineUnitOptions)
                        DropdownMenuItem(value: unit, child: Text(unit)),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _unit = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  _SwitchCard(
                    child: SwitchListTile.adaptive(
                      key: const Key('medicine-instock'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      value: _inStock,
                      onChanged: (value) => setState(() => _inStock = value),
                      activeTrackColor: AppColors.pharmacyGreen,
                      title: const Text(
                        'Visible as in stock',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Out-of-stock items remain listed but cannot be ordered.',
                        style: TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 9.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SwitchCard(
                    child: SwitchListTile.adaptive(
                      key: const Key('medicine-rx'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      value: _requiresPrescription,
                      onChanged: (value) =>
                          setState(() => _requiresPrescription = value),
                      activeTrackColor: AppColors.danger,
                      title: const Text(
                        'Prescription required',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Patients must upload and verify a valid prescription before ordering.',
                        style: TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 9.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('medicine-save'),
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.pharmacyGreen,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      editing ? 'Save changes' : 'Add medicine',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.profile});

  final PharmacyProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.darkNavy, AppColors.heroCta],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkNavy.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              profile.initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                const Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      color: AppColors.mint,
                      size: 14,
                    ),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Verified pharmacy partner',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _HeaderPill(
                      label:
                          '${profile.medicineCount} ${profile.medicineCount == 1 ? 'medicine' : 'medicines'}',
                    ),
                    _HeaderPill(
                      label: profile.acceptingOrders
                          ? 'Accepting orders'
                          : 'Orders paused',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.mutedNavy,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.aquaMist,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, color: AppColors.pharmacyGreen, size: 28),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
