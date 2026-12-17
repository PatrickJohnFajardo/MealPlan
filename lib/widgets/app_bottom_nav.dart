import 'package:flutter/material.dart';
import 'smooth_motion.dart';

/// Floating 5-icon pill bottom navigation bar.
///
/// Chef mode: Home (0) | Calendar (5) | Add (+) (2) | Dishes (1) | History (3).
/// User mode: Home (0) | Poll (1) | Request (+) (2) | History (3) | Profile (4).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isUserMode;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.isUserMode = false,
  });

  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _iconInactive = Color(0xFF8C96D6);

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
                children: isUserMode
                    ? [
                        _navItem(0, Icons.home_outlined, 'Home'),
                        _navItem(1, Icons.how_to_vote_outlined, 'Public Poll'),
                        _navItem(
                            2, Icons.add_circle_outline_rounded, 'Request Food'),
                        _navItem(3, Icons.history_rounded, 'History'),
                        _navItem(4, Icons.person_outline_rounded, 'Profile'),
                      ]
                    : [
                        _navItem(0, Icons.home_outlined, 'Home'),
                        _navItem(5, Icons.calendar_today_outlined, 'Calendar'),
                        _navItem(
                            2, Icons.add_circle_outline_rounded, 'Add Dish'),
                        _navItem(1, Icons.room_service_outlined, 'Dishes'),
                        _navItem(3, Icons.history_rounded, 'History'),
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
                        color: _periwinkle,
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
