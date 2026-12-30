import 'package:flutter/material.dart';

class AuthDecorations extends StatelessWidget {
  const AuthDecorations({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -8,
            right: -26,
            child: SizedBox(
              width: 170,
              height: 230,
              child: CustomPaint(painter: _BranchPainter(mirror: false)),
            ),
          ),
          Positioned(
            left: -34,
            bottom: -18,
            child: SizedBox(
              width: 170,
              height: 240,
              child: CustomPaint(painter: _BranchPainter(mirror: true)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchPainter extends CustomPainter {
  const _BranchPainter({required this.mirror});

  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    if (mirror) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    final Paint stem = Paint()
      ..color = const Color(0xFFBFE7D7).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    final Path main = Path()
      ..moveTo(size.width * 0.92, size.height * 0.02)
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.28,
        size.width * 0.62,
        size.height * 0.5,
        size.width * 0.38,
        size.height * 0.9,
      );
    canvas.drawPath(main, stem);

    final Path side = Path()
      ..moveTo(size.width * 0.66, size.height * 0.42)
      ..cubicTo(
        size.width * 0.52,
        size.height * 0.34,
        size.width * 0.4,
        size.height * 0.28,
        size.width * 0.22,
        size.height * 0.18,
      );
    canvas.drawPath(side, stem);

    void leaf(Offset center, double radius, double angle, double alpha) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final Path leafPath = Path()
        ..moveTo(-radius, 0)
        ..quadraticBezierTo(0, -radius * 0.62, radius, 0)
        ..quadraticBezierTo(0, radius * 0.62, -radius, 0)
        ..close();
      canvas.drawPath(
        leafPath,
        Paint()..color = const Color(0xFFA9E4CE).withValues(alpha: alpha),
      );
      canvas.restore();
    }

    leaf(Offset(size.width * 0.72, size.height * 0.2), 20, -0.75, 0.34);
    leaf(Offset(size.width * 0.85, size.height * 0.34), 23, 0.55, 0.30);
    leaf(Offset(size.width * 0.58, size.height * 0.42), 19, -0.9, 0.30);
    leaf(Offset(size.width * 0.74, size.height * 0.56), 22, 0.45, 0.26);
    leaf(Offset(size.width * 0.44, size.height * 0.64), 18, -0.85, 0.26);
    leaf(Offset(size.width * 0.58, size.height * 0.76), 19, 0.32, 0.22);
    leaf(Offset(size.width * 0.35, size.height * 0.34), 16, -0.55, 0.28);
    leaf(Offset(size.width * 0.28, size.height * 0.14), 17, 0.25, 0.24);
    leaf(Offset(size.width * 0.45, size.height * 0.88), 16, 0.15, 0.18);

    if (mirror) canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BranchPainter oldDelegate) =>
      oldDelegate.mirror != mirror;
}
