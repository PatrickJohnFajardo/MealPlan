import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../providers/providers.dart';
import '../widgets/dish_card.dart';
import '../widgets/vote_button.dart';
import 'tally_screen.dart';

/// The meal selection screen presenting Main Course and Side Dish on one unified screen,
/// with independent course controls plus global bottom controls.
class VotingScreen extends ConsumerStatefulWidget {
  const VotingScreen({super.key});

  @override
  ConsumerState<VotingScreen> createState() => _VotingScreenState();
}

class _VotingScreenState extends ConsumerState<VotingScreen> {
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(authProvider);
    final eligibleAsync = ref.watch(eligibleDishesProvider);
    final existingVoteAsync = ref.watch(existingVoteProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: authAsync.when(
          loading: () => _buildLoading(),
          error: (e, _) => _buildError('Authentication failed: $e'),
          data: (uid) => eligibleAsync.when(
            loading: () => _buildLoading(),
            error: (e, _) => _buildError('Failed to load menu: $e'),
            data: (eligible) => existingVoteAsync.when(
              loading: () => _buildLoading(),
              error: (e, _) => _buildError('Failed to check status: $e'),
              data: (existingVote) {
                _initializeVoting(uid, eligible, existingVote);
                return _buildVotingContent();
              },
            ),
          ),
        ),
      ),
    );
  }

  void _initializeVoting(
    String uid,
    List<Dish> eligible,
    dynamic existingVote,
  ) {
    if (_initialized) return;
    _initialized = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(votingProvider.notifier);

      if (existingVote != null) {
        notifier.markAlreadyVoted(existingVote);
      } else {
        notifier.initialize(eligible, uid);
      }
    });
  }

  Widget _buildVotingContent() {
    final votingState = ref.watch(votingProvider);

    switch (votingState.step) {
      case VotingStep.loading:
        return _buildLoading();

      case VotingStep.selectDish:
        return _buildSingleScreen(votingState);

      case VotingStep.submitting:
        return _buildLoading(message: 'LOCKING IN SELECTION');

      case VotingStep.submitted:
        return _buildSubmitted(votingState);

      case VotingStep.error:
        return _buildError(
          votingState.errorMessage ?? 'An unknown error occurred.',
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Single Screen: Independent Course Controls + Global Bottom Controls
  // ---------------------------------------------------------------------------

  Widget _buildSingleScreen(VotingState votingState) {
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
                    const Spacer(flex: 2),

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

                    const Spacer(flex: 3),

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
                                      .lockIn()
                                  : null,
                              height: 52,
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 48),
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

  Widget _buildSubmitted(VotingState votingState) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 3),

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
              'SELECTION LOCKED IN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 4.0,
              ),
            ),
          ),

          const SizedBox(height: 48),

          // Summary
          _summaryRow('MAIN', votingState.currentMain?.name ?? '-'),
          const SizedBox(height: 12),
          _summaryRow('SIDE', votingState.currentSide?.name ?? '-'),

          const Spacer(flex: 3),

          VoteButton(
            label: 'RESET (TESTING)',
            onPressed: () async {
              final uid = await ref.read(authProvider.future);
              await ref.read(firestoreServiceProvider).deleteTodayVote(uid);
              ref.invalidate(existingVoteProvider);
              _initialized = false;
              ref.read(votingProvider.notifier).resetToVoteAgain();
            },
          ),
          const SizedBox(height: 16),

          const Text(
            'You may make a new selection tomorrow.',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 13,
              letterSpacing: 1.0,
            ),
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
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 1.5,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 24),
            Text(
              message,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                letterSpacing: 3.0,
              ),
            ),
          ],
        ],
      ),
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
          ],
        ),
      ),
    );
  }
}
