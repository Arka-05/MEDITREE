import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../../widgets/document_helper.dart';
import '../../widgets/workspace_switcher.dart';
import 'provider_dashboard_screen.dart';
import 'provider_listings_screen.dart';
import 'provider_onboarding_screen.dart';
import 'provider_orders_screen.dart';
import 'provider_profile_screen.dart';

class ProviderPortalShell extends StatefulWidget {
  const ProviderPortalShell({super.key});

  @override
  State<ProviderPortalShell> createState() => _ProviderPortalShellState();
}

class _ProviderPortalShellState extends State<ProviderPortalShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await MarketplaceScope.of(context).loadProviderWorkspaceData();
      } catch (e) {
        if (!mounted) return;
        final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = MarketplaceScope.of(context);
    final profile = controller.providerProfile;
    final isAdmin = controller.isAdmin;
    // Admins can always inspect listings & orders even without a provider profile.
    final needsOnboarding = !isAdmin && profile == null;
    final pendingOrRejected =
        !isAdmin && profile != null && controller.verificationStatus != VerificationStatus.verified;
    final pages = <Widget>[
      const ProviderDashboardScreen(),
      needsOnboarding
          ? const ProviderOnboardingScreen()
          : (pendingOrRejected ? const ProviderStatusScreen() : const ProviderListingsScreen()),
      needsOnboarding || pendingOrRejected ? const ProviderStatusScreen() : const ProviderOrdersScreen(),
      const ProviderProfileScreen(),
    ];
    final items = const [
      (icon: Icons.dashboard_rounded, label: 'Dashboard'),
      (icon: Icons.medical_services_outlined, label: 'Services'),
      (icon: Icons.receipt_long_outlined, label: 'Orders'),
      (icon: Icons.person_outline_rounded, label: 'Profile'),
    ];

    final appBar = AppBar(
      backgroundColor: Colors.white.withValues(alpha: 0.92),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      title: const Text(
        'Provider Portal',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      actions: const [
        Center(child: WorkspaceSwitcherButton()),
        SizedBox(width: 12),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final content = SafeArea(top: false, child: pages[_index]);
        if (wide) {
          return Scaffold(
            appBar: appBar,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final item in items)
                      NavigationRailDestination(icon: Icon(item.icon), label: Text(item.label)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
          );
        }
        return Scaffold(
          appBar: appBar,
          body: content,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final item in items)
                NavigationDestination(icon: Icon(item.icon), label: item.label),
            ],
          ),
        );
      },
    );
  }
}

class ProviderStatusScreen extends StatefulWidget {
  const ProviderStatusScreen({super.key});
  @override
  State<ProviderStatusScreen> createState() => _ProviderStatusScreenState();
}

class _ProviderStatusScreenState extends State<ProviderStatusScreen> {
  bool _refreshing = false;
  bool _uploadingKyc = false;
  bool _viewingKyc = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final c = MarketplaceScope.of(context);
    try {
      await c.refreshStatus();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Status refreshed.')));
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _uploadKyc() async {
    if (_uploadingKyc) return;
    final picked = await pickDocumentFile(context);
    if (picked == null || !mounted) return;
    setState(() => _uploadingKyc = true);
    try {
      await MarketplaceScope.of(context).uploadMyKyc(
        bytes: picked.bytes,
        fileName: picked.fileName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('KYC document uploaded.')),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _uploadingKyc = false);
    }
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

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final p = c.providerProfile;
    final status = c.verificationStatus;
    final pending = status == VerificationStatus.pending;
    final hasKyc = p?.hasKycDocument == true;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(pending ? 'Verification pending' : 'Verification ${status.label.toLowerCase()}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              pending
                  ? 'Your provider account is pending admin verification. You can refresh status after approval.'
                  : 'Your provider application was rejected.${(p?.rejectionReason ?? '').isNotEmpty ? '\n\nReason: ${p!.rejectionReason}' : ''}\n\nUpdate your profile and resubmit.',
            ),
          ),
        ),
        if (p != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('License / KYC Document', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    hasKyc
                        ? (p.kycFileName?.isNotEmpty == true ? p.kycFileName! : 'KYC document uploaded')
                        : 'No KYC document uploaded yet.',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _uploadingKyc ? null : _uploadKyc,
                        icon: _uploadingKyc
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          _uploadingKyc
                              ? 'Uploading...'
                              : (hasKyc
                                  ? 'Replace KYC Document'
                                  : 'Upload License / KYC Document (Image or PDF)'),
                        ),
                      ),
                      if (hasKyc)
                        TextButton.icon(
                          onPressed: _viewingKyc ? null : () => _viewKyc(p),
                          icon: _viewingKyc
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('View KYC'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _refreshing ? null : _refresh,
          icon: _refreshing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh_rounded),
          label: Text(_refreshing ? 'Refreshing...' : 'Refresh Status'),
        ),
        if (!pending) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: SafeArea(child: ProviderOnboardingScreen())))),
            child: const Text('Edit / Resubmit Profile'),
          ),
        ],
      ],
    );
  }
}
