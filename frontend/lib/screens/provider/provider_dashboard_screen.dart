import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';
import 'provider_onboarding_screen.dart';

class ProviderDashboardScreen extends StatelessWidget {
  const ProviderDashboardScreen({super.key});

  void _openOnboarding(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Provider Onboarding')),
          body: const SafeArea(child: ProviderOnboardingScreen()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final profile = c.providerProfile;
    final isAdminWithoutProfile = c.isAdmin && profile == null;
    final verificationValue = isAdminWithoutProfile
        ? 'Admin preview'
        : c.verificationStatus.label;

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await c.loadProviderWorkspaceData();
        } catch (e) {
          if (!context.mounted) return;
          final msg = e is ApiException ? e.message : e.toString();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Provider Portal', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          Text(
            profile?.displayName ??
                (c.isAdmin
                    ? 'Viewing as Admin (no provider profile linked)'
                    : 'Set up your provider profile'),
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _MetricCard(label: 'Verification', value: verificationValue),
            _MetricCard(label: 'Listings', value: '${c.listings.length}'),
            _MetricCard(label: 'Orders', value: '${c.orders.length}'),
            _MetricCard(label: 'Type', value: c.providerType?.label ?? '-'),
          ]),
          const SizedBox(height: 20),
          if (isAdminWithoutProfile)
            Card(
              key: const Key('admin-provider-preview-banner'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.admin_panel_settings_rounded, size: 18, color: AppColors.purple),
                        SizedBox(width: 8),
                        Text(
                          'Admin Preview Mode',
                          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'No provider profile is linked to this admin account yet. You can still inspect and manage listings and orders directly.',
                      style: TextStyle(color: AppColors.mutedNavy, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('submit-test-provider-profile-button'),
                      onPressed: () => _openOnboarding(context),
                      icon: const Icon(Icons.storefront_outlined, size: 18),
                      label: const Text('Submit Test Provider Profile'),
                    ),
                  ],
                ),
              ),
            )
          else if (c.verificationStatus != VerificationStatus.verified)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  c.verificationStatus == VerificationStatus.pending
                      ? 'Your provider account is pending verification. You can submit/update your profile while waiting for admin approval.'
                      : 'Your provider account was rejected. Please update your profile and resubmit. Reason: ${profile?.rejectionReason ?? '-'}',
                  style: const TextStyle(color: AppColors.mutedNavy, height: 1.4),
                ),
              ),
            ),
          if (c.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(c.errorMessage!, style: const TextStyle(color: Colors.red)),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}
