import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/hospital_models.dart';
import '../services/api_service.dart';
import '../services/hospital_service.dart';

class HospitalProfileScreen extends StatefulWidget {
  const HospitalProfileScreen({super.key, this.service});

  final HospitalService? service;

  @override
  State<HospitalProfileScreen> createState() => _HospitalProfileScreenState();
}

class _HospitalProfileScreenState extends State<HospitalProfileScreen> {
  late final HospitalService _service =
      widget.service ?? const ApiHospitalService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _bioController = TextEditingController();
  final _totalBedsController = TextEditingController();
  final _availableBedsController = TextEditingController();
  final _feeController = TextEditingController();

  String _hospitalType = 'Private';
  bool _emergencyAvailable = false;
  bool _acceptingPatients = true;
  final Set<String> _selectedFacilities = {};
  final Set<String> _selectedSpecialties = {};
  final Set<String> _selectedSlots = {};

  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _saveError;
  HospitalProfile? _profile;
  List<HospitalAppointment> _appointments = [];
  bool _loadingAppointments = false;
  String? _appointmentsError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _bioController.dispose();
    _totalBedsController.dispose();
    _availableBedsController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await _service.getMyProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _applyProfileToForm(profile);
        _loading = false;
      });
      await _loadAppointments();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is ApiException
            ? error.message
            : 'Unable to load your hospital profile.';
      });
    }
  }

  void _applyProfileToForm(HospitalProfile profile) {
    _nameController.text = profile.name;
    _contactController.text = profile.contactName;
    _phoneController.text = profile.phone;
    _addressController.text = profile.address;
    _bioController.text = profile.bio;
    _totalBedsController.text = profile.totalBeds.toString();
    _availableBedsController.text = profile.availableBeds.toString();
    _feeController.text = profile.consultationFee.toString();
    _hospitalType = hospitalTypeOptions.contains(profile.hospitalType)
        ? profile.hospitalType
        : hospitalTypeOptions.first;
    _emergencyAvailable = profile.emergencyAvailable;
    _acceptingPatients = profile.acceptingPatients;
    _selectedFacilities
      ..clear()
      ..addAll(profile.facilities);
    _selectedSpecialties
      ..clear()
      ..addAll(profile.specialties);
    _selectedSlots
      ..clear()
      ..addAll(profile.availableSlots);
  }

  Future<void> _loadAppointments() async {
    setState(() {
      _loadingAppointments = true;
      _appointmentsError = null;
    });
    try {
      final items = await _service.listMyAppointments();
      if (!mounted) return;
      setState(() {
        _appointments = items;
        _loadingAppointments = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingAppointments = false;
        _appointmentsError = error is ApiException
            ? error.message
            : 'Unable to load appointments.';
      });
    }
  }

  Future<void> _saveProfile() async {
    FocusScope.of(context).unfocus();
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final totalBeds = int.tryParse(_totalBedsController.text.trim()) ?? 0;
    final availableBeds =
        int.tryParse(_availableBedsController.text.trim()) ?? 0;
    if (availableBeds > totalBeds) {
      setState(() => _saveError = 'Available beds cannot exceed total beds.');
      return;
    }
    if (_acceptingPatients && _selectedSlots.isEmpty) {
      setState(
        () => _saveError = 'Select at least one appointment slot or turn off accepting appointment requests.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final orderedSlots = <String>[
      ...hospitalSlotOptions.where(_selectedSlots.contains),
      ..._selectedSlots.where((slot) => !hospitalSlotOptions.contains(slot)),
    ];
    final update = HospitalProfileUpdate(
      name: _nameController.text.trim(),
      hospitalType: _hospitalType,
      contactName: _contactController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      bio: _bioController.text.trim(),
      facilities: _selectedFacilities.toList(),
      specialties: _selectedSpecialties.toList(),
      totalBeds: totalBeds,
      availableBeds: availableBeds,
      emergencyAvailable: _emergencyAvailable,
      consultationFee: int.tryParse(_feeController.text.trim()) ?? 0,
      availableSlots: orderedSlots,
      acceptingPatients: _acceptingPatients,
    );
    try {
      final updated = await _service.updateMyProfile(update);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _saving = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Hospital profile updated.')),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = error is ApiException
            ? error.message
            : 'Unable to save your profile. Please try again.';
      });
    }
  }

  Future<void> _updateAppointmentStatus(
    HospitalAppointment appointment,
    String status,
  ) async {
    if (status == 'cancelled') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(
            'Cancel appointment?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Text(
            '${appointment.patientName.isEmpty ? 'The patient' : appointment.patientName} will be notified that the appointment on ${prettyHospitalDate(appointment.date)} at ${appointment.time} was cancelled.',
            style: const TextStyle(fontSize: 12.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              key: const Key('hospital-appointment-confirm-cancel'),
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Cancel appointment'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      final updated = await _service.updateMyAppointmentStatus(
        appointment.id,
        status,
      );
      if (!mounted) return;
      setState(() {
        final index = _appointments.indexWhere((item) => item.id == updated.id);
        if (index != -1) _appointments[index] = updated;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              status == 'completed'
                  ? 'Appointment marked completed.'
                  : 'Appointment cancelled.',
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
                : 'Unable to update this appointment.',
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
          'Hospital Dashboard',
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
              key: const Key('hospital-profile-refresh'),
              onPressed: _loadingAppointments ? null : _loadAppointments,
              tooltip: 'Refresh appointments',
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
        key: const Key('hospital-profile-error'),
        icon: Icons.lock_outline_rounded,
        title: 'Hospital access required',
        message: _loadError!,
        action: FilledButton(
          key: const Key('hospital-profile-retry'),
          onPressed: _loadProfile,
          child: const Text('Try again'),
        ),
      );
    }
    final profile = _profile;
    if (profile == null) {
      return const SizedBox.shrink();
    }
    final facilityOptions = <String>[
      ...hospitalFacilitySuggestions,
      ..._selectedFacilities.where(
        (item) => !hospitalFacilitySuggestions.contains(item),
      ),
    ];
    final specialtyOptions = <String>[
      ...hospitalSpecialtySuggestions,
      ..._selectedSpecialties.where(
        (item) => !hospitalSpecialtySuggestions.contains(item),
      ),
    ];
    final slotOptions = <String>[
      ...hospitalSlotOptions,
      ..._selectedSlots.where((slot) => !hospitalSlotOptions.contains(slot)),
    ];
    return RefreshIndicator(
      onRefresh: _loadAppointments,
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
            subtitle: 'These details are shown to patients in the verified hospital directory.',
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Field(
                  label: 'Hospital name',
                  child: TextFormField(
                    key: const Key('hospital-profile-name'),
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Hospital or clinic name'),
                    validator: (value) => _required(value, 2, 'Hospital name'),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Hospital type',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in hospitalTypeOptions)
                      ChoiceChip(
                        key: Key('hospital-type-$type'),
                        label: Text(type),
                        selected: _hospitalType == type,
                        showCheckmark: false,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _hospitalType = type),
                        selectedColor: AppColors.royal,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _hospitalType == type
                              ? AppColors.royal
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _hospitalType == type
                              ? Colors.white
                              : AppColors.ink,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Contact person',
                  child: TextFormField(
                    key: const Key('hospital-profile-contact'),
                    controller: _contactController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Administrator or coordinator'),
                    validator: (value) => _required(value, 2, 'Contact person'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Phone',
                  child: TextFormField(
                    key: const Key('hospital-profile-phone'),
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
                    key: const Key('hospital-profile-address'),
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
                  label: 'About the hospital',
                  child: TextFormField(
                    key: const Key('hospital-profile-bio'),
                    controller: _bioController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: _decoration(
                      'Services, approach, patient guidance',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Field(
                        label: 'Total beds',
                        child: TextFormField(
                          key: const Key('hospital-profile-total-beds'),
                          controller: _totalBedsController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: _decoration('e.g. 120'),
                          validator: (value) => _numberValidator(
                            value,
                            label: 'Total beds',
                            min: 0,
                            max: 10000,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Field(
                        label: 'Available beds',
                        child: TextFormField(
                          key: const Key('hospital-profile-available-beds'),
                          controller: _availableBedsController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: _decoration('e.g. 28'),
                          validator: (value) => _numberValidator(
                            value,
                            label: 'Available beds',
                            min: 0,
                            max: 10000,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'OPD consultation fee (Rs.)',
                  child: TextFormField(
                    key: const Key('hospital-profile-fee'),
                    controller: _feeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _decoration('e.g. 500'),
                    validator: (value) => _numberValidator(
                      value,
                      label: 'Fee',
                      min: 0,
                      max: 1000000,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Facilities',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final facility in facilityOptions)
                      FilterChip(
                        key: Key('hospital-facility-$facility'),
                        label: Text(facility),
                        selected: _selectedFacilities.contains(facility),
                        showCheckmark: false,
                        onSelected: _saving
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  _selectedFacilities.add(facility);
                                } else {
                                  _selectedFacilities.remove(facility);
                                }
                              }),
                        selectedColor: AppColors.royal.withValues(alpha: 0.14),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _selectedFacilities.contains(facility)
                              ? AppColors.royal
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedFacilities.contains(facility)
                              ? AppColors.royal
                              : AppColors.mutedNavy,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Specialties',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final specialty in specialtyOptions)
                      FilterChip(
                        key: Key('hospital-specialty-$specialty'),
                        label: Text(specialty),
                        selected: _selectedSpecialties.contains(specialty),
                        showCheckmark: false,
                        onSelected: _saving
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  _selectedSpecialties.add(specialty);
                                } else {
                                  _selectedSpecialties.remove(specialty);
                                }
                              }),
                        selectedColor: AppColors.royal.withValues(alpha: 0.14),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _selectedSpecialties.contains(specialty)
                              ? AppColors.royal
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedSpecialties.contains(specialty)
                              ? AppColors.royal
                              : AppColors.mutedNavy,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Available appointment slots',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Patients can only book slots you publish here.',
                  style: TextStyle(
                    color: AppColors.mutedNavy,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final slot in slotOptions)
                      FilterChip(
                        key: Key('hospital-slot-toggle-$slot'),
                        label: Text(slot),
                        selected: _selectedSlots.contains(slot),
                        showCheckmark: false,
                        onSelected: _saving
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  _selectedSlots.add(slot);
                                } else {
                                  _selectedSlots.remove(slot);
                                }
                                if (_selectedSlots.isNotEmpty) {
                                  _saveError = null;
                                }
                              }),
                        selectedColor: AppColors.royal.withValues(alpha: 0.14),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _selectedSlots.contains(slot)
                              ? AppColors.royal
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedSlots.contains(slot)
                              ? AppColors.royal
                              : AppColors.mutedNavy,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _SwitchCard(
                  child: SwitchListTile.adaptive(
                    key: const Key('hospital-profile-emergency'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: _emergencyAvailable,
                    onChanged: _saving
                        ? null
                        : (value) =>
                              setState(() => _emergencyAvailable = value),
                    activeTrackColor: AppColors.danger,
                    title: const Text(
                      '24x7 emergency available',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Shown as an emergency badge in the hospital directory.',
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
                    key: const Key('hospital-profile-accepting'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: _acceptingPatients,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _acceptingPatients = value),
                    activeTrackColor: AppColors.royal,
                    title: const Text(
                      'Accepting appointment requests',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Turn off to hide booking while keeping your hospital listed.',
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
                  key: const Key('hospital-profile-save'),
                  onPressed: _saving ? null : _saveProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.royal,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Saving...' : 'Save profile',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _AppointmentsSection(
            appointments: _appointments,
            loading: _loadingAppointments,
            error: _appointmentsError,
            onRefresh: _loadAppointments,
            onComplete: (appointment) =>
                _updateAppointmentStatus(appointment, 'completed'),
            onCancel: (appointment) =>
                _updateAppointmentStatus(appointment, 'cancelled'),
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
        borderSide: const BorderSide(color: AppColors.royal, width: 1.5),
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
    if (text.length < minLength) {
      return '$label is required';
    }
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

  final HospitalProfile profile;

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
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  profile.address.isEmpty
                      ? 'Complete your public profile so patients can find you.'
                      : '${profile.hospitalType} hospital · ${profile.address}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Verified hospital',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentsSection extends StatelessWidget {
  const _AppointmentsSection({
    required this.appointments,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onComplete,
    required this.onCancel,
  });

  final List<HospitalAppointment> appointments;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final ValueChanged<HospitalAppointment> onComplete;
  final ValueChanged<HospitalAppointment> onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('hospital-appointments-list'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Patient appointments',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Appointments requested through your verified hospital profile.',
                    style: TextStyle(
                      color: AppColors.mutedNavy,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('hospital-appointments-refresh'),
              onPressed: loading ? null : onRefresh,
              tooltip: 'Refresh appointments',
              icon: const Icon(Icons.refresh_rounded, color: AppColors.royal),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (loading && appointments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null)
          Container(
            key: const Key('hospital-appointments-error'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(onPressed: onRefresh, child: const Text('Retry')),
              ],
            ),
          )
        else if (appointments.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.event_available_outlined,
                  color: AppColors.mutedNavy,
                  size: 26,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No appointments yet. Patient requests will appear here.',
                    style: TextStyle(
                      color: AppColors.mutedNavy,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (final appointment in appointments)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _AppointmentCard(
                key: Key('hospital-appointment-${appointment.id}'),
                appointment: appointment,
                onComplete: () => onComplete(appointment),
                onCancel: () => onCancel(appointment),
              ),
            ),
      ],
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    super.key,
    required this.appointment,
    required this.onComplete,
    required this.onCancel,
  });

  final HospitalAppointment appointment;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (appointment.status) {
      'completed' => AppColors.success,
      'cancelled' => AppColors.danger,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
                  appointment.patientName.isEmpty
                      ? 'Patient'
                      : appointment.patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  hospitalAppointmentStatusLabel(appointment.status),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${prettyHospitalDate(appointment.date)} · ${appointment.time}',
            style: const TextStyle(
              color: AppColors.mutedNavy,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (appointment.patientPhone.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              appointment.patientPhone,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (appointment.location.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              appointment.location,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ],
          if (appointment.isUpcoming) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: Key('hospital-appointment-cancel-${appointment.id}'),
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: Key('hospital-appointment-complete-${appointment.id}'),
                    onPressed: onComplete,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Mark completed',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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
        const SizedBox(height: 5),
        child,
      ],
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
            height: 1.4,
          ),
        ),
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
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.mutedNavy, size: 44),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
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
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
