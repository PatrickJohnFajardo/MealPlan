import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/meal_loading_animation.dart';
import 'main_shell.dart';
import 'notification_screen.dart';
import 'voting_screen.dart';

class TierSelectionScreen extends ConsumerWidget {
  const TierSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(todayAllMealPlansProvider);
    final todayFormatted = DateFormat('EEEE, MMM d').format(DateTime.now());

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
                    // Top nav bar: 3D burger on left, notification bell & user avatar on right
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Static 3D burger (no rotation / gestures)
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: IgnorePointer(
                            child: ModelViewer(
                              src: kIsWeb
                                  ? 'models/foodie_model.glb'
                                  : 'assets/images/438b5714-5600-4eef-b364-03f11e3a7fb8.glb',
                              alt: 'Foodie 3D Burger',
                              ar: false,
                              autoRotate: false,
                              cameraControls: false,
                              disableZoom: true,
                              backgroundColor: Colors.transparent,
                            ),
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
                      'What Meal Dish for today?',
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
                          return ListView(
                            padding: const EdgeInsets.only(bottom: 24),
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
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => ref.read(navIndexProvider.notifier).state = 4,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: AppGradients.primary,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
                width: 1.5,
              ),
              boxShadow: AppShadows.glow(AppColors.primary),
            ),
            alignment: Alignment.center,
            child: chef != null && initials.isNotEmpty
                ? Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  )
                : const Icon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: 22,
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

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      splashColor: const Color(0xFFFF7A00).withValues(alpha: 0.20),
      highlightColor: const Color(0xFFFF9100).withValues(alpha: 0.10),
      onTap: () => NotificationScreen.open(context),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF161519),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(
              Icons.notifications_outlined,
              color: AppColors.textPrimary,
              size: 22,
            ),
            if (hasUnread)
              Positioned(
                top: 9,
                right: 9,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFEF4444),
                    border: Border.all(
                      color: const Color(0xFF161519),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x99EF4444),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
