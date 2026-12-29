import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_theme.dart';
import '../core/provider_models.dart';
import '../services/api_service.dart';

typedef ProviderOverviewLoader = Future<ProviderOverview> Function();
typedef ProviderApplicationSubmitter = Future<ProviderOverview> Function(
  ProviderApplicationDraft draft,
  List<ProviderDocumentUpload> documents,
);
typedef ProviderDocumentPicker =
    Future<List<ProviderDocumentUpload>> Function();

class ProviderOnboardingScreen extends StatefulWidget {
  const ProviderOnboardingScreen({
    super.key,
    this.loadOverview,
    this.submitApplication,
    this.pickDocuments,
  });

  final ProviderOverviewLoader? loadOverview;
  final ProviderApplicationSubmitter? submitApplication;
  final ProviderDocumentPicker? pickDocuments;

  @override
  State<ProviderOnboardingScreen> createState() =>
      _ProviderOnboardingScreenState();
}

class _ProviderOnboardingScreenState extends State<ProviderOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _contactNameController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _registrationNumberController = TextEditingController();
  final _notesController = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  String? _submitError;
  String? _documentError;
  ProviderOverview? _overview;
  String _providerType = providerTypeOptions.first.value;
  final List<ProviderDocumentUpload> _documents = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _contactNameController.dispose();
    _businessNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _registrationNumberController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<ProviderOverview> _defaultLoad() async {
    final data = await ApiService.getProviderOverview();
    return ProviderOverview.fromJson(data);
  }

  Future<ProviderOverview> _defaultSubmit(
    ProviderApplicationDraft draft,
    List<ProviderDocumentUpload> documents,
  ) async {
    final data = await ApiService.submitProviderApplication(
      draft: draft,
      documents: documents,
    );
    return ProviderOverview.fromJson(data);
  }

  Future<List<ProviderDocumentUpload>> _defaultPickDocuments() async {
    final picker = ImagePicker();
    final images = await picker.pickMultiImage(imageQuality: 88);
    final result = <ProviderDocumentUpload>[];
    for (final image in images) {
      final Uint8List bytes = await image.readAsBytes();
      final String name = image.name.trim().isEmpty
          ? 'document.jpg'
          : image.name;
      result.add(ProviderDocumentUpload(name: name, bytes: bytes));
    }
    return result;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final overview = await (widget.loadOverview ?? _defaultLoad)();
      if (!mounted) return;
      _applyOverview(overview);
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is ApiException
            ? error.message
            : 'Unable to load your provider registration status.';
      });
    }
  }

  void _applyOverview(ProviderOverview overview) {
    _overview = overview;
    final application = overview.application;
    if (application != null) {
      _providerType =
          providerTypeOptions.any(
            (option) => option.value == application.providerType,
          )
          ? application.providerType
          : providerTypeOptions.first.value;
      _contactNameController.text = application.contactName;
      _businessNameController.text = application.businessName;
      _emailController.text = application.email.isNotEmpty
          ? application.email
          : overview.account.email;
      _phoneController.text = application.phone;
      _addressController.text = application.address;
      _registrationNumberController.text = application.registrationNumber;
      _notesController.text = application.notes;
    } else {
      _emailController.text = overview.account.email;
    }
  }

  Future<void> _pickDocuments() async {
    final remaining = 5 - _documents.length;
    if (remaining <= 0) {
      setState(() => _documentError = 'You can attach up to 5 documents.');
      return;
    }
    try {
      final picked = await (widget.pickDocuments ?? _defaultPickDocuments)();
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _documents.addAll(picked.take(remaining));
        _documentError = _documents.isEmpty
            ? 'Attach at least one verification document.'
            : null;
        if (picked.length > remaining) {
          _documentError =
              'Only 5 documents can be attached; extras were skipped.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open the document picker. Please try again.',
          ),
        ),
      );
    }
  }

  void _removeDocument(int index) {
    setState(() {
      _documents.removeAt(index);
      if (_documents.isEmpty) {
        _documentError = 'Attach at least one verification document.';
      }
    });
  }

  void _updateDocumentType(int index, String? value) {
    if (value == null) return;
    setState(() {
      _documents[index] = _documents[index].copyWith(documentType: value);
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_documents.isEmpty) {
      setState(
        () => _documentError = 'Attach at least one verification document.',
      );
    }
    if (!formValid || _documents.isEmpty) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final draft = ProviderApplicationDraft(
      providerType: _providerType,
      contactName: _contactNameController.text.trim(),
      businessName: _businessNameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      registrationNumber: _registrationNumberController.text.trim(),
      notes: _notesController.text.trim(),
    );
    try {
      final overview = await (widget.submitApplication ?? _defaultSubmit)(
        draft,
        List.unmodifiable(_documents),
      );
      if (!mounted) return;
      setState(() {
        _applyOverview(overview);
        _documents.clear();
        _documentError = null;
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Provider application submitted for review.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = error is ApiException
            ? error.message
            : 'Unable to submit the application. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Provider Registration',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return _CenteredMessage(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load registration status',
        message: _loadError!,
        action: FilledButton(
          key: const Key('provider-retry'),
          onPressed: _load,
          child: const Text('Try again'),
        ),
      );
    }

    final overview = _overview!;
    final application = overview.application;
    final status = application?.status ?? overview.account.providerStatus;
    if (overview.isApprovedProvider || status == 'approved') {
      return _StatusView(
        key: const Key('provider-status-approved'),
        icon: Icons.verified_rounded,
        color: AppColors.success,
        title: 'Your provider account is verified',
        message:
            '${providerTypeLabel(overview.account.providerType ?? application?.providerType)} access is active for ${overview.account.email}.',
        application: application,
      );
    }
    if (status == 'suspended') {
      return _StatusView(
        key: const Key('provider-status-suspended'),
        icon: Icons.block_rounded,
        color: AppColors.danger,
        title: 'Provider account suspended',
        message: 'This account is suspended. Contact MediTree support for assistance.',
        application: application,
      );
    }
    if (overview.isPending || status == 'pending') {
      return _StatusView(
        key: const Key('provider-status-pending'),
        icon: Icons.hourglass_top_rounded,
        color: AppColors.warning,
        title: 'Application under review',
        message: 'Our verification team is reviewing your documents. You will receive a notification once a decision is made.',
        application: application,
      );
    }
    return _buildApplicationForm(overview, application);
  }

  Widget _buildApplicationForm(
    ProviderOverview overview,
    ProviderApplication? application,
  ) {
    final rejected = application?.status == 'rejected';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Join MediTree as a verified provider',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Create a provider profile for patients. Your listing becomes visible only after our team verifies your documents.',
              style: TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
            if (rejected) ...[
              const SizedBox(height: 16),
              Container(
                key: const Key('provider-status-rejected'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.danger,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Previous application needs changes',
                            style: TextStyle(
                              color: AppColors.danger,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            application?.rejectionReason?.isNotEmpty == true
                                ? application!.rejectionReason!
                                : 'Please review your details and upload clearer documents.',
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 11.5,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            _SectionLabel(rejected ? 'Resubmit application' : 'Provider type'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('provider-type-dropdown'),
              initialValue: _providerType,
              isExpanded: true,
              decoration: _inputDecoration('Select provider type'),
              items: [
                for (final option in providerTypeOptions)
                  DropdownMenuItem(
                    value: option.value,
                    child: Text(option.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _providerType = value);
                      }
                    },
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Contact person',
              child: TextFormField(
                key: const Key('provider-contact-name'),
                controller: _contactNameController,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration('Full name of primary contact'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 2) {
                    return 'Contact name is required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Business or practice name',
              child: TextFormField(
                key: const Key('provider-business-name'),
                controller: _businessNameController,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration('Clinic, hospital, pharmacy name'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 2) {
                    return 'Business name is required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Email',
              child: TextFormField(
                key: const Key('provider-email'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration('provider@example.com'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  final valid = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$')
                      .hasMatch(text);
                  if (!valid) return 'Enter a valid email address';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Phone',
              child: TextFormField(
                key: const Key('provider-phone'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration('+91 98765 43210'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  final digits = text.replaceAll(RegExp(r'\D'), '');
                  final valid =
                      RegExp(r'^\+?[\d\s-]{7,20}$').hasMatch(text) &&
                      digits.length >= 7;
                  if (!valid) return 'Enter a valid phone number';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Registered address',
              child: TextFormField(
                key: const Key('provider-address'),
                controller: _addressController,
                minLines: 2,
                maxLines: 3,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration('Street, city, state'),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 5) return 'A valid address is required';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Registration / licence number',
              child: TextFormField(
                key: const Key('provider-registration-number'),
                controller: _registrationNumberController,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration(
                  'Medical council, trade licence, etc.',
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 3) {
                    return 'Registration or licence number is required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            _LabeledField(
              label: 'Additional notes (optional)',
              child: TextFormField(
                key: const Key('provider-notes'),
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                decoration: _inputDecoration('Services offered, timings, etc.'),
              ),
            ),
            const SizedBox(height: 22),
            const _SectionLabel('Verification documents'),
            const SizedBox(height: 4),
            Text(
              'Attach clear photos of your registration certificate, licence or identity proof (JPG, PNG or WebP, up to 10 MB each, maximum 5 files).',
              style: TextStyle(
                color: AppColors.mutedNavy.withValues(alpha: 0.9),
                fontSize: 11,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            for (var index = 0; index < _documents.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DocumentRow(
                  key: ValueKey(
                    'provider-doc-$index-${_documents[index].name}',
                  ),
                  document: _documents[index],
                  index: index,
                  enabled: !_submitting,
                  onTypeChanged: (value) => _updateDocumentType(index, value),
                  onRemove: () => _removeDocument(index),
                ),
              ),
            OutlinedButton.icon(
              key: const Key('provider-pick-documents'),
              onPressed: _submitting || _documents.length >= 5
                  ? null
                  : _pickDocuments,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(
                _documents.isEmpty
                    ? 'Attach documents'
                    : 'Add another document (${_documents.length}/5)',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.royal,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            if (_documentError != null) ...[
              const SizedBox(height: 6),
              Text(
                _documentError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_submitError != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _submitError!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('provider-submit'),
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.royal,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                _submitting
                    ? 'Submitting...'
                    : rejected
                    ? 'Submit updated application'
                    : 'Submit for verification',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (overview.account.email.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Submitted under ${overview.account.email}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.mutedNavy,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.application,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final ProviderApplication? application;

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final app = application;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.mutedNavy,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (app != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Application summary',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SummaryRow(
                    label: 'Provider type',
                    value: providerTypeLabel(app.providerType),
                  ),
                  _SummaryRow(label: 'Business', value: app.businessName),
                  _SummaryRow(label: 'Contact', value: app.contactName),
                  _SummaryRow(
                    label: 'Registration no.',
                    value: app.registrationNumber,
                  ),
                  _SummaryRow(
                    label: 'Status',
                    value: providerStatusLabel(app.status),
                  ),
                  if (_formatDate(app.submittedAt).isNotEmpty)
                    _SummaryRow(
                      label: 'Submitted',
                      value: _formatDate(app.submittedAt),
                    ),
                  _SummaryRow(
                    label: 'Documents',
                    value: '${app.documents.length} attached',
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.mutedNavy, size: 42),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 13,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    super.key,
    required this.document,
    required this.index,
    required this.enabled,
    required this.onTypeChanged,
    required this.onRemove,
  });

  final ProviderDocumentUpload document;
  final int index;
  final bool enabled;
  final ValueChanged<String?> onTypeChanged;
  final VoidCallback onRemove;

  String get _sizeLabel {
    final kb = document.bytes.length / 1024;
    if (kb >= 1024) return '${(kb / 1024).toStringAsFixed(1)} MB';
    return '${kb.toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.description_outlined,
            color: AppColors.royal,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  document.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _sizeLabel,
                  style: const TextStyle(
                    color: AppColors.mutedNavy,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: ValueKey('provider-doc-type-$index'),
                    value: document.documentType,
                    isDense: true,
                    isExpanded: true,
                    style: const TextStyle(
                      color: AppColors.royal,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    items: [
                      for (final entry in documentTypeOptions.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(
                            entry.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: enabled ? onTypeChanged : null,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('provider-doc-remove-$index'),
            onPressed: enabled ? onRemove : null,
            icon: const Icon(
              Icons.close_rounded,
              color: AppColors.mutedNavy,
              size: 18,
            ),
            tooltip: 'Remove document',
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(String hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      color: AppColors.subtle,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.royal, width: 1.4),
    ),
  );
}
