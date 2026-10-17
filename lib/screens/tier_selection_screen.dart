import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/meal_loading_animation.dart';
import 'chef_login_screen.dart';
import 'menu_management_screen.dart';
import 'voting_screen.dart';

class TierSelectionScreen extends ConsumerWidget {
  const TierSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(todayAllMealPlansProvider);
    final todayFormatted = DateFormat('EEEE, MMM d').format(DateTime.now());
    final chef = ref.watch(activeChefProvider);
    final chefName = chef == null ? 'Chef' : _titleCase(chef.name);

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top nav bar
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/logo.png',
                          height: 18,
                          color: AppColors.textPrimary,
                          colorBlendMode: BlendMode.srcIn,
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.textPrimary,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MenuManagementScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.restaurant_menu_rounded,
                              size: 16, color: AppColors.primary),
                          label: const Text(
                            'Menu Catalog',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ProfileChip(
                          name: chefName,
                          onSignOut: () {
                            ref.read(activeChefProvider.notifier).state = null;
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                  builder: (_) => const ChefLoginScreen()),
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // Header
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded,
                            size: 14, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          todayFormatted,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Today\'s meal plans',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pick a tier to configure and lock in today\'s menu.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Tier list
                    Expanded(
                      child: plansAsync.when(
                        data: (planMap) {
                          final lockedCount =
                              planMap.values.where((p) => p != null).length;
                          const total = 4;
                          return ListView(
                            padding: const EdgeInsets.only(bottom: 24),
                            children: [
                              _ProgressCard(locked: lockedCount, total: total),
                              const SizedBox(height: 16),
                              for (final tier in const [
                                PlanTier.fastFood,
                                PlanTier.jen,
                                PlanTier.standard,
                                PlanTier.premium,
                              ]) ...[
                                _buildTierCard(
                                  context,
                                  ref,
                                  tier: tier,
                                  plan: planMap[tier],
                                ),
                                const SizedBox(height: 12),
                              ],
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
                          child: AppCard(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerSoft,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                  ),
                                  child: const Icon(Icons.error_outline_rounded,
                                      color: AppColors.danger),
                                ),
                                const SizedBox(height: 14),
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
                                      fontSize: 13),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.md),
                                    ),
                                  ),
                                  onPressed: () {
                                    ref.invalidate(todayAllMealPlansProvider);
                                  },
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 18),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ),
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
    final accent = tier.accent;

    return AppCard(
      padding: const EdgeInsets.all(18),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(tier.icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tier.prettyName,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isLocked
                          ? 'Planned by ${_titleCase(plan.chefName)}'
                          : 'No meal locked in yet',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              AppBadge(
                label: isLocked ? 'Locked' : 'Ready',
                color: isLocked ? AppColors.success : AppColors.warning,
                icon: isLocked
                    ? Icons.check_circle_rounded
                    : Icons.schedule_rounded,
              ),
            ],
          ),
          if (isLocked) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                children: [
                  _dishRow('Main', plan.mainDish, accent),
                  const SizedBox(height: 8),
                  _dishRow('Side', plan.sideDish, accent),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                isLocked ? 'View or edit' : 'Plan now',
                style: TextStyle(
                  color: isLocked ? AppColors.textSecondary : AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: isLocked ? AppColors.textSecondary : AppColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dishRow(String label, String value, Color accent) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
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
              color: AppColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  static String _titleCase(String s) {
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}

/// Daily completion summary card with gradient background.
class _ProgressCard extends StatelessWidget {
  final int locked;
  final int total;
  const _ProgressCard({required this.locked, required this.total});

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : locked / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppGradients.primary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.glow(AppColors.primary),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily progress',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$locked of $total tiers locked',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: pct),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${(pct * 100).round()}%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar + name chip with a sign-out action.
class _ProfileChip extends StatelessWidget {
  final String name;
  final VoidCallback onSignOut;
  const _ProfileChip({required this.name, required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p[0])
        .take(2)
        .join()
        .toUpperCase();

    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              gradient: AppGradients.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Switch chef',
            child: IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded,
                  color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
