import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// CHOMP floating white pill bottom navigation bar matching the Figma design.
///
/// Indices:
/// - `0` = Home
/// - `1` = Menu / Dishes (or Public Poll in User mode)
/// - `2` = Center "+" action (Add Dish for Chefs / Request Food for Users)
/// - `3` = History
/// - `4` = Profile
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

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                height: 66,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.heroSurface,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _navIcon(
                      index: 0,
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      tooltip: 'Home',
                    ),
                    _navIcon(
                      index: 1,
                      icon: isUserMode
                          ? Icons.how_to_vote_outlined
                          : Icons.room_service_outlined,
                      activeIcon: isUserMode
                          ? Icons.how_to_vote_rounded
                          : Icons.room_service_rounded,
                      tooltip: isUserMode ? 'Public Poll' : 'Menu',
                    ),
                    _navIcon(
                      index: 2,
                      icon: Icons.add_circle_outline_rounded,
                      activeIcon: Icons.add_circle_rounded,
                      tooltip: isUserMode ? 'Request Food' : 'Add Dish',
                    ),
                    _navIcon(
                      index: 3,
                      icon: Icons.history_rounded,
                      activeIcon: Icons.history_rounded,
                      tooltip: 'History',
                    ),
                    _navIcon(
                      index: 4,
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      tooltip: 'Profile',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navIcon({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String tooltip,
  }) {
    final selected = currentIndex == index;
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          splashColor: AppColors.midFlame.withValues(alpha: 0.14),
          highlightColor: AppColors.midFlame.withValues(alpha: 0.08),
          onTap: () => onTap(index),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: selected ? AppColors.deepNavy : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                selected ? activeIcon : icon,
                size: 24,
                color: selected
                    ? Colors.white
                    : AppColors.deepNavy.withValues(alpha: 0.78),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
