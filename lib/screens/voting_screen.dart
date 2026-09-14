import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../widgets/dish_card.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/vote_button.dart';
import 'tally_screen.dart';

/// The meal planning screen presenting Main Course and Side Dish on one unified screen,
/// with independent course controls plus global bottom controls.
class VotingScreen extends ConsumerStatefulWidget {
  final PlanTier? initialTier;

  const VotingScreen({super.key, this.initialTier});

  @override
  ConsumerState<VotingScreen> createState() => _VotingScreenState();
}

class _VotingScreenState extends ConsumerState<VotingScreen> {
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final activeTier = widget.initialTier ??
        ref.watch(selectedTierProvider) ??
        PlanTier.standard;
    final activeChef = ref.watch(activeChefProvider);
    final chefName = activeChef?.name ?? 'CHEF';

    final authAsync = ref.watch(authProvider);
    final eligibleAsync = ref.watch(eligibleDishesForTierProvider(activeTier));
    final firestore = ref.watch(firestoreServiceProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: authAsync.when(
          loading: () => _buildLoading(),
          error: (e, _) => _buildError('Authentication failed: $e'),
          data: (_) => eligibleAsync.when(
            loading: () => _buildLoading(message: 'FETCHING MENU OPTIONS'),
            error: (e, _) => _buildError('Failed to load menu: $e'),
            data: (eligible) => FutureBuilder<MealPlan?>(
              future: firestore.getMealPlan(
                date: firestore.todayString,
                tier: activeTier,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !_initialized) {
                  return _buildLoading();
                }
                _initializePlanner(
                  tier: activeTier,
                  eligible: eligible,
                  chefName: chefName,
                  existingPlan: snapshot.data,
                );
                return _buildPlannerContent(activeTier, chefName);
              },
            ),
          ),
        ),
      ),
    );
  }

  void _initializePlanner({
    required PlanTier tier,
    required List<Dish> eligible,
    required String chefName,
    MealPlan? existingPlan,
  }) {
    if (_initialized) return;
    _initialized = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(votingProvider.notifier);
      notifier.initializeForTier(
        tier: tier,
        eligibleDishes: eligible,
        chefName: chefName,
        existingPlan: existingPlan,
      );
    });
  }

  Widget _buildPlannerContent(PlanTier tier, String chefName) {
    final state = ref.watch(votingProvider);

    switch (state.step) {
      case VotingStep.loading:
        return _buildLoading();

      case VotingStep.selectDish:
        return _buildSingleScreen(tier, chefName, state);

      case VotingStep.submitting:
        return _buildLoading(message: 'LOCKING IN SELECTION');

      case VotingStep.submitted:
        return _buildSubmitted(tier, chefName, state);

      case VotingStep.error:
        return _buildError(
          state.errorMessage ?? 'An unknown error occurred.',
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Top App Bar / Tier Info
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(PlanTier tier, String chefName) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
            onPressed: () {
              Navigator.of(context).maybePop();
            },
          ),
          Column(
            children: [
              Text(
                'TIER: ${tier.displayName.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'SESSION: $chefName',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          // Empty placeholder to balance the back arrow
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Single Screen: Independent Course Controls + Global Bottom Controls
  // ---------------------------------------------------------------------------

  Widget _buildSingleScreen(
    PlanTier tier,
    String chefName,
    VotingState votingState,
  ) {
    final hasAnyDish =
        votingState.currentMain != null || votingState.currentSide != null;
    final hasBothDishes =
        votingState.currentMain != null && votingState.currentSide != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    _buildTopBar(tier, chefName),
                    const Spacer(flex: 1),

                    // ---- MAIN COURSE SECTION ----
                    _sectionHeader('MAIN COURSE'),
                    const SizedBox(height: 12),
                    DishCard(dish: votingState.currentMain),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: VoteButton(
                            label: votingState.currentMain == null
                                ? 'Generate'
                                : 'Reroll',
                            onPressed: () => ref
                                .read(votingProvider.notifier)
                                .rerollMain(),
                            height: 44,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: VoteButton(
                            label: votingState.isMainLocked
                                ? 'Locked'
                                : 'Lock In',
                            isFilled: votingState.isMainLocked,
                            onPressed: votingState.currentMain != null
                                ? () => ref
                                    .read(votingProvider.notifier)
                                    .toggleLockMain()
                                : null,
                            height: 44,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ---- SIDE DISH SECTION ----
                    _sectionHeader('SIDE DISH'),
                    const SizedBox(height: 12),
                    DishCard(dish: votingState.currentSide),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: VoteButton(
                            label: votingState.currentSide == null
                                ? 'Generate'
                                : 'Reroll',
                            onPressed: () => ref
                                .read(votingProvider.notifier)
                                .rerollSide(),
                            height: 44,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: VoteButton(
                            label: votingState.isSideLocked
                                ? 'Locked'
                                : 'Lock In',
                            isFilled: votingState.isSideLocked,
                            onPressed: votingState.currentSide != null
                                ? () => ref
                                    .read(votingProvider.notifier)
                                    .toggleLockSide()
                                : null,
                            height: 44,
                          ),
                        ),
                      ],
                    ),

                    const Spacer(flex: 2),

                    // ---- GLOBAL BOTTOM ACTION BUTTONS ----
                    if (!hasAnyDish) ...[
                      VoteButton(
                        label: 'Generate',
                        onPressed: () =>
                            ref.read(votingProvider.notifier).generate(),
                        height: 52,
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: VoteButton(
                              label: 'Reroll',
                              onPressed: () =>
                                  ref.read(votingProvider.notifier).rerollBoth(),
                              height: 52,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: VoteButton(
                              label: 'Lock In',
                              isFilled: hasBothDishes,
                              onPressed: hasBothDishes
                                  ? () => ref
                                      .read(votingProvider.notifier)
                                      .lockIn(
                                        tierOverride: tier,
                                        chefOverride: chefName,
                                      )
                                  : null,
                              height: 52,
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionHeader(String title) {
    return GestureDetector(
      onLongPress: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TallyScreen()),
        );
      },
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 3.0,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Submitted / Confirmation
  // ---------------------------------------------------------------------------

  Widget _buildSubmitted(
    PlanTier tier,
    String chefName,
    VotingState votingState,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildTopBar(tier, chefName),
          const Spacer(flex: 2),

          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.check,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),

          const SizedBox(height: 32),

          GestureDetector(
            onLongPress: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TallyScreen()),
              );
            },
            child: const Text(
              'MEAL PLAN LOCKED IN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 3.0,
              ),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'TIER: ${tier.displayName.toUpperCase()}  |  BY: $chefName',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 36),

          // Summary
          _summaryRow('MAIN', votingState.currentMain?.name ?? '-'),
          const SizedBox(height: 12),
          _summaryRow('SIDE', votingState.currentSide?.name ?? '-'),

          const Spacer(flex: 2),

          VoteButton(
            label: 'RETURN TO TIERS',
            isFilled: true,
            onPressed: () {
              ref.invalidate(todayAllMealPlansProvider);
              Navigator.of(context).maybePop();
            },
            height: 48,
          ),
          const SizedBox(height: 14),

          VoteButton(
            label: 'UNLOCK / RE-PLAN',
            onPressed: () async {
              await ref.read(votingProvider.notifier).unlockMealPlan();
              ref.invalidate(todayAllMealPlansProvider);
            },
            height: 44,
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            letterSpacing: 2.0,
          ),
        ),
        Flexible(
          child: Text(
            value.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Loading
  // ---------------------------------------------------------------------------

  Widget _buildLoading({String? message}) {
    return MealLoadingAnimation(
      message: message,
      width: 200,
      height: 120,
    );
  }

  // ---------------------------------------------------------------------------
  // Error
  // ---------------------------------------------------------------------------

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'ERROR',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 4.0,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            VoteButton(
              label: 'RETURN TO TIERS',
              onPressed: () {
                Navigator.of(context).maybePop();
              },
              height: 44,
            ),
          ],
        ),
      ),
    );
  }
}
