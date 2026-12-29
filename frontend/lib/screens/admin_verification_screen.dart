import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/provider_models.dart';
import '../services/admin_service.dart';
import '../services/api_service.dart';

class AdminVerificationScreen extends StatefulWidget {
  const AdminVerificationScreen({super.key, this.service});

  final AdminService? service;

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  static const _filters = <(String, String)>[
    ('pending', 'Pending'),
    ('approved', 'Approved'),
    ('rejected', 'Rejected'),
    ('suspended', 'Suspended'),
    ('', 'All'),
  ];

  late final AdminService _service = widget.service ?? const ApiAdminService();

  bool _checkingAccess = true;
  bool _authorized = false;
  String? _accessError;

  String _selectedStatus = 'pending';
  bool _loadingApplications = false;
  String? _listError;
  List<ProviderApplication> _applications = [];

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  Future<void> _checkAccess() async {
    setState(() {
      _checkingAccess = true;
      _accessError = null;
    });
    try {
      final account = await _service.getAccount();
      if (!mounted) return;
      if (account.role != 'admin') {
        setState(() {
          _checkingAccess = false;
          _authorized = false;
        });
        return;
      }
      setState(() {
        _checkingAccess = false;
        _authorized = true;
      });
      await _loadApplications();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checkingAccess = false;
        _accessError = error is ApiException
            ? error.message
            : 'Unable to verify administrator access.';
      });
    }
  }

  Future<void> _loadApplications() async {
    final status = _selectedStatus;
    setState(() {
      _loadingApplications = true;
      _listError = null;
    });
    try {
      final items = await _service.listApplications(
        status: status.isEmpty ? null : status,
      );
      if (!mounted || status != _selectedStatus) return;
      setState(() {
        _applications = items;
        _loadingApplications = false;
      });
    } catch (error) {
      if (!mounted || status != _selectedStatus) return;
      setState(() {
        _loadingApplications = false;
        _listError = error is ApiException
            ? error.message
            : 'Unable to load provider applications.';
      });
    }
  }

  void _selectStatus(String status) {
    if (_selectedStatus == status && _listError == null) return;
    setState(() => _selectedStatus = status);
    _loadApplications();
  }

  void _openDetails(ProviderApplication application) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ApplicationDetailSheet(
        service: _service,
        application: application,
        onUpdated: _handleUpdated,
      ),
    );
  }

  void _handleUpdated(ProviderApplication updated) {
    if (!mounted) return;
    setState(() {
      final index = _applications.indexWhere((item) => item.uid == updated.uid);
      final matchesFilter =
          _selectedStatus.isEmpty || updated.status == _selectedStatus;
      if (!matchesFilter) {
        if (index != -1) _applications.removeAt(index);
      } else if (index != -1) {
        _applications[index] = updated;
      } else {
        _applications.insert(0, updated);
      }
    });
    final message = switch (updated.status) {
      'approved' => 'Provider approved and notified.',
      'rejected' => 'Application rejected and applicant notified.',
      'suspended' => 'Account suspended and sessions revoked.',
      _ => 'Application updated.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
          'Admin Verification',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          if (_authorized)
            IconButton(
              key: const Key('admin-refresh'),
              onPressed: _loadingApplications ? null : _loadApplications,
              tooltip: 'Refresh applications',
              icon: const Icon(Icons.refresh_rounded, color: AppColors.ink),
            ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_checkingAccess) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_accessError != null) {
      return _MessageView(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to verify access',
        message: _accessError!,
        action: FilledButton(
          key: const Key('admin-retry'),
          onPressed: _checkAccess,
          child: const Text('Try again'),
        ),
      );
    }
    if (!_authorized) {
      return const _MessageView(
        key: Key('admin-access-denied'),
        icon: Icons.admin_panel_settings_outlined,
        title: 'Administrator access required',
        message: 'This area is restricted to MediTree administrators. Sign in with an admin account to review provider applications.',
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 54,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                for (var index = 0; index < _filters.length; index++) ...[
                  if (index != 0) const SizedBox(width: 8),
                  Builder(
                    builder: (context) {
                      final (value, label) = _filters[index];
                      final selected = _selectedStatus == value;
                      return ChoiceChip(
                        key: Key(
                          'admin-filter-${value.isEmpty ? 'all' : value}',
                        ),
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) => _selectStatus(value),
                        showCheckmark: false,
                        selectedColor: AppColors.royal,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected ? AppColors.royal : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppColors.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(child: _buildApplications()),
      ],
    );
  }

  Widget _buildApplications() {
    if (_loadingApplications && _applications.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_listError != null) {
      return _MessageView(
        icon: Icons.error_outline_rounded,
        title: 'Could not load applications',
        message: _listError!,
        action: FilledButton(
          key: const Key('admin-list-retry'),
          onPressed: _loadApplications,
          child: const Text('Try again'),
        ),
      );
    }
    if (_applications.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadApplications,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 60),
            Icon(Icons.inbox_outlined, size: 48, color: AppColors.mutedNavy),
            SizedBox(height: 12),
            Text(
              'No applications in this view',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Provider registrations appear here as soon as they are submitted.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadApplications,
      child: ListView.separated(
        key: const Key('admin-applications-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        itemCount: _applications.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final application = _applications[index];
          return _ApplicationCard(
            key: Key('admin-application-${application.uid}'),
            application: application,
            onTap: () => _openDetails(application),
          );
        },
      ),
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    super.key,
    required this.application,
    required this.onTap,
  });

  final ProviderApplication application;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(application.status);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.royal.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    providerTypeIcon(application.providerType),
                    color: AppColors.royal,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        application.businessName.isEmpty
                            ? 'Unnamed provider'
                            : application.businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${providerTypeLabel(application.providerType)} · ${application.contactName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedNavy,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Flexible(
                            child: _StatusBadge(status: application.status),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.attach_file_rounded,
                            size: 12,
                            color: AppColors.mutedNavy,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${application.documents.length}',
                            style: const TextStyle(
                              color: AppColors.mutedNavy,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              formatAdminDate(application.submittedAt),
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.subtle,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: color.withValues(alpha: 0.7),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApplicationDetailSheet extends StatefulWidget {
  const _ApplicationDetailSheet({
    required this.service,
    required this.application,
    required this.onUpdated,
  });

  final AdminService service;
  final ProviderApplication application;
  final ValueChanged<ProviderApplication> onUpdated;

  @override
  State<_ApplicationDetailSheet> createState() =>
      _ApplicationDetailSheetState();
}

class _ApplicationDetailSheetState extends State<_ApplicationDetailSheet> {
  late ProviderApplication _application = widget.application;
  bool _busy = false;
  String? _error;

  Future<void> _approve() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Approve provider?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'This grants provider access to ${_application.businessName} and makes their verified profile visible to patients.',
          style: const TextStyle(fontSize: 12.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('admin-confirm-approve'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.service.approve(_application.uid);
      if (!mounted) return;
      setState(() {
        _application = updated;
        _busy = false;
      });
      widget.onUpdated(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to approve this application.';
      });
    }
  }

  Future<void> _reject() async {
    if (_busy) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ReasonDialog(
        title: 'Reject application',
        description: 'Explain what needs to change. The applicant will see this reason and can resubmit.',
        actionLabel: 'Reject application',
        fieldKey: const Key('admin-reject-reason'),
        confirmKey: const Key('admin-reject-reason-confirm'),
      ),
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.service.reject(_application.uid, reason);
      if (!mounted) return;
      setState(() {
        _application = updated;
        _busy = false;
      });
      widget.onUpdated(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to reject this application.';
      });
    }
  }

  Future<void> _suspend() async {
    if (_busy) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ReasonDialog(
        title: 'Suspend account',
        description: 'This disables the account and revokes active sessions. Use only for verified policy or safety violations.',
        actionLabel: 'Suspend account',
        fieldKey: const Key('admin-suspend-reason'),
        confirmKey: const Key('admin-suspend-reason-confirm'),
      ),
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.suspendUser(_application.uid, reason);
      if (!mounted) return;
      final updated = _application.copyWith(status: 'suspended');
      setState(() {
        _application = updated;
        _busy = false;
      });
      widget.onUpdated(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ApiException
            ? error.message
            : 'Unable to suspend this account.';
      });
    }
  }

  void _previewDocument(ProviderApplicationDocument document) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 540,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.82,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        document.originalName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('admin-document-close'),
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close document',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: FutureBuilder<AdminDocument>(
                    future: widget.service.downloadDocument(
                      _application.uid,
                      document.id,
                    ),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.all(36),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        final error = snapshot.error;
                        return Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            error is ApiException
                                ? error.message
                                : 'Unable to download this document.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }
                      final file = snapshot.data!;
                      if (file.isImage) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: InteractiveViewer(
                            child: Image.memory(
                              file.bytes,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'This image could not be displayed.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.danger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 46,
                              color: AppColors.danger,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Preview not available in the app',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'The private file (${file.contentType}) was fetched securely. PDF documents need an external viewer and are not displayed inline.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.mutedNavy,
                                fontSize: 11,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = _application;
    final canReview = app.status == 'pending';
    final canSuspend = app.status != 'suspended';
    return Container(
      key: const Key('admin-detail-sheet'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.royal.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        providerTypeIcon(app.providerType),
                        color: AppColors.royal,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.businessName.isEmpty
                                ? 'Unnamed provider'
                                : app.businessName,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${providerTypeLabel(app.providerType)} · ${app.contactName}',
                            style: const TextStyle(
                              color: AppColors.mutedNavy,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _StatusBadge(status: app.status),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (app.rejectionReason != null &&
                          app.rejectionReason!.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Rejection reason: ${app.rejectionReason}',
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      _DetailRow(label: 'Email', value: app.email),
                      _DetailRow(label: 'Phone', value: app.phone),
                      _DetailRow(label: 'Address', value: app.address),
                      _DetailRow(
                        label: 'Registration no.',
                        value: app.registrationNumber,
                      ),
                      _DetailRow(
                        label: 'Submitted',
                        value: formatAdminDate(app.submittedAt),
                      ),
                      if (app.notes.isNotEmpty)
                        _DetailRow(label: 'Notes', value: app.notes),
                      const SizedBox(height: 8),
                      const Text(
                        'Verification documents',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (app.documents.isEmpty)
                        const Text(
                          'No documents attached.',
                          style: TextStyle(
                            color: AppColors.mutedNavy,
                            fontSize: 11.5,
                          ),
                        )
                      else
                        for (final document in app.documents)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.aquaMist,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    document.isPdf
                                        ? Icons.picture_as_pdf_rounded
                                        : Icons.description_outlined,
                                    color: AppColors.royal,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          document.originalName,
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
                                          '${documentTypeLabel(document.documentType)} · ${formatFileSize(document.size)}',
                                          style: const TextStyle(
                                            color: AppColors.mutedNavy,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    key: Key('admin-document-${document.id}'),
                                    onPressed: () => _previewDocument(document),
                                    child: const Text(
                                      'View',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      if (canReview || canSuspend) const SizedBox(height: 18),
                      if (canReview)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const Key('admin-reject'),
                                onPressed: _busy ? null : _reject,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: const BorderSide(
                                    color: AppColors.danger,
                                  ),
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'Reject',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                key: const Key('admin-approve'),
                                onPressed: _busy ? null : _approve,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.success,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  _busy ? 'Working...' : 'Approve',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (canSuspend) ...[
                        if (canReview) const SizedBox(height: 10),
                        TextButton.icon(
                          key: const Key('admin-suspend'),
                          onPressed: _busy ? null : _suspend,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          icon: const Icon(Icons.block_rounded, size: 18),
                          label: const Text(
                            'Suspend account',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.fieldKey,
    required this.confirmKey,
  });

  final String title;
  final String description;
  final String actionLabel;
  final Key fieldKey;
  final Key confirmKey;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final reason = _controller.text.trim();
    if (reason.length < 5) {
      setState(() => _error = 'Please enter at least 5 characters.');
      return;
    }
    Navigator.pop(context, reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.description,
            style: const TextStyle(
              color: AppColors.mutedNavy,
              fontSize: 11.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: widget.fieldKey,
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: InputDecoration(
              hintText: 'Enter reason',
              errorText: _error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: widget.confirmKey,
          onPressed: _confirm,
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        providerStatusLabel(status),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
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
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.mutedNavy, size: 44),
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
                height: 1.45,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

Color _statusColor(String status) {
  switch (status) {
    case 'approved':
      return AppColors.success;
    case 'rejected':
      return AppColors.danger;
    case 'suspended':
      return AppColors.mutedNavy;
    case 'pending':
    default:
      return AppColors.warning;
  }
}

IconData providerTypeIcon(String type) {
  switch (type) {
    case 'doctor':
      return Icons.medical_services_rounded;
    case 'hospital':
      return Icons.local_hospital_rounded;
    case 'pharmacy':
      return Icons.medication_rounded;
    case 'nurse':
      return Icons.volunteer_activism_rounded;
    case 'ambulance_provider':
      return Icons.airport_shuttle_rounded;
    case 'diagnostic_centre':
      return Icons.science_rounded;
    default:
      return Icons.storefront_rounded;
  }
}

String documentTypeLabel(String type) {
  return documentTypeOptions[type] ?? 'Other document';
}

String formatAdminDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '$bytes B';
}
