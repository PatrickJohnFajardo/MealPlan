import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum MascotState { idle, loading, spinning, locked }

class FlameMascot extends StatefulWidget {
  const FlameMascot({
    super.key,
    this.assetPath = 'assets/images/mascot_flame.png',
    this.blinkAssetPath,
    this.happyAssetPath,
    this.state = MascotState.idle,
    this.size = 130,
    this.showGlow = true,
    this.floating = false,
    this.peekIn = false,
  });

  /// Your exact mascot PNG (defaults to 'assets/images/mascot_flame.png').
  final String assetPath;

  /// Optional: same PNG with closed eyelids for natural blinking.
  final String? blinkAssetPath;

  /// Optional: same PNG with happy (^ ^) eyes for the locked state.
  final String? happyAssetPath;

  final MascotState state;
  final double size;
  final bool showGlow;

  /// Keeps the idle float when [showGlow] is off.
  final bool floating;
  final bool peekIn;

  @override
  State<FlameMascot> createState() => _FlameMascotState();
}

class _FlameMascotState extends State<FlameMascot>
    with TickerProviderStateMixin {
  late final AnimationController _idleCtrl;
  late final AnimationController _actionCtrl;
  late final AnimationController _celebrateCtrl;
  late final AnimationController _peekCtrl;

  Timer? _blinkTimer;
  bool _isBlinking = false;
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();

    _idleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _actionCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _celebrateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _peekCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
      value: widget.peekIn ? 0.0 : 1.0,
    );

    if (widget.peekIn) {
      _peekCtrl.forward();
    }

    _syncStateControllers(initial: true);
    if (widget.blinkAssetPath != null) {
      _scheduleNextBlink();
    }
  }

  @override
  void didUpdateWidget(covariant FlameMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _syncStateControllers();
    }
    if (oldWidget.blinkAssetPath == null && widget.blinkAssetPath != null) {
      _scheduleNextBlink();
    }
  }

  void _syncStateControllers({bool initial = false}) {
    if (widget.state == MascotState.loading ||
        widget.state == MascotState.spinning) {
      if (!_actionCtrl.isAnimating) {
        _actionCtrl.repeat();
      }
    } else {
      _actionCtrl.stop();
    }

    if (widget.state == MascotState.locked && !initial) {
      _celebrateCtrl.forward(from: 0.0);
    } else if (widget.state == MascotState.locked && initial) {
      _celebrateCtrl.value = 1.0;
    }
  }

  void _scheduleNextBlink() {
    _blinkTimer?.cancel();
    final delayMs = 3400 + _rng.nextInt(2600);
    _blinkTimer = Timer(Duration(milliseconds: delayMs), () async {
      if (!mounted) return;
      if (widget.state == MascotState.idle ||
          widget.state == MascotState.loading) {
        setState(() => _isBlinking = true);
        await Future.delayed(const Duration(milliseconds: 120));
        if (!mounted) return;
        setState(() => _isBlinking = false);

        // Occasional double-blink
        if (_rng.nextDouble() < 0.25 && mounted) {
          await Future.delayed(const Duration(milliseconds: 100));
          if (!mounted) return;
          setState(() => _isBlinking = true);
          await Future.delayed(const Duration(milliseconds: 110));
          if (!mounted) return;
          setState(() => _isBlinking = false);
        }
      }
      if (mounted) _scheduleNextBlink();
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _idleCtrl.dispose();
    _actionCtrl.dispose();
    _celebrateCtrl.dispose();
    _peekCtrl.dispose();
    super.dispose();
  }

  String _currentAssetPath() {
    if (widget.state == MascotState.locked && widget.happyAssetPath != null) {
      return widget.happyAssetPath!;
    }
    if (_isBlinking && widget.blinkAssetPath != null) {
      return widget.blinkAssetPath!;
    }
    return widget.assetPath;
  }

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge([
      _idleCtrl,
      _actionCtrl,
      _celebrateCtrl,
      _peekCtrl,
    ]);

    return SizedBox(
      width: widget.size * 1.35,
      height: widget.size * 1.35,
      child: AnimatedBuilder(
        animation: merged,
        builder: (context, _) {
          final wave = math.sin(_idleCtrl.value * 2 * math.pi);
          final fastWave = math.sin(_actionCtrl.value * 2 * math.pi);

          // Peek-in spring offset
          final peekCurve = Curves.elasticOut.transform(
            _peekCtrl.value.clamp(0.0, 1.0),
          );
          final peekOffsetY = (1.0 - peekCurve) * widget.size * 0.75;

          // Motion parameters applied directly to your exact PNG (kept upright/straight)
          double scaleX = 1.0 - (wave * 0.02);
          double scaleY = 1.0 + (wave * 0.03);
          double offsetY = widget.showGlow || widget.floating ? wave * -4.0 : 0.0;

          switch (widget.state) {
            case MascotState.idle:
              break;
            case MascotState.loading:
              scaleY = 1.03 + (fastWave * 0.04);
              scaleX = 0.98 - (fastWave * 0.02);
              offsetY = fastWave * -5.0;
              break;
            case MascotState.spinning:
              scaleY = 1.04 + (fastWave * 0.05);
              scaleX = 1.0 - (fastWave * 0.04);
              offsetY = fastWave * -4.0;
              break;
            case MascotState.locked:
              final t = _celebrateCtrl.value;
              final hop = math.sin(t * math.pi);
              offsetY = -14.0 * hop * (1.0 - t * 0.2);
              if (t < 0.22) {
                final sq = math.sin((t / 0.22) * math.pi);
                scaleY = 1.0 - 0.12 * sq;
                scaleX = 1.0 + 0.12 * sq;
              } else {
                scaleY = 1.0 + 0.07 * hop;
                scaleX = 1.0 - 0.04 * hop;
              }
              break;
          }

          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Layer 1: Soft pulsing periwinkle glow behind your PNG
              if (widget.showGlow)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MascotGlowPainter(
                      pulse: widget.state == MascotState.loading
                          ? 0.55 + fastWave * 0.14
                          : 0.34 + wave * 0.10,
                    ),
                  ),
                ),

              // Layer 2: Your EXACT straight mascot PNG with breathing bob
              Transform.translate(
                offset: Offset(0, peekOffsetY + offsetY),
                child: Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleX: scaleX,
                  scaleY: scaleY,
                  child: Image.asset(
                    _currentAssetPath(),
                    width: widget.size,
                    height: widget.size,
                    fit: BoxFit.contain,
                    gaplessPlayback: true, // Prevents flicker on frame swap
                  ),
                ),
              ),

              // Layer 3: Rising embers & celebration sparkles around your PNG
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MascotFxPainter(
                      state: widget.state,
                      idleT: _idleCtrl.value,
                      actionT: _actionCtrl.value,
                      celebrateT: _celebrateCtrl.value,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MascotGlowPainter extends CustomPainter {
  _MascotGlowPainter({required this.pulse});
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.54);
    final radius = size.width * 0.48;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF7B88FF).withValues(alpha: pulse.clamp(0.0, 0.85)),
          const Color(0xFF7B88FF).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _MascotGlowPainter old) => old.pulse != pulse;
}

class _MascotFxPainter extends CustomPainter {
  _MascotFxPainter({
    required this.state,
    required this.idleT,
    required this.actionT,
    required this.celebrateT,
  });

  final MascotState state;
  final double idleT;
  final double actionT;
  final double celebrateT;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle floating ambient embers in idle/loading, faster & brighter in spinning
    final t = (state == MascotState.spinning || state == MascotState.loading)
        ? actionT
        : idleT;
    final emberCount = state == MascotState.spinning ? 6 : 3;

    const seeds = [
      (x: 0.24, phase: 0.0, r: 2.6),
      (x: 0.72, phase: 0.35, r: 2.2),
      (x: 0.48, phase: 0.68, r: 2.4),
      (x: 0.35, phase: 0.18, r: 2.0),
      (x: 0.62, phase: 0.52, r: 2.5),
      (x: 0.80, phase: 0.84, r: 1.9),
    ];

    for (int i = 0; i < emberCount; i++) {
      final s = seeds[i];
      final p = (t + s.phase) % 1.0;
      final y = h * (0.48 - p * 0.42);
      final x = w * s.x + math.sin(p * math.pi * 2) * 4.0;
      final alpha = math.sin(p * math.pi) *
          (state == MascotState.spinning ? 0.9 : 0.55);

      canvas.drawCircle(
        Offset(x, y),
        s.r * (1.0 - p * 0.3),
        Paint()..color = const Color(0xFF93B7FF).withValues(alpha: alpha),
      );
    }

    // Celebration sparkle burst on Lock In
    if (state == MascotState.locked && celebrateT < 0.99) {
      final ease = Curves.easeOutCubic.transform(celebrateT);
      final alpha = (1.0 - celebrateT).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = const Color(0xFFB4CCFF).withValues(alpha: alpha);

      for (int i = 0; i < 8; i++) {
        final angle = (i * 2 * math.pi / 8) - (math.pi / 2);
        final dist = w * (0.24 + ease * 0.22);
        final cx = w * 0.5 + math.cos(angle) * dist;
        final cy = h * 0.48 + math.sin(angle) * dist;
        final r = (i.isEven ? 5.0 : 3.2) * (1.0 - ease * 0.4);

        final star = Path()
          ..moveTo(cx, cy - r)
          ..quadraticBezierTo(cx, cy, cx + r, cy)
          ..quadraticBezierTo(cx, cy, cx, cy + r)
          ..quadraticBezierTo(cx, cy, cx - r, cy)
          ..quadraticBezierTo(cx, cy, cx, cy - r)
          ..close();
        canvas.drawPath(star, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MascotFxPainter old) => true;
}
