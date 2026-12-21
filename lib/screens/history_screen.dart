import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
import 'main_shell.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const _bgNavy = Color(0xFF15172E);
  static const _cardNavy = Color(0xFF1D2040);
  static const _innerNavy = Color(0xFF14162B);
  static const _borderIndigo = Color(0xFF4A5399);
  static const _indigo = Color(0xFF463FD6);
  static const _iconTileBg = Color(0xFF33347A);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);

  PlanTier? _selectedTier;

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(mealPlanHistoryProvider);

    return Scaffold(
      backgroundColor: _bgNavy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopBar(),
                  const SizedBox(height: 16),
                  const Text(
                    'Delete a past meal to make its dishes eligible for reroll again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _periwinkleMuted,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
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
                  const SizedBox(height: 18),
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
                            color: _cardNavy,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _borderIndigo),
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
                                style: const TextStyle(color: _periwinkleMuted),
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
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        SmoothTapScale(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                ref.read(navIndexProvider.notifier).state = 0;
              }
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _cardNavy.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderIndigo, width: 1.2),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const Expanded(
          child: Center(
            child: Text(
              'Meal History',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ),
        const SizedBox(width: 44),
      ],
    );
  }

  Widget _buildFilterChip(PlanTier? tier, String label) {
    final isSelected = _selectedTier == tier;

    return SmoothTapScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selectedTier = tier),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _indigo : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? _indigo : _borderIndigo,
              width: 1.1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFFD0D5F0),
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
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
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: _cardNavy,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderIndigo, width: 1.1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _innerNavy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.history_rounded,
                      color: _periwinkle, size: 28),
                ),
                const SizedBox(height: 14),
                const Text(
                  'No meal history yet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Locked-in meal plans will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _periwinkleMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 112),
      itemCount: plans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final plan = plans[index];
        return _buildHistoryCard(context, plan);
      },
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    MealPlan plan,
  ) {
    final formattedDate = _formatDate(plan.date);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardNavy,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderIndigo, width: 1.1),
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
                  color: _iconTileBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(plan.tier.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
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
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            color: _periwinkle,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Planned by ${_titleCase(plan.chefName)}',
                      style: const TextStyle(
                        color: _periwinkleMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Delete to allow reroll',
                child: SmoothTapScale(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _confirmDelete(context, plan),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _innerNavy,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.white,
                        size: 19,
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
                _dishRow('Main', plan.mainDish),
                const SizedBox(height: 8),
                _dishRow('Side', plan.sideDishDisplay),
              ],
            ),
          ),
        ],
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
          width: 44,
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

  Future<void> _confirmDelete(
    BuildContext context,
    MealPlan plan,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardNavy,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: _borderIndigo.withValues(alpha: 0.55),
            width: 1,
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Delete from history?',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _bgNavy.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _borderIndigo.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Deleting "${_titleCase(plan.mainDish)}" & "${_titleCase(plan.sideDishDisplay)}" (${_formatDate(plan.date)}) will release these dishes back into the reroll pool',
                    style: const TextStyle(
                      color: _periwinkleMuted,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text(
                        'Delete',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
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
