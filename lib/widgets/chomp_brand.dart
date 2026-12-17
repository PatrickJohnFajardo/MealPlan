import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Vector implementation of the CHOMP blue-purple flame mascot matching the
/// Figma brand palette (#7D97FF -> #5156E2 -> #3F33C4, #161933, #7085E0, #FFFFFF).
///
/// If [assetPath] is provided, renders that image asset instead (for dropping
/// in exported PNG/WebP brand art later).
class ChompMascot extends StatelessWidget {
  final double size;
  final String? assetPath;

  const ChompMascot({
    super.key,
    this.size = 96,
    this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    if (assetPath != null && assetPath!.isNotEmpty) {
      return Image.asset(
        assetPath!,
        width: size,
        height: size,
        fit: BoxFit.contain,
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChompMascotPainter(),
      ),
    );
  }
}

class _ChompMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Flame silhouette with vertical gradient (#7D97FF -> #5156E2 -> #3F33C4)
    final flamePath = Path()
      ..moveTo(w * 0.50, h * 0.96)
      // Bottom right curve
      ..cubicTo(w * 0.80, h * 0.96, w * 0.92, h * 0.78, w * 0.90, h * 0.62)
      // Right cheek tuft
      ..quadraticBezierTo(w * 0.97, h * 0.56, w * 0.95, h * 0.48)
      ..quadraticBezierTo(w * 0.89, h * 0.50, w * 0.86, h * 0.45)
      // Upper right shoulder
      ..cubicTo(w * 0.88, h * 0.30, w * 0.76, h * 0.22, w * 0.69, h * 0.26)
      // Main top flame tip
      ..cubicTo(w * 0.68, h * 0.14, w * 0.58, h * 0.04, w * 0.47, h * 0.03)
      ..cubicTo(w * 0.51, h * 0.13, w * 0.41, h * 0.19, w * 0.35, h * 0.26)
      // Left upper tuft
      ..cubicTo(w * 0.24, h * 0.22, w * 0.14, h * 0.32, w * 0.16, h * 0.46)
      // Left cheek tuft
      ..quadraticBezierTo(w * 0.08, h * 0.47, w * 0.05, h * 0.54)
      ..quadraticBezierTo(w * 0.09, h * 0.60, w * 0.12, h * 0.64)
      // Bottom left curve back to center
      ..cubicTo(w * 0.10, h * 0.80, w * 0.22, h * 0.96, w * 0.50, h * 0.96)
      ..close();

    final flamePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.topFlame,
          AppColors.midFlame,
          AppColors.baseFlame,
        ],
        stops: [0.0, 0.52, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(flamePath, flamePaint);

    // 2. Eyebrows (#161933)
    final browPaint = Paint()
      ..color = AppColors.deepNavy
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.042
      ..strokeCap = StrokeCap.round;

    final leftBrow = Path()
      ..moveTo(w * 0.31, h * 0.44)
      ..quadraticBezierTo(w * 0.36, h * 0.40, w * 0.41, h * 0.42);
    final rightBrow = Path()
      ..moveTo(w * 0.59, h * 0.42)
      ..quadraticBezierTo(w * 0.64, h * 0.40, w * 0.69, h * 0.44);
    canvas.drawPath(leftBrow, browPaint);
    canvas.drawPath(rightBrow, browPaint);

    // 3. Eyes (white sclera + #161933 pupils + tiny white catchlight)
    final whitePaint = Paint()..color = Colors.white;
    final darkPaint = Paint()..color = AppColors.deepNavy;

    final leftEyeCenter = Offset(w * 0.38, h * 0.55);
    final rightEyeCenter = Offset(w * 0.62, h * 0.55);
    final eyeRadius = w * 0.095;
    final pupilRadius = w * 0.046;

    canvas.drawCircle(leftEyeCenter, eyeRadius, whitePaint);
    canvas.drawCircle(rightEyeCenter, eyeRadius, whitePaint);

    canvas.drawCircle(
      leftEyeCenter.translate(w * 0.01, h * 0.005),
      pupilRadius,
      darkPaint,
    );
    canvas.drawCircle(
      rightEyeCenter.translate(-w * 0.01, h * 0.005),
      pupilRadius,
      darkPaint,
    );

    canvas.drawCircle(
      leftEyeCenter.translate(-w * 0.015, -h * 0.02),
      w * 0.018,
      whitePaint,
    );
    canvas.drawCircle(
      rightEyeCenter.translate(-w * 0.032, -h * 0.02),
      w * 0.018,
      whitePaint,
    );

    // 4. Open happy mouth (#161933)
    final mouthPath = Path()
      ..moveTo(w * 0.27, h * 0.69)
      ..quadraticBezierTo(w * 0.50, h * 0.65, w * 0.73, h * 0.69)
      ..cubicTo(w * 0.75, h * 0.84, w * 0.63, h * 0.89, w * 0.50, h * 0.89)
      ..cubicTo(w * 0.37, h * 0.89, w * 0.25, h * 0.84, w * 0.27, h * 0.69)
      ..close();

    canvas.save();
    canvas.clipPath(mouthPath);
    canvas.drawPath(mouthPath, darkPaint);

    // 5. Tongue (#7085E0) clipped inside the mouth
    final tonguePaint = Paint()..color = AppColors.tongue;
    final tonguePath = Path()
      ..moveTo(w * 0.38, h * 0.88)
      ..quadraticBezierTo(w * 0.44, h * 0.78, w * 0.50, h * 0.82)
      ..quadraticBezierTo(w * 0.56, h * 0.78, w * 0.62, h * 0.88)
      ..close();
    canvas.drawPath(tonguePath, tonguePaint);

    // 6. Cute white fangs (#FFFFFF)
    final leftFang = Path()
      ..moveTo(w * 0.33, h * 0.67)
      ..lineTo(w * 0.41, h * 0.67)
      ..quadraticBezierTo(w * 0.37, h * 0.76, w * 0.33, h * 0.67)
      ..close();
    final rightFang = Path()
      ..moveTo(w * 0.59, h * 0.67)
      ..lineTo(w * 0.67, h * 0.67)
      ..quadraticBezierTo(w * 0.63, h * 0.76, w * 0.59, h * 0.67)
      ..close();
    canvas.drawPath(leftFang, whitePaint);
    canvas.drawPath(rightFang, whitePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Playful CHOMP wordmark featuring a flame emblem in place of the "O".
class ChompWordmark extends StatelessWidget {
  final double fontSize;
  final bool stickerOutline;

  const ChompWordmark({
    super.key,
    this.fontSize = 34,
    this.stickerOutline = false,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = GoogleFonts.fredoka(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      height: 1.0,
      color: AppColors.baseFlame,
    );

    Widget buildLetter(String text) {
      if (!stickerOutline) {
        return ShaderMask(
          shaderCallback: (bounds) =>
              AppGradients.primary.createShader(bounds),
          child: Text(
            text,
            style: textStyle.copyWith(color: Colors.white),
          ),
        );
      }
      return Stack(
        children: [
          Text(
            text,
            style: textStyle.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = fontSize * 0.22
                ..strokeJoin = StrokeJoin.round
                ..color = Colors.white,
            ),
          ),
          ShaderMask(
            shaderCallback: (bounds) =>
                AppGradients.primary.createShader(bounds),
            child: Text(
              text,
              style: textStyle.copyWith(color: Colors.white),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        buildLetter('CH'),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: fontSize * 0.02),
          child: ChompMascot(size: fontSize * 1.05),
        ),
        buildLetter('MP'),
      ],
    );
  }
}
