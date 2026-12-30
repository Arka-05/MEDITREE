import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MarketplaceScope.of(context).refreshForCurrentRole();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = MarketplaceScope.of(context);
    final profile = controller.providerProfile;
    final needsOnboarding = profile == null || controller.verificationStatus != VerificationStatus.verified;
    final pages = <Widget>[
      const ProviderDashboardScreen(),
      needsOnboarding ? const ProviderOnboardingScreen() : const ProviderListingsScreen(),
      const ProviderOrdersScreen(),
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
