import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import 'admin_audit_log_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_operations_screen.dart';
import 'admin_provider_verification_screen.dart';
import 'admin_users_screen.dart';

class AdminPanelShell extends StatefulWidget {
  const AdminPanelShell({super.key});
  @override
  State<AdminPanelShell> createState() => _AdminPanelShellState();
}

class _AdminPanelShellState extends State<AdminPanelShell> {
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
    final pages = const <Widget>[
      AdminDashboardScreen(),
      AdminProviderVerificationScreen(),
      AdminUsersScreen(),
      AdminOperationsScreen(),
      AdminAuditLogScreen(),
    ];
    final items = const [
      (icon: Icons.dashboard_outlined, label: 'Overview'),
      (icon: Icons.verified_user_outlined, label: 'Verify'),
      (icon: Icons.people_outline, label: 'Users'),
      (icon: Icons.monitor_heart_outlined, label: 'Ops'),
      (icon: Icons.history_rounded, label: 'Audit'),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 980;
      final content = SafeArea(child: pages[_index]);
      if (wide) {
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              destinations: [for (final item in items) NavigationRailDestination(icon: Icon(item.icon), label: Text(item.label))],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ]),
        );
      }
      return Scaffold(
        body: content,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [for (final item in items) NavigationDestination(icon: Icon(item.icon), label: item.label)],
        ),
      );
    });
  }
}
