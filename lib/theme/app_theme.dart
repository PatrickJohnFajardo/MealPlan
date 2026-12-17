import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/plan_tier.dart';

/// Design tokens for the CHOMP brand palette.
class AppColors {
  AppColors._();

  // Brand flame palette (exact Figma hex codes)
  static const topFlame = Color(0xFF7D97FF);
  static const midFlame = Color(0xFF5156E2);
  static const baseFlame = Color(0xFF3F33C4);
  static const tongue = Color(0xFF7085E0);
  static const deepNavy = Color(0xFF161933);

  // Surfaces (deep CHOMP navy body + white hero & floating nav)
  static const background = deepNavy;
  static const surface = Color(0xFF1B1F3F);
  static const surfaceMuted = Color(0xFF232852);
  static const border = Color(0x527D97FF);

  // White hero / light surface tokens (Figma top card & bottom nav pill)
  static const heroSurface = Color(0xFFFFFFFF);
  static const heroTextPrimary = deepNavy;
  static const heroTextSecondary = Color(0xFF5B6182);
  static const heroBorder = Color(0x807D97FF);

  // Text on dark surfaces
  static const textPrimary = Colors.white;
  static const textSecondary = Color(0xCCFFFFFF);
  static const textMuted = Color(0xFF8C9EFF);

  // Primary aliases (kept for compatibility across existing screens)
  static const primary = midFlame;
  static const primaryLight = topFlame;
  static const primaryDark = baseFlame;
  static const violet = topFlame;
  static const primarySoft = Color(0xFF222754);

  // Status
  static const success = Color(0xFF10B981);
  static const successSoft = Color(0xFF0F2A22);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFF2E1517);
  static const warning = Color(0xFFF59E0B);
}

class AppGradients {
  AppGradients._();

  static const primary = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.topFlame, AppColors.midFlame, AppColors.baseFlame],
  );

  static const flameHorizontal = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.topFlame, AppColors.midFlame, AppColors.baseFlame],
  );

  static const success = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF10B981), Color(0xFF14B8A6)],
  );
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> cardHover = [
    BoxShadow(
      color: AppColors.primary.withValues(alpha: 0.10),
      blurRadius: 32,
      offset: const Offset(0, 14),
    ),
  ];

  static List<BoxShadow> glow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.35),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];
}

class AppRadius {
  AppRadius._();
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
}

/// Per-tier accent color + icon for visual variety.
extension PlanTierStyle on PlanTier {
  Color get accent {
    switch (this) {
      case PlanTier.fastFood:
        return AppColors.topFlame;
      case PlanTier.standard:
        return AppColors.topFlame;
      case PlanTier.premium:
        return AppColors.topFlame;
    }
  }

  IconData get icon {
    switch (this) {
      case PlanTier.fastFood:
        return Icons.lunch_dining_rounded;
      case PlanTier.standard:
        return Icons.restaurant_rounded;
      case PlanTier.premium:
        return Icons.workspace_premium_rounded;
    }
  }

  String get prettyName {
    final n = displayName.toLowerCase();
    if (this == PlanTier.fastFood) return 'Fast Food';
    return n[0].toUpperCase() + n.substring(1);
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
        brightness: Brightness.dark,
      ),
    );

    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
    );
  }
}

/// White rounded card with soft shadow.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double borderWidth;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    return _HoverLift(
      enabled: onTap != null,
      builder: (hovering) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: borderColor ??
                (hovering
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : AppColors.border),
            width: borderWidth,
          ),
          boxShadow: hovering ? AppShadows.cardHover : AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Small pill badge.
class AppBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const AppBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Deep CHOMP navy background with a soft indigo ambient top glow.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AppColors.background)),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 300,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.baseFlame.withValues(alpha: 0.28),
                    AppColors.midFlame.withValues(alpha: 0.10),
                    AppColors.background,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// Lifts a widget slightly on mouse hover.
class _HoverLift extends StatefulWidget {
  final bool enabled;
  final Widget Function(bool hovering) builder;
  const _HoverLift({required this.enabled, required this.builder});

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.builder(false);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 180),
        offset: _hovering ? const Offset(0, -0.015) : Offset.zero,
        child: widget.builder(_hovering),
      ),
    );
  }
}
