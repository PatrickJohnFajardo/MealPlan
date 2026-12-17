import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/chomp_brand.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/request_food_sheet.dart';
import 'main_shell.dart';
import 'notification_screen.dart';
import 'public_poll_screen.dart';

/// CHOMP Home screen matching the Figma layout:
/// - White rounded hero header with date pill, notifications, avatar badge,
///   dynamic Lunch/Dinner prompt, and peeking CHOMP flame mascot.
/// - Deep `#161933` body with `Fast Food`, `Standard`, and `Premium` tier cards
///   (auto-synced with locked winning meals), active Kitchen Status card, and
///   `Lunch` / `Dinner` slot switcher.
class TierSelectionScreen extends ConsumerStatefulWidget {
  const TierSelectionScreen({super.key});

  @override
  ConsumerState<TierSelectionScreen> createState() =>
      _TierSelectionScreenState();
}

class _TierSelectionScreenState extends ConsumerState<TierSelectionScreen> {
  bool _updatingKitchen = false;

  Future<void> _advanceKitchenStatus(MealPlan plan, KitchenStatus next) async {
    setState(() => _updatingKitchen = true);
    try {
      await ref.read(firestoreServiceProvider).updateKitchenStatus(
            date: plan.date,
            tier: plan.tier,
            mealSlot: plan.mealSlot,
            docId: plan.resolvedId,
            status: next,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update status: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingKitchen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Open Request Food sheet when the center "+" button is tapped in User mode
    ref.listen<int>(requestFoodTriggerProvider, (prev, next) {
      if (prev != null && next > prev && mounted) {
        showRequestFoodSheet(context);
      }
    });

    final plansAsync = ref.watch(todayAllMealPlansProvider);
    final mealSlot = ref.watch(selectedMealSlotProvider);
    final viewMode = ref.watch(effectiveViewModeProvider);
    final isChefMode = viewMode == AppViewMode.chef;
    final account = ref.watch(activeChefProvider);
    final todayFormatted =
        DateFormat('EEEE, MMM d, yyyy').format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: CustomScrollView(
            slivers: [
              // ---------------------------------------------------------------
              // White CHOMP Hero Header (Figma Top Card)
              // ---------------------------------------------------------------
              SliverToBoxAdapter(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                  child: Container(
                    color: AppColors.heroSurface,
                    child: SafeArea(
                      bottom: false,
                      child: Stack(
                        children: [
                          // Peeking CHOMP mascot in bottom-right
                          const Positioned(
                            right: -10,
                            bottom: -14,
                            child: IgnorePointer(
                              child: ChompMascot(size: 132),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top bar: Date pill + Bell + Avatar
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppColors.heroBorder,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 14,
                                            color: AppColors.topFlame,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            todayFormatted,
                                            style: const TextStyle(
                                              color: AppColors.heroTextPrimary,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _buildNotificationBell(context, ref),
                                        const SizedBox(width: 10),
                                        _buildUserCircleButton(ref),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 22),

                                // Headline
                                Padding(
                                  padding: const EdgeInsets.only(right: 92),
                                  child: Text(
                                    isChefMode
                                        ? 'What will you\ncook for ${mealSlot.displayName}?'
                                        : 'What are you\ncraving for ${mealSlot.displayName}?',
                                    style: const TextStyle(
                                      color: AppColors.heroTextPrimary,
                                      fontSize: 28,
                                      height: 1.15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.7,
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 10),

                                // Subtitle
                                Padding(
                                  padding: const EdgeInsets.only(right: 110),
                                  child: Text(
                                    isChefMode
                                        ? 'Track your active kitchen request or switch meal slots below.'
                                        : 'Vote on today\'s public poll or request a dish for the kitchen.',
                                    style: const TextStyle(
                                      color: AppColors.heroTextSecondary,
                                      fontSize: 13.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ),

                                // Quick Chef <-> User switcher pill for Chefs/Admins
                                if (account != null &&
                                    account.isChefOrAdmin) ...[
                                  const SizedBox(height: 14),
                                  GestureDetector(
                                    onTap: () {
                                      ref
                                          .read(activeViewModeProvider.notifier)
                                          .state = isChefMode
                                          ? AppViewMode.user
                                          : AppViewMode.chef;
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.midFlame
                                            .withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppColors.topFlame
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isChefMode
                                                ? Icons.restaurant_rounded
                                                : Icons.how_to_vote_rounded,
                                            size: 13,
                                            color: AppColors.midFlame,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            isChefMode
                                                ? 'Chef Mode • Switch to User'
                                                : 'User Mode • Switch to Chef',
                                            style: const TextStyle(
                                              color: AppColors.midFlame,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ---------------------------------------------------------------
              // Deep Navy Body: Tier Cards + Kitchen Status + Meal Slot Switcher
              // ---------------------------------------------------------------
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                sliver: SliverToBoxAdapter(
                  child: plansAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: MealLoadingAnimation(
                          message: 'CHECKING PLANS',
                          width: 150,
                          height: 95,
                        ),
                      ),
                    ),
                    error: (err, _) => AppCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.danger,
                            size: 36,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Couldn\'t load plans',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$err',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () =>
                                ref.invalidate(todayAllMealPlansProvider),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                    data: (planMap) {
                      final activePlan = _resolveActiveLockedPlan(planMap);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final tier in const [
                            PlanTier.fastFood,
                            PlanTier.standard,
                            PlanTier.premium,
                          ]) ...[
                            _buildTierCard(
                              context,
                              tier: tier,
                              plan: planMap[tier],
                            ),
                            const SizedBox(height: 12),
                          ],

                          const SizedBox(height: 8),

                          // Active Kitchen Status Card (Exact Figma card)
                          _buildKitchenStatusCard(
                            context,
                            plan: activePlan,
                            mealSlot: mealSlot,
                            isChefMode: isChefMode,
                          ),

                          const SizedBox(height: 22),

                          // Choose Meal Slot (Lunch / Dinner)
                          const Text(
                            'Choose Meal Slot',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _MealSlotTile(
                                  slot: MealSlot.lunch,
                                  icon: Icons.wb_sunny_outlined,
                                  selected: mealSlot == MealSlot.lunch,
                                  onTap: () => ref
                                      .read(selectedMealSlotProvider.notifier)
                                      .state = MealSlot.lunch,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _MealSlotTile(
                                  slot: MealSlot.dinner,
                                  icon: Icons.bakery_dining_outlined,
                                  selected: mealSlot == MealSlot.dinner,
                                  onTap: () => ref
                                      .read(selectedMealSlotProvider.notifier)
                                      .state = MealSlot.dinner,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  MealPlan? _resolveActiveLockedPlan(Map<PlanTier, MealPlan?> planMap) {
    final locked = planMap.values.whereType<MealPlan>().toList();
    if (locked.isEmpty) return null;
    locked.sort((a, b) => b.lockedAt.compareTo(a.lockedAt));
    return locked.first;
  }

  Widget _buildTierCard(
    BuildContext context, {
    required PlanTier tier,
    required MealPlan? plan,
  }) {
    final hasLocked = plan != null;

    return GestureDetector(
      onTap: () {
        ref.read(selectedTierProvider.notifier).state = tier;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PublicPollScreen(tier: tier)),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: hasLocked ? AppColors.topFlame : AppColors.border,
            width: hasLocked ? 1.5 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.topFlame,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                tier.icon,
                color: AppColors.deepNavy,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tier.prettyName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasLocked
                        ? '${plan.mainDish} • Locked in'
                        : 'No meal locked in yet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          hasLocked ? AppColors.success : AppColors.textMuted,
                      fontSize: 12.5,
                      fontWeight:
                          hasLocked ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              color: AppColors.topFlame,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKitchenStatusCard(
    BuildContext context, {
    required MealPlan? plan,
    required MealSlot mealSlot,
    required bool isChefMode,
  }) {
    final status = plan?.kitchenStatus ?? KitchenStatus.pending;
    final KitchenStatus? nextStatus = plan == null
        ? null
        : switch (status) {
            KitchenStatus.pending => KitchenStatus.cooking,
            KitchenStatus.cooking => KitchenStatus.ready,
            KitchenStatus.ready => KitchenStatus.served,
            KitchenStatus.served => null,
          };

    final nextLabel = switch (status) {
      KitchenStatus.pending => 'Start Cooking',
      KitchenStatus.cooking => 'Mark Ready',
      KitchenStatus.ready => 'Mark Served',
      KitchenStatus.served => 'Served',
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: plan == null
                      ? AppColors.surfaceMuted
                      : AppColors.topFlame,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.soup_kitchen_rounded,
                      size: 13,
                      color: plan == null
                          ? AppColors.textMuted
                          : AppColors.deepNavy,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      plan == null ? 'Waiting for Poll' : status.badgeLabel,
                      style: TextStyle(
                        color: plan == null
                            ? AppColors.textMuted
                            : AppColors.deepNavy,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (plan != null) ...[
                const Spacer(),
                Flexible(
                  child: Text(
                    plan.mainDish,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.topFlame,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plan == null
                ? 'No ${mealSlot.displayName} meal locked yet'
                : status.headline,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            plan == null
                ? (isChefMode
                    ? 'Meals auto-lock here once users vote on a public poll.'
                    : 'Tap any tier above to vote or request a dish.')
                : status.subtitleForSlot(plan.mealSlot),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
            ),
          ),
          if (isChefMode && plan != null && nextStatus != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: FilledButton.icon(
                onPressed: _updatingKitchen
                    ? null
                    : () => _advanceKitchenStatus(plan, nextStatus),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.midFlame,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _updatingKitchen
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(
                  nextLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNotificationBell(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NotificationScreen()),
        );
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.heroBorder, width: 1.2),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: AppColors.heroTextPrimary,
              size: 20,
            ),
          ),
          if (unreadCount > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                alignment: Alignment.center,
                child: Text(
                  unreadCount > 9 ? '9+' : '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUserCircleButton(WidgetRef ref) {
    final chef = ref.watch(activeChefProvider);
    final initials = chef?.initials ?? 'U';
    return GestureDetector(
      onTap: () => ref.read(navIndexProvider.notifier).state = 4,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.topFlame,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          initials,
          style: const TextStyle(
            color: AppColors.deepNavy,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _MealSlotTile extends StatelessWidget {
  final MealSlot slot;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _MealSlotTile({
    required this.slot,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.midFlame.withValues(alpha: 0.22)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.topFlame : AppColors.border,
            width: selected ? 1.8 : 1.1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 26,
              color: selected ? Colors.white : AppColors.topFlame,
            ),
            const SizedBox(height: 8),
            Text(
              slot.displayName,
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
