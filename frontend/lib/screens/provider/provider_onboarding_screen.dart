import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class ProviderOnboardingScreen extends StatefulWidget {
  const ProviderOnboardingScreen({super.key});
  @override
  State<ProviderOnboardingScreen> createState() => _ProviderOnboardingScreenState();
}

class _ProviderOnboardingScreenState extends State<ProviderOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayName = TextEditingController();
  final _ownerName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _licenseNumber = TextEditingController();
  ProviderType _type = ProviderType.doctor;
  bool _saving = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final c = MarketplaceScope.of(context);
    final p = c.providerProfile;
    _type = c.providerType ?? p?.providerType ?? ProviderType.doctor;
    _displayName.text = p?.displayName ?? '';
    _ownerName.text = p?.ownerName ?? c.me?.name ?? '';
    _phone.text = p?.phone ?? c.me?.phone ?? '';
    _address.text = p?.address ?? '';
    _licenseNumber.text = p?.licenseNumber ?? '';
    _loaded = true;
  }

  @override
  void dispose() {
    _displayName.dispose();
    _ownerName.dispose();
    _phone.dispose();
    _address.dispose();
    _licenseNumber.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) return;
    setState(() => _saving = true);
    final c = MarketplaceScope.of(context);
    try {
      await c.submitProviderProfile(
        providerType: _type,
        displayName: _displayName.text.trim(),
        ownerName: _ownerName.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        licenseNumber: _licenseNumber.text.trim(),
      );
      try {
        await c.refreshStatus();
      } catch (_) {
        // Keep the saved profile visible even if status refresh fails.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Provider profile submitted for verification.')));
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Provider Onboarding', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 6),
        Text('Status: ${c.verificationStatus.label}', style: const TextStyle(color: AppColors.mutedNavy)),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: Column(children: [
            DropdownButtonFormField<ProviderType>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Provider type'),
              items: [for (final t in ProviderType.values) DropdownMenuItem(value: t, child: Text(t.label))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _displayName, decoration: const InputDecoration(labelText: 'Business / Provider name'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _ownerName, decoration: const InputDecoration(labelText: 'Owner name'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone'), validator: (v) => (v == null || v.trim().length < 8) ? 'Enter a valid phone' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'Address'), maxLines: 2, validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _licenseNumber, decoration: const InputDecoration(labelText: 'License number'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Submitting...' : 'Submit for verification'))),
          ]),
        ),
      ],
    );
  }
}
