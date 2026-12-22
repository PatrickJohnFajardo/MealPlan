import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'smooth_motion.dart';

/// Floating 5-icon pill bottom navigation bar:
/// Home (0) | Calendar (5) | Add (+) (2) | Dishes (1) | History (3).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _navy = Color(0xFF181A33);
  static const _indigo = Color(0xFF3F33C4);
  static const _iconInactive = Color(0xFFC3C9FF);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _navItem(0, Icons.home_outlined, 'Home'),
                  _navItem(5, Icons.calendar_today_outlined, 'Calendar'),
                  _navItem(2, Icons.add_circle_outline_rounded, 'Plan Meal'),
                  _navItem(1, LucideIcons.utensilsCrossed, 'Dishes'),
                  _navItem(3, LucideIcons.list, 'Tasks'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String tooltip) {
    final selected = currentIndex == index;
    return Tooltip(
      message: tooltip,
      child: SmoothTapScale(
        pressedScale: 0.92,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onTap(index),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.0 : 0.55,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: selected ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: _indigo,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    icon,
                    color: selected ? Colors.white : _iconInactive,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
