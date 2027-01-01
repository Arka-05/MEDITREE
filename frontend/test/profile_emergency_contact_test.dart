import 'package:emergency_app/config/app_constants.dart';
import 'package:emergency_app/core/app_models.dart';
import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/app_theme.dart';
import 'package:emergency_app/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppConstants exposes expected helpline values', () {
    expect(AppConstants.meditreeHelplineName, 'MediTree 24x7 Helpline');
    expect(AppConstants.meditreeHelplineDisplay, '1800-000-6334');
    expect(AppConstants.meditreeHelplineRaw, '18000006334');
  });

  testWidgets('Profile shows MediTree helpline, unset personal row, and sheet',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final state = AppState(
      initialUser: const UserProfile(
        name: 'Aritra',
        email: 'aritra@meditree.app',
        phone: '+91 9812345678',
        address: 'Kolkata',
        bloodGroup: 'O+',
        memberSince: 'Member since 2027',
      ),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aritra (Self)'), findsNothing);
    expect(find.text('MediTree 24x7 Helpline'), findsOneWidget);
    expect(find.text('1800-000-6334 (Toll-free • Demo)'), findsOneWidget);
    expect(find.text('Personal emergency contact'), findsOneWidget);
    expect(find.text('Not set — tap Edit profile to add'), findsOneWidget);

    final viewButton = find.byKey(const Key('helpline-view-button'));
    await tester.ensureVisible(viewButton);
    await tester.pumpAndSettle();
    await tester.tap(viewButton);
    await tester.pumpAndSettle();

    expect(find.text('Prototype / Demo Helpline'), findsOneWidget);
    expect(find.byKey(const Key('helpline-open-dialer')), findsOneWidget);
    expect(find.byKey(const Key('helpline-copy-number')), findsOneWidget);
    expect(
      find.text(
        'Life-threatening emergency? Call 108 (Ambulance) or 112 (National Emergency)',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('helpline-chip-108')), findsOneWidget);
    expect(find.byKey(const Key('helpline-chip-112')), findsOneWidget);
  });

  testWidgets('Profile displays saved personal emergency contact',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final state = AppState(
      initialUser: const UserProfile(
        name: 'Aritra',
        email: 'aritra@meditree.app',
        phone: '+91 9812345678',
        address: 'Kolkata',
        bloodGroup: 'O+',
        memberSince: 'Member since 2027',
        emergencyContactName: 'Priya Sen',
        emergencyContactPhone: '+91 9876543210',
      ),
    );

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Priya Sen'), findsOneWidget);
    expect(find.text('+91 9876543210'), findsOneWidget);
    expect(find.text('Not set — tap Edit profile to add'), findsNothing);
  });
}
