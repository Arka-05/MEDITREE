import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_models.dart';
import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../services/api_service.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_primary_button.dart';
import 'main_shell.dart';

class HealthOnboardingScreen extends StatefulWidget {
  const HealthOnboardingScreen({
    super.key,
    required this.name,
    required this.email,
    required this.phone,
  });

  final String name;
  final String email;
  final String phone;

  @override
  State<HealthOnboardingScreen> createState() =>
      _HealthOnboardingScreenState();
}

class _HealthOnboardingScreenState extends State<HealthOnboardingScreen> {
  static const List<String> _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  String? _selectedBloodGroup;
  bool _isSaving = false;

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _allergiesController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  String? _validateRange(String? value, double min, double max, String unit) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return null;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed < min || parsed > max) {
      return 'Enter $min–$max $unit';
    }
    return null;
  }

  String _formatMeasurement(String value, String unit) {
    final raw = value.trim();
    if (raw.isEmpty) return '';
    final parsed = double.tryParse(raw);
    if (parsed == null) return '';
    final pretty = parsed % 1 == 0
        ? parsed.toStringAsFixed(0)
        : parsed.toStringAsFixed(1);
    return '$pretty $unit';
  }

  void _toggleBloodGroup(String group) {
    setState(() {
      _selectedBloodGroup = _selectedBloodGroup == group ? null : group;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _goHome() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      premiumRoute(const MainShell()),
      (route) => false,
    );
  }

  Future<void> _saveAndContinue() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final appState = AppScope.maybeOf(context);
      final base = appState?.user ??
          UserProfile(
            name: widget.name,
            email: widget.email,
            phone: widget.phone,
            address: '',
            bloodGroup: '',
            memberSince: 'Member since ${DateTime.now().year}',
          );
      final profile = base.copyWith(
        name: widget.name,
        email: widget.email,
        phone: widget.phone,
        address: _addressController.text.trim(),
        bloodGroup: _selectedBloodGroup ?? '',
        height: _formatMeasurement(_heightController.text, 'cm'),
        weight: _formatMeasurement(_weightController.text, 'kg'),
        allergies: _allergiesController.text.trim(),
      );
      await ApiService.updateProfile(profile.toApiJson());
      if (!mounted) return;
      appState?.setProfile(profile);
      _goHome();
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Could not save health details. You can add them later in Profile.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const AuthBackground(),
          const AuthDecorations(),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, 20, 22, 24 + bottomInset),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const Key('health-skip-top'),
                            onPressed: _isSaving ? null : _goHome,
                            icon: const Icon(Icons.skip_next_rounded, size: 17),
                            label: const Text('Skip for now'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0C8A6D),
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Your health, your way',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF122F38),
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Add a few details for faster care. Everything here is optional.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF6E8089),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        AuthCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _SectionLabel('Blood group'),
                              const SizedBox(height: 9),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final group in _bloodGroups)
                                    _BloodChip(
                                      label: group,
                                      selected: _selectedBloodGroup == group,
                                      onTap: () => _toggleBloodGroup(group),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Expanded(
                                    child: _OptionalField(
                                      key: const Key('health-height'),
                                      controller: _heightController,
                                      label: 'Height',
                                      hint: '170',
                                      suffix: 'cm',
                                      icon: Icons.height_rounded,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      validator: (value) => _validateRange(
                                        value,
                                        50,
                                        250,
                                        'cm',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _OptionalField(
                                      key: const Key('health-weight'),
                                      controller: _weightController,
                                      label: 'Weight',
                                      hint: '65',
                                      suffix: 'kg',
                                      icon: Icons.monitor_weight_outlined,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      validator: (value) => _validateRange(
                                        value,
                                        10,
                                        300,
                                        'kg',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _OptionalField(
                                key: const Key('health-allergies'),
                                controller: _allergiesController,
                                label: 'Allergies',
                                hint: 'e.g. Penicillin, peanuts',
                                icon: Icons.warning_amber_rounded,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 12),
                              _OptionalField(
                                key: const Key('health-address'),
                                controller: _addressController,
                                label: 'Address',
                                hint: 'Street, area, city',
                                icon: Icons.location_on_outlined,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 20),
                              AuthPrimaryButton(
                                key: const Key('health-save'),
                                label: 'Save & Continue',
                                isLoading: _isSaving,
                                onPressed: _isSaving ? null : _saveAndContinue,
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                key: const Key('health-skip'),
                                onPressed: _isSaving ? null : _goHome,
                                child: const Text(
                                  'Skip for now',
                                  style: TextStyle(
                                    color: Color(0xFF0C8A6D),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF17323B),
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _BloodChip extends StatelessWidget {
  const _BloodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0C8A6D) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0C8A6D)
                  : const Color(0xFFDCE8E4),
              width: 1.1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF17323B),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionalField extends StatelessWidget {
  const _OptionalField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.suffix,
    this.keyboardType = TextInputType.text,
    this.maxLines = 1,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? suffix;
  final TextInputType keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      inputFormatters: suffix == null
          ? null
          : [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              LengthLimitingTextInputFormatter(6),
            ],
      decoration: InputDecoration(
        labelText: '$label (optional)',
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF0C8A6D), size: 19),
        suffixText: suffix,
        filled: true,
        fillColor: const Color(0xFFF7FBFA),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE8E4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE8E4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0C8A6D), width: 1.5),
        ),
      ),
    );
  }
}
