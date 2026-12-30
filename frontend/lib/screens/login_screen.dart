import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/auth_preferences.dart';
import '../models/marketplace_models.dart';
import '../state/marketplace_controller.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_divider.dart';
import '../widgets/auth/auth_google_button.dart';
import '../widgets/auth/auth_primary_button.dart';
import '../widgets/auth/auth_stethoscope_illustration.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/meditree_logo.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.signIn});

  final Future<void> Function({
    required String email,
    required String password,
  })? signIn;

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
  UserRole _selectedRole = UserRole.patient;
  ProviderType _selectedProviderType = ProviderType.doctor;

  @override
  void initState() {
    super.initState();
    _restoreRememberMe();
  }

  Future<void> _restoreRememberMe() async {
    try {
      final savedEmail = await AuthPreferences.savedEmail();
      final remember = await AuthPreferences.rememberMe();
      final savedRole = UserRole.fromValue(await AuthPreferences.savedRole());
      final savedProviderType = ProviderType.fromValue(await AuthPreferences.savedProviderType());
      if (!mounted) return;
      setState(() {
        if (savedEmail != null) _identifierController.text = savedEmail;
        _rememberMe = remember;
        _selectedRole = savedRole;
        _selectedProviderType = savedProviderType;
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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
      await AuthPreferences.saveRole(
        role: _selectedRole.value,
        providerType: _selectedRole == UserRole.provider ? _selectedProviderType.apiValue : null,
      );
      if (!mounted) return;
      final marketplace = MarketplaceScope.maybeOf(context);
      if (marketplace != null) {
        await marketplace.resolveRoleForCurrentUser(
          selectedRole: _selectedRole,
          selectedProviderType: _selectedRole == UserRole.provider ? _selectedProviderType : null,
        );
      }
      if (!mounted) return;
      final state = AppScope.of(context);
      try {
        await state.loadAll();
      } catch (_) {
        // loadAll reports errors via AppState.errorMessage; don't block sign-in.
      }
      if (!mounted) return;
      _showMessage('Signed in successfully.');
      // AppGate in main.dart routes by resolved role once auth state is signed in.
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
    final Size viewport = MediaQuery.sizeOf(context);
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double illustrationHeight = (viewport.height * 0.17).clamp(108.0, 150.0);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const AuthBackground(),
          const AuthDecorations(),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MediTreeLogo(iconSize: 54, titleSize: 25),
                      SizedBox(height: illustrationHeight * 0.1),
                      SizedBox(
                        height: illustrationHeight,
                        child: const Center(
                          child: AuthStethoscopeIllustration(),
                        ),
                      ),
                      SizedBox(height: illustrationHeight * 0.08),
                      AuthCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Welcome Back!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.darkNavy,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Sign in to continue your care journey',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text('Sign in as', style: TextStyle(color: AppColors.darkNavy, fontSize: 12.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final role in UserRole.values)
                                  ChoiceChip(
                                    key: Key('login-role-${role.name}'),
                                    label: Text(role.label),
                                    selected: _selectedRole == role,
                                    onSelected: (_) => setState(() => _selectedRole = role),
                                    selectedColor: AppColors.royal.withValues(alpha: 0.14),
                                    labelStyle: TextStyle(
                                      color: _selectedRole == role ? AppColors.royal : AppColors.mutedNavy,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    side: BorderSide(color: _selectedRole == role ? AppColors.royal : AppColors.border),
                                    showCheckmark: false,
                                  ),
                              ],
                            ),
                            if (_selectedRole == UserRole.provider) ...[
                              const SizedBox(height: 12),
                              DropdownButtonFormField<ProviderType>(
                                key: const Key('login-provider-type'),
                                value: _selectedProviderType,
                                decoration: const InputDecoration(labelText: 'Provider type'),
                                items: [
                                  for (final type in ProviderType.values)
                                    DropdownMenuItem(value: type, child: Text(type.label)),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _selectedProviderType = value);
                                },
                              ),
                            ],
                            const SizedBox(height: 18),
                            AuthTextField(
                              key: const Key('login-email'),
                              controller: _identifierController,
                              focusNode: _identifierFocus,
                              hint: 'Email Address',
                              icon: Icons.mail_outline_rounded,
                              errorText: _identifierError,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              onChanged: _clearIdentifierError,
                              onSubmitted: (_) {
                                FocusScope.of(
                                  context,
                                ).requestFocus(_passwordFocus);
                              },
                            ),
                            const SizedBox(height: 14),
                            AuthTextField(
                              key: const Key('login-password'),
                              controller: _passwordController,
                              focusNode: _passwordFocus,
                              hint: 'Password',
                              icon: Icons.lock_outline_rounded,
                              errorText: _passwordError,
                              obscureText: true,
                              hasVisibilityToggle: true,
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.done,
                              onChanged: _clearPasswordError,
                              onSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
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
                                    foregroundColor: AppColors.deepEmerald,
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
                            const SizedBox(height: 20),
                            AuthPrimaryButton(
                              label: _isSubmitting ? 'Signing in...' : 'Login →',
                              icon: Icons.login_rounded,
                              onPressed: _isSubmitting ? null : () => _submit(),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 13,
                                  color: AppColors.mutedNavy,
                                ),
                                const SizedBox(width: 6),
                                const Flexible(
                                  child: Text(
                                    'Use the email address you registered with.',
                                    style: TextStyle(
                                      color: AppColors.mutedNavy,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const AuthDivider(),
                            const SizedBox(height: 16),
                            AuthGoogleButton(
                              label: 'Continue with Google',
                              onTap: _handleGoogleSignInDemo,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account? ",
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12.8,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextButton(
                            onPressed: _openSignUp,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.deepEmerald,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Sign Up',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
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
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: value,
                onChanged: (bool? next) => onChanged(next ?? false),
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                activeColor: AppColors.royal,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Remember me',
              style: TextStyle(
                color: AppColors.mutedNavy,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
