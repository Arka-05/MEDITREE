import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../state/marketplace_controller.dart';

class AdminAuditLogScreen extends StatelessWidget {
  const AdminAuditLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Audit Logs', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        if (c.auditLogs.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No audit events yet.'))),
        for (final log in c.auditLogs)
          Card(
            child: ListTile(
              title: Text(log.action),
              subtitle: Text('${log.targetType}:${log.targetId} • ${log.actorUid}\n${log.details}'),
              isThreeLine: true,
              trailing: Text('${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
            ),
          ),
      ],
    );
  }
}
