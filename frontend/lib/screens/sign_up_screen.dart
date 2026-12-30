import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/auth_preferences.dart';
import '../services/api_service.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_divider.dart';
import '../widgets/auth/auth_social_buttons.dart';
import '../widgets/auth/auth_primary_button.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/meditree_logo.dart';
import 'main_shell.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.createAccount});

  final Future<void> Function({
    required String name,
    required String email,
    required String password,
  })?
  createAccount;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  bool _isSubmitting = false;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _nameFocus.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _focus(FocusNode node) => FocusScope.of(context).requestFocus(node);

  void _goBack() {
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  void _handleGoogleSignUp() {
    _showMessage('Google sign-up is coming soon');
  }

  Future<void> _submit() async {
    final String name = _nameController.text.trim();
    final String email = _emailController.text.trim();
    final String phone = _phoneController.text.trim();
    final String password = _passwordController.text;
    final String confirm = _confirmController.text;

    final bool validEmail = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(email);
    final bool validPhone =
        RegExp(r'^\+?[\d\s-]{7,15}$').hasMatch(phone) &&
        phone.replaceAll(RegExp(r'\D'), '').length >= 7;

    setState(() {
      _nameError = name.isEmpty ? 'Full name is required' : null;
      _emailError = email.isEmpty
          ? 'Email address is required'
          : validEmail
          ? null
          : 'Enter a valid email address';
      _phoneError = phone.isEmpty
          ? 'Phone number is required'
          : validPhone
          ? null
          : 'Enter a valid phone number';
      _passwordError = password.isEmpty
          ? 'Password is required'
          : password.length < 6
          ? 'Password must be at least 6 characters'
          : null;
      _confirmError = confirm.isEmpty
          ? 'Please confirm your password'
          : confirm != password
          ? 'Passwords do not match'
          : null;
    });

    if (_nameError != null ||
        _emailError != null ||
        _phoneError != null ||
        _passwordError != null ||
        _confirmError != null) {
      _showMessage('Please check the highlighted fields');
      return;
    }
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      if (widget.createAccount != null) {
        await widget.createAccount!(
          name: name,
          email: email,
          password: password,
        );
      } else {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        await credential.user?.updateDisplayName(name);
      }
      if (!mounted) return;
      await AuthPreferences.save(rememberMe: true, email: email);
      if (!mounted) return;
      try {
        await ApiService.updateProfile({
          'name': name,
          'email': email,
          'phone': phone,
          'address': '',
          'bloodGroup': '',
          'height': '',
          'weight': '',
          'allergies': '',
        });
      } catch (_) {
        // Profile will be created on first load; continue to home.
      }
      if (!mounted) return;
      final state = AppScope.of(context);
      try {
        await state.loadAll();
      } catch (_) {}
      if (!mounted) return;
      _showMessage('Account created successfully.');
      Navigator.of(
        context,
      ).pushAndRemoveUntil(premiumRoute(const MainShell()), (route) => false);
    } on FirebaseAuthException catch (e) {
      _showMessage(_friendlyAuthError(e));
    } catch (_) {
      _showMessage('Unable to create account. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return e.message ?? 'Unable to create account. Please try again.';
    }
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
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          const MediTreeLogo(iconSize: 104, titleSize: 26),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _BackButton(onPressed: _goBack),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Create Your Account',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF122F38),
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Join MediTree for better health care',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF6E8089),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 20),
                      AuthCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AuthTextField(
                              key: const Key('signup-name'),
                              controller: _nameController,
                              focusNode: _nameFocus,
                              label: 'Full Name',
                              hint: 'Enter your full name',
                              icon: Icons.person_outline_rounded,
                              errorText: _nameError,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              onSubmitted: (_) => _focus(_emailFocus),
                            ),
                            const SizedBox(height: 12),
                            AuthTextField(
                              key: const Key('signup-email'),
                              controller: _emailController,
                              focusNode: _emailFocus,
                              label: 'Email Address',
                              hint: 'Enter your email address',
                              icon: Icons.mail_outline_rounded,
                              errorText: _emailError,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              onSubmitted: (_) => _focus(_phoneFocus),
                            ),
                            const SizedBox(height: 12),
                            AuthTextField(
                              key: const Key('signup-phone'),
                              controller: _phoneController,
                              focusNode: _phoneFocus,
                              label: 'Phone Number',
                              hint: 'Enter your phone number',
                              icon: Icons.phone_outlined,
                              errorText: _phoneError,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              onSubmitted: (_) => _focus(_passwordFocus),
                            ),
                            const SizedBox(height: 12),
                            AuthTextField(
                              key: const Key('signup-password'),
                              controller: _passwordController,
                              focusNode: _passwordFocus,
                              label: 'Password',
                              hint: 'Create a password',
                              icon: Icons.lock_outline_rounded,
                              errorText: _passwordError,
                              obscureText: true,
                              hasVisibilityToggle: true,
                              visibilityToggleKey: const Key(
                                'signup-password-visibility-toggle',
                              ),
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => _focus(_confirmFocus),
                            ),
                            const SizedBox(height: 12),
                            AuthTextField(
                              key: const Key('signup-confirm-password'),
                              controller: _confirmController,
                              focusNode: _confirmFocus,
                              label: 'Confirm Password',
                              hint: 'Re-enter your password',
                              icon: Icons.lock_outline_rounded,
                              errorText: _confirmError,
                              obscureText: true,
                              hasVisibilityToggle: true,
                              visibilityToggleKey: const Key(
                                'signup-confirm-visibility-toggle',
                              ),
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 18),
                            AuthPrimaryButton(
                              label: _isSubmitting
                                  ? 'Creating account...'
                                  : 'Sign Up →',
                              onPressed: _isSubmitting ? null : () => _submit(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      const AuthDivider(label: 'or sign up with'),
                      const SizedBox(height: 16),
                      AuthSocialButtons(
                        onGoogle: _handleGoogleSignUp,
                        onApple: _handleGoogleSignUp,
                        onFaceId: _handleGoogleSignUp,
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Already have an account? ',
                            style: TextStyle(
                              color: Color(0xFF445A64),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextButton(
                            onPressed: _goBack,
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
                              'Login →',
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

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(
        side: BorderSide(color: Color(0xFFDCE8E4), width: 1.1),
      ),
      elevation: 0,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF17323B),
            size: 17,
          ),
        ),
      ),
    );
  }
}
