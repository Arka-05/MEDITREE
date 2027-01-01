import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/auth_preferences.dart';
import '../services/api_service.dart';
import '../state/marketplace_controller.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_divider.dart';
import '../widgets/auth/auth_social_buttons.dart';
import '../widgets/auth/auth_primary_button.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/meditree_logo.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.signIn});

  final Future<void> Function({
    required String email,
    required String password,
  })?
  signIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _emailPattern = RegExp(
    r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
  );

  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _identifierFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  bool _rememberMe = false;
  bool _isSubmitting = false;
  String? _identifierError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _restoreRememberMe();
    _warmUpBackend();
  }

  void _warmUpBackend() {
    unawaited(() async {
      try {
        await http
            .get(Uri.parse('${ApiService.baseUrl}/health'))
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }());
  }

  Future<void> _restoreRememberMe() async {
    try {
      final savedEmail = await AuthPreferences.savedEmail();
      final remember = await AuthPreferences.rememberMe();
      if (!mounted) return;
      setState(() {
        if (savedEmail != null) _identifierController.text = savedEmail;
        _rememberMe = remember;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _identifierFocus.dispose();
    _passwordFocus.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _clearIdentifierError(String _) {
    if (_identifierError != null) {
      setState(() => _identifierError = null);
    }
  }

  void _clearPasswordError(String _) {
    if (_passwordError != null) {
      setState(() => _passwordError = null);
    }
  }

  Future<void> _submit() async {
    final String identifier = _identifierController.text.trim();
    final String password = _passwordController.text;

    setState(() {
      _identifierError = identifier.isEmpty
          ? 'Email address is required'
          : _emailPattern.hasMatch(identifier)
          ? null
          : 'Enter a valid email address';
      _passwordError = password.isEmpty
          ? 'Password is required'
          : password.length < 6
          ? 'Password must be at least 6 characters'
          : null;
    });

    if (_identifierError != null || _passwordError != null) return;
    if (!mounted || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    MarketplaceScope.maybeOf(context)?.clearAuthError();
    try {
      if (widget.signIn != null) {
        await widget.signIn!(email: identifier, password: password);
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: identifier,
          password: password,
        );
      }
      if (!mounted) return;
      await AuthPreferences.save(
        rememberMe: _rememberMe,
        email: _rememberMe ? identifier : null,
      );
      if (!mounted) return;
      final state = AppScope.of(context);
      try {
        await state.loadAll();
      } catch (_) {
        // loadAll reports errors via AppState.errorMessage; don't block sign-in.
      }
      if (!mounted) return;
      _showMessage('Signed in successfully.');
      // AppGate in main.dart resolves /api/me and routes by server role.
    } on FirebaseAuthException catch (e) {
      _showMessage(_friendlyAuthError(e));
    } catch (_) {
      _showMessage('Unable to sign in. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return e.message ?? 'Unable to sign in. Please try again.';
    }
  }

  void _handleGoogleSignInDemo() {
    _showMessage('Google authentication is not configured yet — demo mode');
  }

  void _openForgotPassword() {
    Navigator.of(context).push(premiumRoute(const ForgotPasswordScreen()));
  }

  void _openSignUp() {
    Navigator.of(context).push(premiumRoute(const SignUpScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final marketplace = MarketplaceScope.maybeOf(context);
    final authError = marketplace?.authErrorMessage;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const AuthBackground(),
          const AuthDecorations(),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, 14, 22, 22 + bottomInset),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MediTreeLogo(iconSize: 112, titleSize: 26),
                      const SizedBox(height: 22),
                      const Text(
                        'Welcome Back!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF122F38),
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Sign in to continue your care journey',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF6E8089),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (authError != null && authError.isNotEmpty) ...[
                        Container(
                          key: const Key('login-auth-error-banner'),
                          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.block_rounded,
                                color: AppColors.danger,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  authError,
                                  style: const TextStyle(
                                    color: AppColors.danger,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.danger,
                                  size: 18,
                                ),
                                onPressed: () => marketplace?.clearAuthError(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      AuthCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AuthTextField(
                              key: const Key('login-email'),
                              controller: _identifierController,
                              focusNode: _identifierFocus,
                              label: 'Email Address',
                              hint: 'Enter your email address',
                              icon: Icons.mail_outline_rounded,
                              errorText: _identifierError,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              onChanged: _clearIdentifierError,
                              onSubmitted: (_) {
                                FocusScope.of(context)
                                    .requestFocus(_passwordFocus);
                              },
                            ),
                            const SizedBox(height: 13),
                            AuthTextField(
                              key: const Key('login-password'),
                              controller: _passwordController,
                              focusNode: _passwordFocus,
                              label: 'Password',
                              hint: 'Enter your password',
                              icon: Icons.lock_outline_rounded,
                              errorText: _passwordError,
                              obscureText: true,
                              hasVisibilityToggle: true,
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onChanged: _clearPasswordError,
                              onSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              children: [
                                _RememberMe(
                                  value: _rememberMe,
                                  onChanged: (bool value) {
                                    setState(() => _rememberMe = value);
                                  },
                                ),
                                TextButton(
                                  onPressed: _openForgotPassword,
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF0C8A6D),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            AuthPrimaryButton(
                              label: _isSubmitting
                                  ? 'Signing in...'
                                  : 'Login →',
                              onPressed: _isSubmitting ? null : () => _submit(),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Use the email address you registered with.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF7B8D95),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      const AuthDivider(label: 'or sign in with'),
                      const SizedBox(height: 16),
                      AuthSocialButtons(
                        onGoogle: _handleGoogleSignInDemo,
                        onApple: _handleGoogleSignInDemo,
                        onFaceId: _handleGoogleSignInDemo,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'New to MediTree? ',
                            style: TextStyle(
                              color: Color(0xFF445A64),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextButton(
                            onPressed: _openSignUp,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0C8A6D),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Sign Up',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RememberMe extends StatelessWidget {
  const _RememberMe({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: value,
                onChanged: (bool? next) => onChanged(next ?? false),
                side: const BorderSide(color: Color(0xFFCBD8D4), width: 1.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                activeColor: const Color(0xFF0E9F7C),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 7),
            const Flexible(
              child: Text(
                'Remember me',
                style: TextStyle(
                  color: Color(0xFF445A64),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

