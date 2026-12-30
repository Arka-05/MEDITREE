import 'package:flutter/material.dart';

class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, this.showWaves = true});

  final bool showWaves;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFF9FDFB),
                  Color(0xFFFFFFFF),
                  Color(0xFFF5FBF8),
                ],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
        ),
        if (showWaves)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.95, -0.85),
                  radius: 1.1,
                  colors: [Color(0x3321B894), Color(0x0021B894)],
                ),
              ),
            ),
          ),
        if (showWaves)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(1.05, 0.95),
                  radius: 1.0,
                  colors: [Color(0x2610B981), Color(0x0010B981)],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
