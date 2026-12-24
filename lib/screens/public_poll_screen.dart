import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../models/poll_option.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/request_food_sheet.dart';
import '../widgets/smooth_motion.dart';
import 'voting_screen.dart';

/// Unified Public Poll screen styled in Jher's CHOMP design system:
/// - Curved `#181A33` navy header with slot/tier title & status pills
/// - Crisp white body with `#181A33` navy poll cards, `#7C8BFF` periwinkle
///   progress bars, and PNG [FlameMascot] empty state.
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
  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _bodySubtext = Color(0xFF6E738E);
  static const _indigo = Color(0xFF463FD6);

  String? _busyOptionId;
  bool _updatingKitchen = false;
  bool _quickNominating = false;
  String? _checkedCutoffSessionId;

  Future<void> _handleQuickNominate(
    Dish dish,
    MealSlot mealSlot,
    bool isChefMode,
  ) async {
    final account = ref.read(activeChefProvider);
    if (account == null || _quickNominating) return;
    setState(() => _quickNominating = true);
    try {
      final res = await ref.read(firestoreServiceProvider).submitFoodRequest(
            mealSlot: mealSlot,
            tier: widget.tier,
            dishName: dish.name,
            dishId: dish.id,
            requesterId: account.id,
            requesterName: account.name,
            householdId: account.householdId,
            isChefPick: isChefMode,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.autoLockedNow
                ? '${dish.name} reached majority and auto-locked!'
                : 'Nominated "${dish.name}" to the public poll!',
          ),
          backgroundColor: _navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
      if (mounted) setState(() => _quickNominating = false);
    }
  }

  Future<void> _handleWithdraw(String sessionId, PollOption option) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;
    setState(() => _busyOptionId = option.id);
    try {
      await ref.read(firestoreServiceProvider).withdrawOwnPollOption(
            sessionId: sessionId,
            optionId: option.id,
            userId: account.id,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Withdrew "${option.dishName}" from the poll.'),
          backgroundColor: _navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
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

  Future<void> _handleChefLock(String sessionId, PollOption option) async {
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Remove "${option.dishName}"?',
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: reasonCtrl,
          style: const TextStyle(color: _navy),
          decoration: const InputDecoration(
            labelText: 'Reason shown to users',
            labelStyle: TextStyle(color: _bodySubtext),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: _bodySubtext)),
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
    final lockedOutKeys = ref.watch(lockedOutDishKeysProvider);
    final allDishes =
        ref.watch(allDishesStreamProvider).valueOrNull ?? const <Dish>[];
    final menuDishes = allDishes
        .where((d) => d.isActive && d.tiers.contains(widget.tier))
        .toList();
    final currentUserId = ref.watch(activeChefProvider)?.id ?? '';

    final VotingSession? session = sessionAsync.valueOrNull;
    final UserVote? myVote = myVoteAsync.valueOrNull;
    final MealPlan? lockedPlan = plansAsync.valueOrNull?[widget.tier];
    final List<PollOption> currentOptions = optionsAsync.valueOrNull ?? const [];
    final int maxOptionVotes = currentOptions
        .where((o) => o.isActive)
        .fold<int>(0, (m, o) => o.voteCount > m ? o.voteCount : m);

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
      backgroundColor: Colors.white,
      floatingActionButton: !isLocked
          ? Padding(
              padding: EdgeInsets.only(bottom: widget.showBackButton ? 6 : 82),
              child: SmoothTapScale(
                child: FloatingActionButton.extended(
                  onPressed: () => showRequestFoodSheet(
                    context,
                    initialTier: widget.tier,
                    initialSlot: mealSlot,
                  ),
                  backgroundColor: _navy,
                  foregroundColor: Colors.white,
                  elevation: 4,
                  icon: const Icon(Icons.add_rounded, color: _periwinkle),
                  label: const Text(
                    'Request Food',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            )
          : null,
      body: Column(
        children: [
          // Curved Deep Navy Header (matching Jher's Home/Menu header)
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: _navy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (widget.showBackButton) ...[
                              SmoothTapScale(
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).pop(),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFF3E4680),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: const Icon(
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
                                      color: _periwinkleMuted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isChefMode)
                              SmoothTapScale(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => VotingScreen(
                                          initialTier: widget.tier,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: const Color(0xFF3E4680),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.casino_outlined,
                                          size: 15,
                                          color: _periwinkle,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'Spinner',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _HeaderPill(
                              label: isLocked
                                  ? 'Locked In'
                                  : (session?.needsTieBreak == true
                                      ? 'Tie-Break Needed'
                                      : 'Poll Open'),
                              color: isLocked
                                  ? AppColors.success
                                  : (session?.needsTieBreak == true
                                      ? AppColors.warning
                                      : _periwinkle),
                              icon: isLocked
                                  ? Icons.lock_rounded
                                  : Icons.how_to_vote_rounded,
                            ),
                            if (session != null && !isLocked)
                              _HeaderPill(
                                label:
                                    '$maxOptionVotes of ${session.majorityThreshold} votes to auto-lock',
                                color: _periwinkle,
                                icon: Icons.bolt_rounded,
                              ),
                            if (session?.votingClosesAt != null && !isLocked)
                              _HeaderPill(
                                label:
                                    'Closes ${DateFormat.jm().format(session!.votingClosesAt!)}',
                                color: Colors.white70,
                                icon: Icons.schedule_rounded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Crisp White Scrollable Body
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    if (lockedPlan != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                        child: _LockedMealKitchenCard(
                          plan: lockedPlan,
                          isChefMode: isChefMode,
                          updating: _updatingKitchen,
                          onAdvanceStatus: (next) =>
                              _advanceKitchenStatus(lockedPlan, next),
                        ),
                      ),
                    Expanded(
                      child: optionsAsync.when(
                        loading: () => const Center(
                          child: CircularProgressIndicator(color: _indigo),
                        ),
                        error: (err, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Could not load poll: $err',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ),
                        data: (options) {
                          if (options.isEmpty) {
                            return Center(
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  widget.showBackButton ? 100 : 172,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    const FlameMascot(size: 120),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No dishes requested yet',
                                      style: TextStyle(
                                        color: _navy,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      isChefMode
                                          ? 'Seed a Chef\'s Pick so users have options to vote on right away, or wait for requests.'
                                          : 'Tap "Request Food" below to nominate a dish from the menu or type your craving!',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _bodySubtext,
                                        fontSize: 13.5,
                                        height: 1.4,
                                      ),
                                    ),
                                    if (isChefMode && !isLocked) ...[
                                      const SizedBox(height: 18),
                                      FilledButton.icon(
                                        onPressed: () => showRequestFoodSheet(
                                          context,
                                          initialTier: widget.tier,
                                          initialSlot: mealSlot,
                                        ),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: _navy,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 16,
                                          color: _periwinkle,
                                        ),
                                        label: const Text(
                                          'Seed Chef\'s Pick',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (!isLocked && menuDishes.isNotEmpty) ...[
                                      const SizedBox(height: 22),
                                      const Text(
                                        'Quick nominate from menu:',
                                        style: TextStyle(
                                          color: _bodySubtext,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: menuDishes.take(4).map((dish) {
                                          return ActionChip(
                                            avatar: const Icon(
                                              Icons.add_rounded,
                                              size: 16,
                                              color: _indigo,
                                            ),
                                            label: Text(
                                              dish.name,
                                              style: const TextStyle(
                                                color: _navy,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            backgroundColor:
                                                const Color(0xFFF2F3F8),
                                            side: const BorderSide(
                                              color: Color(0xFFDCE0EE),
                                            ),
                                            onPressed: _quickNominating
                                                ? null
                                                : () => _handleQuickNominate(
                                                      dish,
                                                      mealSlot,
                                                      isChefMode,
                                                    ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }

                          final activeOptions =
                              options.where((o) => o.isActive).toList();
                          final totalVotes = activeOptions.fold<int>(
                              0, (sum, o) => sum + o.voteCount);
                          final String? leadingOptionId =
                              activeOptions.isNotEmpty &&
                                      activeOptions.first.voteCount > 0 &&
                                      (activeOptions.length == 1 ||
                                          activeOptions[0].voteCount >
                                              activeOptions[1].voteCount)
                                  ? activeOptions.first.id
                                  : null;

                          return ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              16,
                              20,
                              widget.showBackButton ? 104 : 156,
                            ),
                            itemCount: options.length + (isLocked ? 0 : 1),
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, rawIndex) {
                              if (!isLocked && rawIndex == 0) {
                                return const Padding(
                                  padding: EdgeInsets.only(bottom: 2, left: 2),
                                  child: Text(
                                    'Tap any dish to vote — switch anytime before cutoff.',
                                    style: TextStyle(
                                      color: _bodySubtext,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                );
                              }
                              final index = isLocked ? rawIndex : rawIndex - 1;
                              final opt = options[index];
                              final isMyVote = myVote?.optionId == opt.id;
                              final isWinner =
                                  session?.winningOptionId == opt.id ||
                                      (lockedPlan != null &&
                                          PollOption.normalizeDishName(
                                                  lockedPlan.mainDish) ==
                                              opt.normalizedName);
                              final isLeading = !isWinner &&
                                  leadingOptionId != null &&
                                  leadingOptionId == opt.id;
                              final ratio = totalVotes > 0
                                  ? (opt.voteCount / totalVotes).clamp(0.0, 1.0)
                                  : 0.0;

                              final canWithdraw = !isLocked &&
                                  !opt.isRemovedByChef &&
                                  currentUserId.isNotEmpty &&
                                  opt.requestedById == currentUserId &&
                                  opt.voteCount <= 1;

                              final isRecentlyServed = !opt.isRemovedByChef &&
                                  (lockedOutKeys.contains(opt.normalizedName) ||
                                      allDishes.any((d) =>
                                          d.name.trim().toLowerCase() ==
                                              opt.normalizedName &&
                                          d.family.trim().isNotEmpty &&
                                          lockedOutKeys.contains(
                                              d.family.trim().toLowerCase())));

                              return _PollOptionCard(
                                option: opt,
                                voteRatio: ratio,
                                isMyVote: isMyVote,
                                isWinner: isWinner,
                                isLeading: isLeading,
                                isRecentlyServed: isRecentlyServed,
                                isPollLocked: isLocked,
                                isChefMode: isChefMode,
                                canWithdraw: canWithdraw,
                                isBusy: _busyOptionId == opt.id,
                                needsTieBreak: session?.needsTieBreak == true,
                                onVote: () => _handleVote(sessionId, opt),
                                onWithdraw: () =>
                                    _handleWithdraw(sessionId, opt),
                                onChefLock: () =>
                                    _handleChefLock(sessionId, opt),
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
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _HeaderPill({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PollOptionCard extends StatelessWidget {
  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);

  final PollOption option;
  final double voteRatio;
  final bool isMyVote;
  final bool isWinner;
  final bool isLeading;
  final bool isRecentlyServed;
  final bool isPollLocked;
  final bool isChefMode;
  final bool canWithdraw;
  final bool isBusy;
  final bool needsTieBreak;
  final VoidCallback onVote;
  final VoidCallback? onWithdraw;
  final VoidCallback onChefLock;
  final VoidCallback onChefRemove;

  const _PollOptionCard({
    required this.option,
    required this.voteRatio,
    required this.isMyVote,
    required this.isWinner,
    this.isLeading = false,
    this.isRecentlyServed = false,
    required this.isPollLocked,
    required this.isChefMode,
    this.canWithdraw = false,
    required this.isBusy,
    required this.needsTieBreak,
    required this.onVote,
    this.onWithdraw,
    required this.onChefLock,
    required this.onChefRemove,
  });

  @override
  Widget build(BuildContext context) {
    final removed = option.isRemovedByChef;

    return Opacity(
      opacity: removed ? 0.55 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _navy,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isWinner
                ? AppColors.success
                : (isMyVote ? _periwinkle : Colors.transparent),
            width: (isWinner || isMyVote) ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isLeading && !removed) ...[
              const AppBadge(
                label: '#1 Leading',
                color: AppColors.success,
                icon: Icons.workspace_premium_rounded,
              ),
              const SizedBox(height: 10),
            ],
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
                        option.isChefPick
                            ? 'Chef\'s Pick • ${option.isFromMenu ? 'Chef Menu' : 'Kitchen Special'}'
                            : 'Requested by ${option.requestedByName} • ${option.isFromMenu ? 'Chef Menu' : 'Custom Request'}',
                        style: const TextStyle(
                          color: _periwinkleMuted,
                          fontSize: 12,
                        ),
                      ),
                      if (option.notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '"${option.notes}"',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (isRecentlyServed && !isWinner) ...[
                        const SizedBox(height: 6),
                        const AppBadge(
                          label: 'Won in last 8 days',
                          color: AppColors.warning,
                          icon: Icons.history_rounded,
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
                  SmoothTapScale(
                    child: SizedBox(
                      height: 36,
                      child: FilledButton(
                        onPressed: isBusy ? null : onVote,
                        style: FilledButton.styleFrom(
                          backgroundColor: isMyVote
                              ? _periwinkle
                              : Colors.white.withValues(alpha: 0.12),
                          foregroundColor: isMyVote ? _navy : Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isBusy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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
                  ),
              ],
            ),

            if (!removed) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: voteRatio,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        color: isWinner ? AppColors.success : _periwinkle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${option.voteCount} vote${option.voteCount == 1 ? '' : 's'} (${(voteRatio * 100).round()}%)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],

            if (canWithdraw && !isChefMode && onWithdraw != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: isBusy ? null : onWithdraw,
                  style: TextButton.styleFrom(
                    foregroundColor: _periwinkleMuted,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.undo_rounded, size: 15),
                  label: const Text(
                    'Withdraw request',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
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
  static const _navy = Color(0xFF181A33);
  static const _bodySubtext = Color(0xFF6E738E);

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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _navy, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: _navy,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.soup_kitchen_outlined,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      plan.kitchenStatus.badgeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  plan.mainDish,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plan.kitchenStatus.headline,
            style: const TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            plan.kitchenStatus.subtitleForSlot(plan.mealSlot),
            style: const TextStyle(
              color: _bodySubtext,
              fontSize: 13,
            ),
          ),
          if (isChefMode && next != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: updating ? null : () => onAdvanceStatus(next),
                style: FilledButton.styleFrom(
                  backgroundColor: _navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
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
