import 'package:flutter/material.dart';

import '../core/app_models.dart';
import '../core/app_theme.dart';
import '../core/doctor_models.dart';
import '../services/api_service.dart';
import '../services/doctor_service.dart';
import 'booking_screen.dart';

class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key, this.service});

  final DoctorService? service;

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  late final DoctorService _service =
      widget.service ?? const ApiDoctorService();
  final _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<DoctorProfile> _doctors = [];
  String _selectedSpecialization = 'All';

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
      _loading = _doctors.isEmpty;
      _error = null;
    });
    try {
      final doctors = await _service.listDoctors();
      if (!mounted) return;
      setState(() {
        _doctors = doctors;
        _loading = false;
        if (_selectedSpecialization != 'All' &&
            !_specializations.contains(_selectedSpecialization)) {
          _selectedSpecialization = 'All';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to load verified doctors.';
      });
    }
  }

  List<String> get _specializations {
    final values = <String>{};
    for (final doctor in _doctors) {
      final specialization = doctor.specialization.trim();
      if (specialization.isNotEmpty) values.add(specialization);
    }
    final sorted = values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  List<DoctorProfile> get _filteredDoctors {
    final query = _searchController.text.trim().toLowerCase();
    return _doctors.where((doctor) {
      final matchesSpecialization =
          _selectedSpecialization == 'All' ||
          doctor.specialization.toLowerCase() ==
              _selectedSpecialization.toLowerCase();
      if (!matchesSpecialization) return false;
      if (query.isEmpty) return true;
      final haystack = [
        doctor.displayName,
        doctor.clinicName,
        doctor.specialization,
        doctor.qualification,
        doctor.bio,
        doctor.clinicAddress,
        ...doctor.languages,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() => _selectedSpecialization = 'All');
  }

  void _openDoctorDetails(DoctorProfile doctor) {
    String? selectedSlot = doctor.availableSlots.isNotEmpty
        ? doctor.availableSlots.first
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final canBook = doctor.canBeBooked;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.9,
              ),
              child: SingleChildScrollView(
                key: const Key('doctor-detail-sheet'),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DoctorAvatar(doctor: doctor, size: 58),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doctor.displayName,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                doctor.specialization.isEmpty
                                    ? 'Specialization not listed'
                                    : doctor.specialization,
                                style: const TextStyle(
                                  color: AppColors.mutedNavy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  if (doctor.verified) ...[
                                    const _VerifiedBadge(),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Text(
                                      doctor.feeLabel,
                                      style: const TextStyle(
                                        color: AppColors.danger,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('doctor-detail-close'),
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailLine(
                      label: 'Clinic',
                      value: doctor.clinicName.isEmpty
                          ? 'Not listed'
                          : doctor.clinicName,
                    ),
                    _DetailLine(
                      label: 'Qualification',
                      value: doctor.qualification.isEmpty
                          ? 'Not listed'
                          : doctor.qualification,
                    ),
                    _DetailLine(
                      label: 'Experience',
                      value: doctor.experienceLabel,
                    ),
                    _DetailLine(
                      label: 'Consultation fee',
                      value: doctor.feeLabel,
                    ),
                    if (doctor.languages.isNotEmpty)
                      _DetailLine(
                        label: 'Languages',
                        value: doctor.languages.join(', '),
                      ),
                    _DetailLine(
                      label: 'Clinic address',
                      value: doctor.clinicAddress.isEmpty
                          ? 'Not listed'
                          : doctor.clinicAddress,
                    ),
                    if (doctor.phone.isNotEmpty)
                      _DetailLine(label: 'Contact', value: doctor.phone),
                    if (doctor.bio.isNotEmpty) ...[
                      const SizedBox(height: 4),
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
                        doctor.bio,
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
                    if (doctor.availableSlots.isEmpty)
                      const Text(
                        'This doctor has not published appointment slots yet.',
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
                          for (final slot in doctor.availableSlots)
                            ChoiceChip(
                              key: Key('doctor-slot-$slot'),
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
                    if (!doctor.acceptingPatients)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'This doctor is not accepting new bookings right now.',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (doctor.availableSlots.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'Booking opens once the doctor publishes availability.',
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
                        key: const Key('doctor-book'),
                        onPressed: !canBook
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                _openBooking(doctor, initialTime: selectedSlot);
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.royal,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          canBook ? 'Book appointment' : 'Booking unavailable',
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

  void _openBooking(DoctorProfile doctor, {String? initialTime}) {
    final subtitle = [
      if (doctor.specialization.isNotEmpty) doctor.specialization,
      if (doctor.clinicName.isNotEmpty) doctor.clinicName,
    ].join(' · ');
    Navigator.of(context).push(
      premiumRoute(
        BookingScreen(
          serviceType: ServiceType.doctors,
          title: doctor.displayName,
          subtitle: subtitle.isEmpty ? 'Doctor consultation' : subtitle,
          price: doctor.feeLabel,
          actionLabel: 'Book appointment',
          location: doctor.clinicAddress.isEmpty ? null : doctor.clinicAddress,
          availableSlots: doctor.availableSlots,
          initialTime: initialTime,
          providerId: doctor.uid,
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
              _DoctorsHeader(
                count: _doctors.length,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('doctors-search'),
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search doctors, speciality or clinic',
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
      return _DoctorsMessage(
        key: const Key('doctors-error'),
        icon: Icons.cloud_off_rounded,
        title: 'Could not load doctors',
        message: _error!,
        action: FilledButton(
          key: const Key('doctors-retry'),
          onPressed: _load,
          child: const Text('Try again'),
        ),
      );
    }
    if (_doctors.isEmpty) {
      return const _DoctorsMessage(
        key: Key('doctors-empty'),
        icon: Icons.medical_services_outlined,
        title: 'No verified doctors yet',
        message: 'Approved doctors will appear here as soon as they complete verification and publish their availability.',
      );
    }

    final filtered = _filteredDoctors;
    final specializations = _specializations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (specializations.isNotEmpty) ...[
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: specializations.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final label = index == 0 ? 'All' : specializations[index - 1];
                final selected = _selectedSpecialization == label;
                return ChoiceChip(
                  key: Key('doctors-filter-$label'),
                  label: Text(label),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) =>
                      setState(() => _selectedSpecialization = label),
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
                '${filtered.length} verified ${filtered.length == 1 ? 'doctor' : 'doctors'}',
                style: const TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              key: const Key('doctors-refresh'),
              onPressed: _load,
              tooltip: 'Refresh doctors',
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
          _DoctorsMessage(
            key: const Key('doctors-no-match'),
            icon: Icons.search_off_rounded,
            title: 'No doctors match your search',
            message:
                'Try a different name, speciality or clear the active filters.',
            action: OutlinedButton(
              key: const Key('doctors-reset-filters'),
              onPressed: _resetFilters,
              child: const Text('Clear filters'),
            ),
          )
        else
          for (final doctor in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DoctorCard(
                key: Key('doctor-card-${doctor.uid}'),
                doctor: doctor,
                onTap: () => _openDoctorDetails(doctor),
              ),
            ),
      ],
    );
  }
}

class _DoctorsHeader extends StatelessWidget {
  const _DoctorsHeader({required this.count, required this.onBack});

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
                'Find a doctor',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Book with verified specialists and choose a time that works for you.',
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

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({super.key, required this.doctor, required this.onTap});

  final DoctorProfile doctor;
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
                _DoctorAvatar(doctor: doctor, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              doctor.displayName,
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
                          const _VerifiedBadge(),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        doctor.specialization.isEmpty
                            ? 'Specialization not listed'
                            : doctor.specialization,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (doctor.clinicName.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          doctor.clinicName,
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
                            icon: Icons.workspace_premium_outlined,
                            label: doctor.experienceLabel,
                          ),
                          _InfoPill(
                            icon: Icons.payments_outlined,
                            label: doctor.feeLabel,
                            accent: AppColors.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            doctor.canBeBooked
                                ? Icons.event_available_rounded
                                : Icons.event_busy_rounded,
                            size: 14,
                            color: doctor.canBeBooked
                                ? AppColors.success
                                : AppColors.mutedNavy,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              doctor.canBeBooked
                                  ? '${doctor.availableSlots.length} slots · next ${doctor.availableSlots.first}'
                                  : !doctor.acceptingPatients
                                  ? 'Not accepting bookings'
                                  : 'Availability not published',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: doctor.canBeBooked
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

class _DoctorAvatar extends StatelessWidget {
  const _DoctorAvatar({required this.doctor, required this.size});

  final DoctorProfile doctor;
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
        doctor.initials,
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
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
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
            width: 112,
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

class _DoctorsMessage extends StatelessWidget {
  const _DoctorsMessage({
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
