import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/marketplace_models.dart';
import '../../services/api_service.dart';
import '../../state/marketplace_controller.dart';

class ProviderListingsScreen extends StatefulWidget {
  const ProviderListingsScreen({super.key});
  @override
  State<ProviderListingsScreen> createState() => _ProviderListingsScreenState();
}

class _ProviderListingsScreenState extends State<ProviderListingsScreen> {
  bool _loading = false;

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      await MarketplaceScope.of(context).loadProviderWorkspaceData();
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
    final profile = c.providerProfile;
    final canManage = profile != null || c.isAdmin;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(children: [
            const Expanded(child: Text('My Listings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink))),
            FilledButton.icon(onPressed: canManage ? () => _openEditor(context, profile) : null, icon: const Icon(Icons.add), label: const Text('Add')),
          ]),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (c.listings.isEmpty && !_loading)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No listings yet.'))),
          for (final item in c.listings)
            Card(
              child: ListTile(
                title: Text(item.title),
                subtitle: Text('${item.description}\n${item.price} • ${item.active ? "Active" : "Inactive"}'),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: canManage ? () => _openEditor(context, profile, existing: item) : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, ProviderProfile? profile, {ServiceListing? existing}) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _ListingEditorDialog(profile: profile, existing: existing));
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(existing == null ? 'Listing created.' : 'Listing updated.')));
    }
  }
}

class _ListingEditorDialog extends StatefulWidget {
  const _ListingEditorDialog({this.profile, this.existing});
  final ProviderProfile? profile;
  final ServiceListing? existing;
  @override
  State<_ListingEditorDialog> createState() => _ListingEditorDialogState();
}

class _ListingEditorDialogState extends State<_ListingEditorDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _desc = TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _price = TextEditingController(text: widget.existing?.price ?? '');
  late final TextEditingController _stationAddress = TextEditingController(
    text: (widget.existing?.metadata['stationAddress'] ?? widget.existing?.metadata['address'] ?? '').toString(),
  );
  late final TextEditingController _contactPhone = TextEditingController(
    text: (widget.existing?.metadata['phone'] ?? '').toString(),
  );
  late final TextEditingController _vehicle = TextEditingController(
    text: (widget.existing?.metadata['vehicle'] ?? widget.existing?.metadata['vehicleNumber'] ?? '').toString(),
  );
  late final TextEditingController _stationLat = TextEditingController(
    text: (widget.existing?.metadata['stationLat'] ?? widget.existing?.metadata['lat'] ?? '').toString(),
  );
  late final TextEditingController _stationLng = TextEditingController(
    text: (widget.existing?.metadata['stationLng'] ?? widget.existing?.metadata['lng'] ?? '').toString(),
  );
  late ProviderType _selectedType = widget.existing?.providerType ?? widget.profile?.providerType ?? ProviderType.doctor;
  bool _active = true;
  bool _saving = false;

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
    _stationAddress.dispose();
    _contactPhone.dispose();
    _vehicle.dispose();
    _stationLat.dispose();
    _stationLng.dispose();
    super.dispose();
  }

  Map<String, dynamic> _metadata() {
    final base = Map<String, dynamic>.from(widget.existing?.metadata ?? const {});
    if (_selectedType != ProviderType.ambulanceOwner) return base;
    void put(String key, String value) {
      final v = value.trim();
      if (v.isEmpty) {
        base.remove(key);
      } else {
        base[key] = v;
      }
    }
    put('stationAddress', _stationAddress.text);
    put('phone', _contactPhone.text);
    put('vehicle', _vehicle.text);
    final lat = double.tryParse(_stationLat.text.trim());
    final lng = double.tryParse(_stationLng.text.trim());
    if (lat != null && lng != null) {
      base['stationLat'] = lat;
      base['stationLng'] = lng;
    } else {
      base.remove('stationLat');
      base.remove('stationLng');
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final c = MarketplaceScope.of(context);
    final showTypeSelector = widget.existing == null && widget.profile == null;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add listing' : 'Edit listing'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (showTypeSelector)
            DropdownButtonFormField<ProviderType>(
              value: _selectedType,
              decoration: const InputDecoration(labelText: 'Provider type'),
              items: [
                for (final t in ProviderType.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (v) => setState(() => _selectedType = v ?? _selectedType),
            ),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: _desc, decoration: const InputDecoration(labelText: 'Description')),
          TextField(controller: _price, decoration: const InputDecoration(labelText: 'Price')),
          if (_selectedType == ProviderType.ambulanceOwner) ...[
            const SizedBox(height: 8),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Ambulance station details (for real route)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            ),
            TextField(controller: _stationAddress, decoration: const InputDecoration(labelText: 'Station address (origin)')),
            TextField(controller: _contactPhone, decoration: const InputDecoration(labelText: 'Provider phone')),
            TextField(controller: _vehicle, decoration: const InputDecoration(labelText: 'Vehicle / registration')),
            TextField(controller: _stationLat, decoration: const InputDecoration(labelText: 'Station latitude (optional)'), keyboardType: TextInputType.number),
            TextField(controller: _stationLng, decoration: const InputDecoration(labelText: 'Station longitude (optional)'), keyboardType: TextInputType.number),
          ],
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : () async {
          setState(() => _saving = true);
          try {
            if (widget.existing == null) {
              await c.createListing(
                providerType: widget.profile?.providerType ?? _selectedType,
                title: _title.text.trim(),
                description: _desc.text.trim(),
                price: _price.text.trim(),
                active: _active,
                metadata: _metadata(),
              );
            } else {
              await c.patchListing(widget.existing!.id, {
                'title': _title.text.trim(),
                'description': _desc.text.trim(),
                'price': _price.text.trim(),
                'active': _active,
                'metadata': _metadata(),
              });
            }
            if (!context.mounted) return;
            Navigator.pop(context, true);
          } catch (e) {
            if (!context.mounted) return;
            final msg = e is ApiException ? e.message : e.toString().replaceFirst('Exception: ', '');
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
          } finally {
            if (mounted) setState(() => _saving = false);
          }
        }, child: Text(_saving ? 'Saving...' : 'Save')),
      ],
    );
  }
}
