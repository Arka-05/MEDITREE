import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emergency_app/core/app_state.dart';
import 'package:emergency_app/core/auth_preferences.dart';
import 'package:emergency_app/screens/health_onboarding_screen.dart';
import 'package:emergency_app/screens/login_screen.dart';
import 'package:emergency_app/screens/main_shell.dart';
import 'package:emergency_app/screens/sign_up_screen.dart';
import 'package:emergency_app/widgets/auth/auth_card.dart';
import 'package:emergency_app/widgets/auth/auth_decorations.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const phoneSmall = Size(360, 640);
  const phoneLarge = Size(390, 844);

  const surfaces = <(Size, double)>[
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (phoneSmall, 1.0),
    (phoneSmall, 1.3),
    (phoneSmall, 2.0),
    (phoneLarge, 1.0),
    (phoneLarge, 2.0),
    (Size(844, 390), 1.0),
    (Size(844, 390), 1.3),
  ];

  Future<void> configureSurface(
    WidgetTester tester, {
    required Size size,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
  }

  void resetSurface(WidgetTester tester) {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  }

  Future<void> pumpSignUp(
    WidgetTester tester, {
    double keyboardInset = 0,
    AppState? state,
    Future<void> Function({
      required String name,
      required String email,
      required String password,
    })? createAccount,
  }) async {
    await tester.pumpWidget(
      AppScope(
        state: state ?? AppState(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(viewInsets: EdgeInsets.only(bottom: keyboardInset)),
              child: SignUpScreen(createAccount: createAccount),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpLoginThenSignUp(WidgetTester tester) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
  }

  Future<void> fillForm(
    WidgetTester tester, {
    String name = 'Aritra Sen',
    String email = 'care@meditree.app',
    String phone = '9812345678',
    String password = 'Secret123',
    String confirm = 'Secret123',
  }) async {
    await tester.enterText(find.byKey(const Key('signup-name')), name);
    await tester.enterText(find.byKey(const Key('signup-email')), email);
    await tester.enterText(find.byKey(const Key('signup-phone')), phone);
    await tester.enterText(find.byKey(const Key('signup-password')), password);
    await tester.enterText(
      find.byKey(const Key('signup-confirm-password')),
      confirm,
    );
  }

  testWidgets('renders branding, heading and all five fields', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);

    expect(find.byKey(const Key('signup-back')), findsOneWidget);
    expect(find.text('MediTree'), findsOneWidget);
    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.text('Join MediTree for better health care'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(5));
    expect(find.byType(AuthDecorations), findsOneWidget);
    expect(find.byType(AuthCard), findsOneWidget);
    expect(find.text('Sign Up →'), findsOneWidget);
    expect(find.text('or sign up with'), findsOneWidget);
    expect(find.text('Already have an account? '), findsOneWidget);
    expect(find.text('Login →'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back button returns to the previous screen', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpLoginThenSignUp(tester);
    expect(find.byType(SignUpScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('signup-back')));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty submit shows all inline validation errors', (
    tester,
  ) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);
    await tester.ensureVisible(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signup-submit')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Full name is required'), findsOneWidget);
    expect(find.text('Email address is required'), findsOneWidget);
    expect(find.text('Phone number is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    expect(find.text('Please confirm your password'), findsOneWidget);
    expect(find.byType(SignUpScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid email and phone are rejected', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);
    await fillForm(tester, email: 'not-an-email', phone: '1234567890');
    await tester.ensureVisible(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signup-submit')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(
      find.text('Enter a valid 10-digit Indian mobile number'),
      findsOneWidget,
    );
    expect(find.byType(SignUpScreen), findsOneWidget);
  });

  testWidgets('short password and mismatched confirmation are rejected', (
    tester,
  ) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);
    await fillForm(tester, password: 'Abc1', confirm: 'different123');
    await tester.ensureVisible(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signup-submit')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.byType(SignUpScreen), findsOneWidget);
  });

  testWidgets('both password visibility toggles work', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);

    final Finder password = find.descendant(
      of: find.byKey(const Key('signup-password')),
      matching: find.byType(TextField),
    );
    final Finder confirm = find.descendant(
      of: find.byKey(const Key('signup-confirm-password')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    expect(tester.widget<TextField>(confirm).obscureText, isTrue);

    await tester.tap(
      find.byKey(const Key('signup-password-visibility-toggle')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);

    await tester.tap(find.byKey(const Key('signup-confirm-visibility-toggle')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(confirm).obscureText, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google registration shows demo feedback', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);
    await tester.ensureVisible(find.byTooltip('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Google sign-up is coming soon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login link returns to the login screen', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester);
    await tester.ensureVisible(find.text('Login →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login →'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
  });

  testWidgets('valid registration enters the app and remembers the user', (
    tester,
  ) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));
    final created = <(String, String, String)>[];
    final state = AppState();
    await pumpSignUp(
      tester,
      state: state,
      createAccount: ({
        required String name,
        required String email,
        required String password,
      }) async {
        created.add((name, email, password));
      },
    );
    await fillForm(tester);
    await tester.ensureVisible(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpAndSettle();

    expect(created, [('Aritra Sen', 'care@meditree.app', 'Secret123')]);
    expect(await AuthPreferences.rememberMe(), isTrue);
    expect(await AuthPreferences.savedEmail(), 'care@meditree.app');
    expect(state.user.name, 'Aritra Sen');
    expect(state.user.phone, '+91 9812345678');
    expect(state.user.height, isEmpty);
    expect(state.user.weight, isEmpty);
    expect(state.user.allergies, isEmpty);
    expect(find.text('Account created successfully.'), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.byType(HealthOnboardingScreen), findsOneWidget);
  });

  testWidgets('health onboarding skips and enters patient home', (tester) async {
    await configureSurface(tester, size: phoneLarge);
    addTearDown(() => resetSurface(tester));

    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: MaterialApp(
          home: HealthOnboardingScreen(
            name: 'Aritra Sen',
            email: 'care@meditree.app',
            phone: '+91 9812345678',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your health, your way'), findsOneWidget);
    expect(find.text('Save & Continue'), findsOneWidget);
    expect(find.text('Skip for now'), findsNWidgets(2));

    await tester.ensureVisible(find.byKey(const Key('health-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('health-skip')));
    await tester.pumpAndSettle();

    expect(find.byType(HealthOnboardingScreen), findsNothing);
    expect(find.byType(MainShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('layout handles keyboard inset without overflow', (tester) async {
    await configureSurface(tester, size: phoneSmall);
    addTearDown(() => resetSurface(tester));

    await pumpSignUp(tester, keyboardInset: 320);

    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in surfaces) {
    final width = size.width.toInt();
    final height = size.height.toInt();

    testWidgets(
      'sign up lays out without overflow at ${width}x$height @ ${scale}x text',
      (tester) async {
        await configureSurface(tester, size: size, textScale: scale);
        addTearDown(() => resetSurface(tester));

        await pumpSignUp(tester);

        expect(find.text('Create Your Account'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(5));
        expect(find.text('Sign Up →'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
