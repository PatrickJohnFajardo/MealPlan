import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/household_member.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart' as app_providers;
import '../providers/providers.dart' hide selectedMealSlotProvider;
import '../theme/app_theme.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
import 'main_shell.dart';
import 'notification_screen.dart';
import 'voting_screen.dart';

/// Currently selected meal slot on the Home screen ('Lunch' or 'Dinner').
final selectedMealSlotProvider = StateProvider<String>((ref) => 'Lunch');

/// Tracks the Chef's local cooking status ('requested' | 'cooking' | 'ready').
final activeCookingStatusProvider = StateProvider<String>((ref) => 'requested');

class TierSelectionScreen extends ConsumerWidget {
  const TierSelectionScreen({super.key});

  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _navyBorder = Color(0xFF7C8BFF);
  static const _cardBorder = Color(0xFFEAEAF2);
  static const _softFill = Color(0xFFEEEDF6);
  static const _bodySubtext = Color(0xFF7A7F9A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(todayAllMealPlansProvider);
    final membersAsync = ref.watch(householdMembersProvider);
    final members = membersAsync.valueOrNull ?? const <HouseholdMember>[];
    final mealSlot = ref.watch(selectedMealSlotProvider);
    final cookingStatus = ref.watch(activeCookingStatusProvider);
    final todayFormatted = DateFormat('EEEE, MMM d, y').format(DateTime.now());

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Deep navy curved header
          _buildHeader(context, ref, todayFormatted),

          // Scrollable white body
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: plansAsync.when(
                  data: (planMap) {
                    final lockedPlans =
                        planMap.values.whereType<MealPlan>().toList()
                          ..sort((a, b) => b.lockedAt.compareTo(a.lockedAt));
                    final activePlan =
                        lockedPlans.isEmpty ? null : lockedPlans.first;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
                      children: [
                        _buildMealSlotToggle(ref, mealSlot),
                        const SizedBox(height: 30),
                        const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Meal Tiers',
                                style: TextStyle(
                                  color: _navy,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              'Tap to roll',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (final tier in const [
                          PlanTier.fastFood,
                          PlanTier.standard,
                          PlanTier.premium,
                        ]) ...[
                          _buildTierCard(
                            context,
                            ref,
                            tier: tier,
                            plan: planMap[tier],
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 22),
                        _buildStatusCard(
                          context: context,
                          ref: ref,
                          mealSlot: mealSlot,
                          activePlan: activePlan,
                          cookingStatus: cookingStatus,
                          members: members,
                        ),
                      ],
                    );
                  },
                  loading: () => const Center(
                    child: MealLoadingAnimation(
                      message: 'CHECKING PLANS',
                      width: 150,
                      height: 95,
                    ),
                  ),
                  error: (err, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _navy.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: const Icon(Icons.error_outline_rounded,
                                  color: AppColors.danger),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Couldn\'t load plans',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '$err',
                              style: const TextStyle(
                                color: _bodySubtext,
                                fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                              ),
                              onPressed: () {
                                ref.invalidate(todayAllMealPlansProvider);
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WidgetRef ref,
    String todayFormatted,
  ) {
    const headline = TextStyle(
      fontFamily: 'Quicksand',
      color: Colors.white,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      height: 1.12,
      letterSpacing: -0.4,
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Container(
        width: double.infinity,
        color: _navy,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Stack(
                children: [
                  // Animated FlameMascot peeking from the bottom-right
                  const Positioned(
                    right: -18,
                    bottom: -28,
                    child: IgnorePointer(
                      child: FlameMascot(
                        size: 112,
                        showGlow: false,
                        peekIn: true,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 42),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top bar: date pill on left, bell & avatar on right
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _navyBorder,
                                    width: 1.2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        todayFormatted,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildNotificationBell(context, ref),
                                const SizedBox(width: 8),
                                _buildUserCircleButton(ref),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        const FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: 'What’s on the\nmenu '),
                                TextSpan(
                                  text: 'today',
                                  style: TextStyle(color: _periwinkle),
                                ),
                                TextSpan(text: '?'),
                              ],
                            ),
                            style: headline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserCircleButton(WidgetRef ref) {
    final chef = ref.watch(activeChefProvider);
    final name = chef == null ? 'Chef' : _titleCase(chef.name);
    final initials = name
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p[0])
        .take(2)
        .join()
        .toUpperCase();

    return Tooltip(
      message: '$name · Profile',
      child: SmoothTapScale(
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => ref.read(navIndexProvider.notifier).state = 4,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: _periwinkle,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: chef != null && initials.isNotEmpty
                  ? Text(
                      initials,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    )
                  : const Icon(
                      Icons.person_rounded,
                      color: _navy,
                      size: 22,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTierCard(
    BuildContext context,
    WidgetRef ref, {
    required PlanTier tier,
    required MealPlan? plan,
  }) {
    final IconData iconData = switch (tier) {
      PlanTier.fastFood => Icons.lunch_dining_outlined,
      PlanTier.standard => Icons.restaurant_rounded,
      PlanTier.premium => Icons.workspace_premium_outlined,
    };

    final isLocked = plan != null;
    final isVotedWinner = isLocked &&
        (plan.lockSource == LockSource.majorityAutoLock ||
            plan.lockSource == LockSource.cutoffAutoLock);

    return SmoothTapScale(
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isLocked
                ? AppColors.success.withValues(alpha: 0.45)
                : _cardBorder,
            width: isLocked ? 1.4 : 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(selectedTierProvider.notifier).state = tier;
            Navigator.of(context)
                .push(
              MaterialPageRoute(
                builder: (_) => VotingScreen(initialTier: tier),
              ),
            )
                .then((_) {
              ref.invalidate(todayAllMealPlansProvider);
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _navy,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(iconData, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tier.prettyName,
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        plan == null
                            ? 'No meal locked in yet'
                            : (isVotedWinner
                                ? 'Voted · ${_titleCase(plan.mainDish)}'
                                : (plan.hasSide
                                    ? '${_titleCase(plan.mainDish)} · ${_titleCase(plan.sideDishDisplay)}'
                                    : _titleCase(plan.mainDish))),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isLocked ? AppColors.success : _bodySubtext,
                          fontSize: 12,
                          fontWeight:
                              isLocked ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isLocked
                        ? AppColors.success.withValues(alpha: 0.14)
                        : _softFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isLocked ? Icons.lock_rounded : Icons.casino_outlined,
                    color: isLocked ? AppColors.success : _navy,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard({
    required BuildContext context,
    required WidgetRef ref,
    required String mealSlot,
    required MealPlan? activePlan,
    required String cookingStatus,
    required List<HouseholdMember> members,
  }) {
    final chef = ref.watch(activeChefProvider);
    final chefName = chef == null ? 'Chef' : _titleCase(chef.name);
    final headcount = members.where((m) {
      return mealSlot == 'Lunch' ? m.eatingLunch : m.eatingDinner;
    }).length;
    final headcountText =
        members.isNotEmpty ? ' · $headcount eating $mealSlot' : '';

    final lockedDish = activePlan?.mainDish;
    final effectiveStatus = activePlan == null
        ? cookingStatus
        : switch (activePlan.kitchenStatus) {
            KitchenStatus.cooking => 'cooking',
            KitchenStatus.ready || KitchenStatus.served => 'ready',
            KitchenStatus.pending => cookingStatus == 'cooking' || cookingStatus == 'ready'
                ? cookingStatus
                : 'requested',
          };

    Future<void> setStatus(String status) async {
      ref.read(activeCookingStatusProvider.notifier).state = status;
      final firestore = ref.read(firestoreServiceProvider);
      if (activePlan != null) {
        final nextKitchen = status == 'ready'
            ? KitchenStatus.ready
            : (status == 'cooking'
                ? KitchenStatus.cooking
                : KitchenStatus.pending);
        await firestore.updateKitchenStatus(
          date: activePlan.date,
          tier: activePlan.tier,
          mealSlot: activePlan.mealSlot,
          docId: activePlan.resolvedId,
          status: nextKitchen,
        );
      }
      await firestore.updateTodayCookingStatus(
        cookingStatus: status,
        mealSlot: mealSlot,
        chefName: chefName,
      );
    }

    String badgeLabel;
    String title;
    String subtitle;
    IconData badgeIcon = Icons.soup_kitchen_outlined;
    VoidCallback? onTap;

    if (lockedDish != null) {
      if (effectiveStatus == 'ready') {
        badgeLabel = 'Ready to Serve';
        badgeIcon = Icons.check_circle_outline_rounded;
        title = '${_titleCase(lockedDish)} is Ready';
        subtitle = 'Household has been notified$headcountText.';
      } else if (effectiveStatus == 'cooking') {
        badgeLabel = 'In Progress';
        title = '${_titleCase(lockedDish)} is Cooking';
        subtitle = '$mealSlot preparation is underway$headcountText.';
        onTap = () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text('Mark $mealSlot ready?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Not yet'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Ready'),
                ),
              ],
            ),
          );
          if (confirmed == true) await setStatus('ready');
        };
      } else {
        badgeLabel = 'Requested';
        title = '${_titleCase(lockedDish)} is locked in';
        subtitle = 'Tap here when you start cooking$headcountText.';
        onTap = () => setStatus('cooking');
      }
    } else {
      badgeLabel = 'Pending';
      title = 'No active kitchen request';
      subtitle = 'Waiting for members to decide or roll a $mealSlot tier above$headcountText.';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(badgeIcon, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    badgeLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _navy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _bodySubtext,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMealSlotToggle(WidgetRef ref, String mealSlot) {
    Widget segment(String label, IconData icon) {
      final selected = mealSlot == label;
      final color = selected ? Colors.white : _navy;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ref.read(selectedMealSlotProvider.notifier).state = label;
            ref.read(app_providers.selectedMealSlotProvider.notifier).state =
                label == 'Dinner' ? MealSlot.dinner : MealSlot.lunch;
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? _navy : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 17),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _softFill,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          segment('Lunch', Icons.wb_sunny_outlined),
          segment('Dinner', Icons.dark_mode_outlined),
        ],
      ),
    );
  }

  static String _titleCase(String s) {
    if (s.toUpperCase() == 'VIP SCALE' || s.toUpperCase() == 'CHEF 1') {
      return 'VIP Scale';
    }
    if (s.toUpperCase() == 'CHEF 2') return 'Jen';
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Widget _buildNotificationBell(BuildContext context, WidgetRef ref) {
    final hasUnread = ref.watch(hasUnreadNotificationsProvider);

    return SmoothTapScale(
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => NotificationScreen.open(context),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _navy,
            shape: BoxShape.circle,
            border: Border.all(
              color: _navyBorder,
              width: 1.2,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
                size: 22,
              ),
              if (hasUnread)
                Positioned(
                  top: 9,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFEF4444),
                      border: Border.all(color: _navy, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
