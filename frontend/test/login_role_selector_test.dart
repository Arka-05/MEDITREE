import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/screens/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login role selector shows provider type only for Provider role', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen(signIn: _noopSignIn)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-role-patient')), findsOneWidget);
    expect(find.byKey(const Key('login-role-provider')), findsOneWidget);
    expect(find.byKey(const Key('login-role-admin')), findsOneWidget);
    expect(find.byKey(const Key('login-provider-type')), findsNothing);

    await tester.tap(find.byKey(const Key('login-role-provider')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-provider-type')), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-role-admin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-provider-type')), findsNothing);
  });
}

Future<void> _noopSignIn({required String email, required String password}) async {}
