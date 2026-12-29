import 'package:flutter/material.dart';

import '../../core/app_models.dart';
import '../../core/app_state.dart';
import '../../core/app_theme.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/gradient_icon.dart';
import '../../widgets/section_header.dart';
import '../booking_screen.dart';
import '../doctors_screen.dart';
import '../hospitals_screen.dart';
import '../nurses_screen.dart';
import '../pharmacies_screen.dart';
import '../reports_screen.dart';

class ServiceCatalogScreen extends StatefulWidget {
  const ServiceCatalogScreen({super.key, required this.config});

  final ServiceCatalogConfig config;

  @override
  State<ServiceCatalogScreen> createState() => _ServiceCatalogScreenState();
}

class _ServiceCatalogScreenState extends State<ServiceCatalogScreen> {
  int _selectedFilter = 0;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openBooking(
    CatalogEntry entry, {
    String? initialTime,
    String? initialRequirement,
  }) {
    final isTest = widget.config.type == ServiceType.tests;
    Navigator.of(context).push(
      premiumRoute(
        BookingScreen(
          serviceType: widget.config.type,
          title: entry.title,
          subtitle: entry.subtitle,
          price: entry.price,
          actionLabel: widget.config.actionLabel,
          availableSlots: entry.availableSlots.isEmpty
              ? null
              : entry.availableSlots,
          initialTime: initialTime,
          serviceRequirementOptions: entry.serviceOptions,
          initialRequirement: initialRequirement,
          labOptions: isTest ? entry.availableLabs : const [],
          homeCollectionAvailable: isTest
              ? entry.homeCollectionAvailable
              : true,
        ),
      ),
    );
  }

  void _openDoctorDetails(CatalogEntry entry) {
    final config = widget.config;
    String? selectedSlot = entry.availableSlots.isNotEmpty
        ? entry.availableSlots.first
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GradientIcon(
                          icon: entry.icon,
                          primary: config.primary,
                          secondary: config.secondary,
                          size: 52,
                          radius: 16,
                          glow: false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.title,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entry.specialization ?? entry.subtitle,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          entry.price,
                          style: TextStyle(
                            color: config.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailLine(
                      label: 'Qualification',
                      value: entry.qualification ?? '-',
                    ),
                    _DetailLine(
                      label: 'Experience',
                      value: entry.experience ?? '-',
                    ),
                    _DetailLine(label: 'Consultation fee', value: entry.price),
                    _DetailLine(
                      label: 'Rating',
                      value: entry.rating > 0
                          ? '${entry.rating.toStringAsFixed(1)} / 5.0'
                          : '-',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Available appointment slots',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final slot in entry.availableSlots)
                          ChoiceChip(
                            label: Text(slot),
                            selected: selectedSlot == slot,
                            onSelected: (_) =>
                                setSheetState(() => selectedSlot = slot),
                            selectedColor: config.primary.withValues(
                              alpha: 0.12,
                            ),
                            labelStyle: TextStyle(
                              color: selectedSlot == slot
                                  ? config.primary
                                  : AppColors.mutedNavy,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                            side: BorderSide(
                              color: selectedSlot == slot
                                  ? config.primary
                                  : AppColors.border,
                            ),
                            showCheckmark: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _openBooking(entry, initialTime: selectedSlot);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: config.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Book appointment'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openBookingHistory() {
    final isDoctor = widget.config.type == ServiceType.doctors;
    final isTest = widget.config.type == ServiceType.tests;
    Navigator.of(context).push(
      premiumRoute(
        _BookingHistoryScreen(
          serviceType: widget.config.type,
          title: isDoctor
              ? 'Doctor booking history'
              : isTest
              ? 'Test booking history'
              : 'Booking history',
        ),
      ),
    );
  }

  void _openTestDetails(CatalogEntry entry) {
    final config = widget.config;
    String? selectedLab = entry.availableLabs.isNotEmpty
        ? entry.availableLabs.first
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GradientIcon(
                          icon: entry.icon,
                          primary: config.primary,
                          secondary: config.secondary,
                          size: 52,
                          radius: 16,
                          glow: false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.title,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entry.subtitle,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          entry.price,
                          style: TextStyle(
                            color: config.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailLine(label: 'Price', value: entry.price),
                    _DetailLine(
                      label: 'Home collection',
                      value: entry.homeCollectionAvailable
                          ? 'Available'
                          : 'Not available',
                    ),
                    _DetailLine(
                      label: 'Details',
                      value: entry.medicineInfo ?? entry.subtitle,
                    ),
                    const SizedBox(height: 10),
                    if (entry.availableLabs.isNotEmpty) ...[
                      const Text(
                        'Select laboratory',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final lab in entry.availableLabs)
                            ChoiceChip(
                              label: Text(lab),
                              selected: selectedLab == lab,
                              onSelected: (_) =>
                                  setSheetState(() => selectedLab = lab),
                              selectedColor: config.primary.withValues(
                                alpha: 0.12,
                              ),
                              labelStyle: TextStyle(
                                color: selectedLab == lab
                                    ? config.primary
                                    : AppColors.mutedNavy,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                              side: BorderSide(
                                color: selectedLab == lab
                                    ? config.primary
                                    : AppColors.border,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          final labs = entry.availableLabs;
                          final orderedLabs = <String>[
                            ?selectedLab,
                            ...labs.where((l) => l != selectedLab),
                          ];
                          Navigator.of(context).push(
                            premiumRoute(
                              BookingScreen(
                                serviceType: widget.config.type,
                                title: entry.title,
                                subtitle: entry.subtitle,
                                price: entry.price,
                                actionLabel: widget.config.actionLabel,
                                labOptions: orderedLabs,
                                homeCollectionAvailable:
                                    entry.homeCollectionAvailable,
                              ),
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: config.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Book test'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    if (config.type == ServiceType.doctors) {
      return const DoctorsScreen();
    }
    if (config.type == ServiceType.hospitals) {
      return const HospitalsScreen();
    }
    if (config.type == ServiceType.pharmacy) {
      return const PharmaciesScreen();
    }
    if (config.type == ServiceType.nurses) {
      return const NursesScreen();
    }
    final isDoctor = config.type == ServiceType.doctors;
    final isTest = config.type == ServiceType.tests;
    final selectedLabel = config.filters[_selectedFilter];
    final query = _searchController.text.trim().toLowerCase();
    final entries = config.entries.where((entry) {
      final matchesFilter =
          selectedLabel == 'All' ||
          entry.tags.contains(selectedLabel) ||
          entry.specialization == selectedLabel;
      final haystack =
          '${entry.title} ${entry.subtitle} ${entry.specialization ?? ''} ${entry.qualification ?? ''} ${entry.address ?? ''} ${entry.facilities.join(' ')} ${entry.medicineInfo ?? ''} ${entry.serviceOptions.join(' ')} ${entry.availableLabs.join(' ')} ${entry.tags.join(' ')}'
              .toLowerCase();
      final matchesQuery = query.isEmpty || haystack.contains(query);
      return matchesFilter && matchesQuery;
    }).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 34),
          children: [
            _CatalogHeader(config: config),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    title: isDoctor
                        ? 'Find a doctor'
                        : isTest
                        ? 'Find medical tests'
                        : 'Available care',
                    subtitle: isDoctor
                        ? 'Search, compare and book specialists'
                        : isTest
                        ? 'Search tests, compare prices and book labs'
                        : 'Verified providers near you',
                    actionLabel: (isDoctor || isTest) ? 'History' : null,
                    onAction: (isDoctor || isTest) ? _openBookingHistory : null,
                  ),
                  if (isTest) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          premiumRoute(const ReportsScreen(initialFilter: 1)),
                        ),
                        icon: const Icon(Icons.description_outlined, size: 16),
                        label: const Text('View completed test reports'),
                      ),
                    ),
                  ],
                  if (isDoctor || isTest) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: isDoctor
                            ? 'Search doctors or specialization'
                            : 'Search medical tests and diagnostics',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: config.filters.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return FilterPill(
                          label: config.filters[index],
                          selected: index == _selectedFilter,
                          activeColor: config.primary,
                          onTap: () => setState(() => _selectedFilter = index),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (entries.isEmpty)
                    _EmptyFilter(color: config.primary, label: selectedLabel)
                  else
                    ...entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _CatalogCard(
                          entry: entry,
                          config: config,
                          onBook: () => isDoctor
                              ? _openDoctorDetails(entry)
                              : isTest
                              ? _openTestDetails(entry)
                              : _openBooking(entry),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  _SupportCard(color: config.primary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({required this.config});

  final ServiceCatalogConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [config.primary, config.secondary],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: config.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -32,
            top: -38,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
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
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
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
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Icon(
                      config.type.icon,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          config.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          config.tagline,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                config.description,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    required this.entry,
    required this.config,
    required this.onBook,
  });

  final CatalogEntry entry;
  final ServiceCatalogConfig config;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final isDoctor = config.type == ServiceType.doctors;
    final isTest = config.type == ServiceType.tests;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientIcon(
                icon: entry.icon,
                primary: config.primary,
                secondary: config.secondary,
                size: 50,
                radius: 16,
                glow: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isDoctor
                          ? (entry.specialization ?? entry.subtitle)
                          : entry.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                    if (entry.rating > 0) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: AppColors.warning,
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            entry.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 86),
                child: Text(
                  entry.price,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: config.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          if (isDoctor) ...[
            const SizedBox(height: 10),
            _InfoRow(
              icon: Icons.school_outlined,
              text: entry.qualification ?? 'Verified qualification',
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.work_history_outlined,
              text: entry.experience ?? 'Experienced specialist',
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.schedule_rounded,
              text: entry.availableSlots.isEmpty
                  ? 'Slots available'
                  : 'Slots: ${entry.availableSlots.take(2).join(', ')}',
            ),
          ],
          if (isTest) ...[
            const SizedBox(height: 10),
            _InfoRow(
              icon: Icons.science_outlined,
              text: entry.medicineInfo ?? entry.subtitle,
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.biotech_outlined,
              text: entry.availableLabs.isEmpty
                  ? 'Lab selection available at booking'
                  : 'Labs: ${entry.availableLabs.take(2).join(', ')}',
            ),
            const SizedBox(height: 4),
            _InfoRow(
              icon: entry.homeCollectionAvailable
                  ? Icons.home_outlined
                  : Icons.apartment_outlined,
              text: entry.homeCollectionAvailable
                  ? 'Home sample collection available'
                  : 'Home collection not available',
            ),
          ],
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppChip(
                    label: entry.badge,
                    color: config.primary,
                    icon: Icons.bolt_rounded,
                    dense: true,
                  ),
                ),
              ),
              Material(
                color: config.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  onTap: onBook,
                  borderRadius: BorderRadius.circular(11),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isDoctor
                              ? 'View & Book'
                              : isTest
                              ? 'View / Book'
                              : config.actionLabel,
                          style: TextStyle(
                            color: config.primary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: config.primary,
                          size: 12,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SupportCard extends StatelessWidget {
  const _SupportCard({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.softBlue,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.support_agent_rounded, color: color, size: 21),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Not sure what you need?',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Talk to a care advisor, 24x7',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('A care advisor will call you shortly.'),
                ),
              );
            },
            child: const Text('Call', style: TextStyle(fontSize: 10.5)),
          ),
        ],
      ),
    );
  }
}

class _EmptyFilter extends StatelessWidget {
  const _EmptyFilter({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, color: color, size: 34),
          const SizedBox(height: 10),
          Text(
            'No results for "$label"',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Try another filter to see more options.',
            style: TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: AppColors.mutedNavy),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.mutedNavy,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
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
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingHistoryScreen extends StatelessWidget {
  const _BookingHistoryScreen({required this.serviceType, required this.title});

  final ServiceType serviceType;
  final String title;

  @override
  Widget build(BuildContext context) {
    final appointments = AppScope.of(context).appointments
        .where((a) => a.service == serviceType)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: appointments.isEmpty
          ? const Center(
              child: Text(
                'No bookings yet.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: appointments.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final a = appointments[index];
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
                              a.title,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            a.status.label,
                            style: TextStyle(
                              color: a.status == AppointmentStatus.upcoming
                                  ? AppColors.emerald
                                  : AppColors.muted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        a.subtitle,
                        style: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${a.time} • ${a.price}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
