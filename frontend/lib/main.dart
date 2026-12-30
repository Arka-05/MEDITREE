import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'core/auth_preferences.dart';
import 'firebase_options.dart';
import 'models/marketplace_models.dart';
import 'screens/admin/admin_panel_shell.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/provider/provider_portal_shell.dart';
import 'state/marketplace_controller.dart';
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
  runApp(HealthcareApp(initialState: AppState(), marketplaceController: MarketplaceController()));
}

class HealthcareApp extends StatefulWidget {
  const HealthcareApp({
    super.key,
    this.initialState,
    this.marketplaceController,
    this.authStateChanges,
    this.currentUser,
    this.signOut,
  });

  final AppState? initialState;
  final MarketplaceController? marketplaceController;
  final Stream<User?> Function()? authStateChanges;
  final User? Function()? currentUser;
  final Future<void> Function()? signOut;

  @override
  State<HealthcareApp> createState() => _HealthcareAppState();
}

class _HealthcareAppState extends State<HealthcareApp> {
  late final AppState _state;
  late final MarketplaceController _marketplace;
  late final Stream<User?> _authStream;
  StreamSubscription<User?>? _authSubscription;
  bool _authChecked = false;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState ?? AppState();
    _marketplace = widget.marketplaceController ?? MarketplaceController();
    _authStream = widget.authStateChanges?.call() ??
        FirebaseAuth.instance.authStateChanges();
    _authSubscription = _authStream.listen((user) {
      if (user == null) {
        _state.clear();
        _marketplace.clearSession();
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
        await AuthPreferences.clearSession();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _authChecked = true);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _state.dispose();
    _marketplace.dispose();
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
      child: MarketplaceScope(
        controller: _marketplace,
        child: StreamBuilder<User?>(
          stream: _authStream,
          initialData:
              widget.currentUser?.call() ?? FirebaseAuth.instance.currentUser,
          builder: (context, snapshot) {
            final user = snapshot.data;
            return MaterialApp(
              title: 'MediTree',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              themeMode: ThemeMode.light,
              home: user == null ? const LoginScreen() : RoleGate(user: user),
            );
          },
        ),
      ),
    );
  }
}

class RoleGate extends StatefulWidget {
  const RoleGate({super.key, required this.user});
  final User user;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  Future<void>? _future;
  String? _uid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureResolved();
  }

  @override
  void didUpdateWidget(covariant RoleGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) _ensureResolved(force: true);
  }

  void _ensureResolved({bool force = false}) {
    if (!force && _uid == widget.user.uid && _future != null) return;
    _uid = widget.user.uid;
    final controller = MarketplaceScope.of(context);
    _future = controller.resolveRoleForCurrentUser(user: widget.user);
  }

  @override
  Widget build(BuildContext context) {
    final controller = MarketplaceScope.of(context);
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting || controller.isResolvingRole;
        if (waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        switch (controller.role) {
          case UserRole.admin:
            return const AdminPanelShell();
          case UserRole.provider:
            return const ProviderPortalShell();
          case UserRole.patient:
            return const MainShell();
        }
      },
    );
  }
}
