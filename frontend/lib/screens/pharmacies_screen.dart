import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/pharmacy_models.dart';
import '../services/api_service.dart';
import '../services/pharmacy_service.dart';
import 'pharmacy_order_screen.dart';

class PharmaciesScreen extends StatefulWidget {
  const PharmaciesScreen({super.key, this.service});

  final PharmacyService? service;

  @override
  State<PharmaciesScreen> createState() => _PharmaciesScreenState();
}

class _PharmaciesScreenState extends State<PharmaciesScreen> {
  late final PharmacyService _service =
      widget.service ?? const ApiPharmacyService();
  final _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<PharmacyProfile> _pharmacies = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _pharmacies.isEmpty;
      _error = null;
    });
    try {
      final pharmacies = await _service.listPharmacies();
      if (!mounted) return;
      setState(() {
        _pharmacies = pharmacies;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to load verified pharmacies.';
      });
    }
  }

  List<PharmacyProfile> get _filteredPharmacies {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _pharmacies;
    return _pharmacies.where((pharmacy) {
      final haystack = [
        pharmacy.displayName,
        pharmacy.address,
        pharmacy.bio,
        pharmacy.openingHours,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _openPharmacyDetails(PharmacyProfile pharmacy) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => _PharmacyDetailSheet(
        service: _service,
        pharmacy: pharmacy,
        onOrder: (detail, medicine) {
          Navigator.pop(sheetContext);
          Navigator.of(context).push(
            premiumRoute(
              PharmacyOrderScreen(
                pharmacy: detail.pharmacy,
                medicine: medicine,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.only(bottom: 34),
            children: [
              _PharmaciesHeader(
                count: _pharmacies.length,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('pharmacies-search'),
                            controller: _searchController,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Search pharmacy, area or hours',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                      tooltip: 'Clear search',
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          key: const Key('pharmacies-orders'),
                          onPressed: () => Navigator.of(context)
                              .push(premiumRoute(const PharmacyOrdersScreen())),
                          tooltip: 'My medicine orders',
                          icon: const Icon(
                            Icons.receipt_long_rounded,
                            color: AppColors.pharmacyGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildBody(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 70),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _PharmaciesMessage(
        key: const Key('pharmacies-error'),
        icon: Icons.cloud_off_rounded,
        title: 'Could not load pharmacies',
        message: _error!,
        action: FilledButton(
          key: const Key('pharmacies-retry'),
          onPressed: _load,
          child: const Text('Try again'),
        ),
      );
    }
    if (_pharmacies.isEmpty) {
      return const _PharmaciesMessage(
        key: Key('pharmacies-empty'),
        icon: Icons.local_pharmacy_outlined,
        title: 'No verified pharmacies yet',
        message: 'Approved pharmacies will appear here as soon as they complete verification and publish their inventory.',
      );
    }

    final filtered = _filteredPharmacies;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${filtered.length} verified ${filtered.length == 1 ? 'pharmacy' : 'pharmacies'}',
                style: const TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              key: const Key('pharmacies-refresh'),
              onPressed: _load,
              tooltip: 'Refresh pharmacies',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.pharmacyGreen,
                size: 19,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (filtered.isEmpty)
          _PharmaciesMessage(
            key: const Key('pharmacies-no-match'),
            icon: Icons.search_off_rounded,
            title: 'No pharmacies match your search',
            message: 'Try a different pharmacy name or area.',
            action: OutlinedButton(
              key: const Key('pharmacies-clear-search'),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
              child: const Text('Clear search'),
            ),
          )
        else
          for (final pharmacy in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PharmacyCard(
                key: Key('pharmacy-card-${pharmacy.uid}'),
                pharmacy: pharmacy,
                onTap: () => _openPharmacyDetails(pharmacy),
              ),
            ),
      ],
    );
  }
}

class _PharmaciesHeader extends StatelessWidget {
  const _PharmaciesHeader({required this.count, required this.onBack});

  final int count;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.darkNavy, AppColors.heroCta],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkNavy.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -34,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                color: AppColors.mint.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: onBack,
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.mint,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$count verified',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Find a pharmacy',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Order medicines from verified pharmacies with clear stock, prescription and delivery details.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({super.key, required this.pharmacy, required this.onTap});

  final PharmacyProfile pharmacy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PharmacyAvatar(pharmacy: pharmacy, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pharmacy.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (pharmacy.verified) const _VerifiedBadge(),
                        ],
                      ),
                      if (pharmacy.address.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          pharmacy.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _InfoPill(
                            icon: Icons.medication_outlined,
                            label:
                                '${pharmacy.inStockMedicineCount}/${pharmacy.medicineCount} in stock',
                          ),
                          _InfoPill(
                            icon: pharmacy.deliveryAvailable
                                ? Icons.delivery_dining_rounded
                                : Icons.storefront_rounded,
                            label: pharmacy.deliveryLabel,
                            accent: AppColors.pharmacyGreen,
                          ),
                          if (pharmacy.openingHours.isNotEmpty)
                            _InfoPill(
                              icon: Icons.schedule_rounded,
                              label: pharmacy.openingHours,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            pharmacy.acceptingOrders
                                ? Icons.check_circle_rounded
                                : Icons.pause_circle_outline_rounded,
                            size: 14,
                            color: pharmacy.acceptingOrders
                                ? AppColors.success
                                : AppColors.mutedNavy,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              pharmacy.acceptingOrders
                                  ? 'Accepting medicine orders'
                                  : 'Not accepting new orders right now',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: pharmacy.acceptingOrders
                                    ? AppColors.deepTeal
                                    : AppColors.mutedNavy,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.subtle,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PharmacyDetailSheet extends StatefulWidget {
  const _PharmacyDetailSheet({
    required this.service,
    required this.pharmacy,
    required this.onOrder,
  });

  final PharmacyService service;
  final PharmacyProfile pharmacy;
  final void Function(PharmacyDetail detail, PharmacyMedicine medicine) onOrder;

  @override
  State<_PharmacyDetailSheet> createState() => _PharmacyDetailSheetState();
}

class _PharmacyDetailSheetState extends State<_PharmacyDetailSheet> {
  final _searchController = TextEditingController();
  bool _loading = true;
  String? _error;
  PharmacyDetail? _detail;
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.service.getPharmacy(widget.pharmacy.uid);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to load pharmacy inventory.';
      });
    }
  }

  List<String> _categories(PharmacyDetail detail) {
    final values = <String>{};
    for (final medicine in detail.medicines) {
      if (medicine.category.trim().isNotEmpty) {
        values.add(medicine.category.trim());
      }
    }
    final sorted = values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  List<PharmacyMedicine> _filteredMedicines(PharmacyDetail detail) {
    final query = _searchController.text.trim().toLowerCase();
    return detail.medicines.where((medicine) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          medicine.category.toLowerCase() == _selectedCategory.toLowerCase();
      if (!matchesCategory) return false;
      if (query.isEmpty) return true;
      final haystack = [
        medicine.name,
        medicine.description,
        medicine.category,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final pharmacy = detail?.pharmacy ?? widget.pharmacy;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          key: const Key('pharmacy-detail-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PharmacyAvatar(pharmacy: pharmacy, size: 58),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pharmacy.displayName,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          pharmacy.address.isEmpty
                              ? 'Address not listed'
                              : pharmacy.address,
                          style: const TextStyle(
                            color: AppColors.mutedNavy,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (pharmacy.verified) const _VerifiedBadge(),
                            _InfoPill(
                              icon: pharmacy.deliveryAvailable
                                  ? Icons.delivery_dining_rounded
                                  : Icons.storefront_rounded,
                              label: pharmacy.deliveryLabel,
                              accent: AppColors.pharmacyGreen,
                            ),
                            if (pharmacy.openingHours.isNotEmpty)
                              _InfoPill(
                                icon: Icons.schedule_rounded,
                                label: pharmacy.openingHours,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('pharmacy-detail-close'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _DetailLine(
                label: 'Phone',
                value: pharmacy.phone.isEmpty ? 'Not listed' : pharmacy.phone,
              ),
              _DetailLine(label: 'Delivery', value: pharmacy.deliveryLabel),
              if (pharmacy.bio.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  pharmacy.bio,
                  style: const TextStyle(
                    color: AppColors.mutedNavy,
                    fontSize: 11.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Medicines & essentials',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (!pharmacy.acceptingOrders)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    'This pharmacy is not accepting new medicine orders right now.',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _PharmaciesMessage(
                  key: const Key('pharmacy-detail-error'),
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load medicines',
                  message: _error!,
                  action: FilledButton(
                    key: const Key('pharmacy-detail-retry'),
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                )
              else if (detail == null || detail.medicines.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'This pharmacy has not listed any medicines yet.',
                    style: TextStyle(
                      color: AppColors.mutedNavy,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                )
              else ...[
                TextField(
                  key: const Key('pharmacy-medicines-search'),
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search medicines in this pharmacy',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Clear medicine search',
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _categories(detail).length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final categories = _categories(detail);
                      final label = index == 0 ? 'All' : categories[index - 1];
                      final selected = _selectedCategory == label;
                      return ChoiceChip(
                        key: Key('pharmacy-category-$label'),
                        label: Text(label),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = label),
                        selectedColor: AppColors.pharmacyGreen,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected
                              ? AppColors.pharmacyGreen
                              : AppColors.border,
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
                ..._filteredMedicines(detail).map(
                  (medicine) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MedicineCard(
                      key: Key('medicine-card-${medicine.id}'),
                      medicine: medicine,
                      onTap: medicine.inStock && pharmacy.acceptingOrders
                          ? () => widget.onOrder(detail, medicine)
                          : null,
                    ),
                  ),
                ),
                if (_filteredMedicines(detail).isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'No medicines match this search or category.',
                      style: TextStyle(
                        color: AppColors.mutedNavy,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({super.key, required this.medicine, required this.onTap});

  final PharmacyMedicine medicine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                          const SizedBox(height: 3),
                          Text(
                            medicine.category,
                            style: const TextStyle(
                              color: AppColors.mutedNavy,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${medicine.priceLabel} / ${medicine.unitLabel}',
                      style: const TextStyle(
                        color: AppColors.pharmacyGreen,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (medicine.description.isNotEmpty) ...[
                  const SizedBox(height: 5),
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
                    _InfoPill(
                      icon: medicine.inStock
                          ? Icons.check_circle_outline_rounded
                          : Icons.cancel_outlined,
                      label: medicine.inStock ? 'In stock' : 'Out of stock',
                      accent: medicine.inStock
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                    if (medicine.requiresPrescription)
                      const _InfoPill(
                        icon: Icons.description_outlined,
                        label: 'Prescription required',
                        accent: AppColors.danger,
                      ),
                  ],
                ),
                if (medicine.inStock && onTap != null) ...[
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Tap to order →',
                      style: TextStyle(
                        color: AppColors.pharmacyGreen,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PharmacyAvatar extends StatelessWidget {
  const _PharmacyAvatar({required this.pharmacy, required this.size});

  final PharmacyProfile pharmacy;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.darkNavy, AppColors.heroCta],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Text(
        pharmacy.initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.32,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _VerifiedBadge extends StatelessWidget {
  const _VerifiedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.mint.withValues(alpha: 0.45)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, color: AppColors.emerald, size: 12),
          SizedBox(width: 3),
          Text(
            'Verified',
            style: TextStyle(
              color: AppColors.emerald,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    this.accent = AppColors.mutedNavy,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.aquaMist,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PharmaciesMessage extends StatelessWidget {
  const _PharmaciesMessage({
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.aquaMist,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: AppColors.pharmacyGreen, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedNavy,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}
