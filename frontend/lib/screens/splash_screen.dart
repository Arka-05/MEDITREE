import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/splash/meditree_splash_painters.dart';

class MediTreeSplashScreen extends StatefulWidget {
  const MediTreeSplashScreen({
    super.key,
    this.onCompleted,
    this.duration = const Duration(milliseconds: 2350),
    this.reducedMotionDuration = const Duration(milliseconds: 300),
  });

  final VoidCallback? onCompleted;
  final Duration duration;
  final Duration reducedMotionDuration;

  @override
  State<MediTreeSplashScreen> createState() => _MediTreeSplashScreenState();
}

class _MediTreeSplashScreenState extends State<MediTreeSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  // 0.0–0.5s: waves slide up & background "+" crosses fade in.
  late final Animation<double> _waveSlide;
  late final Animation<double> _crossOpacity;

  // 0.25–0.8s: emblem, wordmark, and flanking tagline lines animate in.
  late final Animation<double> _emblemProgress;
  late final Animation<double> _wordmarkProgress;
  late final Animation<double> _taglineLineProgress;

  // 0.55–1.15s: stethoscope draws in, heart bounces in, leaves unfurl.
  late final Animation<double> _stethoscopeProgress;
  late final Animation<double> _heartEntrance;
  late final Animation<double> _heartOpacity;
  late final Animation<double> _leafProgress;

  // 0.95–2.0s: white heart ECG & glowing bottom-wave ECG trace left-to-right,
  // followed by one soft heartbeat scale pulse (1.0 -> 1.07 -> 1.0).
  late final Animation<double> _heartEcgProgress;
  late final Animation<double> _waveEcgProgress;
  late final Animation<double> _heartbeatPulse;

  Timer? _reducedMotionTimer;
  bool _started = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    _waveSlide = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.213, curve: Curves.easeOutCubic),
    );
    _crossOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.213, curve: Curves.easeOut),
    );

    _emblemProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.106, 0.340, curve: Curves.easeOutBack),
    );
    _wordmarkProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.128, 0.340, curve: Curves.easeOutCubic),
    );
    _taglineLineProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.170, 0.360, curve: Curves.easeOutCubic),
    );

    _stethoscopeProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.234, 0.489, curve: Curves.easeOutCubic),
    );
    _heartEntrance = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.260, 0.489, curve: Curves.easeOutBack),
    );
    _heartOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.245, 0.390, curve: Curves.easeOut),
    );
    _leafProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.275, 0.489, curve: Curves.easeOutCubic),
    );

    _heartEcgProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.404, 0.702, curve: Curves.easeInOutCubic),
    );
    _waveEcgProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.404, 0.851, curve: Curves.easeInOutCubic),
    );
    _heartbeatPulse = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.07)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.07, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.680, 0.851),
      ),
    );

    _controller.addStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _notifyCompleted();
    }
  }

  void _notifyCompleted() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onCompleted?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.value = 1.0;
      if (widget.reducedMotionDuration == Duration.zero) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _notifyCompleted());
      } else {
        _reducedMotionTimer = Timer(
          widget.reducedMotionDuration,
          _notifyCompleted,
        );
      }
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _reducedMotionTimer?.cancel();
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: SplashColors.deepTeal,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [SplashColors.bgTop, SplashColors.bgBottom],
            ),
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final double emblemScale =
                  (0.72 + 0.28 * _emblemProgress.value).clamp(0.0, 1.15);
              final double emblemOpacity =
                  ((_controller.value - 0.106) / 0.14).clamp(0.0, 1.0);
              final double wordmarkOpacity = _wordmarkProgress.value;
              final double wordmarkOffsetX =
                  (1.0 - _wordmarkProgress.value) * 16.0;
              final double taglineOpacity = _taglineLineProgress.value;
              final double heartCombinedScale =
                  (_heartEntrance.value.clamp(0.0, 1.18)) *
                      _heartbeatPulse.value;

              return LayoutBuilder(
                builder: (context, constraints) {
                  final double width = constraints.maxWidth;
                  final double height = constraints.maxHeight;
                  final bool isCompactHeight = height < 520;
                  final double waveHeight =
                      (height * (isCompactHeight ? 0.20 : 0.24))
                          .clamp(92.0, 210.0);
                  final double emblemSize =
                      (mathMin(width * 0.15, height * 0.085))
                          .clamp(42.0, 66.0);
                  final double wordmarkSize =
                      (emblemSize * 0.68).clamp(28.0, 44.0);
                  final double topSafe = MediaQuery.paddingOf(context).top;
                  final double availableCenterHeight = mathMax(
                    96.0,
                    height - topSafe - waveHeight * 0.72,
                  );

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Soft translucent mint "+" crosses in outer margins.
                      IgnorePointer(
                        child: CustomPaint(
                          painter: SplashCrossesPainter(
                            opacity: _crossOpacity.value,
                          ),
                        ),
                      ),

                      // Layered bottom waves + glowing mint ECG band.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: waveHeight,
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: SplashWavesPainter(
                              waveSlide: _waveSlide.value,
                              ecgProgress: _waveEcgProgress.value,
                            ),
                          ),
                        ),
                      ),

                      // Foreground brand lockup, tagline, and centerpiece.
                      SafeArea(
                        bottom: false,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: 460,
                              maxHeight: availableCenterHeight,
                            ),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                24,
                                isCompactHeight ? 10 : height * 0.08,
                                24,
                                isCompactHeight ? 6 : 16,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Brand lockup: vector emblem + "MediTree" wordmark.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Opacity(
                                          opacity: emblemOpacity,
                                          child: Transform.scale(
                                            scale: emblemScale,
                                            child: MediTreeEmblem(
                                              size: emblemSize,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: emblemSize * 0.24),
                                        Opacity(
                                          opacity: wordmarkOpacity,
                                          child: Transform.translate(
                                            offset: Offset(wordmarkOffsetX, 0),
                                            child: Text(
                                              'MediTree',
                                              style: TextStyle(
                                                color: SplashColors.deepTeal,
                                                fontSize: wordmarkSize,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -1.1,
                                                height: 1.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  SizedBox(height: isCompactHeight ? 8 : 14),

                                  // Tagline with thin horizontal teal flanking lines.
                                  Opacity(
                                    opacity: taglineOpacity,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 320,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 34,
                                              child: Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child: FractionallySizedBox(
                                                  widthFactor:
                                                      _taglineLineProgress.value
                                                          .clamp(0.0, 1.0),
                                                  child: Container(
                                                    height: 1.25,
                                                    decoration: BoxDecoration(
                                                      color: SplashColors
                                                          .taglineTeal
                                                          .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            1,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            const Text(
                                              'Your Health, Our Priority',
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: SplashColors.taglineTeal,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.25,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            SizedBox(
                                              width: 34,
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: FractionallySizedBox(
                                                  widthFactor:
                                                      _taglineLineProgress.value
                                                          .clamp(0.0, 1.0),
                                                  child: Container(
                                                    height: 1.25,
                                                    decoration: BoxDecoration(
                                                      color: SplashColors
                                                          .taglineTeal
                                                          .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            1,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  SizedBox(height: isCompactHeight ? 8 : 24),

                                  // Centerpiece: stethoscope + emerald heart + ECG + leaves.
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: isCompactHeight ? 210 : 320,
                                        maxHeight: isCompactHeight ? 155 : 250,
                                      ),
                                      child: AspectRatio(
                                        aspectRatio: 1.28,
                                        child: CustomPaint(
                                          painter: SplashCenterpiecePainter(
                                            stethoscopeProgress:
                                                _stethoscopeProgress.value,
                                            heartScale: heartCombinedScale,
                                            heartOpacity: _heartOpacity.value,
                                            leafProgress: _leafProgress.value,
                                            ecgProgress:
                                                _heartEcgProgress.value,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

double mathMin(double a, double b) => a < b ? a : b;
double mathMax(double a, double b) => a > b ? a : b;
