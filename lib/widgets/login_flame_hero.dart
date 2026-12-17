import 'dart:math' as math;
import 'package:flutter/material.dart';

class LoginFlameHero extends StatefulWidget {
  const LoginFlameHero({
    super.key,
    this.assetPath = 'assets/images/mascot_flame.png',
    this.height = 380,
    this.mascotSize = 175,
    this.isLoading = false,
    this.curvedBottom = true,
  });

  /// Your exact mascot PNG (defaults to 'assets/images/mascot_flame.png').
  final String assetPath;

  /// Total height of the dark navy hero section.
  final double height;

  /// Display size of your PNG mascot in the center.
  final double mascotSize;

  /// Set true while Google Sign-In is running for a faster glow + flame flare.
  final bool isLoading;

  /// True for the Login curved header; false for full-dark screens (e.g., Clock-in).
  final bool curvedBottom;

  @override
  State<LoginFlameHero> createState() => _LoginFlameHeroState();
}

class _LoginFlameHeroState extends State<LoginFlameHero>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _ambientCtrl;
  late final AnimationController _loadingCtrl;

  @override
  void initState() {
    super.initState();

    // Smooth flame float & gentle breathing sway (2.8s loop)
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    // Slower independent loop for drifting food icons & twinkling stars (6.4s loop)
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6400),
    )..repeat();

    // Faster pulse triggered while signing in with Google
    _loadingCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    if (widget.isLoading) _loadingCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant LoginFlameHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _loadingCtrl.repeat();
      } else {
        _loadingCtrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _ambientCtrl.dispose();
    _loadingCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge([_floatCtrl, _ambientCtrl, _loadingCtrl]);

    final content = SizedBox(
      width: double.infinity,
      height: widget.height,
      child: AnimatedBuilder(
        animation: merged,
        builder: (context, child) {
          final fWave = math.sin(_floatCtrl.value * 2 * math.pi);
          final lWave = math.sin(_loadingCtrl.value * 2 * math.pi);

          // Gentle upright flame float that keeps your PNG face crisp and straight
          final hoverY = widget.isLoading ? lWave * -7.5 : fWave * -6.0;
          final scaleX = widget.isLoading
              ? 0.985 - (lWave * 0.022)
              : 1.0 - (fWave * 0.018);
          final scaleY = widget.isLoading
              ? 1.03 + (lWave * 0.035)
              : 1.0 + (fWave * 0.024);

          final glowStrength = widget.isLoading
              ? 0.56 + (lWave * 0.14)
              : 0.38 + (fWave * 0.10);

          return Stack(
            alignment: Alignment.center,
            children: [
              // Layer 1: Soft breathing radial glow + floating icons + twinkling stars
              Positioned.fill(
                child: CustomPaint(
                  painter: _HeroBackdropPainter(
                    ambientT: _ambientCtrl.value,
                    glowStrength: glowStrength,
                    isLoading: widget.isLoading,
                  ),
                ),
              ),

              // Layer 2: Your exact straight mascot PNG floating upright in the center
              Transform.translate(
                offset: Offset(0, hoverY),
                child: Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleX: scaleX,
                  scaleY: scaleY,
                  child: child,
                ),
              ),
            ],
          );
        },
        child: Image.asset(
          widget.assetPath,
          width: widget.mascotSize,
          height: widget.mascotSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );

    if (!widget.curvedBottom) return content;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF181A36),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

class _HeroBackdropPainter extends CustomPainter {
  _HeroBackdropPainter({
    required this.ambientT,
    required this.glowStrength,
    required this.isLoading,
  });

  final double ambientT;
  final double glowStrength;
  final bool isLoading;

  static const _periwinkle = Color(0xFF7B88FF);
  static const _lineColor = Color(0xFF8390FF);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.52;
    final baseR = math.min(size.width, size.height) * 0.46;

    // 1. Soft radial periwinkle glow behind the flame
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _periwinkle.withValues(alpha: glowStrength.clamp(0.0, 0.85)),
          const Color(0xFF535EE0).withValues(alpha: glowStrength * 0.35),
          _periwinkle.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: baseR));
    canvas.drawCircle(Offset(cx, cy), baseR, glowPaint);

    // 2. Five floating food outline icons (staggered drift + gentle tilt)
    _drawFloatingIcon(
      canvas,
      center: Offset(size.width * 0.27, size.height * 0.24),
      baseAngle: -0.22,
      phase: 0.0,
      scale: 0.95,
      drawer: _drawChefHat,
    );
    _drawFloatingIcon(
      canvas,
      center: Offset(size.width * 0.72, size.height * 0.24),
      baseAngle: 0.14,
      phase: 0.22,
      scale: 0.95,
      drawer: _drawFryingPan,
    );
    _drawFloatingIcon(
      canvas,
      center: Offset(size.width * 0.85, size.height * 0.50),
      baseAngle: 0.16,
      phase: 0.48,
      scale: 0.95,
      drawer: _drawUtensils,
    );
    _drawFloatingIcon(
      canvas,
      center: Offset(size.width * 0.77, size.height * 0.78),
      baseAngle: -0.14,
      phase: 0.70,
      scale: 0.95,
      drawer: _drawSteamingBowl,
    );
    _drawFloatingIcon(
      canvas,
      center: Offset(size.width * 0.22, size.height * 0.78),
      baseAngle: 0.12,
      phase: 0.85,
      scale: 0.95,
      drawer: _drawBurger,
    );

    // 3. Four twinkling 4-point diamond stars
    final stars = [
      (x: 0.58, y: 0.16, r: 6.5, phase: 0.10), // top-center-right small
      (x: 0.22, y: 0.42, r: 10.5, phase: 0.40), // mid-left medium
      (x: 0.16, y: 0.56, r: 7.0, phase: 0.72), // lower-left tiny
      (x: 0.79, y: 0.65, r: 10.0, phase: 0.25), // lower-right medium
    ];

    for (final s in stars) {
      final pulse = 0.5 + 0.5 * math.sin((ambientT * 2 + s.phase) * 2 * math.pi);
      final alpha = (isLoading ? 0.35 : 0.22) + pulse * 0.55;
      final scale = 0.78 + pulse * 0.34;
      _drawStar(
        canvas,
        Offset(size.width * s.x, size.height * s.y),
        s.r * scale,
        alpha,
      );
    }
  }

  void _drawFloatingIcon(
    Canvas canvas, {
    required Offset center,
    required double baseAngle,
    required double phase,
    required double scale,
    required void Function(Canvas, Paint) drawer,
  }) {
    final t = (ambientT + phase) * 2 * math.pi;
    final dy = math.sin(t) * (isLoading ? 7.5 : 5.5);
    final dx = math.cos(t) * 2.5;
    final wobble = math.sin(t * 0.5) * 0.08;
    final opacity = 0.48 + 0.18 * (0.5 + 0.5 * math.sin(t));

    final paint = Paint()
      ..color = _lineColor.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(center.dx + dx, center.dy + dy);
    canvas.rotate(baseAngle + wobble);
    canvas.scale(scale);
    canvas.translate(-20, -20); // 40x40 local icon box
    drawer(canvas, paint);
    canvas.restore();
  }

  // Icon 1: Chef Hat
  void _drawChefHat(Canvas canvas, Paint p) {
    final puff = Path()
      ..moveTo(11, 24)
      ..cubicTo(6, 22, 6, 13, 13, 13)
      ..cubicTo(14, 7, 26, 7, 27, 13)
      ..cubicTo(34, 13, 34, 22, 29, 24);
    canvas.drawPath(puff, p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11, 24, 18, 8),
        const Radius.circular(2.5),
      ),
      p,
    );
    canvas.drawLine(const Offset(16, 24), const Offset(16, 20), p);
    canvas.drawLine(const Offset(20, 24), const Offset(20, 19), p);
    canvas.drawLine(const Offset(24, 24), const Offset(24, 20), p);
  }

  // Icon 2: Frying Pan
  void _drawFryingPan(Canvas canvas, Paint p) {
    canvas.drawCircle(const Offset(16, 24), 10, p);
    canvas.drawCircle(const Offset(16, 24), 6.2, p);
    final handle = Path()
      ..moveTo(23.5, 16.5)
      ..lineTo(32.5, 7.5)
      ..quadraticBezierTo(34.5, 5.5, 36, 7)
      ..quadraticBezierTo(37.5, 8.5, 35.5, 10.5)
      ..lineTo(26.5, 19.5);
    canvas.drawPath(handle, p);
  }

  // Icon 3: Fork & Spoon
  void _drawUtensils(Canvas canvas, Paint p) {
    // Fork (left)
    canvas.drawLine(const Offset(10, 7), const Offset(10, 16), p);
    canvas.drawLine(const Offset(13.5, 7), const Offset(13.5, 16), p);
    canvas.drawLine(const Offset(17, 7), const Offset(17, 16), p);
    final forkBase = Path()
      ..moveTo(10, 16)
      ..quadraticBezierTo(13.5, 20.5, 17, 16);
    canvas.drawPath(forkBase, p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11.8, 19.5, 3.4, 14.5),
        const Radius.circular(1.7),
      ),
      p,
    );

    // Spoon (right)
    canvas.drawOval(const Rect.fromLTWH(23, 7, 9, 12.5), p);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(25.8, 19.5, 3.4, 14.5),
        const Radius.circular(1.7),
      ),
      p,
    );
  }

  // Icon 4: Steaming Bowl
  void _drawSteamingBowl(Canvas canvas, Paint p) {
    final bowl = Path()
      ..moveTo(6, 20)
      ..lineTo(34, 20)
      ..cubicTo(34, 31, 26, 33, 20, 33)
      ..cubicTo(14, 33, 6, 31, 6, 20)
      ..close();
    canvas.drawPath(bowl, p);
    canvas.drawLine(const Offset(14, 35), const Offset(26, 35), p);

    // Three steam wisps
    for (final x in [14.0, 20.0, 26.0]) {
      final steam = Path()
        ..moveTo(x, 16)
        ..quadraticBezierTo(x - 2, 13, x, 10.5)
        ..quadraticBezierTo(x + 2, 8.5, x, 6.5);
      canvas.drawPath(steam, p);
    }
  }

  // Icon 5: Burger
  void _drawBurger(Canvas canvas, Paint p) {
    // Top bun
    final topBun = Path()
      ..moveTo(8, 18)
      ..cubicTo(8, 9, 32, 9, 32, 18)
      ..close();
    canvas.drawPath(topBun, p);
    // Wavy patty / filling
    final wave = Path()
      ..moveTo(7, 22)
      ..quadraticBezierTo(11, 20, 15, 22)
      ..quadraticBezierTo(20, 24, 25, 22)
      ..quadraticBezierTo(29, 20, 33, 22);
    canvas.drawPath(wave, p);
    // Bottom bun
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 25.5, 24, 6),
        const Radius.circular(3),
      ),
      p,
    );
  }

  // 4-point diamond star
  void _drawStar(Canvas canvas, Offset c, double r, double alpha) {
    final star = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = _periwinkle.withValues(alpha: alpha.clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroBackdropPainter old) => true;
}
