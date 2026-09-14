import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../widgets/meal_loading_animation.dart';
import 'chef_login_screen.dart';
import 'voting_screen.dart';

class TierSelectionScreen extends ConsumerWidget {
  const TierSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chef = ref.watch(activeChefProvider);
    final plansAsync = ref.watch(todayAllMealPlansProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top status bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ACTIVE SESSION',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            chef?.name ?? 'CHEF',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: const BorderSide(color: Colors.white30, width: 1.0),
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onPressed: () {
                          ref.read(activeChefProvider.notifier).state = null;
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(builder: (_) => const ChefLoginScreen()),
                          );
                        },
                        child: const Text(
                          'SWITCH CHEF',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // Header title
                  const Text(
                    'SELECT MENU TIER',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'CHOOSE A PLAN TO CONFIGURE FOR TODAY',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 11,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Tier list
                  Expanded(
                    child: plansAsync.when(
                      data: (planMap) {
                        return ListView(
                          children: [
                            _buildTierCard(
                              context,
                              ref,
                              tier: PlanTier.jen,
                              plan: planMap[PlanTier.jen],
                            ),
                            const SizedBox(height: 16),
                            _buildTierCard(
                              context,
                              ref,
                              tier: PlanTier.standard,
                              plan: planMap[PlanTier.standard],
                            ),
                            const SizedBox(height: 16),
                            _buildTierCard(
                              context,
                              ref,
                              tier: PlanTier.premium,
                              plan: planMap[PlanTier.premium],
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
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'ERROR LOADING PLANS: $err',
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white),
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                              ),
                              onPressed: () {
                                ref.invalidate(todayAllMealPlansProvider);
                              },
                              child: const Text('RETRY'),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildTierCard(
    BuildContext context,
    WidgetRef ref, {
    required PlanTier tier,
    required MealPlan? plan,
  }) {
    final isLocked = plan != null;

    return InkWell(
      onTap: () {
        ref.read(selectedTierProvider.notifier).state = tier;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VotingScreen(initialTier: tier),
          ),
        ).then((_) {
          ref.invalidate(todayAllMealPlansProvider);
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(
            color: isLocked ? Colors.white : Colors.white60,
            width: isLocked ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  tier.displayName.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isLocked ? Colors.white : Colors.transparent,
                    border: Border.all(color: Colors.white, width: 1.0),
                  ),
                  child: Text(
                    isLocked ? 'LOCKED' : 'READY',
                    style: TextStyle(
                      color: isLocked ? Colors.black : Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isLocked) ...[
              Text(
                'MAIN: ${plan.mainDish.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'SIDE: ${plan.sideDish.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'BY: ${plan.chefName.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1.0,
                ),
              ),
            ] else ...[
              const Text(
                'NO MEAL LOCKED IN YET FOR TODAY',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  letterSpacing: 1.0,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                isLocked ? 'VIEW / EDIT >' : 'PLAN NOW >',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
