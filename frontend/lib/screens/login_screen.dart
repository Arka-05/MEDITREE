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
      final savedProviderType = ProviderType.fromValue(
        await AuthPreferences.savedProviderType(),
      );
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
        providerType: _selectedRole == UserRole.provider
            ? _selectedProviderType.apiValue
            : null,
      );
      if (!mounted) return;
      final marketplace = MarketplaceScope.maybeOf(context);
      if (marketplace != null) {
        await marketplace.resolveRoleForCurrentUser(
          selectedRole: _selectedRole,
          selectedProviderType: _selectedRole == UserRole.provider
              ? _selectedProviderType
              : null,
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
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
                      const Text(
                        'Sign in as',
                        style: TextStyle(
                          color: Color(0xFF17323B),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      _RoleSelector(
                        selected: _selectedRole,
                        onChanged: (role) {
                          setState(() => _selectedRole = role);
                        },
                      ),
                      if (_selectedRole == UserRole.provider) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<ProviderType>(
                          key: const Key('login-provider-type'),
                          initialValue: _selectedProviderType,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Provider type',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFD6E4DF),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFF0E9F7C),
                                width: 1.6,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: [
                            for (final type in ProviderType.values)
                              DropdownMenuItem(
                                value: type,
                                child: Text(type.label),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _selectedProviderType = value);
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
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

class _RoleSelector extends StatelessWidget {
  const _RoleSelector({required this.selected, required this.onChanged});

  final UserRole selected;
  final ValueChanged<UserRole> onChanged;

  IconData _iconFor(UserRole role) {
    switch (role) {
      case UserRole.patient:
        return Icons.person_add_alt_1_rounded;
      case UserRole.provider:
        return Icons.medical_services_outlined;
      case UserRole.admin:
        return Icons.verified_user_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF4F1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final role in UserRole.values)
            Expanded(
              child: _RoleSegment(
                key: Key('login-role-${role.name}'),
                label: role.label,
                icon: _iconFor(role),
                selected: selected == role,
                onTap: () => onChanged(role),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleSegment extends StatelessWidget {
  const _RoleSegment({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color foreground = selected ? Colors.white : const Color(0xFF5E727B);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 36,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF12A07F), Color(0xFF0A7F67)],
                )
              : null,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0A7F67).withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: foreground),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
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
