import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import 'menu_management_screen.dart';
import 'profile_screen.dart';
import 'tier_selection_screen.dart';

/// Currently selected bottom-nav tab (0 = Home, 1 = Search/Catalog).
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: index == 4 ? 2 : (index == 1 ? 1 : 0),
        children: const [
          TierSelectionScreen(),
          MenuManagementScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: index,
        onTap: (i) {
          if (i == 0 || i == 1 || i == 4) {
            ref.read(navIndexProvider.notifier).state = i;
          } else if (i == 2) {
            ref.read(navIndexProvider.notifier).state = 1;
            ref.read(addDishTriggerProvider.notifier).state++;
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Coming soon')),
            );
          }
        },
      ),
    );
  }
}
