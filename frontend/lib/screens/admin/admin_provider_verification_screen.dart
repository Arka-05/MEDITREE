import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../../widgets/document_helper.dart';

class AdminProviderVerificationScreen extends StatefulWidget {
  const AdminProviderVerificationScreen({super.key});
  @override
  State<AdminProviderVerificationScreen> createState() => _AdminProviderVerificationScreenState();
}

class _AdminProviderVerificationScreenState extends State<AdminProviderVerificationScreen> {
  String _status = 'pending';
  bool _loading = false;
  String? _loadingKycId;
  String? _purgingKycId;
  List<ProviderProfile> _items = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = MarketplaceScope.of(context);
      await repo.loadAdminProviders(status: _status);
      if (!mounted) return;
      setState(() => _items = repo.providers.where((p) => p.status.name == _status).toList());
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _viewKyc(ProviderProfile p) async {
    if (_loadingKycId != null) return;
    setState(() => _loadingKycId = p.id);
    try {
      final link = await MarketplaceScope.of(context).getProviderKycLink(p.id);
      if (!mounted) return;
      await openSignedDocument(
        context,
        link,
        title: 'KYC Document • ${p.displayName}',
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loadingKycId = null);
    }
  }

  Future<void> _approve(ProviderProfile p) async {
    try {
      await MarketplaceScope.of(context).approveProvider(p.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Provider approved.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _purgeKyc(ProviderProfile provider) async {
    if (_purgingKycId != null) return;
    setState(() => _purgingKycId = provider.id);
    try {
      await MarketplaceScope.of(context).purgeProviderKyc(provider.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('KYC document permanently purged.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _purgingKycId = null);
    }
  }

  Future<void> _reject(ProviderProfile provider) async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _RejectReasonDialog());
    if (reason == null || reason.trim().isEmpty) return;
    try {
      await MarketplaceScope.of(context).rejectProvider(provider.id, reason: reason.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Provider rejected.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Provider Verification', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final s in const ['pending', 'verified', 'rejected'])
              ChoiceChip(label: Text(s), selected: _status == s, onSelected: (_) { setState(() => _status = s); _load(); }),
          ]),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (_items.isEmpty && !_loading) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No providers found.'))),
          for (final p in _items)
            Builder(builder: (context) {
              final isKycPurged = p.kycStatus == 'verified_and_purged' ||
                  p.kycStatus == 'purged';
              final canViewKyc = !isKycPurged && p.hasKycDocument;
              final canPurgeKyc = !isKycPurged &&
                  p.hasKycDocument &&
                  (p.status == VerificationStatus.verified ||
                      p.status == VerificationStatus.rejected);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.displayName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: 4),
                    Text('${p.providerType.label} • ${p.ownerEmail}\n${p.phone}\n${p.address}', style: const TextStyle(color: AppColors.mutedNavy, height: 1.35)),
                    if (isKycPurged) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: Key('admin-kyc-purged-badge-${p.id}'),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_user_rounded, size: 15, color: Color(0xFF047857)),
                            SizedBox(width: 5),
                            Text(
                              'KYC Verified & Auto-Purged',
                              style: TextStyle(
                                color: Color(0xFF047857),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if ((p.kycFileName ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'KYC: ${p.kycFileName}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                    if ((p.rejectionReason ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Reason: ${p.rejectionReason}', style: const TextStyle(color: Colors.red)),
                    ],
                    if (canViewKyc || canPurgeKyc || _status == 'pending') ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (canViewKyc)
                          OutlinedButton.icon(
                            key: Key('admin-view-kyc-${p.id}'),
                            onPressed: _loadingKycId == p.id ? null : () => _viewKyc(p),
                            icon: _loadingKycId == p.id
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.description_outlined, size: 17),
                            label: const Text('View KYC Document'),
                          ),
                        if (canPurgeKyc)
                          OutlinedButton.icon(
                            key: Key('admin-purge-kyc-${p.id}'),
                            onPressed: _purgingKycId == p.id ? null : () => _purgeKyc(p),
                            icon: _purgingKycId == p.id
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.danger,
                                    ),
                                  )
                                : const Icon(Icons.delete_forever_rounded, size: 17),
                            label: const Text('Purge KYC Now'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                            ),
                          ),
                        if (_status == 'pending') ...[
                          FilledButton(onPressed: () => _approve(p), child: const Text('Approve')),
                          OutlinedButton(onPressed: () => _reject(p), child: const Text('Reject')),
                        ],
                      ]),
                    ],
                  ]),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();
  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject provider'),
      content: TextField(controller: _controller, decoration: const InputDecoration(labelText: 'Reason'), maxLines: 3),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Reject')),
      ],
    );
  }
}
