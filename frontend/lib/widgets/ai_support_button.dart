import 'package:flutter/material.dart';

/// Floating 24x7 AI support shortcut that pops in from the side of the screen.
class AiSupportButton extends StatefulWidget {
  const AiSupportButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<AiSupportButton> createState() => _AiSupportButtonState();
}

class _AiSupportButtonState extends State<AiSupportButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _slide;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _slide = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the shortcut compact while showing the whole badge, including the
    // embedded "24x7 AI Support" label.
    final double buttonSize = MediaQuery.sizeOf(context).width < 360 ? 56 : 62;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = _slide.value;
        final scale = 0.72 + 0.28 * _scale.value;
        return Opacity(
          opacity: (slide * 1.6).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(84 * (1 - slide), 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Tooltip(
        message: '24x7 AI Support',
        child: Semantics(
          button: true,
          label: 'Open 24x7 AI support',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: _pressed ? 0.93 : 1,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              child: Container(
                key: const Key('ai-support-fab'),
                width: buttonSize,
                height: buttonSize,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x5520A87A),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Color(0x44FFFFFF),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/ai_support.png',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
