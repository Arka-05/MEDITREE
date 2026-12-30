import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../state/marketplace_controller.dart';

class ProviderListingsScreen extends StatelessWidget {
  const ProviderListingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final profile = c.providerProfile;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(children: [
          const Expanded(child: Text('My Listings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink))),
          FilledButton.icon(onPressed: profile == null ? null : () => _openEditor(context, profile), icon: const Icon(Icons.add), label: const Text('Add')),
        ]),
        const SizedBox(height: 12),
        if (c.listings.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No listings yet.'))),
        for (final item in c.listings)
          Card(
            child: ListTile(
              title: Text(item.title),
              subtitle: Text('${item.description}\n${item.price} • ${item.active ? "Active" : "Inactive"}'),
              isThreeLine: true,
              trailing: Wrap(spacing: 4, children: [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: profile == null ? null : () => _openEditor(context, profile, existing: item)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => c.deleteListing(item.id)),
              ]),
            ),
          ),
      ],
    );
  }

  Future<void> _openEditor(BuildContext context, ProviderProfile profile, {ServiceListing? existing}) async {
    await showDialog<void>(context: context, builder: (_) => _ListingEditorDialog(profile: profile, existing: existing));
  }
}

class _ListingEditorDialog extends StatefulWidget {
  const _ListingEditorDialog({required this.profile, this.existing});
  final ProviderProfile profile;
  final ServiceListing? existing;
  @override
  State<_ListingEditorDialog> createState() => _ListingEditorDialogState();
}

class _ListingEditorDialogState extends State<_ListingEditorDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _desc = TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _price = TextEditingController(text: widget.existing?.price ?? '');
  bool _active = true;

  @override
  void initState() {
    super.initState();
    _active = widget.existing?.active ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add listing' : 'Edit listing'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: _desc, decoration: const InputDecoration(labelText: 'Description')),
          TextField(controller: _price, decoration: const InputDecoration(labelText: 'Price')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          final listing = ServiceListing(
            id: widget.existing?.id ?? 'listing_${DateTime.now().millisecondsSinceEpoch}',
            providerId: widget.profile.id,
            providerType: widget.profile.providerType,
            title: _title.text.trim(),
            description: _desc.text.trim(),
            price: _price.text.trim(),
            active: _active,
          );
          await c.saveListing(listing);
          if (!context.mounted) return;
          Navigator.pop(context);
        }, child: const Text('Save')),
      ],
    );
  }
}
