import 'package:flutter/material.dart';

import '../core/app_models.dart';
import '../core/app_theme.dart';
import '../core/hospital_models.dart';
import '../services/api_service.dart';
import '../services/hospital_service.dart';
import 'booking_screen.dart';

class HospitalsScreen extends StatefulWidget {
  const HospitalsScreen({super.key, this.service});

  final HospitalService? service;

  @override
  State<HospitalsScreen> createState() => _HospitalsScreenState();
}

class _HospitalsScreenState extends State<HospitalsScreen> {
  late final HospitalService _service =
      widget.service ?? const ApiHospitalService();
  final _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<HospitalProfile> _hospitals = [];
  String _selectedType = 'All';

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
      _loading = _hospitals.isEmpty;
      _error = null;
    });
    try {
      final hospitals = await _service.listHospitals();
      if (!mounted) return;
      setState(() {
        _hospitals = hospitals;
        _loading = false;
        if (_selectedType != 'All' && !_hospitalTypes.contains(_selectedType)) {
          _selectedType = 'All';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to load verified hospitals.';
      });
    }
  }

  List<String> get _hospitalTypes {
    final values = <String>{};
    for (final hospital in _hospitals) {
      final type = hospital.hospitalType.trim();
      if (type.isNotEmpty) values.add(type);
    }
    return values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  List<HospitalProfile> get _filteredHospitals {
    final query = _searchController.text.trim().toLowerCase();
    return _hospitals.where((hospital) {
      final matchesType =
          _selectedType == 'All' ||
          hospital.hospitalType.toLowerCase() == _selectedType.toLowerCase();
      if (!matchesType) return false;
      if (query.isEmpty) return true;
      final haystack = [
        hospital.displayName,
        hospital.hospitalType,
        hospital.address,
        hospital.bio,
        ...hospital.facilities,
        ...hospital.specialties,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() => _selectedType = 'All');
  }

  void _openHospitalDetails(HospitalProfile hospital) {
    String? selectedSlot = hospital.availableSlots.isNotEmpty
        ? hospital.availableSlots.first
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final canBook = hospital.canBeBooked;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.9,
              ),
              child: SingleChildScrollView(
                key: const Key('hospital-detail-sheet'),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HospitalAvatar(hospital: hospital, size: 58),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hospital.displayName,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                hospital.hospitalType,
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
                                  if (hospital.verified) const _VerifiedBadge(),
                                  if (hospital.emergencyAvailable)
                                    const _EmergencyBadge(),
                                  _InfoPill(
                                    icon: Icons.payments_outlined,
                                    label: hospital.feeLabel,
                                    accent: AppColors.danger,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('hospital-detail-close'),
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailLine(
                      label: 'Address',
                      value: hospital.address.isEmpty
                          ? 'Not listed'
                          : hospital.address,
                    ),
                    _DetailLine(
                      label: 'Contact',
                      value: hospital.phone.isEmpty
                          ? 'Not listed'
                          : hospital.phone,
                    ),
                    _DetailLine(label: 'Beds', value: hospital.bedsLabel),
                    _DetailLine(
                      label: 'Emergency',
                      value: hospital.emergencyAvailable
                          ? 'Available'
                          : 'Not listed as 24x7',
                    ),
                    if (hospital.specialties.isNotEmpty)
                      _DetailLine(
                        label: 'Specialties',
                        value: hospital.specialties.join(', '),
                      ),
                    if (hospital.facilities.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Facilities',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final facility in hospital.facilities)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.aquaMist,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                facility,
                                style: const TextStyle(
                                  color: AppColors.deepTeal,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (hospital.bio.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'About',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hospital.bio,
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
                      'Available appointment slots',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (hospital.availableSlots.isEmpty)
                      const Text(
                        'This hospital has not published appointment slots yet.',
                        style: TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final slot in hospital.availableSlots)
                            ChoiceChip(
                              key: Key('hospital-slot-$slot'),
                              label: Text(slot),
                              selected: selectedSlot == slot,
                              onSelected: canBook
                                  ? (_) =>
                                        setSheetState(() => selectedSlot = slot)
                                  : null,
                              selectedColor: AppColors.royal.withValues(
                                alpha: 0.12,
                              ),
                              labelStyle: TextStyle(
                                color: selectedSlot == slot
                                    ? AppColors.royal
                                    : AppColors.mutedNavy,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                              side: BorderSide(
                                color: selectedSlot == slot
                                    ? AppColors.royal
                                    : AppColors.border,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (!hospital.acceptingPatients)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'This hospital is not accepting new appointment requests right now.',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (hospital.availableSlots.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'Booking opens once the hospital publishes availability.',
                          style: TextStyle(
                            color: AppColors.mutedNavy,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('hospital-book'),
                        onPressed: !canBook
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                _openBooking(
                                  hospital,
                                  initialTime: selectedSlot,
                                );
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.royal,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          canBook
                              ? 'Request appointment'
                              : 'Booking unavailable',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openBooking(HospitalProfile hospital, {String? initialTime}) {
    final subtitle = hospital.hospitalType.isEmpty
        ? 'Hospital appointment'
        : '${hospital.hospitalType} hospital';
    Navigator.of(context).push(
      premiumRoute(
        BookingScreen(
          serviceType: ServiceType.hospitals,
          title: hospital.displayName,
          subtitle: subtitle,
          price: hospital.feeLabel,
          actionLabel: 'Request appointment',
          location: hospital.address.isEmpty ? null : hospital.address,
          availableSlots: hospital.availableSlots,
          initialTime: initialTime,
          providerId: hospital.uid,
        ),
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
              _HospitalsHeader(
                count: _hospitals.length,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('hospitals-search'),
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search hospitals, speciality or facility',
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
      return _HospitalsMessage(
        key: const Key('hospitals-error'),
        icon: Icons.cloud_off_rounded,
        title: 'Could not load hospitals',
        message: _error!,
        action: FilledButton(
          key: const Key('hospitals-retry'),
          onPressed: _load,
          child: const Text('Try again'),
        ),
      );
    }
    if (_hospitals.isEmpty) {
      return const _HospitalsMessage(
        key: Key('hospitals-empty'),
        icon: Icons.local_hospital_outlined,
        title: 'No verified hospitals yet',
        message: 'Approved hospitals will appear here as soon as they complete verification and publish their profile.',
      );
    }

    final filtered = _filteredHospitals;
    final types = _hospitalTypes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (types.isNotEmpty) ...[
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: types.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final label = index == 0 ? 'All' : types[index - 1];
                final selected = _selectedType == label;
                return ChoiceChip(
                  key: Key('hospitals-filter-$label'),
                  label: Text(label),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _selectedType = label),
                  selectedColor: AppColors.royal,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected ? AppColors.royal : AppColors.border,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                '${filtered.length} verified ${filtered.length == 1 ? 'hospital' : 'hospitals'}',
                style: const TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              key: const Key('hospitals-refresh'),
              onPressed: _load,
              tooltip: 'Refresh hospitals',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.royal,
                size: 19,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (filtered.isEmpty)
          _HospitalsMessage(
            key: const Key('hospitals-no-match'),
            icon: Icons.search_off_rounded,
            title: 'No hospitals match your search',
            message:
                'Try a different name, facility or clear the active filters.',
            action: OutlinedButton(
              key: const Key('hospitals-reset-filters'),
              onPressed: _resetFilters,
              child: const Text('Clear filters'),
            ),
          )
        else
          for (final hospital in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HospitalCard(
                key: Key('hospital-card-${hospital.uid}'),
                hospital: hospital,
                onTap: () => _openHospitalDetails(hospital),
              ),
            ),
      ],
    );
  }
}

class _HospitalsHeader extends StatelessWidget {
  const _HospitalsHeader({required this.count, required this.onBack});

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
                'Find a hospital',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Request OPD appointments with verified hospitals and check beds, facilities and emergency availability.',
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

class _HospitalCard extends StatelessWidget {
  const _HospitalCard({super.key, required this.hospital, required this.onTap});

  final HospitalProfile hospital;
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
                _HospitalAvatar(hospital: hospital, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              hospital.displayName,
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
                          if (hospital.verified) const _VerifiedBadge(),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${hospital.hospitalType} hospital',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (hospital.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          hospital.address,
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
                          if (hospital.emergencyAvailable)
                            const _EmergencyBadge(),
                          _InfoPill(
                            icon: Icons.bed_outlined,
                            label: hospital.bedsLabel,
                          ),
                          _InfoPill(
                            icon: Icons.payments_outlined,
                            label: hospital.feeLabel,
                            accent: AppColors.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            hospital.canBeBooked
                                ? Icons.event_available_rounded
                                : Icons.event_busy_rounded,
                            size: 14,
                            color: hospital.canBeBooked
                                ? AppColors.success
                                : AppColors.mutedNavy,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              hospital.canBeBooked
                                  ? '${hospital.availableSlots.length} slots · next ${hospital.availableSlots.first}'
                                  : !hospital.acceptingPatients
                                  ? 'Not accepting appointment requests'
                                  : 'Availability not published',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: hospital.canBeBooked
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

class _HospitalAvatar extends StatelessWidget {
  const _HospitalAvatar({required this.hospital, required this.size});

  final HospitalProfile hospital;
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
        hospital.initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.34,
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, size: 11, color: AppColors.success),
          SizedBox(width: 3),
          Text(
            'Verified',
            style: TextStyle(
              color: AppColors.deepTeal,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyBadge extends StatelessWidget {
  const _EmergencyBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emergency_rounded, size: 11, color: AppColors.danger),
          SizedBox(width: 3),
          Text(
            '24x7 Emergency',
            style: TextStyle(
              color: AppColors.danger,
              fontSize: 8.5,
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.aquaMist,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: accent),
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HospitalsMessage extends StatelessWidget {
  const _HospitalsMessage({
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
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.mutedNavy, size: 42),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 15.5,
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
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}
