import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/household_member.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart' as app_providers;
import '../providers/providers.dart' hide selectedMealSlotProvider;
import '../theme/app_theme.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
import 'main_shell.dart';
import 'notification_screen.dart';
import 'public_poll_screen.dart';

/// Currently selected meal slot on the Home screen ('Lunch' or 'Dinner').
final selectedMealSlotProvider = StateProvider<String>((ref) => 'Lunch');

/// Tracks the Chef's local cooking status ('requested' | 'cooking' | 'ready').
final activeCookingStatusProvider = StateProvider<String>((ref) => 'requested');

class TierSelectionScreen extends ConsumerWidget {
  const TierSelectionScreen({super.key});

  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _navyBorder = Color(0xFF3E4680);
  static const _bodySubtext = Color(0xFF7A7F9A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(todayAllMealPlansProvider);
    final votesAsync = ref.watch(todayVotesProvider);
    final membersAsync = ref.watch(householdMembersProvider);
    final todayVotes = votesAsync.valueOrNull ?? const <UserVote>[];
    final members = membersAsync.valueOrNull ?? const <HouseholdMember>[];
    final mealSlot = ref.watch(selectedMealSlotProvider);
    final viewMode = ref.watch(effectiveViewModeProvider);
    final isUserMode = viewMode == AppViewMode.user;
    final cookingStatus = ref.watch(activeCookingStatusProvider);
    final todayFormatted = DateFormat('EEE, MMM d, y').format(DateTime.now());

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Deep navy curved header
          _buildHeader(context, ref, todayFormatted, mealSlot, isUserMode),

          // Scrollable white body
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: plansAsync.when(
                  data: (planMap) {
                    final hasAnyLocked = planMap.values.any((p) => p != null);
                    return RefreshIndicator(
                      color: _navy,
                      onRefresh: () async {
                        ref.invalidate(todayAllMealPlansProvider);
                        ref.invalidate(recentWinnersProvider);
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 118),
                        children: [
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
                            const SizedBox(height: 14),
                          ],
                          const SizedBox(height: 6),
                          _buildStatusCard(
                            context: context,
                            ref: ref,
                            mealSlot: mealSlot,
                            hasAnyLocked: hasAnyLocked,
                            cookingStatus: cookingStatus,
                            todayVotes: todayVotes,
                            members: members,
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Choose Meal Slot',
                            style: TextStyle(
                              color: _navy,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildMealSlotCard(
                                  ref: ref,
                                  label: 'Lunch',
                                  icon: Icons.wb_sunny_outlined,
                                  selected: mealSlot == 'Lunch',
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _buildMealSlotCard(
                                  ref: ref,
                                  label: 'Dinner',
                                  icon: Icons.bakery_dining_outlined,
                                  selected: mealSlot == 'Dinner',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
    String mealSlot,
    bool isUserMode,
  ) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        width: double.infinity,
        color: _navy,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Animated FlameMascot anchored to bottom-right
                  const Positioned(
                    right: -24,
                    bottom: -42,
                    child: IgnorePointer(
                      child: FlameMascot(
                        size: 136,
                        showGlow: false,
                        peekIn: true,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                                  color: _navy,
                                  borderRadius: BorderRadius.circular(999),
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
                                      color: _periwinkle,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        todayFormatted,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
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
                                const SizedBox(width: 10),
                                _buildUserCircleButton(ref),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Padding(
                          padding: const EdgeInsets.only(right: 120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isUserMode)
                                const Text(
                                  'What will you',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    isUserMode ? 'Vote for ' : 'cook for ',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                  Flexible(
                                    child: ClipRect(
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 320),
                                        switchInCurve: Curves.easeOutCubic,
                                        switchOutCurve: Curves.easeInCubic,
                                        layoutBuilder: (currentChild,
                                            previousChildren) {
                                          return Stack(
                                            alignment: Alignment.centerLeft,
                                            children: [
                                              ...previousChildren,
                                              if (currentChild != null)
                                                currentChild,
                                            ],
                                          );
                                        },
                                        transitionBuilder: (child, anim) {
                                          final isIncoming = child.key ==
                                              ValueKey<String>(mealSlot);
                                          final beginOffset = isIncoming
                                              ? const Offset(0, 0.55)
                                              : const Offset(0, -0.55);
                                          return FadeTransition(
                                            opacity: anim,
                                            child: SlideTransition(
                                              position: Tween<Offset>(
                                                begin: beginOffset,
                                                end: Offset.zero,
                                              ).animate(anim),
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: Text(
                                          isUserMode ? '$mealSlot!' : '$mealSlot?',
                                          key: ValueKey<String>(mealSlot),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _periwinkle,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w800,
                                            height: 1.15,
                                            letterSpacing: -0.6,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isUserMode
                                    ? 'Vote or request a dish before ${mealSlot == 'Lunch' ? '10:30 AM' : '4:00 PM'}'
                                    : 'Track your active kitchen request or\nswitch meal slots below.',
                                style: const TextStyle(
                                  color: _periwinkleMuted,
                                  fontSize: 12.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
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
    final isLocked = plan != null;
    final isUserMode =
        ref.watch(effectiveViewModeProvider) == AppViewMode.user;
    final slotStr = ref.watch(selectedMealSlotProvider);
    final slotEnum = slotStr == 'Dinner' ? MealSlot.dinner : MealSlot.lunch;
    final firestore = ref.watch(firestoreServiceProvider);
    final sessionId = VotingSession.buildSessionId(
      date: firestore.todayString,
      mealSlot: slotEnum,
      tier: tier,
    );
    final pollOptions =
        ref.watch(pollOptionsStreamProvider(sessionId)).valueOrNull ?? const [];
    final pollSession =
        ref.watch(activePublicPollSessionProvider(tier)).valueOrNull;
    final needsTieBreak = !isLocked && pollSession?.needsTieBreak == true;
    final activeOptions = pollOptions.where((o) => o.isActive).toList();
    final totalVotes =
        activeOptions.fold<int>(0, (sum, o) => sum + o.voteCount);

    final String subtitleText;
    if (isLocked) {
      subtitleText = 'Winner: ${plan.mainDish}';
    } else if (activeOptions.isNotEmpty) {
      final dishWord = activeOptions.length == 1 ? 'dish' : 'dishes';
      final voteWord = totalVotes == 1 ? 'vote' : 'votes';
      subtitleText =
          '${activeOptions.length} $dishWord • $totalVotes $voteWord\nLeading: ${activeOptions.first.dishName}';
    } else {
      subtitleText = isUserMode
          ? 'No requests yet • Tap to nominate'
          : 'No meal locked in yet';
    }

    final IconData iconData = switch (tier) {
      PlanTier.fastFood => Icons.fastfood_outlined,
      PlanTier.standard => Icons.restaurant_rounded,
      PlanTier.premium => Icons.workspace_premium_outlined,
    };

    return SmoothTapScale(
      child: Material(
        color: _navy,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(selectedTierProvider.notifier).state = tier;
            final slotStr = ref.read(selectedMealSlotProvider);
            ref.read(app_providers.selectedMealSlotProvider.notifier).state =
                slotStr == 'Dinner' ? MealSlot.dinner : MealSlot.lunch;
            Navigator.of(context)
                .push(
              MaterialPageRoute(
                builder: (_) => PublicPollScreen(tier: tier),
              ),
            )
                .then((_) {
              ref.invalidate(todayAllMealPlansProvider);
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(iconData, color: _navy, size: 22),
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
                          const SizedBox(height: 4),
                          Text(
                            subtitleText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isLocked
                                  ? AppColors.success
                                  : _periwinkleMuted,
                              fontSize: 12,
                              height: 1.35,
                              fontWeight:
                                  isLocked ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (needsTieBreak)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.6),
                          ),
                        ),
                        child: const Text(
                          'Tie-Break',
                          style: TextStyle(
                            color: AppColors.warning,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else if (!isLocked && activeOptions.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _periwinkle.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${activeOptions.length} req',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: _periwinkle,
                              size: 14,
                            ),
                          ],
                        ),
                      )
                    else
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: _periwinkle,
                        size: 20,
                      ),
                  ],
                ),
                if (isLocked) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        _dishRow('Main', plan.mainDish),
                        const SizedBox(height: 8),
                        _dishRow('Side', plan.sideDishDisplay),
                      ],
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

  Widget _buildStatusCard({
    required BuildContext context,
    required WidgetRef ref,
    required String mealSlot,
    required bool hasAnyLocked,
    required String cookingStatus,
    required List<UserVote> todayVotes,
    required List<HouseholdMember> members,
  }) {
    final chef = ref.watch(activeChefProvider);
    final chefName = chef == null ? 'Chef' : _titleCase(chef.name);
    final headcount = members.where((m) {
      return mealSlot == 'Lunch' ? m.eatingLunch : m.eatingDinner;
    }).length;
    final headcountText = members.isNotEmpty
        ? ' · $headcount eating $mealSlot'
        : '';

    String badgeLabel;
    String title;
    String subtitle;
    Color badgeColor = _navy;
    final canOpenVotes = todayVotes.isNotEmpty;

    String leadingDish = 'Nominated Dish';
    if (todayVotes.isNotEmpty) {
      final counts = <String, int>{};
      for (final v in todayVotes) {
        if (v.selectedDishName.trim().isNotEmpty) {
          counts[v.selectedDishName.trim()] =
              (counts[v.selectedDishName.trim()] ?? 0) + 1;
        }
      }
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (sorted.isNotEmpty) leadingDish = sorted.first.key;
    }

    if (hasAnyLocked) {
      if (cookingStatus == 'ready') {
        badgeLabel = 'Ready to Serve';
        badgeColor = const Color(0xFF10B981);
        title = '$mealSlot is Ready!';
        subtitle = 'Household has been notified$headcountText.';
      } else if (cookingStatus == 'cooking') {
        badgeLabel = 'In Progress';
        badgeColor = const Color(0xFF463FD6);
        title = 'Your request is Cooking';
        subtitle = '$mealSlot preparation is underway$headcountText.';
      } else {
        badgeLabel = 'Requested';
        badgeColor = _navy;
        title = 'Meal locked & ready to cook';
        subtitle = 'Tap Start Cooking when you begin$headcountText.';
      }
    } else if (todayVotes.isNotEmpty) {
      final total = todayVotes.length;
      final voteWord = total == 1 ? 'vote' : 'votes';
      badgeLabel = 'Live Voting · $total $voteWord';
      badgeColor = const Color(0xFF463FD6);
      title = 'Leading: $leadingDish';
      subtitle = 'Tap to see voters, allergens & lock winner$headcountText';
    } else {
      badgeLabel = 'Pending';
      title = 'No active kitchen request';
      subtitle = 'Lock in a $mealSlot meal tier above to start cooking$headcountText.';
    }

    return SmoothTapScale(
      enabled: canOpenVotes,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canOpenVotes
              ? () => _showVotesAndAllergensSheet(
                    context,
                    ref,
                    todayVotes,
                    leadingDish: leadingDish,
                    mealSlot: mealSlot,
                    chefName: chefName,
                  )
              : null,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _navy, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            todayVotes.isNotEmpty && !hasAnyLocked
                                ? Icons.how_to_vote_rounded
                                : cookingStatus == 'ready' && hasAnyLocked
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.soup_kitchen_outlined,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            badgeLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (canOpenVotes)
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: _navy,
                        size: 20,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  child: Align(
                    key: ValueKey<String>('$badgeLabel|$mealSlot|$title'),
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: _navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: _bodySubtext,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasAnyLocked && cookingStatus != 'ready') ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cookingStatus == 'cooking'
                            ? const Color(0xFF10B981)
                            : _navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () async {
                        final nextStatus =
                            cookingStatus == 'cooking' ? 'ready' : 'cooking';
                        ref.read(activeCookingStatusProvider.notifier).state =
                            nextStatus;
                        await ref
                            .read(firestoreServiceProvider)
                            .updateTodayCookingStatus(
                              cookingStatus: nextStatus,
                              mealSlot: mealSlot,
                              chefName: chefName,
                            );
                      },
                      icon: Icon(
                        cookingStatus == 'cooking'
                            ? Icons.check_rounded
                            : Icons.local_fire_department_rounded,
                        size: 18,
                      ),
                      label: Text(
                        cookingStatus == 'cooking'
                            ? 'Mark $mealSlot Ready'
                            : 'Start Cooking $mealSlot',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  void _showVotesAndAllergensSheet(
    BuildContext context,
    WidgetRef ref,
    List<UserVote> votes, {
    required String leadingDish,
    required String mealSlot,
    required String chefName,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1D5DB),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Household Votes & Allergens',
                                style: TextStyle(
                                  color: _navy,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${votes.length} ${votes.length == 1 ? 'member' : 'members'} voted today',
                                style: const TextStyle(
                                  color: _bodySubtext,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: const Color(0xFFF4F5FA),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(ctx).pop(),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.close_rounded,
                                color: _bodySubtext,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: votes.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final v = votes[index];
                          final initial = v.userName.trim().isNotEmpty
                              ? v.userName.trim()[0].toUpperCase()
                              : '?';
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _navy,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: const BoxDecoration(
                                        color: _periwinkle,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initial,
                                        style: const TextStyle(
                                          color: _navy,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            v.userName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Voted: ${v.selectedDishName}',
                                            style: const TextStyle(
                                              color: _periwinkleMuted,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                if (v.allergens.isNotEmpty)
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final allergen in v.allergens)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF47252B),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: const Color(0xFFEF4444)
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          child: Text(
                                            '⚠ $allergen',
                                            style: const TextStyle(
                                              color: Color(0xFFFCA5A5),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  )
                                else
                                  const Text(
                                    'No allergens reported',
                                    style: TextStyle(
                                      color: _periwinkleMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (v.chefNote.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Chef Note: ${v.chefNote}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () async {
                        await ref
                            .read(firestoreServiceProvider)
                            .closeTodayVotingAndLockWinner(
                              winningDishName: leadingDish,
                              chefName: chefName,
                              mealSlot: mealSlot,
                            );
                        ref.invalidate(todayAllMealPlansProvider);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      icon: const Icon(Icons.lock_rounded, size: 18),
                      label: Text(
                        'Close Voting & Lock "$leadingDish"',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  Widget _buildMealSlotCard({
    required WidgetRef ref,
    required String label,
    required IconData icon,
    required bool selected,
  }) {
    return SmoothTapScale(
      child: Material(
        color: selected ? const Color(0xFFF4F5FF) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(selectedMealSlotProvider.notifier).state = label;
            ref.read(app_providers.selectedMealSlotProvider.notifier).state =
                label == 'Dinner' ? MealSlot.dinner : MealSlot.lunch;
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? _navy : _navy.withValues(alpha: 0.45),
                width: selected ? 1.6 : 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: _navy, size: 24),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dishRow(String label, String value) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: _periwinkle,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: const TextStyle(
              color: _periwinkleMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            _titleCase(value),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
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
