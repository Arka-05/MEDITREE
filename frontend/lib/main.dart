import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'core/auth_preferences.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'widgets/auth/meditree_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(HealthcareApp(initialState: AppState()));
}

class HealthcareApp extends StatefulWidget {
  const HealthcareApp({
    super.key,
    this.initialState,
    this.authStateChanges,
    this.currentUser,
    this.signOut,
  });

  final AppState? initialState;
  final Stream<User?> Function()? authStateChanges;
  final User? Function()? currentUser;
  final Future<void> Function()? signOut;

  @override
  State<HealthcareApp> createState() => _HealthcareAppState();
}

class _HealthcareAppState extends State<HealthcareApp> {
  late final AppState _state;
  late final Stream<User?> _authStream;
  StreamSubscription<User?>? _authSubscription;
  bool _authChecked = false;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState ?? AppState();
    _authStream = widget.authStateChanges?.call() ??
        FirebaseAuth.instance.authStateChanges();
    _authSubscription = _authStream.listen((user) {
      if (user == null) {
        _state.clear();
      }
    });
    _enforceRememberMe();
  }

  Future<void> _enforceRememberMe() async {
    try {
      await _authStream.first.timeout(
        const Duration(seconds: 5),
        onTimeout: () =>
            widget.currentUser?.call() ?? FirebaseAuth.instance.currentUser,
      );
      final user =
          widget.currentUser?.call() ?? FirebaseAuth.instance.currentUser;
      final rememberMe = await AuthPreferences.rememberMe();
      if (!mounted) return;
      if (!rememberMe && user != null) {
        if (widget.signOut != null) {
          await widget.signOut!();
        } else {
          await FirebaseAuth.instance.signOut();
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _authChecked = true);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_authChecked) {
      return const MaterialApp(
        title: 'MediTree',
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: Center(child: MediTreeLogo(iconSize: 54, titleSize: 25)),
        ),
      );
    }
    return AppScope(
      state: _state,
      child: StreamBuilder<User?>(
        stream: _authStream,
        initialData:
            widget.currentUser?.call() ?? FirebaseAuth.instance.currentUser,
        builder: (context, snapshot) {
          return MaterialApp(
            title: 'MediTree',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            themeMode: ThemeMode.light,
            home: snapshot.hasData ? const MainShell() : const LoginScreen(),
          );
        },
      ),
    );
  }
}
