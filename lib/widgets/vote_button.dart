import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A reusable SaaS-style button.
/// - Filled: indigo→violet gradient with soft glow (primary action / active state).
/// - Outlined: white surface with subtle border (secondary action).
class VoteButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isFilled;
  final double height;
  final IconData? icon;
  final Gradient? gradient;

  const VoteButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isFilled = false,
    this.height = 52,
    this.icon,
    this.gradient,
  });

  @override
  State<VoteButton> createState() => _VoteButtonState();
}

class _VoteButtonState extends State<VoteButton> {
  bool _hovering = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    final filled = widget.isFilled;
    final gradient = widget.gradient ?? AppGradients.primary;

    final fgColor = filled
        ? Colors.white
        : (isEnabled ? AppColors.textPrimary : AppColors.textMuted);

    final label = _prettify(widget.label);

    return MouseRegion(
      cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTapDown: isEnabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: isEnabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              gradient: filled && isEnabled ? gradient : null,
              color: filled
                  ? (isEnabled ? null : AppColors.border)
                  : (_hovering && isEnabled
                      ? AppColors.surfaceMuted
                      : AppColors.surface),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: filled
                  ? null
                  : Border.all(
                      color: _hovering && isEnabled
                          ? AppColors.primary.withValues(alpha: 0.4)
                          : AppColors.border,
                    ),
              boxShadow: filled && isEnabled
                  ? AppShadows.glow(gradient.colors.first)
                      .map((s) => BoxShadow(
                            color: s.color.withValues(
                                alpha: _hovering ? 0.45 : 0.28),
                            blurRadius: _hovering ? 24 : 16,
                            offset: s.offset,
                          ))
                      .toList()
                  : [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 18, color: fgColor),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.height < 50 ? 14 : 15,
                      fontWeight: FontWeight.w600,
                      color: fgColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Converts "RETURN TO TIERS" style labels into "Return to tiers".
  static String _prettify(String s) {
    if (s.isEmpty) return s;
    if (s == s.toUpperCase()) {
      final lower = s.toLowerCase();
      return lower[0].toUpperCase() + lower.substring(1);
    }
    return s;
  }
}
