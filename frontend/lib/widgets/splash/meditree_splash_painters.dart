import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class SplashColors {
  static const Color bgTop = Color(0xFFE2FAF1);
  static const Color bgBottom = Color(0xFFF5FFFB);
  static const Color deepTeal = Color(0xFF0B4A4A);
  static const Color deepTealFold = Color(0xFF073A3B);
  static const Color stethoscopeTeal = Color(0xFF0C5855);
  static const Color emerald = Color(0xFF06A168);
  static const Color emeraldBright = Color(0xFF19BF82);
  static const Color mintGlow = Color(0xFF8CEAD0);
  static const Color waveMint = Color(0xFFA7ECD4);
  static const Color waveEmerald = Color(0xFF0BB176);
  static const Color waveEcgMint = Color(0xFF7CF5CC);
  static const Color crossMint = Color(0xFF56C9A5);
  static const Color taglineTeal = Color(0xFF1F6663);
}

Path _extractTrimmedPath(Path source, double progress) {
  final clamped = progress.clamp(0.0, 1.0);
  if (clamped <= 0.0) return Path();
  if (clamped >= 1.0) return source;

  final metrics = source.computeMetrics(forceClosed: false).toList();
  if (metrics.isEmpty) return Path();

  double totalLength = 0.0;
  for (final metric in metrics) {
    totalLength += metric.length;
  }
  double remaining = totalLength * clamped;
  final result = Path();

  for (final metric in metrics) {
    if (remaining <= 0.0) break;
    final segment = remaining < metric.length ? remaining : metric.length;
    result.addPath(metric.extractPath(0.0, segment), Offset.zero);
    remaining -= segment;
  }
  return result;
}

/// Rounded-square MediTree logo badge reusing the real app icon asset.
/// Uses a smooth rounded clip and slight zoom/alignment offset to crop out
/// the faint black marks along the outer right edge of `app_icon.png` while
/// keeping the leaves, wordmark, and outer rim clean and legible.
class MediTreeEmblem extends StatelessWidget {
  const MediTreeEmblem({super.key, this.size = 58});

  static const String assetPath = 'assets/icon/app_icon.png';
  static const double cornerRadiusFactor = 0.22;
  static const double imageScale = 1.06;
  static const Alignment imageAlignment = Alignment(-0.04, 0.0);

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * cornerRadiusFactor);
    final innerRadius = BorderRadius.circular(
      math.max(0.0, size * cornerRadiusFactor - 1.2),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(
          color: SplashColors.emerald.withValues(alpha: 0.24),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: SplashColors.deepTeal.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
          BoxShadow(
            color: SplashColors.emerald.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: innerRadius,
        clipBehavior: Clip.antiAlias,
        child: Transform.scale(
          scale: imageScale,
          alignment: imageAlignment,
          child: Image.asset(
            assetPath,
            width: size,
            height: size,
            fit: BoxFit.cover,
            alignment: imageAlignment,
            filterQuality: FilterQuality.high,
            isAntiAlias: true,
            errorBuilder: (context, error, stackTrace) => ColoredBox(
              color: SplashColors.bgTop,
              child: Center(
                child: Icon(
                  Icons.local_hospital_rounded,
                  color: SplashColors.emerald,
                  size: size * 0.54,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 4 subtle rounded translucent mint "+" crosses scattered in the outer margins.
class SplashCrossesPainter extends CustomPainter {
  const SplashCrossesPainter({required this.opacity});

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = (0.20 * opacity).clamp(0.0, 1.0);
    if (alpha <= 0.001) return;

    final paint = Paint()
      ..color = SplashColors.crossMint.withValues(alpha: alpha)
      ..style = PaintingStyle.fill;

    // Top-right, mid-left, mid-right near stethoscope, lower-left above waves.
    _drawCross(canvas, paint, size.width * 0.87, size.height * 0.125, 28);
    _drawCross(canvas, paint, size.width * 0.11, size.height * 0.355, 22);
    _drawCross(canvas, paint, size.width * 0.895, size.height * 0.555, 19);
    _drawCross(canvas, paint, size.width * 0.135, size.height * 0.71, 25);
  }

  void _drawCross(
    Canvas canvas,
    Paint paint,
    double cx,
    double cy,
    double extent,
  ) {
    final thickness = extent * 0.28;
    final radius = Radius.circular(thickness * 0.45);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: thickness, height: extent),
        radius,
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: extent, height: thickness),
        radius,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant SplashCrossesPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

/// Animated centerpiece: deep-teal U-shaped stethoscope with earpieces and
/// sweeping chest piece around an emerald heart with mint radial glow, crisp
/// white ECG pulse line, and flanking green leaf pairs with subtle midribs.
class SplashCenterpiecePainter extends CustomPainter {
  const SplashCenterpiecePainter({
    required this.stethoscopeProgress,
    required this.heartScale,
    required this.heartOpacity,
    required this.leafProgress,
    required this.ecgProgress,
  });

  final double stethoscopeProgress;
  final double heartScale;
  final double heartOpacity;
  final double leafProgress;
  final double ecgProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final heartCenter = Offset(w * 0.50, h * 0.40);
    final heartUnit = math.min(w * 0.21, h * 0.29);

    // 1. Soft mint radial glow behind the heart.
    if (heartOpacity > 0.001) {
      final glowRadius = math.min(w, h) * 0.46;
      canvas.drawCircle(
        heartCenter,
        glowRadius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              SplashColors.mintGlow.withValues(alpha: 0.42 * heartOpacity),
              SplashColors.mintGlow.withValues(alpha: 0.14 * heartOpacity),
              Colors.transparent,
            ],
            stops: const [0.0, 0.58, 1.0],
          ).createShader(Rect.fromCircle(center: heartCenter, radius: glowRadius)),
      );
    }

    // 2. Flanking green leaf pairs (angled upward-outward behind arms).
    if (leafProgress > 0.001) {
      _drawLeafPair(
        canvas,
        anchor: Offset(w * 0.245, h * 0.555),
        isLeft: true,
        scaleBase: math.min(w, h) * 0.0046,
        progress: leafProgress,
      );
      _drawLeafPair(
        canvas,
        anchor: Offset(w * 0.755, h * 0.555),
        isLeft: false,
        scaleBase: math.min(w, h) * 0.0046,
        progress: leafProgress,
      );
    }

    // 3. Stethoscope U-shaped arms, earpieces, and bottom tubing to chest piece.
    if (stethoscopeProgress > 0.001) {
      _drawStethoscope(canvas, w, h, stethoscopeProgress);
    }

    // 4. Centered emerald heart with bounce/heartbeat scale + crisp white ECG.
    if (heartOpacity > 0.001 && heartScale > 0.001) {
      canvas.save();
      canvas.translate(heartCenter.dx, heartCenter.dy);
      canvas.scale(heartScale);
      canvas.translate(-heartCenter.dx, -heartCenter.dy);

      final heartPath = _buildHeartPath(heartCenter, heartUnit);

      // Soft emerald ambient shadow.
      canvas.drawPath(
        heartPath,
        Paint()
          ..color = SplashColors.emerald.withValues(alpha: 0.24 * heartOpacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );

      // Heart fill.
      canvas.drawPath(
        heartPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              SplashColors.emeraldBright.withValues(alpha: heartOpacity),
              SplashColors.emerald.withValues(alpha: heartOpacity),
              const Color(0xFF058758).withValues(alpha: heartOpacity),
            ],
            stops: const [0.0, 0.58, 1.0],
          ).createShader(
            Rect.fromCenter(
              center: heartCenter,
              width: heartUnit * 1.9,
              height: heartUnit * 1.65,
            ),
          ),
      );

      // Subtle glossy highlight on upper-left lobe.
      canvas.save();
      canvas.clipPath(heartPath);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(heartCenter.dx - heartUnit * 0.36, heartCenter.dy - heartUnit * 0.27),
          width: heartUnit * 0.34,
          height: heartUnit * 0.16,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.28 * heartOpacity),
      );

      // Crisp white ECG line: flat -> sharp spike up -> deep dip -> small bump -> flat.
      if (ecgProgress > 0.001) {
        final ecg = Path()
          ..moveTo(heartCenter.dx - heartUnit * 0.88, heartCenter.dy + heartUnit * 0.06)
          ..lineTo(heartCenter.dx - heartUnit * 0.38, heartCenter.dy + heartUnit * 0.06)
          ..lineTo(heartCenter.dx - heartUnit * 0.24, heartCenter.dy - heartUnit * 0.34)
          ..lineTo(heartCenter.dx - heartUnit * 0.06, heartCenter.dy + heartUnit * 0.32)
          ..lineTo(heartCenter.dx + heartUnit * 0.09, heartCenter.dy - heartUnit * 0.10)
          ..lineTo(heartCenter.dx + heartUnit * 0.23, heartCenter.dy + heartUnit * 0.06)
          ..lineTo(heartCenter.dx + heartUnit * 0.88, heartCenter.dy + heartUnit * 0.06);

        final trimmed = _extractTrimmedPath(ecg, ecgProgress);
        final strokeW = math.max(2.6, heartUnit * 0.088);

        canvas.drawPath(
          trimmed,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.34 * heartOpacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeW * 2.1
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
        canvas.drawPath(
          trimmed,
          Paint()
            ..color = Colors.white.withValues(alpha: heartOpacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeW
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }

      canvas.restore();
      canvas.restore();
    }
  }

  void _drawLeafPair(
    Canvas canvas, {
    required Offset anchor,
    required bool isLeft,
    required double scaleBase,
    required double progress,
  }) {
    final dir = isLeft ? -1.0 : 1.0;
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final unfurl = (1.0 - eased) * 0.26 * (isLeft ? 1.0 : -1.0);
    final opacity = eased;

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(unfurl);

    // Larger upper leaf angled upward-outward.
    _drawCurvedLeaf(
      canvas,
      origin: Offset(0, -10 * scaleBase),
      length: 54 * scaleBase * (0.65 + 0.35 * eased),
      width: 24 * scaleBase * (0.65 + 0.35 * eased),
      angle: dir * 0.72 - (isLeft ? 0.0 : 0.0),
      isLeft: isLeft,
      colorTop: SplashColors.emeraldBright.withValues(alpha: opacity),
      colorBottom: SplashColors.emerald.withValues(alpha: opacity),
      opacity: opacity,
    );

    // Smaller lower leaf angled more horizontally outward.
    _drawCurvedLeaf(
      canvas,
      origin: Offset(dir * 2 * scaleBase, 6 * scaleBase),
      length: 39 * scaleBase * (0.65 + 0.35 * eased),
      width: 18 * scaleBase * (0.65 + 0.35 * eased),
      angle: dir * 1.18,
      isLeft: isLeft,
      colorTop: const Color(0xFF28D091).withValues(alpha: opacity),
      colorBottom: const Color(0xFF079762).withValues(alpha: opacity),
      opacity: opacity,
    );

    canvas.restore();
  }

  void _drawCurvedLeaf(
    Canvas canvas, {
    required Offset origin,
    required double length,
    required double width,
    required double angle,
    required bool isLeft,
    required Color colorTop,
    required Color colorBottom,
    required double opacity,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    // Point leaf upward (-pi/2) then tilt outward by angle.
    canvas.rotate(-math.pi / 2 + angle);

    final leafPath = Path()
      ..moveTo(0, 0)
      ..cubicTo(
        length * 0.34,
        -width * 0.92,
        length * 0.78,
        -width * 0.42,
        length,
        0,
      )
      ..cubicTo(
        length * 0.76,
        width * 0.48,
        length * 0.30,
        width * 0.82,
        0,
        0,
      )
      ..close();

    canvas.drawPath(
      leafPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [colorBottom, colorTop],
        ).createShader(Rect.fromLTWH(0, -width, length, width * 2)),
    );

    // Subtle midrib line curving along the leaf center.
    final midrib = Path()
      ..moveTo(length * 0.08, 0)
      ..quadraticBezierTo(
        length * 0.50,
        isLeft ? -width * 0.06 : width * 0.06,
        length * 0.88,
        0,
      );
    canvas.drawPath(
      midrib,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.42 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, width * 0.08)
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  void _drawStethoscope(Canvas canvas, double w, double h, double progress) {
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final strokeW = math.max(5.5, w * 0.032);
    final tubePaint = Paint()
      ..color = SplashColors.stethoscopeTeal.withValues(alpha: eased)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final leftArm = Path()
      ..moveTo(w * 0.34, h * 0.14)
      ..cubicTo(
        w * 0.16,
        h * 0.25,
        w * 0.19,
        h * 0.65,
        w * 0.50,
        h * 0.675,
      );
    final rightArm = Path()
      ..moveTo(w * 0.66, h * 0.14)
      ..cubicTo(
        w * 0.84,
        h * 0.25,
        w * 0.81,
        h * 0.65,
        w * 0.50,
        h * 0.675,
      );

    final bottomTubing = Path()
      ..moveTo(w * 0.50, h * 0.675)
      ..cubicTo(
        w * 0.50,
        h * 0.84,
        w * 0.62,
        h * 0.84,
        w * 0.70,
        h * 0.825,
      );

    final armTrim = _extractTrimmedPath(leftArm, eased);
    final rightTrim = _extractTrimmedPath(rightArm, eased);
    final tubingTrim = _extractTrimmedPath(
      bottomTubing,
      ((progress - 0.18) / 0.82).clamp(0.0, 1.0),
    );

    canvas.drawPath(armTrim, tubePaint);
    canvas.drawPath(rightTrim, tubePaint);
    canvas.drawPath(tubingTrim, tubePaint);

    // Subtle specular highlight inside the U-curve for crisp depth.
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14 * eased)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW * 0.24
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(armTrim, highlightPaint);
    canvas.drawPath(rightTrim, highlightPaint);

    // Rounded earpieces tilted slightly inward at top of both arms.
    final earAlpha = ((progress - 0.05) / 0.45).clamp(0.0, 1.0);
    if (earAlpha > 0.01) {
      final earPaint = Paint()
        ..color = SplashColors.deepTeal.withValues(alpha: earAlpha);
      final earW = strokeW * 1.45;
      final earH = strokeW * 1.95;

      canvas.save();
      canvas.translate(w * 0.355, h * 0.125);
      canvas.rotate(-0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: earW, height: earH),
          Radius.circular(earW * 0.46),
        ),
        earPaint,
      );
      canvas.restore();

      canvas.save();
      canvas.translate(w * 0.645, h * 0.125);
      canvas.rotate(0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: earW, height: earH),
          Radius.circular(earW * 0.46),
        ),
        earPaint,
      );
      canvas.restore();
    }

    // Small deep-teal collar cap at bottom center Y-junction.
    final capAlpha = ((progress - 0.30) / 0.45).clamp(0.0, 1.0);
    if (capAlpha > 0.01) {
      canvas.drawCircle(
        Offset(w * 0.50, h * 0.675),
        strokeW * 0.68,
        Paint()..color = SplashColors.deepTeal.withValues(alpha: capAlpha),
      );
    }

    // Circular chest piece: emerald outer ring, white middle ring, deep-teal dot.
    final chestT = Curves.easeOutBack.transform(
      ((progress - 0.45) / 0.55).clamp(0.0, 1.0),
    );
    if (chestT > 0.01) {
      final chestCenter = Offset(w * 0.725, h * 0.825);
      final chestRadius = math.min(w, h) * 0.095 * chestT;

      canvas.drawCircle(
        chestCenter,
        chestRadius,
        Paint()
          ..color = SplashColors.emerald.withValues(alpha: 0.24)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(
        chestCenter,
        chestRadius,
        Paint()..color = SplashColors.emerald,
      );
      canvas.drawCircle(
        chestCenter,
        chestRadius * 0.68,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        chestCenter,
        chestRadius * 0.34,
        Paint()..color = SplashColors.deepTeal,
      );
    }
  }

  Path _buildHeartPath(Offset center, double size) {
    final cx = center.dx;
    final cy = center.dy;
    return Path()
      ..moveTo(cx, cy + size * 0.62)
      ..cubicTo(
        cx - size * 1.18,
        cy - size * 0.08,
        cx - size * 0.78,
        cy - size * 0.98,
        cx,
        cy - size * 0.34,
      )
      ..cubicTo(
        cx + size * 0.78,
        cy - size * 0.98,
        cx + size * 1.18,
        cy - size * 0.08,
        cx,
        cy + size * 0.62,
      )
      ..close();
  }

  @override
  bool shouldRepaint(covariant SplashCenterpiecePainter oldDelegate) =>
      oldDelegate.stethoscopeProgress != stethoscopeProgress ||
      oldDelegate.heartScale != heartScale ||
      oldDelegate.heartOpacity != heartOpacity ||
      oldDelegate.leafProgress != leafProgress ||
      oldDelegate.ecgProgress != ecgProgress;
}

/// Layered bottom curved waves (pale mint rim, bright emerald band, deep-teal
/// wave with darker fold rising on right) and glowing translucent mint ECG line
/// peaking left-of-center and tapering off toward the right.
class SplashWavesPainter extends CustomPainter {
  const SplashWavesPainter({
    required this.waveSlide,
    required this.ecgProgress,
  });

  final double waveSlide;
  final double ecgProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final shiftY = (1.0 - waveSlide.clamp(0.0, 1.0)) * h * 0.42;

    canvas.save();
    canvas.translate(0, shiftY);

    // Band 1: Pale mint top rim.
    final mintWave = Path()
      ..moveTo(0, h * 0.16)
      ..cubicTo(w * 0.24, h * 0.02, w * 0.48, h * 0.34, w * 0.76, h * 0.20)
      ..cubicTo(w * 0.88, h * 0.14, w * 0.95, h * 0.12, w, h * 0.08)
      ..lineTo(w, h * 1.6)
      ..lineTo(0, h * 1.6)
      ..close();
    canvas.drawPath(
      mintWave,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            SplashColors.waveMint.withValues(alpha: 0.72),
            SplashColors.waveMint.withValues(alpha: 0.35),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.5)),
    );

    // Band 2: Bright emerald middle wave.
    final emeraldWave = Path()
      ..moveTo(0, h * 0.30)
      ..cubicTo(w * 0.22, h * 0.16, w * 0.46, h * 0.48, w * 0.74, h * 0.32)
      ..cubicTo(w * 0.88, h * 0.24, w * 0.94, h * 0.20, w, h * 0.15)
      ..lineTo(w, h * 1.6)
      ..lineTo(0, h * 1.6)
      ..close();
    canvas.drawPath(
      emeraldWave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF13BF82),
            SplashColors.waveEmerald,
            Color(0xFF079565),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.12, w, h * 0.6)),
    );

    // Band 3: Deep-teal bottom wave.
    final deepWave = Path()
      ..moveTo(0, h * 0.44)
      ..cubicTo(w * 0.28, h * 0.34, w * 0.52, h * 0.60, w * 0.80, h * 0.46)
      ..cubicTo(w * 0.90, h * 0.41, w * 0.96, h * 0.37, w, h * 0.33)
      ..lineTo(w, h * 1.6)
      ..lineTo(0, h * 1.6)
      ..close();
    canvas.drawPath(
      deepWave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF0C5655),
            SplashColors.deepTeal,
            SplashColors.deepTealFold,
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.32, w, h * 0.68)),
    );

    // Slightly darker fold rising on the right side inside the deep-teal band.
    final rightFold = Path()
      ..moveTo(w * 0.42, h * 1.05)
      ..cubicTo(w * 0.62, h * 0.72, w * 0.80, h * 0.56, w, h * 0.44)
      ..lineTo(w, h * 1.6)
      ..lineTo(w * 0.42, h * 1.6)
      ..close();
    canvas.drawPath(
      rightFold,
      Paint()..color = SplashColors.deepTealFold.withValues(alpha: 0.72),
    );

    // Subtle glowing translucent mint ECG line across the deep-teal wave,
    // peaking left-of-center and tapering off toward the right.
    if (ecgProgress > 0.001) {
      final baselineY = h * 0.72;
      final ecgPath = Path()
        ..moveTo(0, baselineY)
        ..lineTo(w * 0.22, baselineY)
        ..lineTo(w * 0.26, baselineY - h * 0.045)
        ..lineTo(w * 0.295, baselineY + h * 0.03)
        ..lineTo(w * 0.34, baselineY - h * 0.21)
        ..lineTo(w * 0.385, baselineY + h * 0.145)
        ..lineTo(w * 0.425, baselineY - h * 0.065)
        ..lineTo(w * 0.465, baselineY)
        ..lineTo(w, baselineY);

      final trimmed = _extractTrimmedPath(ecgPath, ecgProgress);
      final glowShader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          SplashColors.waveEcgMint.withValues(alpha: 0.18),
          SplashColors.waveEcgMint.withValues(alpha: 0.58),
          SplashColors.waveEcgMint.withValues(alpha: 0.38),
          SplashColors.waveEcgMint.withValues(alpha: 0.04),
        ],
        stops: const [0.0, 0.34, 0.62, 1.0],
      ).createShader(Rect.fromLTWH(0, h * 0.4, w, h * 0.55));

      final lineShader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          SplashColors.waveEcgMint.withValues(alpha: 0.32),
          SplashColors.waveEcgMint.withValues(alpha: 0.90),
          SplashColors.waveEcgMint.withValues(alpha: 0.55),
          SplashColors.waveEcgMint.withValues(alpha: 0.06),
        ],
        stops: const [0.0, 0.34, 0.62, 1.0],
      ).createShader(Rect.fromLTWH(0, h * 0.4, w, h * 0.55));

      canvas.drawPath(
        trimmed,
        Paint()
          ..shader = glowShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        trimmed,
        Paint()
          ..shader = lineShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SplashWavesPainter oldDelegate) =>
      oldDelegate.waveSlide != waveSlide ||
      oldDelegate.ecgProgress != ecgProgress;
}
