import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../widgets/auth/auth_background.dart';
import '../widgets/auth/auth_card.dart';
import '../widgets/auth/auth_decorations.dart';
import '../widgets/auth/auth_primary_button.dart';
import '../widgets/auth/auth_text_field.dart';
import '../widgets/auth/meditree_logo.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.sendPasswordResetEmail});

  final Future<void> Function({required String email})? sendPasswordResetEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  bool _isSubmitting = false;
  String? _emailError;

  @override
  void dispose() {
    _emailFocus.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final String email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() => _emailError = 'Email address is required');
      _showMessage('Please enter your email address.');
      return;
    }

    final bool valid = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
    setState(() {
      _emailError = valid ? null : 'Enter a valid email address';
    });
    if (_emailError != null) return;
    if (!mounted) return;

    setState(() => _isSubmitting = true);
    try {
      if (widget.sendPasswordResetEmail != null) {
        await widget.sendPasswordResetEmail!(email: email);
      } else {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      }
      if (!mounted) return;
      _showMessage(
        'If an account exists for this email, a reset link has been sent. Check Inbox/Spam.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showMessage(e.message ?? 'Could not send reset link.');
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not send reset link.');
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
                            backgroundColor: Colors.white.withValues(alpha: 0.8),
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
                                if (_emailError != null) {
                                  setState(() => _emailError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 20),
                            AuthPrimaryButton(
                              label: _isSubmitting
                                  ? 'Sending...'
                                  : 'Send Reset Link →',
                              onPressed: _isSubmitting ? null : _submit,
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
