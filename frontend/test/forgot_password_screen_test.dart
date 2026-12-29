import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/screens/forgot_password_screen.dart';
import 'package:emergency_app/screens/login_screen.dart';

void main() {
  const phoneSmall = Size(360, 640);
  const phoneLarge = Size(390, 844);

  Future<void> configureSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
  }

  void resetSurface(WidgetTester tester) {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  Future<void> pumpForgot(
    WidgetTester tester, {
    double keyboardInset = 0,
    Future<void> Function(String email)? sendPasswordReset,
  }) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(viewInsets: EdgeInsets.only(bottom: keyboardInset)),
              child: ForgotPasswordScreen(sendPasswordReset: sendPasswordReset),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders branding, reset form and secure reset note', (
    tester,
  ) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpForgot(tester);

    expect(find.byKey(const Key('forgot-password-back')), findsOneWidget);
    expect(find.text('MediTree'), findsOneWidget);
    expect(find.text('Reset Your Password'), findsOneWidget);
    expect(
      find.text("Enter your email and we'll send reset instructions"),
      findsOneWidget,
    );
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Send Reset Link →'), findsOneWidget);
    expect(
      find.text('A secure reset link will be sent to your registered email'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('back button returns to login', (tester) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('forgot-password-back')));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ForgotPasswordScreen), findsNothing);
  });

  testWidgets('empty and invalid email show inline errors', (tester) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpForgot(tester);
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(find.text('Email address is required'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('forgot-email')), 'bad-email');
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('valid email invokes password reset and shows success feedback', (
    tester,
  ) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    String? sentTo;
    await pumpForgot(
      tester,
      sendPasswordReset: (email) async {
        sentTo = email;
      },
    );
    await tester.enterText(
      find.byKey(const Key('forgot-email')),
      'care@meditree.app',
    );
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(sentTo, 'care@meditree.app');
    expect(find.textContaining('Password reset link sent'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed password reset shows a safe error', (tester) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpForgot(
      tester,
      sendPasswordReset: (email) async {
        throw Exception('network down');
      },
    );
    await tester.enterText(
      find.byKey(const Key('forgot-email')),
      'care@meditree.app',
    );
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(
      find.text('Unable to send the reset email. Please try again.'),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [phoneSmall, phoneLarge, const Size(844, 390)]) {
    testWidgets(
      'reset screen lays out without overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        await configureSurface(tester, size);
        addTearDown(() => resetSurface(tester));

        await pumpForgot(tester, keyboardInset: size == phoneSmall ? 280 : 0);

        expect(find.text('Reset Your Password'), findsOneWidget);
        expect(find.text('Send Reset Link →'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
