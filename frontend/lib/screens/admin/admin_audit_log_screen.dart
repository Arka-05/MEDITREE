import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});
  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadAdminAuditLogs();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Audit Logs', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (c.auditLogs.isEmpty && !_loading) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No audit events yet.'))),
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
      ),
    );
  }
}
