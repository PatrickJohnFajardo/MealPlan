import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'smooth_motion.dart';

/// Floating 5-icon pill bottom navigation bar with:
/// - Expanding active periwinkle pill (filled icon + concise label)
/// - Glowing CHOMP flame gradient center "+" hero action
/// - Optional live emerald indicator dot on the User Poll tab
///
/// Chef mode: Home (0) | Calendar (5) | Add (+) (2) | Dishes (1) | History (3).
/// User mode: Home (0) | Poll (1) | Request (+) (2) | History (3) | Profile (4).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isUserMode;
  final bool showPollDot;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.isUserMode = false,
    this.showPollDot = false,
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _periwinkle.withValues(alpha: 0.22),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.32),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: isUserMode
                    ? [
                        _navItem(
                          0,
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                        ),
                        _navItem(
                          1,
                          icon: Icons.how_to_vote_outlined,
                          activeIcon: Icons.how_to_vote_rounded,
                          label: 'Poll',
                          showDot: showPollDot,
                        ),
                        _heroPlusItem('Request Food'),
                        _navItem(
                          3,
                          icon: Icons.history_rounded,
                          activeIcon: Icons.history_rounded,
                          label: 'History',
                        ),
                        _navItem(
                          4,
                          icon: Icons.person_outline_rounded,
                          activeIcon: Icons.person_rounded,
                          label: 'Profile',
                        ),
                      ]
                    : [
                        _navItem(
                          0,
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                        ),
                        _navItem(
                          5,
                          icon: Icons.calendar_today_outlined,
                          activeIcon: Icons.calendar_today_rounded,
                          label: 'Shifts',
                        ),
                        _heroPlusItem('Add Dish'),
                        _navItem(
                          1,
                          icon: Icons.room_service_outlined,
                          activeIcon: Icons.room_service_rounded,
                          label: 'Dishes',
                        ),
                        _navItem(
                          3,
                          icon: Icons.history_rounded,
                          activeIcon: Icons.history_rounded,
                          label: 'History',
                        ),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroPlusItem(String tooltip) {
    return Tooltip(
      message: tooltip,
      child: SmoothTapScale(
        pressedScale: 0.90,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onTap(2),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: AppGradients.flameHorizontal,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.midFlame.withValues(alpha: 0.45),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    int index, {
    required IconData icon,
    required IconData activeIcon,
    required String label,
    bool showDot = false,
  }) {
    final selected = currentIndex == index;
    return Tooltip(
      message: label,
      child: SmoothTapScale(
        pressedScale: 0.92,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onTap(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: selected ? 12 : 9),
            decoration: BoxDecoration(
              color: selected ? _periwinkle : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      selected ? activeIcon : icon,
                      color: selected ? Colors.white : _iconInactive,
                      size: 22,
                    ),
                    if (showDot && !selected)
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                            border: Border.all(color: _navy, width: 1.4),
                          ),
                        ),
                      ),
                  ],
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
