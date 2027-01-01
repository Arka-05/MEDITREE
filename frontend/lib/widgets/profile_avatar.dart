import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_theme.dart';

/// Maximum profile photo file size accepted by Edit Profile (5 MB).
const int kMaxProfilePhotoBytes = 5 * 1024 * 1024;

/// Maximum avatar size cached in `SharedPreferences` (1 MB) to avoid
/// exhausting browser `localStorage` quotas on Flutter Web.
const int kMaxLocalAvatarBytes = 1024 * 1024;

/// Allowed MIME types for profile photos.
const Set<String> kAllowedProfileImageMimeTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
};

const Set<String> _allowedProfileImageExtensions = {
  'jpg',
  'jpeg',
  'png',
  'webp',
};

/// Result of validating a selected profile photo.
class ProfileImageValidationResult {
  const ProfileImageValidationResult.valid({required this.mimeType})
      : error = null;

  const ProfileImageValidationResult.invalid(this.error) : mimeType = null;

  final String? mimeType;
  final String? error;

  bool get isValid => error == null && mimeType != null;
}

String _profileImageExtension(String fileName) {
  final clean = fileName.split('?').first.split('#').first;
  final dot = clean.lastIndexOf('.');
  if (dot == -1 || dot == clean.length - 1) return '';
  return clean.substring(dot + 1).toLowerCase();
}

String? _sniffImageMimeType(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 && // R
      bytes[1] == 0x49 && // I
      bytes[2] == 0x46 && // F
      bytes[3] == 0x46 && // F
      bytes[8] == 0x57 && // W
      bytes[9] == 0x45 && // E
      bytes[10] == 0x42 && // B
      bytes[11] == 0x50) { // P
    return 'image/webp';
  }
  return null;
}

/// Validates a picked profile image against allowed MIME types
/// (`image/jpeg`, `image/png`, `image/webp`), file extension, magic bytes,
/// and [maxBytes] (defaults to 5 MB).
ProfileImageValidationResult validateProfileImage({
  required Uint8List bytes,
  required String fileName,
  String? mimeType,
  int maxBytes = kMaxProfilePhotoBytes,
}) {
  if (bytes.isEmpty) {
    return const ProfileImageValidationResult.invalid(
      'Selected image could not be read.',
    );
  }

  final normalizedMime =
      (mimeType ?? '').split(';').first.trim().toLowerCase();
  if (normalizedMime.isNotEmpty &&
      !kAllowedProfileImageMimeTypes.contains(normalizedMime)) {
    return const ProfileImageValidationResult.invalid(
      'Unsupported format. Please choose a JPEG, PNG, or WEBP image.',
    );
  }

  final ext = _profileImageExtension(fileName);
  if (ext.isNotEmpty && !_allowedProfileImageExtensions.contains(ext)) {
    return const ProfileImageValidationResult.invalid(
      'Unsupported format. Please choose a JPEG, PNG, or WEBP image.',
    );
  }

  if (bytes.lengthInBytes > maxBytes) {
    final maxMb = (maxBytes / (1024 * 1024)).round();
    return ProfileImageValidationResult.invalid(
      'Image is too large. Maximum allowed size is $maxMb MB.',
    );
  }

  final sniffed = _sniffImageMimeType(bytes);
  if (sniffed == null) {
    return const ProfileImageValidationResult.invalid(
      'Invalid image file. Only JPEG, PNG, and WEBP images are supported.',
    );
  }

  return ProfileImageValidationResult.valid(mimeType: sniffed);
}

/// Computes the consistent per-user `SharedPreferences` avatar key shared by
/// `ProfileScreen` and `EditProfileScreen`.
String avatarStorageKey({String? uid, required String email}) {
  final trimmedUid = uid?.trim() ?? '';
  if (trimmedUid.isNotEmpty) return 'meditree_avatar_$trimmedUid';
  final normalizedEmail = email.trim().toLowerCase();
  if (normalizedEmail.isNotEmpty) return 'meditree_avatar_$normalizedEmail';
  return 'meditree_avatar_guest';
}

/// Loads saved local avatar bytes from `SharedPreferences`, removing any
/// corrupted or empty value.
Future<Uint8List?> loadAvatarBytes(String key) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(key);
    if (encoded == null) return null;
    if (encoded.isEmpty) {
      await prefs.remove(key);
      return null;
    }
    try {
      final decoded = base64Decode(encoded);
      if (decoded.isEmpty) {
        await prefs.remove(key);
        return null;
      }
      return decoded;
    } on FormatException {
      await prefs.remove(key);
      return null;
    }
  } catch (_) {
    return null;
  }
}

/// Saves local avatar bytes into `SharedPreferences`.
Future<bool> saveAvatarBytes(String key, Uint8List bytes) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.setString(key, base64Encode(bytes));
}

/// Removes local avatar bytes from `SharedPreferences`.
Future<void> removeAvatarBytes(String key) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(key);
}

/// Interactive circular profile avatar with local persistence via
/// [SharedPreferences], supporting both Android/iOS and Chrome web
/// without any `dart:io` imports.
///
/// Display fallback order:
/// 1. Saved local image bytes
/// 2. Optional [networkImageUrl]
/// 3. [initials] text
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.storageKey,
    required this.initials,
    this.networkImageUrl,
    this.radius = 31,
    this.picker,
    this.revision = 0,
  });

  /// User-specific `SharedPreferences` key (e.g. `meditree_avatar_<uid>`).
  final String storageKey;

  /// Fallback initials shown when no local or network image is available.
  final String initials;

  /// Optional remote avatar URL (e.g. uploaded photo URL or Firebase `photoURL`).
  final String? networkImageUrl;

  /// Inner avatar radius matching the profile header design.
  final double radius;

  /// Optional injected picker for testing.
  final ImagePicker? picker;

  /// Increment to reload local avatar bytes after edits on another screen.
  final int revision;

  static const int maxFileBytes = kMaxLocalAvatarBytes;
  static const double maxDimension = 512;
  static const int imageQuality = 80;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  late final ImagePicker _picker = widget.picker ?? ImagePicker();

  Uint8List? _bytes;
  bool _isBusy = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageKey != widget.storageKey ||
        oldWidget.revision != widget.revision) {
      if (oldWidget.storageKey != widget.storageKey) {
        _bytes = null;
        _isBusy = false;
      }
      _loadAvatar();
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _loadAvatar() async {
    final key = widget.storageKey;
    final token = ++_loadToken;
    final decoded = await loadAvatarBytes(key);
    if (!mounted || widget.storageKey != key || token != _loadToken) return;
    if (decoded == null && _bytes != null) {
      setState(() => _bytes = null);
    } else if (decoded != null) {
      setState(() => _bytes = decoded);
    }
  }

  Future<void> _handleTap() async {
    if (_isBusy) return;
    final hasCustomPhoto = _bytes != null;

    if (kIsWeb && !hasCustomPhoto) {
      await _pickAndSave(ImageSource.gallery);
      return;
    }

    await _showAvatarOptionsSheet(hasCustomPhoto: hasCustomPhoto);
  }

  Future<void> _showAvatarOptionsSheet({required bool hasCustomPhoto}) async {
    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.subtle.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Text(
                    'Profile photo',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('avatar-option-gallery'),
                  leading: const _SheetIcon(
                    icon: Icons.photo_library_outlined,
                    color: AppColors.royal,
                  ),
                  title: Text(
                    kIsWeb ? 'Choose photo' : 'Choose from gallery',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: () => Navigator.pop(sheetContext, _AvatarAction.gallery),
                ),
                if (!kIsWeb)
                  ListTile(
                    key: const Key('avatar-option-camera'),
                    leading: const _SheetIcon(
                      icon: Icons.photo_camera_outlined,
                      color: AppColors.emerald,
                    ),
                    title: const Text(
                      'Take photo',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onTap: () =>
                        Navigator.pop(sheetContext, _AvatarAction.camera),
                  ),
                if (hasCustomPhoto)
                  ListTile(
                    key: const Key('avatar-option-remove'),
                    leading: const _SheetIcon(
                      icon: Icons.delete_outline_rounded,
                      color: AppColors.danger,
                    ),
                    title: const Text(
                      'Remove photo',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onTap: () =>
                        Navigator.pop(sheetContext, _AvatarAction.remove),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    switch (action) {
      case _AvatarAction.gallery:
        await _pickAndSave(ImageSource.gallery);
      case _AvatarAction.camera:
        await _pickAndSave(ImageSource.camera);
      case _AvatarAction.remove:
        await _removeAvatar();
    }
  }

  Future<void> _pickAndSave(ImageSource source) async {
    final key = widget.storageKey;
    final token = ++_loadToken;
    setState(() => _isBusy = true);
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: ProfileAvatar.maxDimension,
        maxHeight: ProfileAvatar.maxDimension,
        imageQuality: ProfileAvatar.imageQuality,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted || widget.storageKey != key || token != _loadToken) return;
      if (bytes.isEmpty) {
        _showMessage('Selected image could not be read.');
        return;
      }
      if (bytes.lengthInBytes > ProfileAvatar.maxFileBytes) {
        _showMessage('Please choose an image smaller than 1 MB.');
        return;
      }

      final saved = await saveAvatarBytes(key, bytes);
      if (!mounted || widget.storageKey != key || token != _loadToken) return;
      if (!saved) {
        _showMessage('Could not save profile photo. Please try again.');
        return;
      }

      setState(() => _bytes = bytes);
    } on PlatformException catch (e) {
      _showMessage(
        e.message?.trim().isNotEmpty == true
            ? e.message!
            : 'Could not access photos. Please check permissions.',
      );
    } catch (_) {
      _showMessage('Unable to update profile photo. Please try again.');
    } finally {
      if (mounted && widget.storageKey == key && token == _loadToken) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _removeAvatar() async {
    final key = widget.storageKey;
    final token = ++_loadToken;
    setState(() => _isBusy = true);
    try {
      await removeAvatarBytes(key);
      if (!mounted || widget.storageKey != key || token != _loadToken) return;
      setState(() => _bytes = null);
    } catch (_) {
      _showMessage('Unable to remove profile photo. Please try again.');
    } finally {
      if (mounted && widget.storageKey == key && token == _loadToken) {
        setState(() => _isBusy = false);
      }
    }
  }

  Widget _buildInitials() {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: Text(
          widget.initials,
          style: const TextStyle(
            color: AppColors.royal,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarContent() {
    final bytes = _bytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildNetworkOrInitials(),
      );
    }
    return _buildNetworkOrInitials();
  }

  Widget _buildNetworkOrInitials() {
    final url = widget.networkImageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildInitials(),
      );
    }
    return _buildInitials();
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.radius * 2;
    final hasCustomPhoto = _bytes != null;

    return Semantics(
      button: true,
      enabled: !_isBusy,
      label: hasCustomPhoto ? 'Change profile picture' : 'Add profile picture',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('profile-avatar-button'),
              onTap: _isBusy ? null : _handleTap,
              customBorder: const CircleBorder(),
              mouseCursor: _isBusy
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click,
              splashColor: Colors.white.withValues(alpha: 0.24),
              highlightColor: Colors.white.withValues(alpha: 0.12),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: SizedBox(
                  width: diameter,
                  height: diameter,
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildAvatarContent(),
                        if (_isBusy)
                          ColoredBox(
                            color: Colors.black.withValues(alpha: 0.32),
                            child: const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.royal.withValues(alpha: 0.18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  size: 12.5,
                  color: AppColors.royal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _AvatarAction { gallery, camera, remove }

class _SheetIcon extends StatelessWidget {
  const _SheetIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
