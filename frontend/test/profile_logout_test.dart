import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/auth_preferences.dart';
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
}
