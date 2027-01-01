import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../services/api_service.dart';
import '../state/marketplace_controller.dart';
import '../widgets/gradient_button.dart';
import '../widgets/profile_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, this.picker});

  /// Optional injected image picker for testing.
  final ImagePicker? picker;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final ImagePicker _picker = widget.picker ?? ImagePicker();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _bloodController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  late final TextEditingController _allergiesController;
  late final TextEditingController _emergencyNameController;
  late final TextEditingController _emergencyPhoneController;

  Uint8List? _existingLocalBytes;
  Uint8List? _pendingPhotoBytes;
  String? _pendingPhotoFileName;
  String? _pendingPhotoMimeType;
  bool _pendingRemoval = false;
  bool _isPickingPhoto = false;
  String _storageKey = 'meditree_avatar_guest';
  bool _prefilled = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _addressController = TextEditingController();
    _bloodController = TextEditingController();
    _heightController = TextEditingController();
    _weightController = TextEditingController();
    _allergiesController = TextEditingController();
    _emergencyNameController = TextEditingController();
    _emergencyPhoneController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    final user = AppScope.of(context).user;
    final firebaseUser = _safeCurrentUser();
    final marketplaceUid = MarketplaceScope.maybeOf(context)?.me?.uid;
    _storageKey = avatarStorageKey(
      uid: (firebaseUser?.uid.trim().isNotEmpty == true)
          ? firebaseUser!.uid.trim()
          : marketplaceUid,
      email: user.email,
    );
    _nameController.text = user.name;
    _emailController.text = user.email;
    _phoneController.text = user.phone;
    _addressController.text = user.address;
    _bloodController.text = user.bloodGroup;
    _heightController.text = user.height;
    _weightController.text = user.weight;
    _allergiesController.text = user.allergies;
    _emergencyNameController.text = user.emergencyContactName;
    _emergencyPhoneController.text = user.emergencyContactPhone;
    _prefilled = true;
    _loadExistingAvatar();
  }

  User? _safeCurrentUser() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadExistingAvatar() async {
    final key = _storageKey;
    final bytes = await loadAvatarBytes(key);
    if (!mounted || key != _storageKey) return;
    if (bytes != null) {
      setState(() => _existingLocalBytes = bytes);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _handleAvatarTap() async {
    if (_isSaving || _isPickingPhoto) return;
    if (kIsWeb) {
      await _pickImage(ImageSource.gallery);
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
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
                    'Change profile photo',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('edit-avatar-option-gallery'),
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.royal,
                  ),
                  title: const Text(
                    'Choose from gallery',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
                ),
                ListTile(
                  key: const Key('edit-avatar-option-camera'),
                  leading: const Icon(
                    Icons.photo_camera_outlined,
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
                  onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || source == null) return;
    await _pickImage(source);
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _isPickingPhoto = true);
    try {
      final XFile? picked = await _picker.pickImage(source: source);
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final validation = validateProfileImage(
        bytes: bytes,
        fileName: picked.name,
        mimeType: picked.mimeType,
        maxBytes: kMaxProfilePhotoBytes,
      );
      if (!validation.isValid) {
        _showSnack(
          validation.error ?? 'Please choose a valid JPEG, PNG, or WEBP image.',
        );
        return;
      }

      final ext = switch (validation.mimeType) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        _ => 'jpg',
      };
      final rawName = picked.name.trim();
      final resolvedName = rawName.isEmpty ? 'profile_photo.$ext' : rawName;

      setState(() {
        _pendingPhotoBytes = bytes;
        _pendingPhotoFileName = resolvedName;
        _pendingPhotoMimeType = validation.mimeType;
        _pendingRemoval = false;
      });
    } on PlatformException catch (e) {
      _showSnack(
        e.message?.trim().isNotEmpty == true
            ? e.message!
            : 'Could not access photos. Please check permissions.',
      );
    } catch (_) {
      _showSnack('Unable to select profile photo. Please try again.');
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _markRemovePhoto() {
    if (_isSaving || _isPickingPhoto) return;
    setState(() {
      _pendingPhotoBytes = null;
      _pendingPhotoFileName = null;
      _pendingPhotoMimeType = null;
      _pendingRemoval = true;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _bloodController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _allergiesController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    super.dispose();
  }

  static const Set<String> _allowedBloodGroups = {
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  };

  String _normalizePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91 $digits';
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+91 ${digits.substring(2)}';
    }
    return value.trim();
  }

  String? _normalizeHeight(String value) {
    final raw = value.trim().toLowerCase().replaceAll('cm', '').trim();
    if (raw.isEmpty) return '';
    final n = double.tryParse(raw);
    if (n == null || n < 50 || n > 250) return null;
    final pretty = n % 1 == 0 ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    return '$pretty cm';
  }

  String? _normalizeWeight(String value) {
    final raw = value.trim().toLowerCase().replaceAll('kg', '').trim();
    if (raw.isEmpty) return '';
    final n = double.tryParse(raw);
    if (n == null || n < 10 || n > 300) return null;
    final pretty = n % 1 == 0 ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    return '$pretty kg';
  }

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final bloodGroup = _bloodController.text.trim().toUpperCase();
    final height = _normalizeHeight(_heightController.text);
    final weight = _normalizeWeight(_weightController.text);
    if (bloodGroup.isNotEmpty && !_allowedBloodGroups.contains(bloodGroup)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Select a valid blood group.')),
      );
      return;
    }
    if (height == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enter a valid height (50-250 cm).')),
      );
      return;
    }
    if (weight == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enter a valid weight (10-300 kg).')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      var updatedPhotoUrl = state.user.photoUrl;
      var avatarChanged = false;

      if (_pendingPhotoBytes != null) {
        final bytes = _pendingPhotoBytes!;
        final fileName = _pendingPhotoFileName ?? 'profile_photo.jpg';
        final mimeType = _pendingPhotoMimeType;
        String? uploadedUrl;

        if (_safeCurrentUser() != null) {
          try {
            uploadedUrl = await ApiService.uploadProfilePhoto(
              bytes: bytes,
              fileName: fileName,
              contentType: mimeType,
            );
          } on ApiException {
            // Fall back to local persistence if upload endpoint or cloud
            // storage is unavailable (e.g., 404/503/offline).
            uploadedUrl = null;
          } catch (_) {
            uploadedUrl = null;
          }
        }

        if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
          updatedPhotoUrl = uploadedUrl;
          if (bytes.lengthInBytes <= kMaxLocalAvatarBytes) {
            try {
              await saveAvatarBytes(_storageKey, bytes);
            } catch (_) {
              // Network URL is already persisted.
            }
          } else {
            try {
              await removeAvatarBytes(_storageKey);
            } catch (_) {}
          }
        } else {
          if (bytes.lengthInBytes > kMaxLocalAvatarBytes) {
            if (!mounted) return;
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not upload photo to the server. Try an image under 1 MB for local saving.',
                ),
              ),
            );
            return;
          }
          final savedLocally = await saveAvatarBytes(_storageKey, bytes);
          if (!savedLocally) {
            if (!mounted) return;
            messenger.showSnackBar(
              const SnackBar(
                content: Text('Could not save profile photo. Please try again.'),
              ),
            );
            return;
          }
        }
        avatarChanged = true;
      } else if (_pendingRemoval) {
        await removeAvatarBytes(_storageKey);
        updatedPhotoUrl = '';
        avatarChanged = true;
      }

      if (avatarChanged) {
        state.notifyAvatarChanged();
      }

      await state.updateProfile(
        state.user.copyWith(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _normalizePhone(_phoneController.text),
          address: _addressController.text.trim(),
          bloodGroup: bloodGroup,
          height: height,
          weight: weight,
          allergies: _allergiesController.text.trim(),
          photoUrl: updatedPhotoUrl,
          emergencyContactName: _emergencyNameController.text.trim(),
          emergencyContactPhone: _normalizePhone(_emergencyPhoneController.text),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Profile updated successfully.')),
    );
  }

  Widget _buildAvatarPreview(String initials, String? networkUrl) {
    Widget initialsFallback() => ColoredBox(
          color: Colors.white,
          child: Center(
            child: Text(
              initials,
              style: const TextStyle(
                color: AppColors.royal,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );

    if (_pendingRemoval) {
      return initialsFallback();
    }
    if (_pendingPhotoBytes != null) {
      return Image.memory(
        _pendingPhotoBytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => initialsFallback(),
      );
    }
    if (_existingLocalBytes != null) {
      return Image.memory(
        _existingLocalBytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => initialsFallback(),
      );
    }
    final cleanUrl = networkUrl?.trim() ?? '';
    if (cleanUrl.isNotEmpty) {
      return Image.network(
        cleanUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => initialsFallback(),
      );
    }
    return initialsFallback();
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final firebasePhotoUrl = _safeCurrentUser()?.photoURL;
    final existingNetworkUrl = user.photoUrl.trim().isNotEmpty
        ? user.photoUrl.trim()
        : firebasePhotoUrl;
    final hasCustomPhoto =
        _pendingPhotoBytes != null ||
        (!_pendingRemoval &&
            (_existingLocalBytes != null || user.photoUrl.trim().isNotEmpty));

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        title: const Text('Edit profile'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Center(
              child: Column(
                children: [
                  Semantics(
                    button: true,
                    enabled: !_isSaving && !_isPickingPhoto,
                    label: hasCustomPhoto
                        ? 'Change profile photo'
                        : 'Upload profile photo',
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            key: const Key('edit-profile-avatar-button'),
                            onTap: (_isSaving || _isPickingPhoto)
                                ? null
                                : _handleAvatarTap,
                            customBorder: const CircleBorder(),
                            mouseCursor: (_isSaving || _isPickingPhoto)
                                ? SystemMouseCursors.basic
                                : SystemMouseCursors.click,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [AppColors.royal, AppColors.sky],
                                ),
                              ),
                              child: SizedBox(
                                width: 76,
                                height: 76,
                                child: ClipOval(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _buildAvatarPreview(
                                        user.initials,
                                        existingNetworkUrl,
                                      ),
                                      if (_isPickingPhoto)
                                        ColoredBox(
                                          color: Colors.black.withValues(
                                            alpha: 0.3,
                                          ),
                                          child: const Center(
                                            child: SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                      Color
                                                    >(Colors.white),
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
                              key: const Key('edit-profile-camera-badge'),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: AppColors.royal,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.royal.withValues(
                                      alpha: 0.28,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (hasCustomPhoto)
                    TextButton.icon(
                      key: const Key('edit-profile-remove-photo'),
                      onPressed: (_isSaving || _isPickingPhoto)
                          ? null
                          : _markRemovePhoto,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 15,
                        color: AppColors.danger,
                      ),
                      label: const Text(
                        'Remove photo',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )
                  else
                    const Text(
                      'Tap avatar to upload photo (JPG, PNG, WEBP · max 5 MB)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _FormLabel('Basic details'),
            const SizedBox(height: 9),
            _EditField(
              controller: _nameController,
              label: 'Full name',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              validator: _required('full name'),
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _emailController,
              label: 'Email address',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Email is required';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _phoneController,
              label: 'Phone number',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              ],
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                if (digits.length == 10 || (digits.length == 12 && digits.startsWith('91'))) {
                  return null;
                }
                return 'Enter a valid phone number';
              },
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _addressController,
              label: 'Address',
              icon: Icons.location_on_outlined,
              maxLines: 2,
            ),
            const SizedBox(height: 22),
            const _FormLabel('Health details'),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: _EditField(
                    controller: _bloodController,
                    label: 'Blood group',
                    icon: Icons.bloodtype_outlined,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _EditField(
                    controller: _heightController,
                    label: 'Height (cm)',
                    icon: Icons.height_rounded,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _EditField(
                    controller: _weightController,
                    label: 'Weight (kg)',
                    icon: Icons.monitor_weight_outlined,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _allergiesController,
              label: 'Allergies (optional)',
              icon: Icons.warning_amber_rounded,
              maxLines: 2,
            ),
            const SizedBox(height: 22),
            const _FormLabel('Emergency contact'),
            const SizedBox(height: 9),
            _EditField(
              controller: _emergencyNameController,
              label: 'Contact name (optional)',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 11),
            _EditField(
              controller: _emergencyPhoneController,
              label: 'Contact phone (optional)',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              ],
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                if (digits.length == 10 ||
                    (digits.length == 12 && digits.startsWith('91'))) {
                  return null;
                }
                return 'Enter a valid phone number';
              },
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.softBlue,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.sync_rounded, color: AppColors.royal, size: 18),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Changes are saved to your MediTree health profile and used for future bookings.',
                      style: TextStyle(
                        color: AppColors.royalDark,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: GradientButton(
              label: _isSaving ? 'Saving...' : 'Save changes',
              icon: Icons.check_rounded,
              loading: _isSaving,
              onPressed: _isSaving ? null : () => _save(),
            ),
          ),
        ),
      ),
    );
  }

  String? Function(String?) _required(String field) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return 'Please enter your $field';
      }
      return null;
    };
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 14,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
    );
  }
}

class _EditField extends StatelessWidget {
  const _EditField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.validator,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: maxLines,
      validator: validator,
      inputFormatters: inputFormatters,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.muted),
        alignLabelWithHint: maxLines > 1,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }
}
