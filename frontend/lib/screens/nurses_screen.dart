import 'package:flutter/material.dart';

import '../core/app_models.dart';
import '../core/app_theme.dart';
import '../core/nurse_models.dart';
import '../services/api_service.dart';
import '../services/nurse_service.dart';
import 'booking_screen.dart';

class NursesScreen extends StatefulWidget {
  const NursesScreen({super.key, this.service});

  final NurseService? service;

  @override
  State<NursesScreen> createState() => _NursesScreenState();
}

class _NursesScreenState extends State<NursesScreen> {
  late final NurseService _service = widget.service ?? const ApiNurseService();
  final _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<NurseProfile> _nurses = [];
  String _selectedService = 'All';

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
      _loading = _nurses.isEmpty;
      _error = null;
    });
    try {
      final nurses = await _service.listNurses();
      if (!mounted) return;
      setState(() {
        _nurses = nurses;
        _loading = false;
        if (_selectedService != 'All' &&
            !_services.contains(_selectedService)) {
          _selectedService = 'All';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to load verified nurses.';
      });
    }
  }

  List<String> get _services {
    final values = <String>{};
    for (final nurse in _nurses) {
      for (final service in nurse.services) {
        final value = service.trim();
        if (value.isNotEmpty) values.add(value);
      }
    }
    final sorted = values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  List<NurseProfile> get _filteredNurses {
    final query = _searchController.text.trim().toLowerCase();
    return _nurses.where((nurse) {
      final matchesService =
          _selectedService == 'All' ||
          nurse.services.any(
            (service) =>
                service.toLowerCase() == _selectedService.toLowerCase(),
          );
      if (!matchesService) return false;
      if (query.isEmpty) return true;
      final haystack = [
        nurse.displayName,
        nurse.agencyName,
        nurse.qualification,
        nurse.bio,
        nurse.serviceArea,
        ...nurse.services,
        ...nurse.languages,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() => _selectedService = 'All');
  }

  void _openNurseDetails(NurseProfile nurse) {
    String? selectedSlot = nurse.availableSlots.isNotEmpty
        ? nurse.availableSlots.first
        : null;
    String? selectedService = nurse.services.isNotEmpty
        ? nurse.services.first
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final canBook = nurse.canBeBooked;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.9,
              ),
              child: SingleChildScrollView(
                key: const Key('nurse-detail-sheet'),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _NurseAvatar(nurse: nurse, size: 58),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nurse.displayName,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                nurse.qualification.isEmpty
                                    ? 'Qualification not listed'
                                    : nurse.qualification,
                                style: const TextStyle(
                                  color: AppColors.mutedNavy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  if (nurse.verified) ...[
                                    const _VerifiedBadge(),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Text(
                                      nurse.rateLabel,
                                      style: const TextStyle(
                                        color: AppColors.purple,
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
                          key: const Key('nurse-detail-close'),
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailLine(
                      label: 'Agency',
                      value: nurse.agencyName.isEmpty
                          ? 'Independent professional'
                          : nurse.agencyName,
                    ),
                    _DetailLine(
                      label: 'Experience',
                      value: nurse.experienceLabel,
                    ),
                    _DetailLine(
                      label: 'Service area',
                      value: nurse.serviceArea.isEmpty
                          ? 'Not listed'
                          : nurse.serviceArea,
                    ),
                    if (nurse.languages.isNotEmpty)
                      _DetailLine(
                        label: 'Languages',
                        value: nurse.languages.join(', '),
                      ),
                    if (nurse.phone.isNotEmpty)
                      _DetailLine(label: 'Contact', value: nurse.phone),
                    if (nurse.bio.isNotEmpty) ...[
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
                        nurse.bio,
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
                      'Nursing services',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (nurse.services.isEmpty)
                      const Text(
                        'This nurse has not listed services yet.',
                        style: TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11.5,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final service in nurse.services)
                            ChoiceChip(
                              key: Key('nurse-service-$service'),
                              label: Text(service),
                              selected: selectedService == service,
                              onSelected: canBook
                                  ? (_) => setSheetState(
                                      () => selectedService = service,
                                    )
                                  : null,
                              selectedColor: AppColors.purple.withValues(
                                alpha: 0.12,
                              ),
                              labelStyle: TextStyle(
                                color: selectedService == service
                                    ? AppColors.purple
                                    : AppColors.mutedNavy,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                              side: BorderSide(
                                color: selectedService == service
                                    ? AppColors.purple
                                    : AppColors.border,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                    const SizedBox(height: 14),
                    const Text(
                      'Available visit slots',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (nurse.availableSlots.isEmpty)
                      const Text(
                        'This nurse has not published visit slots yet.',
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
                          for (final slot in nurse.availableSlots)
                            ChoiceChip(
                              key: Key('nurse-slot-$slot'),
                              label: Text(slot),
                              selected: selectedSlot == slot,
                              onSelected: canBook
                                  ? (_) =>
                                        setSheetState(() => selectedSlot = slot)
                                  : null,
                              selectedColor: AppColors.purple.withValues(
                                alpha: 0.12,
                              ),
                              labelStyle: TextStyle(
                                color: selectedSlot == slot
                                    ? AppColors.purple
                                    : AppColors.mutedNavy,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                              side: BorderSide(
                                color: selectedSlot == slot
                                    ? AppColors.purple
                                    : AppColors.border,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (!nurse.acceptingPatients)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'This nurse is not accepting new care requests right now.',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (nurse.availableSlots.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          'Requests open once the nurse publishes availability.',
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
                        key: const Key('nurse-book'),
                        onPressed: !canBook
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                _openBooking(
                                  nurse,
                                  initialTime: selectedSlot,
                                  initialService: selectedService,
                                );
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.purple,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          canBook ? 'Request care' : 'Requests unavailable',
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

  void _openBooking(
    NurseProfile nurse, {
    String? initialTime,
    String? initialService,
  }) {
    final subtitle = [
      if (nurse.qualification.isNotEmpty) nurse.qualification,
      ?initialService,
    ].join(' · ');
    Navigator.of(context).push(
      premiumRoute(
        BookingScreen(
          serviceType: ServiceType.nurses,
          title: nurse.displayName,
          subtitle: subtitle.isEmpty ? 'Home nursing care' : subtitle,
          price: nurse.rateLabel,
          actionLabel: 'Request service',
          location: nurse.serviceArea.isEmpty ? null : nurse.serviceArea,
          availableSlots: nurse.availableSlots,
          initialTime: initialTime,
          serviceRequirementOptions: nurse.services,
          initialRequirement: initialService,
          providerId: nurse.uid,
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
              _NursesHeader(
                count: _nurses.length,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('nurses-search'),
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search nurses, services or area',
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
      return _NursesMessage(
        key: const Key('nurses-error'),
        icon: Icons.cloud_off_rounded,
        title: 'Could not load nurses',
        message: _error!,
        action: FilledButton(
          key: const Key('nurses-retry'),
          onPressed: _load,
          child: const Text('Try again'),
        ),
      );
    }
    if (_nurses.isEmpty) {
      return const _NursesMessage(
        key: Key('nurses-empty'),
        icon: Icons.volunteer_activism_outlined,
        title: 'No verified nurses yet',
        message: 'Approved nurses will appear here as soon as they complete verification and publish their services.',
      );
    }

    final filtered = _filteredNurses;
    final services = _services;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (services.isNotEmpty) ...[
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: services.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final label = index == 0 ? 'All' : services[index - 1];
                final selected = _selectedService == label;
                return ChoiceChip(
                  key: Key('nurses-filter-$label'),
                  label: Text(label),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _selectedService = label),
                  selectedColor: AppColors.purple,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected ? AppColors.purple : AppColors.border,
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
                '${filtered.length} verified ${filtered.length == 1 ? 'nurse' : 'nurses'}',
                style: const TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              key: const Key('nurses-refresh'),
              onPressed: _load,
              tooltip: 'Refresh nurses',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.purple,
                size: 19,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (filtered.isEmpty)
          _NursesMessage(
            key: const Key('nurses-no-match'),
            icon: Icons.search_off_rounded,
            title: 'No nurses match your search',
            message:
                'Try a different name, service or clear the active filters.',
            action: OutlinedButton(
              key: const Key('nurses-reset-filters'),
              onPressed: _resetFilters,
              child: const Text('Clear filters'),
            ),
          )
        else
          for (final nurse in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _NurseCard(
                key: Key('nurse-card-${nurse.uid}'),
                nurse: nurse,
                onTap: () => _openNurseDetails(nurse),
              ),
            ),
      ],
    );
  }
}

class _NursesHeader extends StatelessWidget {
  const _NursesHeader({required this.count, required this.onBack});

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
                'Find a nurse',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Request verified home nursing and elder care at a time that works for you.',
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

class _NurseCard extends StatelessWidget {
  const _NurseCard({super.key, required this.nurse, required this.onTap});

  final NurseProfile nurse;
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
                _NurseAvatar(nurse: nurse, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              nurse.displayName,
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
                        nurse.qualification.isEmpty
                            ? 'Qualification not listed'
                            : nurse.qualification,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nurse.services.isEmpty
                            ? 'Nursing services not listed'
                            : nurse.services.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _InfoPill(
                            icon: Icons.workspace_premium_outlined,
                            label: nurse.experienceLabel,
                          ),
                          _InfoPill(
                            icon: Icons.payments_outlined,
                            label: nurse.rateLabel,
                            accent: AppColors.purple,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            nurse.canBeBooked
                                ? Icons.event_available_rounded
                                : Icons.event_busy_rounded,
                            size: 14,
                            color: nurse.canBeBooked
                                ? AppColors.success
                                : AppColors.mutedNavy,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              nurse.canBeBooked
                                  ? '${nurse.availableSlots.length} slots · next ${nurse.availableSlots.first}'
                                  : !nurse.acceptingPatients
                                  ? 'Not accepting requests'
                                  : 'Availability not published',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: nurse.canBeBooked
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

class _NurseAvatar extends StatelessWidget {
  const _NurseAvatar({required this.nurse, required this.size});

  final NurseProfile nurse;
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
          colors: [AppColors.purple, AppColors.purpleLight],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Text(
        nurse.initials,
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

class _NursesMessage extends StatelessWidget {
  const _NursesMessage({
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
