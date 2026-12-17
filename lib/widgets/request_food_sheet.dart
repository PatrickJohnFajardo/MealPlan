import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/smooth_motion.dart';

/// Opens the CHOMP "Request a Dish" white modal bottom sheet (matching Jher's
/// Add Dish modal design) so a user can pick from the Chef's menu or type any
/// free-text craving straight onto the public poll.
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
  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _subtleBg = Color(0xFFF2F3F8);
  static const _borderColor = Color(0xFFDCE0EE);
  static const _mutedText = Color(0xFF6E738E);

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

  InputDecoration _lightInput(String hint, {Widget? prefixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _mutedText, fontSize: 14),
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _navy, width: 1.5),
      ),
    );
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
        isChefPick: ref.read(effectiveViewModeProvider) == AppViewMode.chef,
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
          backgroundColor: _navy,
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
      padding: EdgeInsets.fromLTRB(22, 14, 22, 22 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Request a Dish',
                style: TextStyle(
                  color: _navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pick from the chef\'s menu or type any craving — it goes straight to the public poll.',
                style: TextStyle(
                  color: _mutedText,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),

              // Slot pill toggle (matching Jher's Course Category toggle)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _subtleBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    for (final slot in MealSlot.values)
                      Expanded(
                        child: _ChoicePill(
                          label: slot.displayName,
                          selected: _selectedSlot == slot,
                          onTap: () => setState(() => _selectedSlot = slot),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _subtleBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    for (final tier in const [
                      PlanTier.fastFood,
                      PlanTier.standard,
                      PlanTier.premium,
                    ])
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
                  ],
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Dish Name *',
                style: TextStyle(
                  color: _navy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _dishController,
                onChanged: (_) => setState(() {
                  _selectedCatalogDish = null;
                  _error = null;
                }),
                style: const TextStyle(color: _navy, fontSize: 14.5),
                decoration: _lightInput(
                  'Search menu or type any dish (e.g. Sinigang)',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: _periwinkle,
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
                          color: _mutedText,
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
                                color: isSelected ? Colors.white : _navy,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: isSelected ? _navy : _subtleBg,
                            side: BorderSide(
                              color: isSelected ? _navy : _borderColor,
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
                  child: LinearProgressIndicator(color: _periwinkle),
                ),
                error: (_, __) => const SizedBox.shrink(),
              ),

              const Text(
                'Note (optional)',
                style: TextStyle(
                  color: _navy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                style: const TextStyle(color: _navy, fontSize: 14),
                decoration: _lightInput('e.g. extra sabaw, less spicy'),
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

              const SizedBox(height: 20),

              SmoothTapScale(
                child: SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _submitting ? null : () => _submit(),
                    style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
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
                              fontSize: 15,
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
  static const _navy = Color(0xFF181A33);
  static const _mutedText = Color(0xFF6E738E);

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
          color: selected ? _navy : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : _mutedText,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
