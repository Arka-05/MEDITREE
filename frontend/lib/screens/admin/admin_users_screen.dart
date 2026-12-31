import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  bool _loading = false;
  String? _busyUid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String _errorMessage(Object e) =>
      e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _currentUserUid(MarketplaceController controller) {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) return uid;
    } catch (_) {
      // Firebase may not be initialized in isolated widget tests.
    }
    final meUid = controller.me?.uid;
    return (meUid != null && meUid.isNotEmpty) ? meUid : null;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadAdminUsers();
    } catch (e) {
      _showSnack(_errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _banUser(AdminUserRecord user) async {
    if (_busyUid != null) return;
    final label = user.name.isEmpty ? user.email : user.name;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _BanReasonDialog(userLabel: label),
    );
    if (reason == null || !mounted) return;

    setState(() => _busyUid = user.uid);
    try {
      await MarketplaceScope.of(context).banAdminUser(
        user.uid,
        reason: reason,
      );
      if (!mounted) return;
      _showSnack('User banned.');
      await _load();
    } catch (e) {
      _showSnack(_errorMessage(e));
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  Future<void> _unbanUser(AdminUserRecord user) async {
    if (_busyUid != null) return;
    setState(() => _busyUid = user.uid);
    try {
      await MarketplaceScope.of(context).unbanAdminUser(user.uid);
      if (!mounted) return;
      _showSnack('User unbanned.');
      await _load();
    } catch (e) {
      _showSnack(_errorMessage(e));
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  Future<void> _deleteUser(AdminUserRecord user) async {
    if (_busyUid != null) return;
    final label = user.name.isEmpty ? user.email : user.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete User'),
        content: Text(
          'Permanently delete "$label"?\n\n'
          'This action cannot be undone and will remove their Firebase login, '
          'profile, and listings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyUid = user.uid);
    try {
      await MarketplaceScope.of(context).deleteAdminUser(user.uid);
      if (!mounted) return;
      _showSnack('User deleted.');
      await _load();
    } catch (e) {
      _showSnack(_errorMessage(e));
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final currentUid = _currentUserUid(c);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Users',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (c.adminUsers.isEmpty && !_loading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No users found.'),
              ),
            ),
          for (final u in c.adminUsers)
            _buildUserCard(
              user: u,
              isSelf: currentUid != null && u.uid == currentUid,
              isBusy: _busyUid == u.uid,
            ),
        ],
      ),
    );
  }

  Widget _buildUserCard({
    required AdminUserRecord user,
    required bool isSelf,
    required bool isBusy,
  }) {
    final displayName = user.name.isEmpty ? user.email : user.name;
    final metaLine =
        '${user.role}${user.providerType != null ? ' • ${user.providerType}' : ''}${user.providerStatus != null ? ' • ${user.providerStatus}' : ''}';
    final hasBanReason =
        user.disabled && (user.banReason?.trim().isNotEmpty ?? false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.ink,
                        ),
                      ),
                      if (user.disabled)
                        Container(
                          key: Key('admin-user-banned-${user.uid}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'BANNED',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${user.email}${user.phone.isNotEmpty ? ' • ${user.phone}' : ''}',
                    style: const TextStyle(
                      color: AppColors.mutedNavy,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    metaLine,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12.5,
                    ),
                  ),
                  if (hasBanReason) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Reason: ${user.banReason}',
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!isSelf)
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                PopupMenuButton<String>(
                  key: Key('admin-user-menu-${user.uid}'),
                  tooltip: 'User actions',
                  onSelected: (action) {
                    if (action == 'ban') {
                      _banUser(user);
                    } else if (action == 'unban') {
                      _unbanUser(user);
                    } else if (action == 'delete') {
                      _deleteUser(user);
                    }
                  },
                  itemBuilder: (_) => [
                    if (!user.disabled)
                      const PopupMenuItem<String>(
                        value: 'ban',
                        child: Row(
                          children: [
                            Icon(
                              Icons.block_rounded,
                              size: 18,
                              color: AppColors.orange,
                            ),
                            SizedBox(width: 10),
                            Text('Ban User'),
                          ],
                        ),
                      )
                    else
                      const PopupMenuItem<String>(
                        value: 'unban',
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: AppColors.success,
                            ),
                            SizedBox(width: 10),
                            Text('Unban User'),
                          ],
                        ),
                      ),
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.danger,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete User',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

class _BanReasonDialog extends StatefulWidget {
  const _BanReasonDialog({required this.userLabel});
  final String userLabel;

  @override
  State<_BanReasonDialog> createState() => _BanReasonDialogState();
}

class _BanReasonDialogState extends State<_BanReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ban User'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Suspend "${widget.userLabel}" from accessing MediTree?'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              hintText: 'Enter reason for suspension',
            ),
            maxLines: 3,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Ban'),
        ),
      ],
    );
  }
}
