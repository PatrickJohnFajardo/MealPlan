import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_notification.dart';
import '../models/plan_tier.dart';
import '../models/voting_session.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../services/push_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/request_food_sheet.dart';
import 'calendar_screen.dart';
import 'history_screen.dart';
import 'menu_management_screen.dart';
import 'profile_screen.dart';
import 'public_poll_screen.dart';
import 'tier_selection_screen.dart' hide selectedMealSlotProvider;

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

    // Listen for newly locked meal plans to fire OS/phone notifications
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
            final dishSummary = item.hasSide
                ? '${item.mainDish} + ${item.sideDish}'
                : item.mainDish;
            PushNotificationService.instance.showNotification(
              id: item.id.hashCode,
              title: item.title,
              body: 'Planned by ${item.chefName}: $dishSummary',
            );
          }
        }
      },
    );

    final viewMode = ref.watch(effectiveViewModeProvider);
    final isUserMode = viewMode == AppViewMode.user;
    final selectedTier = ref.watch(selectedTierProvider) ?? PlanTier.standard;
    final mealSlot = ref.watch(selectedMealSlotProvider);
    final firestore = ref.watch(firestoreServiceProvider);
    final pollSessionId = VotingSession.buildSessionId(
      date: firestore.todayString,
      mealSlot: mealSlot,
      tier: selectedTier,
    );
    final activeOptions = isUserMode
        ? (ref.watch(pollOptionsStreamProvider(pollSessionId)).valueOrNull ??
                const [])
            .where((o) => o.isActive)
            .toList()
        : const [];
    final myVote = isUserMode
        ? ref.watch(currentUserPollVoteProvider(pollSessionId)).valueOrNull
        : null;
    final showPollDot = isUserMode && activeOptions.isNotEmpty && myVote == null;
    final index = ref.watch(navIndexProvider);
    final stackIndex = switch (index) {
      1 => 1,
      3 => 2,
      4 => 3,
      5 => 4,
      _ => 0,
    };

    final pages = <Widget>[
      const TierSelectionScreen(),
      if (isUserMode)
        PublicPollScreen(tier: selectedTier, showBackButton: false)
      else
        const MenuManagementScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
      const CalendarScreen(),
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
          return IgnorePointer(
            ignoring: !isActive,
            child: AnimatedOpacity(
              opacity: isActive ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: isActive ? 1.0 : 0.985,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: TickerMode(
                  enabled: isActive,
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
              isUserMode: isUserMode,
              showPollDot: showPollDot,
              onTap: (i) {
                if (i == 0 || i == 1 || i == 3 || i == 4 || i == 5) {
                  ref.read(navIndexProvider.notifier).state = i;
                } else if (i == 2) {
                  if (isUserMode) {
                    showRequestFoodSheet(context);
                  } else {
                    ref.read(navIndexProvider.notifier).state = 1;
                    ref.read(addDishTriggerProvider.notifier).state++;
                  }
                }
              },
            ),
    );
  }
}
