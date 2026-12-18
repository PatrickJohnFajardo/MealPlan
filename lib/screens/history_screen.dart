import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
import 'main_shell.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const _navy = Color(0xFF181A33);
  static const _innerNavy = Color(0xFF232645);
  static const _pillNavy = Color(0xFF2B2F52);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _fieldBorder = Color(0xFFD5D8E4);
  static const _mutedText = Color(0xFF7A7F9A);
  static const _deleteRed = Color(0xFFE5484D);

  PlanTier? _selectedTier;

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(mealPlanHistoryProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildTopBar(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip(null, 'All Tiers'),
                            const SizedBox(width: 8),
                            for (final tier in PlanTier.values) ...[
                              _buildFilterChip(tier, tier.prettyName),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: historyAsync.when(
                          data: (plans) {
                            final filtered = _selectedTier == null
                                ? plans
                                : plans
                                    .where((p) => p.tier == _selectedTier)
                                    .toList();
                            return _buildHistoryList(context, filtered);
                          },
                          loading: () => const Center(
                            child: MealLoadingAnimation(
                              message: 'LOADING HISTORY',
                              width: 150,
                              height: 95,
                            ),
                          ),
                          error: (err, _) => Center(
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: _fieldBorder),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline_rounded,
                                      color: AppColors.danger, size: 36),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Error loading history: $err',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: _mutedText),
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
        ],
      ),
    );
  }

  Widget _buildTopBar() {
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
                  const Positioned(
                    right: -20,
                    bottom: -40,
                    child: IgnorePointer(
                      child: FlameMascot(
                        size: 126,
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
                        SmoothTapScale(
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () =>
                                ref.read(navIndexProvider.notifier).state = 0,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: _navy,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  width: 1.2,
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_left_rounded,
                                size: 24,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.only(right: 116),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Meal History',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                ref.watch(effectiveViewModeProvider) ==
                                        AppViewMode.chef
                                    ? 'Delete a past meal to make its dishes eligible for reroll again'
                                    : 'View past winning meals and kitchen favorites',
                                style: const TextStyle(
                                  color: _periwinkleMuted,
                                  fontSize: 13,
                                  height: 1.35,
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

  Widget _buildFilterChip(PlanTier? tier, String label) {
    final isSelected = _selectedTier == tier;
    final IconData? icon = switch (tier) {
      PlanTier.fastFood => Icons.lunch_dining_rounded,
      PlanTier.standard => Icons.restaurant_rounded,
      PlanTier.premium => Icons.workspace_premium_outlined,
      null => null,
    };

    return SmoothTapScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _selectedTier = tier),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _navy : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? _navy : _fieldBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: isSelected ? Colors.white : _mutedText,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : _navy,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryList(
    BuildContext context,
    List<MealPlan> plans,
  ) {
    if (plans.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 112),
          child: Container(
            padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _fieldBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F5FA),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.history_rounded,
                    color: _mutedText, size: 28),
              ),
              const SizedBox(height: 14),
              const Text(
                'No meal history yet',
                style: TextStyle(
                  color: _navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Locked-in meal plans will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _mutedText, fontSize: 13),
              ),
            ],
          ),
        ),
        ),
      );
    }

    return RefreshIndicator(
      color: _navy,
      onRefresh: () async {
        ref.invalidate(mealPlanHistoryProvider);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 112),
        itemCount: plans.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final plan = plans[index];
          return _buildHistoryCard(context, plan);
        },
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    MealPlan plan,
  ) {
    final accent = plan.tier.accent;
    final formattedDate = _formatDate(plan.date);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(plan.tier.icon, color: _navy, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          plan.tier.prettyName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _pillNavy,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            formattedDate,
                            style: const TextStyle(
                              color: Color(0xFFB6BCD9),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Planned by ${_titleCase(plan.chefName)}',
                      style: const TextStyle(
                        color: _periwinkleMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (ref.watch(effectiveViewModeProvider) == AppViewMode.chef)
                Tooltip(
                  message: 'Delete to allow reroll',
                  child: SmoothTapScale(
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _confirmDelete(context, plan),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: _deleteRed,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _innerNavy,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _dishRow('Main', plan.mainDish, accent),
                const SizedBox(height: 8),
                _dishRow('Side', plan.sideDishDisplay, accent),
              ],
            ),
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
          width: 42,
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
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    MealPlan plan,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Delete from history?',
                  style: TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Deleting "${_titleCase(plan.mainDish)}" & "${_titleCase(plan.sideDishDisplay)}" (${_formatDate(plan.date)}) will release these dishes back into the reroll pool.',
                  style: const TextStyle(
                    color: _mutedText,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: _mutedText,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                            side: const BorderSide(color: _fieldBorder),
                          ),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _deleteRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true) return;

    await ref.read(firestoreServiceProvider).deleteMealPlan(
          date: plan.date,
          tier: plan.tier,
          docId: plan.id,
        );
    await ref.read(votingProvider.notifier).releaseDishesForReroll(
          tier: plan.tier,
          mainDish: plan.mainDish,
          sideDish: plan.sideDish,
        );

    // Refresh lockout & eligible dish providers so deleted meals can be rerolled immediately
    ref.invalidate(recentWinnersProvider);
    ref.invalidate(recentWinningVariationsProvider);
    ref.invalidate(eligibleDishesForTierProvider);
    ref.invalidate(todayAllMealPlansProvider);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deleted ${_titleCase(plan.mainDish)} & ${_titleCase(plan.sideDishDisplay)} — now available to reroll.',
          ),
        ),
      );
    }
  }

  static String _formatDate(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    return DateFormat('MMM d, yyyy').format(parsed);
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
}
