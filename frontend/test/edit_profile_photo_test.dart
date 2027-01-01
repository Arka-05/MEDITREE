import 'dart:convert';
import 'dart:typed_data';

import 'package:emergency_app/core/app_models.dart';
import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/screens/edit_profile_screen.dart';
import 'package:emergency_app/screens/profile_screen.dart';
import 'package:emergency_app/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Minimal valid 1x1 transparent PNG.
final Uint8List _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

final Uint8List _validJpegBytes = Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
]);

final Uint8List _validWebpBytes = Uint8List.fromList([
  0x52, 0x49, 0x46, 0x46, 0x00, 0x00, 0x00, 0x00,
  0x57, 0x45, 0x42, 0x50, 0x56, 0x50, 0x38, 0x20,
]);

class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker({this.nextFile});

  XFile? nextFile;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    return nextFile;
  }
}

class _FakeAppState extends AppState {
  _FakeAppState({super.initialUser});

  UserProfile? savedProfile;

  @override
  Future<void> updateProfile(UserProfile profile) async {
    savedProfile = profile;
    setProfile(profile);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('validateProfileImage', () {
    test('accepts JPEG, PNG, and WEBP images under 5 MB', () {
      expect(
        validateProfileImage(
          bytes: _validJpegBytes,
          fileName: 'avatar.jpg',
          mimeType: 'image/jpeg',
        ).isValid,
        isTrue,
      );
      expect(
        validateProfileImage(
          bytes: _validPngBytes,
          fileName: 'avatar.png',
          mimeType: 'image/png',
        ).isValid,
        isTrue,
      );
      expect(
        validateProfileImage(
          bytes: _validWebpBytes,
          fileName: 'avatar.webp',
          mimeType: 'image/webp',
        ).isValid,
        isTrue,
      );
    });

    test('rejects invalid MIME types, extensions, magic bytes, and >5MB files', () {
      final badMime = validateProfileImage(
        bytes: _validPngBytes,
        fileName: 'avatar.png',
        mimeType: 'image/gif',
      );
      expect(badMime.isValid, isFalse);
      expect(badMime.error, contains('JPEG, PNG, or WEBP'));

      final badExt = validateProfileImage(
        bytes: _validPngBytes,
        fileName: 'doc.pdf',
      );
      expect(badExt.isValid, isFalse);
      expect(badExt.error, contains('JPEG, PNG, or WEBP'));

      final spoofed = validateProfileImage(
        bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46]), // %PDF
        fileName: 'fake.jpg',
        mimeType: 'image/jpeg',
      );
      expect(spoofed.isValid, isFalse);
      expect(spoofed.error, contains('Invalid image file'));

      final oversized = Uint8List(kMaxProfilePhotoBytes + 1)
        ..[0] = 0xFF
        ..[1] = 0xD8
        ..[2] = 0xFF;
      final tooBig = validateProfileImage(
        bytes: oversized,
        fileName: 'huge.jpg',
        mimeType: 'image/jpeg',
      );
      expect(tooBig.isValid, isFalse);
      expect(tooBig.error, contains('5 MB'));
    });
  });

  group('EditProfileScreen photo upload', () {
    const user = UserProfile(
      name: 'Aritra Mondal',
      email: 'aritra@meditree.app',
      phone: '+91 9812345678',
      address: 'Kolkata',
      bloodGroup: 'O+',
      memberSince: 'Member since 2027',
    );

    testWidgets(
      'removes provider text, shows badge, previews, removes, and validates',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final picker = _FakeImagePicker();
        final state = _FakeAppState(initialUser: user);

        await tester.pumpWidget(
          AppScope(
            state: state,
            child: MaterialApp(
              theme: AppTheme.light,
              home: EditProfileScreen(picker: picker),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Your photo is managed by your account provider'),
          findsNothing,
        );
        expect(find.text('AM'), findsOneWidget);
        expect(find.byKey(const Key('edit-profile-avatar-button')), findsOneWidget);
        expect(find.byKey(const Key('edit-profile-camera-badge')), findsOneWidget);
        expect(find.byKey(const Key('edit-profile-remove-photo')), findsNothing);

        // Select an invalid GIF image -> shows error and keeps initials.
        picker.nextFile = XFile.fromData(
          _validPngBytes,
          name: 'animated.gif',
          mimeType: 'image/gif',
        );
        await tester.tap(find.byKey(const Key('edit-profile-avatar-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit-avatar-option-gallery')));
        await tester.pumpAndSettle();

        expect(
          find.text('Unsupported format. Please choose a JPEG, PNG, or WEBP image.'),
          findsOneWidget,
        );
        expect(find.text('AM'), findsOneWidget);
        ScaffoldMessenger.of(
          tester.element(find.byType(EditProfileScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Select a valid PNG -> shows live preview and Remove photo button.
        picker.nextFile = XFile.fromData(
          _validPngBytes,
          name: 'avatar.png',
          mimeType: 'image/png',
        );
        await tester.tap(find.byKey(const Key('edit-profile-avatar-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit-avatar-option-gallery')));
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsOneWidget);
        expect(find.byKey(const Key('edit-profile-remove-photo')), findsOneWidget);

        // Remove photo -> reverts live preview back to AM initials.
        await tester.tap(find.byKey(const Key('edit-profile-remove-photo')));
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsNothing);
        expect(find.text('AM'), findsOneWidget);
        expect(find.byKey(const Key('edit-profile-remove-photo')), findsNothing);
      },
    );

    testWidgets(
      'saves selected photo with profile details and reflects on ProfileScreen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final picker = _FakeImagePicker(
          nextFile: XFile.fromData(
            _validPngBytes,
            name: 'avatar.png',
            mimeType: 'image/png',
          ),
        );
        final state = _FakeAppState(initialUser: user);

        await tester.pumpWidget(
          AppScope(
            state: state,
            child: MaterialApp(
              theme: AppTheme.light,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      const Expanded(child: ProfileScreen()),
                      TextButton(
                        key: const Key('open-edit'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => EditProfileScreen(picker: picker),
                            ),
                          );
                        },
                        child: const Text('Open Edit'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open-edit')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('edit-profile-avatar-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('edit-avatar-option-gallery')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();

        expect(state.savedProfile, isNotNull);
        expect(state.avatarRevision, 1);

        final key = avatarStorageKey(email: user.email);
        final persisted = await loadAvatarBytes(key);
        expect(persisted, isNotNull);
        expect(persisted, _validPngBytes);

        // ProfileScreen now renders the saved Image inside ProfileAvatar.
        expect(
          find.descendant(
            of: find.byType(ProfileAvatar),
            matching: find.byType(Image),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
