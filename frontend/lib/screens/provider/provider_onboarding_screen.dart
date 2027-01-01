import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../../widgets/document_helper.dart';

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
  PickedDocument? _pendingKycFile;
  bool _saving = false;
  bool _viewingKyc = false;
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

  Future<void> _pickKyc() async {
    final picked = await pickDocumentFile(context);
    if (picked == null || !mounted) return;
    setState(() => _pendingKycFile = picked);
  }

  Future<void> _viewKyc(ProviderProfile profile) async {
    if (_viewingKyc) return;
    setState(() => _viewingKyc = true);
    try {
      final link = await MarketplaceScope.of(context).getProviderKycLink(profile.id);
      if (!mounted) return;
      await openSignedDocument(context, link, title: 'KYC Document');
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _viewingKyc = false);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _saving) return;
    setState(() => _saving = true);
    final c = MarketplaceScope.of(context);
    final kycFile = _pendingKycFile;
    try {
      await c.submitProviderProfile(
        providerType: _type,
        displayName: _displayName.text.trim(),
        ownerName: _ownerName.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        licenseNumber: _licenseNumber.text.trim(),
      );
      if (kycFile != null) {
        await c.uploadMyKyc(bytes: kycFile.bytes, fileName: kycFile.fileName);
        if (mounted) setState(() => _pendingKycFile = null);
      }
      try {
        await c.refreshStatus();
      } catch (_) {
        // Keep the saved profile visible even if status refresh fails.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kycFile != null
                ? 'Provider profile and KYC document submitted for verification.'
                : 'Provider profile submitted for verification.',
          ),
        ),
      );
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
    final profile = c.providerProfile;
    final hasUploadedKyc = profile?.hasKycDocument == true;
    final uploadedFileName = profile?.kycFileName;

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
            const SizedBox(height: 14),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'License / KYC Document',
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Supports JPG, PNG, WEBP, or PDF up to 10 MB.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    if (_pendingKycFile != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.description_outlined, size: 18, color: AppColors.emerald),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Selected: ${_pendingKycFile!.fileName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove selected file',
                            onPressed: _saving ? null : () => setState(() => _pendingKycFile = null),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ] else if (hasUploadedKyc) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.verified_outlined, size: 18, color: AppColors.emerald),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              uploadedFileName?.isNotEmpty == true
                                  ? uploadedFileName!
                                  : 'KYC document uploaded',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('onboarding-view-kyc-button'),
                            onPressed: _viewingKyc || profile == null ? null : () => _viewKyc(profile),
                            icon: _viewingKyc
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('View KYC'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('onboarding-upload-kyc-button'),
                      onPressed: _saving ? null : _pickKyc,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: Text(
                        _pendingKycFile != null || hasUploadedKyc
                            ? 'Replace License / KYC Document'
                            : 'Upload License / KYC Document (Image or PDF)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: Color(0xFF047857),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Privacy Guarantee: Your KYC document is stored privately and permanently deleted immediately after admin verification.',
                              style: TextStyle(
                                color: Color(0xFF065F46),
                                fontSize: 11.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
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
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(_saving ? 'Submitting...' : 'Submit for verification'),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}
