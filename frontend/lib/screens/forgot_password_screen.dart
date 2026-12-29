import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_primary_button.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/meditree_logo.dart';

typedef PasswordResetSender = Future<void> Function(String email);

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.sendPasswordReset});

  final PasswordResetSender? sendPasswordReset;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  String? _emailError;
  String? _successMessage;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailFocus.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _defaultSendReset(String email) {
    return FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'Network error. Check your connection and try again.';
        case 'user-not-found':
          return 'No account was found for that email address.';
        default:
          return 'Unable to send the reset email. Please try again.';
      }
    }
    return 'Unable to send the reset email. Please try again.';
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final String email = _emailController.text.trim();
    final bool valid = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(email);

    setState(() {
      _emailError = email.isEmpty
          ? 'Email address is required'
          : valid
          ? null
          : 'Enter a valid email address';
      _successMessage = null;
    });

    if (_emailError != null) return;

    setState(() => _isSubmitting = true);
    try {
      final sender = widget.sendPasswordReset ?? _defaultSendReset;
      await sender(email);
      if (!mounted) return;
      const message =
          'Password reset link sent. Check your inbox and spam folder.';
      setState(() => _successMessage = message);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      final message = _friendlyError(error);
      setState(() => _emailError = message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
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
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          key: const Key('forgot-password-back'),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: AppColors.darkNavy,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.8,
                            ),
                            foregroundColor: AppColors.darkNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const MediTreeLogo(iconSize: 50, titleSize: 24),
                      const SizedBox(height: 26),
                      AuthCard(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Reset Your Password',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.darkNavy,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 7),
                            const Text(
                              "Enter your email and we'll send reset instructions",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 24),
                            AuthTextField(
                              key: const Key('forgot-email'),
                              controller: _emailController,
                              focusNode: _emailFocus,
                              hint: 'Email Address',
                              icon: Icons.mail_outline_rounded,
                              errorText: _emailError,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              onChanged: (_) {
                                if (_emailError != null ||
                                    _successMessage != null) {
                                  setState(() {
                                    _emailError = null;
                                    _successMessage = null;
                                  });
                                }
                              },
                            ),
                            if (_successMessage != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _successMessage!,
                                      style: const TextStyle(
                                        color: AppColors.success,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 20),
                            AuthPrimaryButton(
                              label: _isSubmitting
                                  ? 'Sending...'
                                  : 'Send Reset Link →',
                              onPressed: _isSubmitting ? null : _submit,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 13,
                                  color: AppColors.mutedNavy,
                                ),
                                const SizedBox(width: 6),
                                const Flexible(
                                  child: Text(
                                    'A secure reset link will be sent to your registered email',
                                    style: TextStyle(
                                      color: AppColors.mutedNavy,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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
