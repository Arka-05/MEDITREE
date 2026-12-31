import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadAdminUsers();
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
          const Text('Users', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (c.adminUsers.isEmpty && !_loading) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No users found.'))),
          for (final u in c.adminUsers)
            Card(child: ListTile(
              title: Text(u.name.isEmpty ? u.email : u.name),
              subtitle: Text('${u.email}${u.phone.isNotEmpty ? ' • ${u.phone}' : ''}\n${u.role}${u.providerType != null ? ' • ${u.providerType}' : ''}${u.providerStatus != null ? ' • ${u.providerStatus}' : ''}'),
              isThreeLine: true,
            )),
        ],
      ),
    );
  }
}
