import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/marketplace_models.dart';

/// Maximum allowed document size enforced before upload (10 MB).
const int kMaxDocumentBytes = 10 * 1024 * 1024;

/// Allowed document file extensions matching the FastAPI backend.
const List<String> kAllowedDocumentExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'pdf',
];

class PickedDocument {
  const PickedDocument({
    required this.bytes,
    required this.fileName,
  });

  final Uint8List bytes;
  final String fileName;

  int get sizeBytes => bytes.lengthInBytes;
}

String _extensionOf(String value) {
  final withoutQuery = value.split('?').first.split('#').first;
  final dot = withoutQuery.lastIndexOf('.');
  if (dot == -1 || dot == withoutQuery.length - 1) return '';
  return withoutQuery.substring(dot + 1).toLowerCase();
}

bool isImageDocument(SignedDocumentLink link) {
  final mime = link.contentType?.toLowerCase() ?? '';
  if (mime.startsWith('image/')) return true;
  if (mime == 'application/pdf') return false;
  final fileExt = _extensionOf(link.fileName ?? '');
  if (fileExt == 'jpg' ||
      fileExt == 'jpeg' ||
      fileExt == 'png' ||
      fileExt == 'webp') {
    return true;
  }
  final urlExt = _extensionOf(link.url);
  return urlExt == 'jpg' ||
      urlExt == 'jpeg' ||
      urlExt == 'png' ||
      urlExt == 'webp';
}

/// Opens the cross-platform file picker restricted to JPG, PNG, WEBP, and PDF
/// up to 10 MB. Returns `null` if cancelled or invalid (with a SnackBar shown).
Future<PickedDocument?> pickDocumentFile(BuildContext context) async {
  try {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: kAllowedDocumentExtensions,
    );
    if (file == null) return null;

    final fileName = file.name.trim().isEmpty ? 'document' : file.name.trim();
    final ext = _extensionOf(fileName);
    if (ext.isNotEmpty && !kAllowedDocumentExtensions.contains(ext)) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Unsupported format. Please select JPG, PNG, WEBP, or PDF.'),
          ),
        );
      }
      return null;
    }

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Selected file is empty or unreadable.')),
        );
      }
      return null;
    }

    if (bytes.lengthInBytes > kMaxDocumentBytes) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('File is too large. Maximum allowed size is 10 MB.')),
        );
      }
      return null;
    }

    return PickedDocument(bytes: bytes, fileName: fileName);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Could not pick file: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
    return null;
  }
}

Future<void> _launchDocumentUrl(BuildContext context, String rawUrl) async {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null || rawUrl.trim().isEmpty) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Invalid document URL.')),
    );
    return;
  }

  try {
    final opened = await launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      final fallbackOpened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!fallbackOpened && context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Could not open document link.')),
        );
      }
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not open document link.')),
      );
    }
  }
}

/// Opens a fresh signed document URL. Shows an interactive image preview dialog
/// for images (unless [forceExternal] is true), or opens PDFs/downloads via
/// `url_launcher`.
Future<void> openSignedDocument(
  BuildContext context,
  SignedDocumentLink link, {
  String title = 'Document preview',
  bool forceExternal = false,
}) async {
  if (link.url.trim().isEmpty) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Document link is unavailable.')),
    );
    return;
  }

  if (forceExternal || !isImageDocument(link)) {
    await _launchDocumentUrl(context, link.url);
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if ((link.fileName ?? '').isNotEmpty)
                          Text(
                            link.fileName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open in browser',
                    onPressed: () => _launchDocumentUrl(dialogContext, link.url),
                    icon: const Icon(Icons.open_in_new_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      link.url,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Padding(
                          padding: EdgeInsets.all(48),
                          child: CircularProgressIndicator(),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.broken_image_outlined,
                                size: 42,
                                color: AppColors.muted,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Could not render image preview.',
                                style: TextStyle(color: AppColors.muted),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () =>
                                    _launchDocumentUrl(dialogContext, link.url),
                                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                label: const Text('Open in browser'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
