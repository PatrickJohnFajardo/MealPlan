import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import 'history_screen.dart';
import 'menu_management_screen.dart';
import 'profile_screen.dart';
import 'tier_selection_screen.dart';

/// Currently selected bottom-nav tab (0 = Home, 1 = Search/Catalog, 3 = History, 4 = Profile).
final navIndexProvider = StateProvider<int>((ref) => 0);

/// Incremented when the centre "+" is tapped; the catalog listens and opens
/// its Add Dish dialog.
final addDishTriggerProvider = StateProvider<int>((ref) => 0);

/// Hosts a single, persistent bottom navigation bar. Switching tabs swaps
/// the body in place, so the bar never animates or "zooms" like it does when
/// each page pushes its own route.
class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(navIndexProvider);

    int stackIndex;
    switch (index) {
      case 1:
        stackIndex = 1;
        break;
      case 3:
        stackIndex = 2;
        break;
      case 4:
        stackIndex = 3;
        break;
      default:
        stackIndex = 0;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: stackIndex,
        children: const [
          TierSelectionScreen(),
          MenuManagementScreen(),
          HistoryScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: index,
        onTap: (i) {
          if (i == 0 || i == 1 || i == 3 || i == 4) {
            ref.read(navIndexProvider.notifier).state = i;
          } else if (i == 2) {
            ref.read(navIndexProvider.notifier).state = 1;
            ref.read(addDishTriggerProvider.notifier).state++;
          }
        },
      ),
    );
  }
}
