import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../widgets/gradient_button.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _bloodController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  late final TextEditingController _allergiesController;
  bool _prefilled = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _addressController = TextEditingController();
    _bloodController = TextEditingController();
    _heightController = TextEditingController();
    _weightController = TextEditingController();
    _allergiesController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    final user = AppScope.of(context).user;
    _nameController.text = user.name;
    _emailController.text = user.email;
    _phoneController.text = user.phone;
    _addressController.text = user.address;
    _bloodController.text = user.bloodGroup;
    _heightController.text = user.height;
    _weightController.text = user.weight;
    _allergiesController.text = user.allergies;
    _prefilled = true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _bloodController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _allergiesController.dispose();
    super.dispose();
  }

  static const Set<String> _allowedBloodGroups = {
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  };

  String _normalizePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91 $digits';
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+91 ${digits.substring(2)}';
    }
    return value.trim();
  }

  String? _normalizeHeight(String value) {
    final raw = value.trim().toLowerCase().replaceAll('cm', '').trim();
    if (raw.isEmpty) return '';
    final n = double.tryParse(raw);
    if (n == null || n < 50 || n > 250) return null;
    final pretty = n % 1 == 0 ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    return '$pretty cm';
  }

  String? _normalizeWeight(String value) {
    final raw = value.trim().toLowerCase().replaceAll('kg', '').trim();
    if (raw.isEmpty) return '';
    final n = double.tryParse(raw);
    if (n == null || n < 10 || n > 300) return null;
    final pretty = n % 1 == 0 ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    return '$pretty kg';
  }

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final bloodGroup = _bloodController.text.trim().toUpperCase();
    final height = _normalizeHeight(_heightController.text);
    final weight = _normalizeWeight(_weightController.text);
    if (bloodGroup.isNotEmpty && !_allowedBloodGroups.contains(bloodGroup)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Select a valid blood group.')),
      );
      return;
    }
    if (height == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enter a valid height (50-250 cm).')),
      );
      return;
    }
    if (weight == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enter a valid weight (10-300 kg).')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      await state.updateProfile(
        state.user.copyWith(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _normalizePhone(_phoneController.text),
          address: _addressController.text.trim(),
          bloodGroup: bloodGroup,
          height: height,
          weight: weight,
          allergies: _allergiesController.text.trim(),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Profile updated successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        title: const Text('Edit profile'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppColors.royal, AppColors.sky],
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 38,
                      backgroundColor: Colors.white,
                      child: Text(
                        user.initials,
                        style: const TextStyle(
                          color: AppColors.royal,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your photo is managed by your account provider',
                    style: TextStyle(
                      color: AppColors.subtle,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _FormLabel('Basic details'),
            const SizedBox(height: 9),
            _EditField(
              controller: _nameController,
              label: 'Full name',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              validator: _required('full name'),
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _emailController,
              label: 'Email address',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Email is required';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _phoneController,
              label: 'Phone number',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              ],
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                if (digits.length == 10 || (digits.length == 12 && digits.startsWith('91'))) {
                  return null;
                }
                return 'Enter a valid phone number';
              },
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _addressController,
              label: 'Address',
              icon: Icons.location_on_outlined,
              maxLines: 2,
            ),
            const SizedBox(height: 22),
            const _FormLabel('Health details'),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: _EditField(
                    controller: _bloodController,
                    label: 'Blood group',
                    icon: Icons.bloodtype_outlined,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _EditField(
                    controller: _heightController,
                    label: 'Height (cm)',
                    icon: Icons.height_rounded,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _EditField(
                    controller: _weightController,
                    label: 'Weight (kg)',
                    icon: Icons.monitor_weight_outlined,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _allergiesController,
              label: 'Allergies (optional)',
              icon: Icons.warning_amber_rounded,
              maxLines: 2,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.softBlue,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.sync_rounded, color: AppColors.royal, size: 18),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Changes are saved to your MediTree health profile and used for future bookings.',
                      style: TextStyle(
                        color: AppColors.royalDark,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: GradientButton(
              label: _isSaving ? 'Saving...' : 'Save changes',
              icon: Icons.check_rounded,
              onPressed: _isSaving ? null : () => _save(),
            ),
          ),
        ),
      ),
    );
  }

  String? Function(String?) _required(String field) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return 'Please enter your $field';
      }
      return null;
    };
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 14,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
    );
  }
}

class _EditField extends StatelessWidget {
  const _EditField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.validator,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: maxLines,
      validator: validator,
      inputFormatters: inputFormatters,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.muted),
        alignLabelWithHint: maxLines > 1,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }
}
