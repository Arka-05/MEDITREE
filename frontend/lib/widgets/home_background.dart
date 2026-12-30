import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Resolution-independent medical background used behind the home dashboard.
///
/// Drawn as vectors so it stays crisp on every screen density.
class HomeBackground extends StatelessWidget {
  const HomeBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(
        painter: _HomeBackgroundPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _HomeBackgroundPainter extends CustomPainter {
  const _HomeBackgroundPainter();

  static const double _designWidth = 590;
  static const double _designHeight = 1280;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final double scale = math.max(
      size.width / _designWidth,
      size.height / _designHeight,
    );
    final double offsetX = (size.width - _designWidth * scale) / 2;
    final double offsetY = (size.height - _designHeight * scale) / 2;

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale);
    canvas.clipRect(const Rect.fromLTWH(0, 0, _designWidth, _designHeight));

    _paintBase(canvas);
    _paintBroadWaves(canvas);
    _paintHalftone(canvas, const Offset(452, 272), 160, 148, 9.5, 0.24);
    _paintHalftone(canvas, const Offset(116, 908), 195, 178, 9.5, 0.22);
    _paintHalftone(canvas, const Offset(82, 205), 60, 58, 8.5, 0.16);
    _paintWaveOutlines(canvas);
    _paintGlows(canvas);
    _paintEcgs(canvas);
    _paintPluses(canvas);
    _paintSparkle(canvas, const Offset(542, 1192), 27, 0.7);

    canvas.restore();
  }

  void _paintBase(Canvas canvas) {
    final Rect rect = const Rect.fromLTWH(0, 0, _designWidth, _designHeight);
    final Paint base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFB6E4D8),
          Color(0xFFD7F0E7),
          Color(0xFFC0E8DE),
          Color(0xFFD5EEE9),
          Color(0xFFBCE4DA),
        ],
        stops: [0, 0.2, 0.5, 0.78, 1],
      ).createShader(rect);
    canvas.drawRect(rect, base);

    // Soft highlight clouds for a glossy, layered look.
    _softBlob(canvas, const Offset(320, 40), 300, 170, 0.38);
    _softBlob(canvas, const Offset(490, 210), 180, 190, 0.30);
    _softBlob(canvas, const Offset(40, 520), 170, 240, 0.20);
    _softBlob(canvas, const Offset(470, 1060), 190, 160, 0.26);
  }

  void _softBlob(
    Canvas canvas,
    Offset center,
    double radiusX,
    double radiusY,
    double opacity,
  ) {
    final Rect rect = Rect.fromCenter(
      center: center,
      width: radiusX * 2,
      height: radiusY * 2,
    );
    final Paint paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: opacity),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawOval(rect, paint);
  }

  void _paintBroadWaves(Canvas canvas) {
    // Top-left sweeping translucent ribbon.
    final Path topRibbon = Path()
      ..moveTo(0, 0)
      ..lineTo(590, 0)
      ..lineTo(590, 118)
      ..cubicTo(512, 82, 432, 122, 350, 190)
      ..cubicTo(256, 268, 168, 322, 72, 306)
      ..cubicTo(44, 302, 20, 294, 0, 282)
      ..close();
    canvas.drawPath(
      topRibbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x55FFFFFF), Color(0x22E8FCF6)],
        ).createShader(const Rect.fromLTWH(0, 0, 590, 330)),
    );

    // Ribbon winding from middle-left to upper-right.
    final Path upperRibbon = Path()
      ..moveTo(0, 318)
      ..cubicTo(118, 338, 198, 258, 288, 182)
      ..cubicTo(372, 110, 470, 72, 590, 96)
      ..lineTo(590, 238)
      ..cubicTo(482, 198, 392, 248, 310, 322)
      ..cubicTo(224, 400, 152, 468, 0, 410)
      ..close();
    canvas.drawPath(
      upperRibbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0x2EFFFFFF), Color(0x4AEAFBF6), Color(0x2AFFFFFF)],
        ).createShader(const Rect.fromLTWH(0, 60, 590, 420)),
    );

    // Large pale glow sweeping down from the upper right.
    final Path upperRightGlow = Path()
      ..moveTo(296, 226)
      ..cubicTo(352, 140, 462, 84, 590, 90)
      ..lineTo(590, 322)
      ..cubicTo(520, 266, 440, 280, 386, 356)
      ..cubicTo(340, 418, 322, 470, 286, 512)
      ..cubicTo(274, 414, 278, 304, 296, 226)
      ..close();
    canvas.drawPath(
      upperRightGlow,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x66FFFFFF), Color(0x1FFFFFFF)],
        ).createShader(const Rect.fromLTWH(270, 80, 320, 450)),
    );

    // Middle flowing band that sweeps from the left edge to the right.
    final Path middleBand = Path()
      ..moveTo(0, 446)
      ..cubicTo(92, 430, 156, 500, 242, 532)
      ..cubicTo(336, 568, 410, 614, 492, 654)
      ..cubicTo(532, 674, 562, 682, 590, 678)
      ..lineTo(590, 804)
      ..cubicTo(506, 792, 436, 734, 354, 690)
      ..cubicTo(252, 636, 174, 616, 86, 606)
      ..cubicTo(50, 602, 24, 604, 0, 608)
      ..close();
    canvas.drawPath(
      middleBand,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x1FFFFFFF), Color(0x38FFFFFF), Color(0x1AFFFFFF)],
        ).createShader(const Rect.fromLTWH(0, 430, 590, 380)),
    );

    // Lower ribbon.
    final Path lowerRibbon = Path()
      ..moveTo(0, 786)
      ..cubicTo(88, 732, 168, 796, 250, 838)
      ..cubicTo(342, 886, 430, 880, 500, 804)
      ..cubicTo(538, 762, 564, 736, 590, 724)
      ..lineTo(590, 884)
      ..cubicTo(534, 914, 474, 980, 392, 1012)
      ..cubicTo(294, 1050, 198, 1012, 118, 988)
      ..cubicTo(72, 974, 34, 974, 0, 990)
      ..close();
    canvas.drawPath(
      lowerRibbon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x1CFFFFFF), Color(0x4ADFF7F0), Color(0x26FFFFFF)],
        ).createShader(const Rect.fromLTWH(0, 720, 590, 340)),
    );

    // Light band near the bottom.
    final Path bottomBand = Path()
      ..moveTo(0, 1018)
      ..cubicTo(86, 934, 178, 1006, 270, 1012)
      ..cubicTo(362, 1018, 430, 978, 498, 900)
      ..cubicTo(534, 858, 562, 834, 590, 826)
      ..lineTo(590, 1016)
      ..cubicTo(530, 1050, 466, 1094, 382, 1122)
      ..cubicTo(282, 1156, 184, 1124, 96, 1128)
      ..cubicTo(58, 1130, 26, 1140, 0, 1156)
      ..close();
    canvas.drawPath(
      bottomBand,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x3DFFFFFF), Color(0x24FFFFFF)],
        ).createShader(const Rect.fromLTWH(0, 820, 590, 340)),
    );

    // Very bottom soft wave.
    final Path bottomWave = Path()
      ..moveTo(0, 1162)
      ..cubicTo(86, 1092, 176, 1174, 274, 1186)
      ..cubicTo(372, 1198, 462, 1166, 528, 1118)
      ..cubicTo(552, 1100, 572, 1092, 590, 1090)
      ..lineTo(590, 1280)
      ..lineTo(0, 1280)
      ..close();
    canvas.drawPath(
      bottomWave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x38FFFFFF), Color(0x16FFFFFF)],
        ).createShader(const Rect.fromLTWH(0, 1080, 590, 200)),
    );

    // Bottom-right frosted corner shape.
    final Path bottomCorner = Path()
      ..moveTo(182, 1280)
      ..cubicTo(216, 1192, 316, 1162, 404, 1174)
      ..cubicTo(486, 1186, 544, 1228, 590, 1262)
      ..lineTo(590, 1280)
      ..close();
    canvas.drawPath(
      bottomCorner,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
  }

  void _paintHalftone(
    Canvas canvas,
    Offset center,
    double radiusX,
    double radiusY,
    double spacing,
    double maxAlpha,
  ) {
    final Path clip = Path()
      ..addOval(
        Rect.fromCenter(
          center: center,
          width: radiusX * 2,
          height: radiusY * 2,
        ),
      );
    canvas.save();
    canvas.clipPath(clip);

    final Paint dot = Paint()..color = Colors.white;
    final double startX = center.dx - radiusX;
    final double endX = center.dx + radiusX;
    final double startY = center.dy - radiusY;
    final double endY = center.dy + radiusY;

    for (double x = startX; x <= endX; x += spacing) {
      for (double y = startY; y <= endY; y += spacing) {
        final double nx = (x - center.dx) / radiusX;
        final double ny = (y - center.dy) / radiusY;
        final double distanceSquared = nx * nx + ny * ny;
        if (distanceSquared >= 1) continue;
        final double fade = (1 - distanceSquared).clamp(0.0, 1.0);
        dot.color = Colors.white.withValues(alpha: maxAlpha * fade);
        canvas.drawCircle(Offset(x, y), 1.9, dot);
      }
    }
    canvas.restore();
  }

  void _paintWaveOutlines(Canvas canvas) {
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8
      ..color = Colors.white.withValues(alpha: 0.42);

    final Path topLine = Path()
      ..moveTo(0, 208)
      ..cubicTo(118, 318, 190, 104, 332, 164)
      ..cubicTo(430, 206, 512, 214, 590, 142);
    canvas.drawPath(topLine, line);

    final Path midLine = Path()
      ..moveTo(0, 472)
      ..cubicTo(98, 438, 172, 506, 262, 534)
      ..cubicTo(392, 574, 468, 676, 590, 684);
    canvas.drawPath(
      midLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.28),
    );

    final Path lowerLine = Path()
      ..moveTo(0, 798)
      ..cubicTo(96, 738, 168, 822, 260, 854)
      ..cubicTo(360, 890, 458, 858, 522, 790)
      ..cubicTo(552, 758, 570, 738, 590, 728);
    canvas.drawPath(lowerLine, line);

    final Path lowerSecond = Path()
      ..moveTo(0, 1018)
      ..cubicTo(86, 936, 178, 1008, 270, 1014)
      ..cubicTo(362, 1020, 430, 980, 498, 902)
      ..cubicTo(534, 860, 564, 836, 590, 828);
    canvas.drawPath(
      lowerSecond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.7
        ..color = Colors.white.withValues(alpha: 0.54),
    );

    final Path bottomLine = Path()
      ..moveTo(120, 1280)
      ..cubicTo(164, 1204, 250, 1168, 344, 1174)
      ..cubicTo(432, 1180, 512, 1220, 558, 1262);
    canvas.drawPath(
      bottomLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.44),
    );
  }

  void _paintGlows(Canvas canvas) {
    _bokeh(canvas, const Offset(71, 477), 30, 0.72);
    _bokeh(canvas, const Offset(166, 821), 38, 0.62);
    _bokeh(canvas, const Offset(516, 987), 32, 0.58);
    _bokeh(canvas, const Offset(374, 1100), 16, 0.28);
  }

  void _bokeh(Canvas canvas, Offset center, double radius, double opacity) {
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    final Paint paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: opacity),
          Colors.white.withValues(alpha: opacity * 0.35),
          Colors.white.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  void _paintEcgs(Canvas canvas) {
    _drawEcg(
      canvas,
      Path()
        ..moveTo(388, 143)
        ..lineTo(410, 143)
        ..lineTo(418, 136)
        ..lineTo(428, 147)
        ..lineTo(438, 140)
        ..lineTo(445, 141)
        ..lineTo(455, 54)
        ..lineTo(468, 191)
        ..lineTo(478, 124)
        ..lineTo(487, 137)
        ..lineTo(496, 129)
        ..lineTo(506, 135)
        ..lineTo(518, 139)
        ..lineTo(590, 142),
    );

    _drawEcg(
      canvas,
      Path()
        ..moveTo(0, 398)
        ..lineTo(37, 398)
        ..lineTo(48, 386)
        ..lineTo(60, 404)
        ..lineTo(72, 389)
        ..lineTo(84, 391)
        ..lineTo(94, 321)
        ..lineTo(111, 455)
        ..lineTo(123, 384)
        ..lineTo(134, 398)
        ..lineTo(145, 385)
        ..lineTo(157, 397)
        ..lineTo(186, 398),
    );

    _drawEcg(
      canvas,
      Path()
        ..moveTo(382, 1118)
        ..lineTo(410, 1118)
        ..lineTo(420, 1106)
        ..lineTo(432, 1124)
        ..lineTo(442, 1108)
        ..lineTo(449, 1041)
        ..lineTo(466, 1171)
        ..lineTo(478, 1102)
        ..lineTo(488, 1117)
        ..lineTo(499, 1104)
        ..lineTo(511, 1117)
        ..lineTo(590, 1118),
    );
  }

  void _drawEcg(Canvas canvas, Path path) {
    final Paint glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(path, glow);

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.66);
    canvas.drawPath(path, line);
  }

  void _paintPluses(Canvas canvas) {
    _plus(canvas, const Offset(182, 187), 27, 0.42);
    _plus(canvas, const Offset(466, 205), 17, 0.34);
    _plus(canvas, const Offset(509, 497), 62, 0.44);
    _plus(canvas, const Offset(535, 708), 28, 0.40);
    _plus(canvas, const Offset(516, 884), 57, 0.42);
    _plus(canvas, const Offset(447, 930), 18, 0.36);
    _plus(canvas, const Offset(72, 580), 38, 0.42);
    _plus(canvas, const Offset(100, 680), 52, 0.46);
    _plus(canvas, const Offset(118, 468), 20, 0.34);
    _plus(canvas, const Offset(548, 636), 16, 0.32);
    _plus(canvas, const Offset(354, 1138), 26, 0.40);
  }

  void _plus(Canvas canvas, Offset center, double size, double alpha) {
    final double arm = size * 0.36;
    final Radius radius = Radius.circular(arm * 0.28);
    final Path vertical = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: arm, height: size),
          radius,
        ),
      );
    final Path horizontal = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: size, height: arm),
          radius,
        ),
      );
    final Path plus = Path.combine(
      ui.PathOperation.union,
      vertical,
      horizontal,
    );

    canvas.drawPath(
      plus,
      Paint()
        ..color = Colors.white.withValues(alpha: alpha * 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      plus,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawPath(
      plus,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.48),
    );
  }

  void _paintSparkle(Canvas canvas, Offset center, double size, double alpha) {
    final double cx = center.dx;
    final double cy = center.dy;
    final double r = size;
    final Path star = Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx + r * 0.16, cy - r * 0.16, cx + r, cy)
      ..quadraticBezierTo(cx + r * 0.16, cy + r * 0.16, cx, cy + r)
      ..quadraticBezierTo(cx - r * 0.16, cy + r * 0.16, cx - r, cy)
      ..quadraticBezierTo(cx - r * 0.16, cy - r * 0.16, cx, cy - r)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _HomeBackgroundPainter oldDelegate) => false;
}
