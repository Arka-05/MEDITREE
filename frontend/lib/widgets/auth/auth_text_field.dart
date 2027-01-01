import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';

class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    this.label,
    this.errorText,
    this.obscureText = false,
    this.hasVisibilityToggle = false,
    this.visibilityToggleKey = const Key('password-visibility-toggle'),
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.autofillHints,
    this.inputFormatters,
    this.maxLength,
    this.counterText,
    this.prefixText,
    this.prefixStyle,
    this.enabled = true,
    this.autocorrect = true,
    this.enableSuggestions = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData icon;
  final String? label;
  final String? errorText;
  final bool obscureText;
  final bool hasVisibilityToggle;
  final Key visibilityToggleKey;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final String? counterText;
  final String? prefixText;
  final TextStyle? prefixStyle;
  final bool enabled;
  final bool autocorrect;
  final bool enableSuggestions;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  late bool _obscured;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    widget.focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant AuthTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.obscureText != widget.obscureText) {
      _obscured = widget.obscureText;
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final bool focused = widget.focusNode.hasFocus;
    final bool hasError = widget.errorText != null;
    final Color borderColor = hasError
        ? AppColors.danger
        : focused
        ? const Color(0xFF0E9F7C)
        : const Color(0xFFD6E4DF);
    final Color iconColor = hasError
        ? AppColors.danger
        : focused
        ? const Color(0xFF0E9F7C)
        : const Color(0xFF8FA1A8);

    final Widget? suffix = widget.hasVisibilityToggle
        ? IconButton(
            key: widget.visibilityToggleKey,
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              _obscured
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 19,
              color: const Color(0xFF84969E),
            ),
            onPressed: () => setState(() => _obscured = !_obscured),
          )
        : null;

    final Widget field = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: focused || hasError ? 1.6 : 1.1,
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: const Color(0xFF0E9F7C).withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        obscureText: _obscured,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        autofillHints: widget.autofillHints,
        inputFormatters: widget.inputFormatters,
        maxLength: widget.maxLength,
        enabled: widget.enabled,
        autocorrect: widget.autocorrect,
        enableSuggestions: widget.enableSuggestions,
        cursorColor: const Color(0xFF0E9F7C),
        style: const TextStyle(
          color: Color(0xFF17323B),
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: widget.errorText,
          errorMaxLines: 2,
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          counterText: widget.counterText ?? (widget.maxLength != null ? '' : null),
          prefixText: widget.prefixText,
          prefixStyle: widget.prefixStyle ??
              const TextStyle(
                color: Color(0xFF17323B),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 15,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 13, right: 8),
            child: Icon(widget.icon, size: 19, color: iconColor),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 40,
          ),
          suffixIcon: suffix,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 40,
          ),
          hintStyle: const TextStyle(
            color: Color(0xFF9AA9B1),
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
          errorStyle: const TextStyle(
            color: AppColors.danger,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    if (widget.label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label!,
          style: const TextStyle(
            color: Color(0xFF17323B),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        field,
      ],
    );
  }
}
