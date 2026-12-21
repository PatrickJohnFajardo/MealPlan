import 'package:flutter/material.dart';
import '../models/plan_tier.dart';

/// Design tokens for the modern SaaS look.
class AppColors {
  AppColors._();

  // Surfaces (dark, matching the login screen)
  static const background = Color(0xFF070607);
  static const surface = Color(0xFF131215);
  static const surfaceMuted = Color(0xFF1A181D);
  static const border = Color(0xFF262429);

  // Text
  static const textPrimary = Colors.white;
  static const textSecondary = Color(0xB3FFFFFF);
  static const textMuted = Color(0x73FFFFFF);

  // Brand (fiery orange)
  static const primary = Color(0xFFFF7A00);
  static const primaryDark = Color(0xFFE65100);
  static const violet = Color(0xFFFF9100);
  static const primarySoft = Color(0xFF2A1A0C);

  // Status
  static const success = Color(0xFF10B981);
  static const successSoft = Color(0xFF0F2A22);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFF2E1517);
  static const warning = Color(0xFFF59E0B);

  // Chomp Flame Brand Tokens (used by ChompBrand widgets)
  static const deepNavy = Color(0xFF181A36);
  static const topFlame = Color(0xFF93B7FF);
  static const midFlame = Color(0xFF6B76FF);
  static const baseFlame = Color(0xFF4935E8);
  static const tongue = Color(0xFF7B88FF);
}

class AppGradients {
  AppGradients._();

  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primary, AppColors.violet],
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
        return const Color(0xFFF97316);
      case PlanTier.standard:
        return const Color(0xFF0EA5E9);
      case PlanTier.premium:
        return const Color(0xFF8B5CF6);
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
      fontFamily: 'Quicksand',
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF18161A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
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
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          fontFamily: 'Quicksand',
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

/// Soft decorative background with blurred brand blobs.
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
          height: 380,
          child: IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFE65100),
                    Color(0xFFBF360C),
                    Color(0xFF4E1D06),
                    Color(0xFF150A03),
                    Color(0xFF070607),
                  ],
                  stops: [0.0, 0.22, 0.50, 0.78, 1.0],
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
