import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_notification.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../services/push_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import 'calendar_screen.dart';
import 'household_tasks_screen.dart';
import 'member_shell.dart';
import 'menu_management_screen.dart';
import 'profile_screen.dart';
import 'tier_selection_screen.dart';
import 'voting_screen.dart';

/// Currently selected bottom-nav tab (0 = Home, 1 = Search/Catalog, 3 = History, 4 = Profile).
final navIndexProvider = StateProvider<int>((ref) => 0);

/// Incremented when the centre "+" is tapped; the catalog listens and opens
/// its Add Dish dialog.
final addDishTriggerProvider = StateProvider<int>((ref) => 0);

/// Hosts a single, persistent bottom navigation bar. Switching tabs swaps
/// the body in place, so the bar never animates or "zooms" like it does when
/// each page pushes its own route.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final Set<String> _seenNotificationIds = <String>{};
  bool _initialLoadDone = false;

  @override
  Widget build(BuildContext context) {
    // Initialize notification permission / setting
    final notificationsEnabled = ref.watch(notificationsEnabledProvider);

    // Listen for all live notifications (Meal Plans & Household Tasks) for ALL roles
    ref.listen<AsyncValue<List<AppNotification>>>(
      notificationsStreamProvider,
      (prev, next) {
        final list = next.valueOrNull;
        if (list == null) return;

        if (!_initialLoadDone) {
          for (final item in list) {
            _seenNotificationIds.add(item.id);
          }
          _initialLoadDone = true;
          return;
        }

        for (final item in list) {
          if (_seenNotificationIds.add(item.id) && notificationsEnabled) {
            final body = item.body.trim().isNotEmpty
                ? item.body.trim()
                : 'Planned by ${item.chefName}: ${item.hasSide ? '${item.mainDish} + ${item.sideDish}' : item.mainDish}';
            PushNotificationService.instance.showNotification(
              id: item.id.hashCode,
              title: item.title,
              body: body,
            );
          }
        }
      },
    );

    final viewMode = ref.watch(effectiveViewModeProvider);
    if (viewMode == AppViewMode.user) {
      return const MemberShell();
    }

    final index = ref.watch(navIndexProvider);
    final stackIndex = switch (index) {
      1 => 1,
      3 => 2,
      4 => 3,
      5 => 4,
      _ => 0,
    };

    const pages = <Widget>[
      TierSelectionScreen(),
      MenuManagementScreen(),
      HouseholdTasksScreen(),
      ProfileScreen(),
      CalendarScreen(),
    ];

    return Scaffold(
      backgroundColor: (index == 0 || index == 1 || index == 3)
          ? Colors.white
          : AppColors.background,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: List<Widget>.generate(pages.length, (i) {
          final isActive = i == stackIndex;
          // The calendar is an overlay: Home stays visible (blurred) behind it.
          final isVisible = isActive || (i == 0 && stackIndex == 4);
          return IgnorePointer(
            ignoring: !isActive,
            child: AnimatedOpacity(
              opacity: isVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: isVisible ? 1.0 : 0.985,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: TickerMode(
                  enabled: isVisible,
                  child: pages[i],
                ),
              ),
            ),
          );
        }),
      ),
      bottomNavigationBar: index == 4
          ? null
          : AppBottomNav(
              currentIndex: index,
              onTap: (i) {
                if (i == 0 || i == 1 || i == 3 || i == 4 || i == 5) {
                  ref.read(navIndexProvider.notifier).state = i;
                } else if (i == 2) {
                  final tier = ref.read(selectedTierProvider);
                  Navigator.of(context)
                      .push(
                    MaterialPageRoute(
                      builder: (_) => VotingScreen(initialTier: tier),
                    ),
                  )
                      .then((_) {
                    ref.invalidate(todayAllMealPlansProvider);
                  });
                }
              },
            ),
    );
  }
}
