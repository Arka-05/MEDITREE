import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../state/marketplace_controller.dart';

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Users & Providers', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        Card(child: ListTile(title: const Text('Patient app users'), subtitle: Text('Managed via existing auth/profile flow. Current signed-in patient profile is available in app state.'))),
        const SizedBox(height: 8),
        for (final p in c.providers)
          Card(child: ListTile(title: Text(p.displayName), subtitle: Text('${p.ownerEmail} • ${p.providerType.label} • ${p.status.label}'))),
      ],
    );
  }
}
