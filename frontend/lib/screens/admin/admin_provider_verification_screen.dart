import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../state/marketplace_controller.dart';

class AdminProviderVerificationScreen extends StatelessWidget {
  const AdminProviderVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final pending = c.providers.where((p) => p.status == VerificationStatus.pending).toList();
    final others = c.providers.where((p) => p.status != VerificationStatus.pending).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Provider Verification', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 12),
        if (pending.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No pending providers.'))),
        for (final p in pending)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.displayName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text('${p.providerType.label} • ${p.ownerEmail}\n${p.phone}\n${p.address}', style: const TextStyle(color: AppColors.mutedNavy, height: 1.35)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton(onPressed: () => c.approveProvider(p.id), child: const Text('Approve')),
                  OutlinedButton(onPressed: () => _reject(context, p), child: const Text('Reject')),
                ]),
              ]),
            ),
          ),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('All providers', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
          const SizedBox(height: 8),
          for (final p in others)
            Card(child: ListTile(title: Text(p.displayName), subtitle: Text('${p.providerType.label} • ${p.status.label}${p.rejectionReason != null && p.rejectionReason!.isNotEmpty ? ' • ${p.rejectionReason}' : ''}'))),
        ]
      ],
    );
  }

  Future<void> _reject(BuildContext context, ProviderProfile provider) async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _RejectReasonDialog());
    if (reason == null || reason.trim().isEmpty) return;
    await MarketplaceScope.of(context).rejectProvider(provider.id, reason: reason.trim());
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();
  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject provider'),
      content: TextField(controller: _controller, decoration: const InputDecoration(labelText: 'Reason'), maxLines: 3),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Reject')),
      ],
    );
  }
}
