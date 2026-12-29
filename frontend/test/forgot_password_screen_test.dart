import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/screens/forgot_password_screen.dart';
import 'package:emergency_app/screens/login_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
    Future<void> Function({required String email})? sendPasswordResetEmail,
  }) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                viewInsets: EdgeInsets.only(bottom: keyboardInset),
              ),
              child: ForgotPasswordScreen(
                sendPasswordResetEmail: sendPasswordResetEmail,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders branding and reset form', (tester) async {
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
      find.text('Demo mode — no email will actually be sent'),
      findsNothing,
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
    expect(find.text('Please enter your email address.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('forgot-email')), 'bad-email');
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('valid email sends a password reset link', (tester) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    final sentEmails = <String>[];
    await pumpForgot(
      tester,
      sendPasswordResetEmail: ({required String email}) async {
        sentEmails.add(email);
      },
    );
    await tester.enterText(
      find.byKey(const Key('forgot-email')),
      'care@meditree.app',
    );
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(sentEmails, ['care@meditree.app']);
    expect(
      find.text(
        'If an account exists for this email, a reset link has been sent. Check Inbox/Spam.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('FirebaseAuthException shows the error message', (tester) async {
    await configureSurface(tester, phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpForgot(
      tester,
      sendPasswordResetEmail: ({required String email}) async {
        throw FirebaseAuthException(
          code: 'network-request-failed',
          message: 'A network error occurred.',
        );
      },
    );
    await tester.enterText(
      find.byKey(const Key('forgot-email')),
      'care@meditree.app',
    );
    await tester.tap(find.text('Send Reset Link →'));
    await tester.pumpAndSettle();

    expect(find.text('A network error occurred.'), findsOneWidget);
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
