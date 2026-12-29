import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/doctor_models.dart';
import '../services/api_service.dart';
import '../services/doctor_service.dart';

class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({super.key, this.service});

  final DoctorService? service;

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  late final DoctorService _service =
      widget.service ?? const ApiDoctorService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _clinicController = TextEditingController();
  final _specializationController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _experienceController = TextEditingController();
  final _feeController = TextEditingController();
  final _addressController = TextEditingController();
  final _bioController = TextEditingController();
  final _languagesController = TextEditingController();
  final Set<String> _selectedSlots = {};
  bool _acceptingPatients = true;

  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _saveError;
  DoctorProfile? _profile;
  List<DoctorAppointment> _appointments = [];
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
    _clinicController.dispose();
    _specializationController.dispose();
    _qualificationController.dispose();
    _experienceController.dispose();
    _feeController.dispose();
    _addressController.dispose();
    _bioController.dispose();
    _languagesController.dispose();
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
            : 'Unable to load your doctor profile.';
      });
    }
  }

  void _applyProfileToForm(DoctorProfile profile) {
    _nameController.text = profile.name;
    _clinicController.text = profile.clinicName;
    _specializationController.text = profile.specialization;
    _qualificationController.text = profile.qualification;
    _experienceController.text = profile.experienceYears.toString();
    _feeController.text = profile.consultationFee.toString();
    _addressController.text = profile.clinicAddress;
    _bioController.text = profile.bio;
    _languagesController.text = profile.languages.join(', ');
    _selectedSlots
      ..clear()
      ..addAll(profile.availableSlots);
    _acceptingPatients = profile.acceptingPatients;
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
    if (_selectedSlots.isEmpty) {
      setState(
        () => _saveError = 'Select at least one available appointment slot.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final orderedSlots = <String>[
      ...doctorSlotOptions.where(_selectedSlots.contains),
      ..._selectedSlots.where((slot) => !doctorSlotOptions.contains(slot)),
    ];
    final update = DoctorProfileUpdate(
      name: _nameController.text.trim(),
      clinicName: _clinicController.text.trim(),
      specialization: _specializationController.text.trim(),
      qualification: _qualificationController.text.trim(),
      experienceYears: int.tryParse(_experienceController.text.trim()) ?? 0,
      consultationFee: int.tryParse(_feeController.text.trim()) ?? 0,
      bio: _bioController.text.trim(),
      languages: encodeDoctorLanguages(_languagesController.text),
      clinicAddress: _addressController.text.trim(),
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
          const SnackBar(content: Text('Doctor profile updated.')),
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
    DoctorAppointment appointment,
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
            '${appointment.patientName.isEmpty ? 'The patient' : appointment.patientName} will be notified that the appointment on ${prettyDoctorDate(appointment.date)} at ${appointment.time} was cancelled.',
            style: const TextStyle(fontSize: 12.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              key: const Key('doctor-appointment-confirm-cancel'),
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
          'Doctor Dashboard',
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
              key: const Key('doctor-profile-refresh'),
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
        key: const Key('doctor-profile-error'),
        icon: Icons.lock_outline_rounded,
        title: 'Doctor access required',
        message: _loadError!,
        action: FilledButton(
          key: const Key('doctor-profile-retry'),
          onPressed: _loadProfile,
          child: const Text('Try again'),
        ),
      );
    }
    final profile = _profile;
    if (profile == null) {
      return const SizedBox.shrink();
    }
    final slotOptions = <String>[
      ...doctorSlotOptions,
      ...profile.availableSlots.where(
        (slot) => !doctorSlotOptions.contains(slot),
      ),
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
            subtitle: 'These details are shown to patients in the verified doctor directory.',
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Field(
                  label: 'Doctor name',
                  child: TextFormField(
                    key: const Key('doctor-profile-name'),
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Dr Full Name'),
                    validator: (value) => _required(value, 2, 'Doctor name'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Clinic or practice name',
                  child: TextFormField(
                    key: const Key('doctor-profile-clinic'),
                    controller: _clinicController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Clinic name'),
                    validator: (value) => _required(value, 2, 'Clinic name'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Specialization',
                  child: TextFormField(
                    key: const Key('doctor-profile-specialization'),
                    controller: _specializationController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('e.g. Cardiology'),
                    validator: (value) => _required(value, 2, 'Specialization'),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final suggestion in doctorSpecializationSuggestions)
                      ActionChip(
                        key: Key('doctor-specialization-$suggestion'),
                        label: Text(suggestion),
                        onPressed: _saving
                            ? null
                            : () {
                                _specializationController.text = suggestion;
                                setState(() {});
                              },
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.border),
                        labelStyle: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Qualification',
                  child: TextFormField(
                    key: const Key('doctor-profile-qualification'),
                    controller: _qualificationController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('e.g. MBBS, MD (Cardiology)'),
                    validator: (value) => _required(value, 2, 'Qualification'),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Field(
                        label: 'Experience (years)',
                        child: TextFormField(
                          key: const Key('doctor-profile-experience'),
                          controller: _experienceController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: _decoration('e.g. 8'),
                          validator: (value) => _numberValidator(
                            value,
                            label: 'Experience',
                            min: 0,
                            max: 60,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Field(
                        label: 'Consultation fee (Rs.)',
                        child: TextFormField(
                          key: const Key('doctor-profile-fee'),
                          controller: _feeController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: _decoration('e.g. 500'),
                          validator: (value) => _numberValidator(
                            value,
                            label: 'Fee',
                            min: 0,
                            max: 1000000,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Clinic address',
                  child: TextFormField(
                    key: const Key('doctor-profile-address'),
                    controller: _addressController,
                    minLines: 2,
                    maxLines: 3,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Street, area, city'),
                    validator: (value) => _required(value, 5, 'Clinic address'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Languages',
                  child: TextFormField(
                    key: const Key('doctor-profile-languages'),
                    controller: _languagesController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('English, Hindi (comma separated)'),
                  ),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'About your practice',
                  child: TextFormField(
                    key: const Key('doctor-profile-bio'),
                    controller: _bioController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: _decoration(
                      'Areas of care, approach, and patient guidance',
                    ),
                  ),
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
                        key: Key('doctor-slot-toggle-$slot'),
                        label: Text(slot),
                        selected: _selectedSlots.contains(slot),
                        showCheckmark: false,
                        onSelected: _saving
                            ? null
                            : (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedSlots.add(slot);
                                  } else {
                                    _selectedSlots.remove(slot);
                                  }
                                  if (_selectedSlots.isNotEmpty) {
                                    _saveError = null;
                                  }
                                });
                              },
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
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    key: const Key('doctor-profile-accepting'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: _acceptingPatients,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _acceptingPatients = value),
                    activeTrackColor: AppColors.royal,
                    title: const Text(
                      'Accepting new patients',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Turn off to hide your booking button while keeping your listing visible.',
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
                  key: const Key('doctor-profile-save'),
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

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.profile});

  final DoctorProfile profile;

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
                  profile.specialization.isEmpty
                      ? 'Complete your public profile so patients can find you.'
                      : profile.specialization,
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
                    'Verified doctor',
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

  final List<DoctorAppointment> appointments;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final ValueChanged<DoctorAppointment> onComplete;
  final ValueChanged<DoctorAppointment> onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('doctor-appointments-list'),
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
                    'Appointments booked with your verified profile.',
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
              key: const Key('doctor-appointments-refresh'),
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
            key: const Key('doctor-appointments-error'),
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
                    'No appointments yet. Patient bookings will appear here.',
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
                key: Key('doctor-appointment-${appointment.id}'),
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

  final DoctorAppointment appointment;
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
                  doctorAppointmentStatusLabel(appointment.status),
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
            '${prettyDoctorDate(appointment.date)} · ${appointment.time}',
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
                    key: Key('doctor-appointment-cancel-${appointment.id}'),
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
                    key: Key('doctor-appointment-complete-${appointment.id}'),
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
