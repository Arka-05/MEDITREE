import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emergency_app/core/app_models.dart';
import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/auth_preferences.dart';
import 'package:emergency_app/screens/edit_profile_screen.dart';
import 'package:emergency_app/screens/login_screen.dart';
import 'package:emergency_app/screens/profile_screen.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'remember_me': true,
      'saved_email': 'care@meditree.app',
    }),
  );

  testWidgets('logout clears remember me preferences and returns to login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var signOutCalls = 0;
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          home: ProfileScreen(
            signOut: () async {
              signOutCalls++;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byKey(const Key('logout-button'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(signOutCalls, 1);
    expect(await AuthPreferences.rememberMe(), isFalse);
    expect(await AuthPreferences.savedEmail(), isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('fresh UserProfile and API mapping have no fake health defaults', () {
    const profile = UserProfile(
      name: 'New User',
      email: 'new@meditree.app',
      phone: '',
      address: '',
      bloodGroup: '',
      memberSince: '',
    );
    expect(profile.height, isEmpty);
    expect(profile.weight, isEmpty);
    expect(profile.allergies, isEmpty);
    expect(profile.toApiJson()['height'], '');
    expect(profile.toApiJson()['weight'], '');
    expect(profile.toApiJson()['allergies'], '');

    final mapped = UserProfile.fromApiJson(
      {'name': 'New User', 'email': 'new@meditree.app'},
      fallbackEmail: 'new@meditree.app',
    );
    expect(mapped.height, isEmpty);
    expect(mapped.weight, isEmpty);
    expect(mapped.allergies, isEmpty);
  });

  testWidgets('empty profile shows Not set and health card opens edit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final state = AppState(
      initialUser: const UserProfile(
        name: 'New User',
        email: 'new@meditree.app',
        phone: '',
        address: '',
        bloodGroup: '',
        memberSince: '',
      ),
    );
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not set'), findsWidgets);
    expect(find.text('172 cm'), findsNothing);
    expect(find.text('68 kg'), findsNothing);
    expect(find.text('None reported'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('health-snapshot-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('health-snapshot-card')));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsOneWidget);
    expect(find.text('None reported'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit profile accepts cleared optional fields and validates ranges', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final state = AppState(
      initialUser: const UserProfile(
        name: 'New User',
        email: 'new@meditree.app',
        phone: '+91 9812345678',
        address: '',
        bloodGroup: '',
        memberSince: '',
      ),
    );
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(home: EditProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(5), '300');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid height (50-250 cm).'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    await tester.enterText(fields.at(5), '');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Select a valid blood group.'), findsNothing);
    expect(find.text('Enter a valid height (50-250 cm).'), findsNothing);
  });
}
