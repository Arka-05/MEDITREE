import 'package:flutter/material.dart';

import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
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
        await MarketplaceScope.of(context).refreshForCurrentRole();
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
    final needsOnboarding = profile == null;
    final pendingOrRejected = profile != null && controller.verificationStatus != VerificationStatus.verified;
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final content = SafeArea(child: pages[_index]);
        if (wide) {
          return Scaffold(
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

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final p = c.providerProfile;
    final status = c.verificationStatus;
    final pending = status == VerificationStatus.pending;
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
