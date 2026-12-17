import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../models/poll_option.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/chomp_brand.dart';
import '../widgets/request_food_sheet.dart';
import 'voting_screen.dart';

/// Unified CHOMP Public Poll screen for a `{today}_{mealSlot}_{tier}` slot.
///
/// - In **User Mode**: users vote/switch votes on requested dishes and tap
///   `+ Request Food` to nominate from the Chef's menu or free-text.
/// - In **Chef Mode**: chefs monitor live votes, moderate/remove unavailable
///   requests, break ties or lock early, and progress kitchen status
///   (`Pending -> Cooking -> Ready -> Served`).
class PublicPollScreen extends ConsumerStatefulWidget {
  final PlanTier tier;
  final bool showBackButton;

  const PublicPollScreen({
    super.key,
    required this.tier,
    this.showBackButton = true,
  });

  @override
  ConsumerState<PublicPollScreen> createState() => _PublicPollScreenState();
}

class _PublicPollScreenState extends ConsumerState<PublicPollScreen> {
  String? _busyOptionId;
  bool _updatingKitchen = false;
  String? _checkedCutoffSessionId;

  Future<void> _handleVote(String sessionId, PollOption option) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;
    setState(() => _busyOptionId = option.id);
    try {
      final res = await ref.read(firestoreServiceProvider).castPublicPollVote(
            sessionId: sessionId,
            optionId: option.id,
            userId: account.id,
            userName: account.name,
          );
      if (!mounted) return;
      if (res.autoLockedNow) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${option.dishName} reached majority and auto-locked!',
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyOptionId = null);
    }
  }

  Future<void> _handleChefLock(
    String sessionId,
    PollOption option,
  ) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;
    setState(() => _busyOptionId = option.id);
    try {
      await ref.read(firestoreServiceProvider).chefLockPublicPollWinner(
            sessionId: sessionId,
            optionId: option.id,
            chefName: account.name,
            lockSource: LockSource.chefManual,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Locked in "${option.dishName}" for the kitchen!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not lock winner: $e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyOptionId = null);
    }
  }

  Future<void> _handleChefRemove(String sessionId, PollOption option) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;
    final reasonCtrl = TextEditingController(text: 'Ingredients unavailable');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove "${option.dishName}"?'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Reason shown to users',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await ref.read(firestoreServiceProvider).chefRemovePollOption(
          sessionId: sessionId,
          optionId: option.id,
          chefName: account.name,
          reason: reasonCtrl.text.trim().isEmpty
              ? 'Removed by chef'
              : reasonCtrl.text.trim(),
        );
  }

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
            content: Text('Failed to update status: $e'),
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
    final mealSlot = ref.watch(selectedMealSlotProvider);
    final viewMode = ref.watch(effectiveViewModeProvider);
    final isChefMode = viewMode == AppViewMode.chef;
    final firestore = ref.watch(firestoreServiceProvider);
    final sessionId = VotingSession.buildSessionId(
      date: firestore.todayString,
      mealSlot: mealSlot,
      tier: widget.tier,
    );

    final sessionAsync = ref.watch(activePublicPollSessionProvider(widget.tier));
    final optionsAsync = ref.watch(pollOptionsStreamProvider(sessionId));
    final myVoteAsync = ref.watch(currentUserPollVoteProvider(sessionId));
    final plansAsync = ref.watch(todayAllMealPlansProvider);

    final VotingSession? session = sessionAsync.valueOrNull;
    final UserVote? myVote = myVoteAsync.valueOrNull;
    final MealPlan? lockedPlan = plansAsync.valueOrNull?[widget.tier];

    // Automatically resolve expired polls at cutoff time (lock clear leader or flag tie-break)
    if (session != null &&
        session.isExpiredAt(DateTime.now()) &&
        _checkedCutoffSessionId != session.resolvedId) {
      _checkedCutoffSessionId = session.resolvedId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(firestoreServiceProvider)
            .tryAutoLockPublicPollAtCutoff(session.resolvedId);
      });
    }

    final bool isLocked =
        lockedPlan != null || (session != null && session.isClosed);

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: !isLocked
          ? FloatingActionButton.extended(
              onPressed: () => showRequestFoodSheet(
                context,
                initialTier: widget.tier,
                initialSlot: mealSlot,
              ),
              backgroundColor: AppColors.midFlame,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Request Food',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                    child: Row(
                      children: [
                        if (widget.showBackButton) ...[
                          Material(
                            color: AppColors.surface,
                            shape: const CircleBorder(
                              side: BorderSide(color: AppColors.border),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => Navigator.of(context).pop(),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${mealSlot.displayName} • ${widget.tier.prettyName}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isChefMode
                                    ? 'Chef Poll Console • Live Requests'
                                    : 'Public Poll • Vote or request a dish',
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isChefMode)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      VotingScreen(initialTier: widget.tier),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.casino_outlined,
                              size: 16,
                              color: AppColors.topFlame,
                            ),
                            label: const Text(
                              'Spinner',
                              style: TextStyle(
                                color: AppColors.topFlame,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Session status summary pill row
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AppBadge(
                          label: isLocked
                              ? 'Locked In'
                              : (session?.needsTieBreak == true
                                  ? 'Tie-Break Needed'
                                  : 'Poll Open'),
                          color: isLocked
                              ? AppColors.success
                              : (session?.needsTieBreak == true
                                  ? AppColors.warning
                                  : AppColors.topFlame),
                          icon: isLocked
                              ? Icons.lock_rounded
                              : Icons.how_to_vote_rounded,
                        ),
                        if (session != null && !isLocked)
                          AppBadge(
                            label:
                                'Majority: ${session.majorityThreshold} vote${session.majorityThreshold == 1 ? '' : 's'}',
                            color: AppColors.topFlame,
                            icon: Icons.bolt_rounded,
                          ),
                        if (session?.votingClosesAt != null && !isLocked)
                          AppBadge(
                            label:
                                'Closes ${DateFormat.jm().format(session!.votingClosesAt!)}',
                            color: AppColors.textSecondary,
                            icon: Icons.schedule_rounded,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Locked Meal + Kitchen Status Card (Auto-synced!)
                  if (lockedPlan != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _LockedMealKitchenCard(
                        plan: lockedPlan,
                        isChefMode: isChefMode,
                        updating: _updatingKitchen,
                        onAdvanceStatus: (next) =>
                            _advanceKitchenStatus(lockedPlan, next),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Options List
                  Expanded(
                    child: optionsAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.topFlame,
                        ),
                      ),
                      error: (err, _) => Center(
                        child: Text(
                          'Could not load poll: $err',
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                      data: (options) {
                        if (options.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const ChompMascot(size: 100),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'No dishes requested yet',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Tap "Request Food" below to nominate a dish from the menu or type your craving!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final totalVotes = options
                            .where((o) => o.isActive)
                            .fold<int>(0, (sum, o) => sum + o.voteCount);

                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          itemCount: options.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final opt = options[index];
                            final isMyVote = myVote?.optionId == opt.id;
                            final isWinner = session?.winningOptionId == opt.id ||
                                (lockedPlan != null &&
                                    PollOption.normalizeDishName(
                                            lockedPlan.mainDish) ==
                                        opt.normalizedName);
                            final ratio = totalVotes > 0
                                ? (opt.voteCount / totalVotes).clamp(0.0, 1.0)
                                : 0.0;

                            return _PollOptionCard(
                              option: opt,
                              voteRatio: ratio,
                              isMyVote: isMyVote,
                              isWinner: isWinner,
                              isPollLocked: isLocked,
                              isChefMode: isChefMode,
                              isBusy: _busyOptionId == opt.id,
                              needsTieBreak: session?.needsTieBreak == true,
                              onVote: () => _handleVote(sessionId, opt),
                              onChefLock: () => _handleChefLock(sessionId, opt),
                              onChefRemove: () =>
                                  _handleChefRemove(sessionId, opt),
                            );
                          },
                        );
                      },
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
}

class _PollOptionCard extends StatelessWidget {
  final PollOption option;
  final double voteRatio;
  final bool isMyVote;
  final bool isWinner;
  final bool isPollLocked;
  final bool isChefMode;
  final bool isBusy;
  final bool needsTieBreak;
  final VoidCallback onVote;
  final VoidCallback onChefLock;
  final VoidCallback onChefRemove;

  const _PollOptionCard({
    required this.option,
    required this.voteRatio,
    required this.isMyVote,
    required this.isWinner,
    required this.isPollLocked,
    required this.isChefMode,
    required this.isBusy,
    required this.needsTieBreak,
    required this.onVote,
    required this.onChefLock,
    required this.onChefRemove,
  });

  @override
  Widget build(BuildContext context) {
    final removed = option.isRemovedByChef;

    return Opacity(
      opacity: removed ? 0.55 : 1.0,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        borderColor: isWinner
            ? AppColors.success
            : (isMyVote ? AppColors.topFlame : AppColors.border),
        borderWidth: (isWinner || isMyVote) ? 1.8 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              option.dishName,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                decoration: removed
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          if (isWinner) ...[
                            const SizedBox(width: 8),
                            const AppBadge(
                              label: 'Winner',
                              color: AppColors.success,
                              icon: Icons.emoji_events_rounded,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Requested by ${option.requestedByName} • ${option.isFromMenu ? 'Chef Menu' : 'Custom Request'}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      if (option.notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '"${option.notes}"',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (removed && option.removedReason != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Removed by chef: ${option.removedReason}',
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (!removed && !isPollLocked)
                  SizedBox(
                    height: 36,
                    child: FilledButton(
                      onPressed: isBusy ? null : onVote,
                      style: FilledButton.styleFrom(
                        backgroundColor: isMyVote
                            ? AppColors.topFlame
                            : AppColors.surfaceMuted,
                        foregroundColor:
                            isMyVote ? AppColors.deepNavy : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              isMyVote ? 'Voted ✓' : 'Vote',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
              ],
            ),

            if (!removed) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: voteRatio,
                        minHeight: 7,
                        backgroundColor: AppColors.background,
                        color: isWinner ? AppColors.success : AppColors.topFlame,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${option.voteCount} vote${option.voteCount == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],

            if (isChefMode && !removed && !isPollLocked) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isBusy ? null : onChefLock,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.success,
                        side: const BorderSide(color: AppColors.success),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.lock_rounded, size: 15),
                      label: Text(
                        needsTieBreak ? 'Break Tie & Lock' : 'Lock Winner',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Remove unavailable dish',
                    onPressed: isBusy ? null : onChefRemove,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LockedMealKitchenCard extends StatelessWidget {
  final MealPlan plan;
  final bool isChefMode;
  final bool updating;
  final ValueChanged<KitchenStatus> onAdvanceStatus;

  const _LockedMealKitchenCard({
    required this.plan,
    required this.isChefMode,
    required this.updating,
    required this.onAdvanceStatus,
  });

  KitchenStatus? get _nextStatus {
    switch (plan.kitchenStatus) {
      case KitchenStatus.pending:
        return KitchenStatus.cooking;
      case KitchenStatus.cooking:
        return KitchenStatus.ready;
      case KitchenStatus.ready:
        return KitchenStatus.served;
      case KitchenStatus.served:
        return null;
    }
  }

  String get _nextActionLabel {
    switch (plan.kitchenStatus) {
      case KitchenStatus.pending:
        return 'Start Cooking';
      case KitchenStatus.cooking:
        return 'Mark Ready';
      case KitchenStatus.ready:
        return 'Mark Served';
      case KitchenStatus.served:
        return 'Completed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = _nextStatus;
    return AppCard(
      padding: const EdgeInsets.all(16),
      borderColor: AppColors.topFlame,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppBadge(
                label: plan.kitchenStatus.badgeLabel,
                color: plan.kitchenStatus == KitchenStatus.ready ||
                        plan.kitchenStatus == KitchenStatus.served
                    ? AppColors.success
                    : AppColors.topFlame,
                icon: Icons.soup_kitchen_rounded,
              ),
              const Spacer(),
              Text(
                plan.mainDish,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            plan.kitchenStatus.headline,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            plan.kitchenStatus.subtitleForSlot(plan.mealSlot),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
            ),
          ),
          if (isChefMode && next != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: updating ? null : () => onAdvanceStatus(next),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.midFlame,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: updating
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
                  _nextActionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
