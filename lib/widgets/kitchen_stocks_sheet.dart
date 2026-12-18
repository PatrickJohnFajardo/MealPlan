import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../models/pantry_item.dart';
import '../providers/providers.dart';
import 'request_food_sheet.dart';
import 'smooth_motion.dart';

/// Opens the read-only **"What's in the Kitchen Today"** modal sheet so voters
/// can browse live `In Stock` / `Low Stock` ingredients from CHOMP Kitchen and
/// immediately nominate a cookable dish or custom craving.
Future<void> showKitchenStocksSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _KitchenStocksSheet(),
  );
}

class _KitchenStocksSheet extends ConsumerStatefulWidget {
  const _KitchenStocksSheet();

  @override
  ConsumerState<_KitchenStocksSheet> createState() =>
      _KitchenStocksSheetState();
}

class _KitchenStocksSheetState extends ConsumerState<_KitchenStocksSheet> {
  static const _navy = Color(0xFF181A33);
  static const _indigo = Color(0xFF5156E2);
  static const _indigoSoft = Color(0xFFEEF0FF);
  static const _border = Color(0xFFE6E8F2);
  static const _subtleBg = Color(0xFFF6F7FB);
  static const _muted = Color(0xFF6E738E);

  PantryCategory? _selectedCategory;

  static IconData _categoryIcon(PantryCategory cat) {
    switch (cat) {
      case PantryCategory.vegetables:
        return Icons.eco_outlined;
      case PantryCategory.fruits:
        return Icons.spa_outlined;
      case PantryCategory.meatSeafood:
        return Icons.set_meal_outlined;
      case PantryCategory.dairyEggs:
        return Icons.egg_outlined;
      case PantryCategory.condimentsDry:
        return Icons.kitchen_outlined;
      case PantryCategory.frozenReady:
        return Icons.ac_unit_rounded;
      case PantryCategory.other:
        return Icons.inventory_2_outlined;
    }
  }

  void _openRequestForDish(Dish? dish) {
    final nav = Navigator.of(context);
    final parentContext = nav.context;
    nav.pop();
    showRequestFoodSheet(
      parentContext,
      initialTier: dish != null && dish.tiers.isNotEmpty ? dish.tiers.first : null,
      initialDish: dish,
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableItems = ref.watch(availablePantryItemsProvider);
    final pantryAsync = ref.watch(pantryItemsStreamProvider);
    final cookableDishes = ref
        .watch(smartDishMatchesProvider)
        .where((m) => m.isCookableNow)
        .take(8)
        .toList();

    final filtered = _selectedCategory == null
        ? availableItems
        : availableItems
            .where((i) => i.category == _selectedCategory)
            .toList();

    final maxHeight = MediaQuery.of(context).size.height * 0.84;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: _border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'In the Kitchen Today',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${availableItems.length} available ingredient${availableItems.length == 1 ? '' : 's'} · live from CHOMP Kitchen',
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            // Cookable Right Now strip (1-tap request)
            if (cookableDishes.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 4, 22, 8),
                child: Text(
                  'Available to Cook Right Now',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  itemCount: cookableDishes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final match = cookableDishes[i];
                    return SmoothTapScale(
                      child: GestureDetector(
                        onTap: () => _openRequestForDish(match.dish),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _indigoSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _indigo.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add_rounded,
                                size: 15,
                                color: _indigo,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                match.dish.name,
                                style: const TextStyle(
                                  color: _indigo,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Category filter pills
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
                children: [
                  _categoryPill(
                    label: 'All',
                    selected: _selectedCategory == null,
                    onTap: () => setState(() => _selectedCategory = null),
                  ),
                  for (final cat in PantryCategory.values)
                    _categoryPill(
                      label: cat.displayName,
                      selected: _selectedCategory == cat,
                      onTap: () => setState(() => _selectedCategory = cat),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Read-only ingredient list
            Flexible(
              child: pantryAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: CircularProgressIndicator(color: _indigo),
                  ),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load kitchen stocks: $err',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted, fontSize: 13),
                  ),
                ),
                data: (_) {
                  if (filtered.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: Text(
                        availableItems.isEmpty
                            ? 'No kitchen stocks listed yet.\nYou can still request any dish or custom craving!'
                            : 'No available ingredients in this category.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _muted, fontSize: 13.5),
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      final isLow = item.status == StockStatus.lowStock;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _subtleBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _categoryIcon(item.category),
                                color: _navy,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      color: _navy,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.quantityLabel.isEmpty
                                        ? item.category.displayName
                                        : '${item.category.displayName} · ${item.quantityLabel}',
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isLow ? _indigoSoft : _subtleBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isLow ? 'Low Stock' : 'In Stock',
                                style: TextStyle(
                                  color: isLow ? _indigo : _navy,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
              child: SmoothTapScale(
                child: SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () => _openRequestForDish(null),
                    style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      'Request a Dish →',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? _navy : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? _navy : _border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : _navy,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
