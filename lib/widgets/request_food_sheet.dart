import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';

/// Opens the CHOMP "Request a Dish" modal bottom sheet so a user (or chef)
/// can pick a dish from the Chef's menu or type any free-text craving straight
/// onto the public poll for `{today}_{mealSlot}_{tier}`.
Future<bool?> showRequestFoodSheet(
  BuildContext context, {
  PlanTier? initialTier,
  MealSlot? initialSlot,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _RequestFoodSheet(
      initialTier: initialTier,
      initialSlot: initialSlot,
    ),
  );
}

class _RequestFoodSheet extends ConsumerStatefulWidget {
  final PlanTier? initialTier;
  final MealSlot? initialSlot;

  const _RequestFoodSheet({
    this.initialTier,
    this.initialSlot,
  });

  @override
  ConsumerState<_RequestFoodSheet> createState() => _RequestFoodSheetState();
}

class _RequestFoodSheetState extends ConsumerState<_RequestFoodSheet> {
  final TextEditingController _dishController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  late PlanTier _selectedTier;
  late MealSlot _selectedSlot;
  Dish? _selectedCatalogDish;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedTier =
        widget.initialTier ?? ref.read(selectedTierProvider) ?? PlanTier.standard;
    _selectedSlot = widget.initialSlot ?? ref.read(selectedMealSlotProvider);
  }

  @override
  void dispose() {
    _dishController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit({Dish? catalogDish}) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;

    final dishName = catalogDish?.name ?? _dishController.text.trim();
    if (dishName.isEmpty) {
      setState(() => _error = 'Type a dish name or tap one from the menu.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final firestore = ref.read(firestoreServiceProvider);
      final result = await firestore.submitFoodRequest(
        mealSlot: _selectedSlot,
        tier: _selectedTier,
        dishName: dishName,
        dishId: catalogDish?.id ?? _selectedCatalogDish?.id,
        notes: _notesController.text.trim(),
        requesterId: account.id,
        requesterName: account.name,
        householdId: account.householdId,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);

      final String message;
      if (result.autoLockedNow) {
        message =
            '${result.option.dishName} reached majority and auto-locked!';
      } else if (result.wasDuplicateUpvoted) {
        message =
            '${result.option.dishName} is already on the poll — added your vote!';
      } else {
        message = 'Added "${result.option.dishName}" to the public poll!';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.midFlame,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message?.toString() ?? 'Invalid dish name.';
        });
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not submit request: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final menuAsync = ref.watch(tierMenuProvider(_selectedTier));
    final query = _dishController.text.trim().toLowerCase();

    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.topFlame.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Request a Dish',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pick from the chef\'s menu or type any craving — it goes straight to the public poll.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),

              // Slot & Tier chips
              Row(
                children: [
                  for (final slot in MealSlot.values) ...[
                    Expanded(
                      child: _ChoicePill(
                        label: slot.displayName,
                        selected: _selectedSlot == slot,
                        onTap: () => setState(() => _selectedSlot = slot),
                      ),
                    ),
                    if (slot != MealSlot.values.last) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final tier in const [
                    PlanTier.fastFood,
                    PlanTier.standard,
                    PlanTier.premium,
                  ]) ...[
                    Expanded(
                      child: _ChoicePill(
                        label: tier.prettyName,
                        selected: _selectedTier == tier,
                        onTap: () => setState(() {
                          _selectedTier = tier;
                          _selectedCatalogDish = null;
                        }),
                      ),
                    ),
                    if (tier != PlanTier.premium) const SizedBox(width: 8),
                  ],
                ],
              ),

              const SizedBox(height: 16),

              // Search / Free-text dish input
              TextField(
                controller: _dishController,
                onChanged: (_) => setState(() {
                  _selectedCatalogDish = null;
                  _error = null;
                }),
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search menu or type any dish (e.g. Sinigang)',
                  hintStyle: const TextStyle(color: AppColors.textSecondary),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.topFlame,
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: AppColors.topFlame,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Menu autocomplete suggestions
              menuAsync.when(
                data: (dishes) {
                  final filtered = query.isEmpty
                      ? dishes.take(6).toList()
                      : dishes
                          .where((d) =>
                              d.name.toLowerCase().contains(query) ||
                              d.family.toLowerCase().contains(query))
                          .take(6)
                          .toList();

                  if (filtered.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'From Chef\'s Menu',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: filtered.map((dish) {
                          final isSelected =
                              _selectedCatalogDish?.id == dish.id;
                          return ActionChip(
                            label: Text(
                              dish.name,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: isSelected
                                ? AppColors.midFlame
                                : AppColors.background,
                            side: BorderSide(
                              color: isSelected
                                  ? AppColors.topFlame
                                  : AppColors.border,
                            ),
                            onPressed: () {
                              setState(() {
                                _selectedCatalogDish = dish;
                                _dishController.text = dish.name;
                                _error = null;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(color: AppColors.topFlame),
                ),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // Optional notes
              TextField(
                controller: _notesController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Optional note (e.g. extra sabaw, less spicy)',
                  hintStyle: const TextStyle(color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.topFlame),
                  ),
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],

              const SizedBox(height: 18),

              SizedBox(
                height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppGradients.flameHorizontal,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: ElevatedButton(
                    onPressed: _submitting ? null : () => _submit(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _dishController.text.trim().isNotEmpty &&
                                    _selectedCatalogDish == null
                                ? 'Add "${_dishController.text.trim()}" to Poll'
                                : 'Submit to Public Poll',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.midFlame : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.topFlame : AppColors.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
