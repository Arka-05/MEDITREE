import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/auth_preferences.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import '../login_screen.dart';

class ProviderProfileScreen extends StatefulWidget {
  const ProviderProfileScreen({super.key});
  @override
  State<ProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ProviderProfileScreen> {
  bool _signingOut = false;
  bool _refreshing = false;

  Future<void> _logout() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    final marketplace = MarketplaceScope.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    try {
      await marketplace.clearSession();
      await AuthPreferences.clearSession();
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      navigator.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _refreshStatus() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await MarketplaceScope.of(context).refreshStatus();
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
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Provider Profile', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        Card(child: ListTile(title: const Text('Name'), subtitle: Text(p?.displayName ?? '-'))),
        Card(child: ListTile(title: const Text('Owner'), subtitle: Text(p?.ownerName ?? '-'))),
        Card(child: ListTile(title: const Text('Type'), subtitle: Text(c.providerType?.label ?? '-'))),
        Card(child: ListTile(title: const Text('Verification'), subtitle: Text(c.verificationStatus.label))),
        Card(child: ListTile(title: const Text('Phone'), subtitle: Text(p?.phone ?? '-'))),
        Card(child: ListTile(title: const Text('Address'), subtitle: Text(p?.address ?? '-'))),
        Card(child: ListTile(title: const Text('License'), subtitle: Text((p?.licenseNumber ?? '').isEmpty ? '-' : p!.licenseNumber))),
        if ((p?.rejectionReason ?? '').isNotEmpty)
          Card(child: ListTile(title: const Text('Rejection reason'), subtitle: Text(p!.rejectionReason!))),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _refreshing ? null : _refreshStatus,
          icon: _refreshing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh_rounded),
          label: Text(_refreshing ? 'Refreshing...' : 'Refresh Status'),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _signingOut ? null : _logout,
          icon: const Icon(Icons.logout_rounded),
          label: Text(_signingOut ? 'Signing out...' : 'Logout'),
        ),
      ],
    );
  }
}
