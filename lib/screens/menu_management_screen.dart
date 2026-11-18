import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/meal_loading_animation.dart';
import 'main_shell.dart';
import '../widgets/vote_button.dart';

class MenuManagementScreen extends ConsumerStatefulWidget {
  const MenuManagementScreen({super.key});

  @override
  ConsumerState<MenuManagementScreen> createState() =>
      _MenuManagementScreenState();
}

class _MenuManagementScreenState extends ConsumerState<MenuManagementScreen> {
  String _searchQuery = '';
  String _categoryFilter = 'All'; // 'All', 'Main', 'Side'
  PlanTier? _tierFilter; // null = all tiers
  bool _onlyActiveFilter = false;
  bool _isImporting = false;

  @override
  Widget build(BuildContext context) {
    final dishesAsync = ref.watch(allDishesStreamProvider);

    ref.listen<int>(addDishTriggerProvider, (prev, next) {
      if (prev != next) _openDishDialog(context);
    });

    // Auto-sync the Google Sheet every time the Search tab is opened.
    ref.listen<int>(navIndexProvider, (prev, next) {
      if (next == 1 && prev != 1) _syncFromSheets();
    });

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20.0, vertical: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top App Bar
                    _buildTopBar(context),
                    const SizedBox(height: 16),

                    // Search & Filters Box
                    _buildFiltersCard(),
                    const SizedBox(height: 14),

                    // Dish List Stream
                    Expanded(
                      child: _isImporting
                          ? const Center(
                              child: MealLoadingAnimation(
                                message: 'SYNCING MENU',
                                width: 150,
                                height: 95,
                              ),
                            )
                          : dishesAsync.when(
                              data: (dishes) => _buildDishList(dishes),
                              loading: () => const Center(
                                child: MealLoadingAnimation(
                                  message: 'LOADING CATALOG',
                                  width: 150,
                                  height: 95,
                                ),
                              ),
                              error: (err, _) => Center(
                                child: AppCard(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.error_outline_rounded,
                                            color: AppColors.danger, size: 36),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Error loading dishes: $err',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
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

  // ---------------------------------------------------------------------------
  // Top App Bar
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => ref.read(navIndexProvider.notifier).state = 0,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.arrow_back_rounded,
                  size: 20, color: AppColors.textPrimary),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Menu Catalog',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Manage all dishes, tier assignments, and availability',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Add Dish',
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openDishDialog(context),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF9100), Color(0xFFE65100)],
                  ),
                  boxShadow: AppShadows.glow(AppColors.primary),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Filters Box
  // ---------------------------------------------------------------------------

  Widget _buildFiltersCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          // Search input
          TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'Search dishes or family (e.g. Adobo, Sinigang)…',
              hintStyle:
                  const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
              prefixIcon: const Icon(Icons.search_rounded,
                  color: AppColors.textSecondary, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.surfaceMuted,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Category & Tier Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Category Pills
                _filterChip(
                  label: 'All Courses',
                  selected: _categoryFilter == 'All',
                  onSelected: () => setState(() => _categoryFilter = 'All'),
                ),
                const SizedBox(width: 6),
                _filterChip(
                  label: 'Mains',
                  icon: Icons.dinner_dining_rounded,
                  selected: _categoryFilter == 'Main',
                  onSelected: () => setState(() => _categoryFilter = 'Main'),
                ),
                const SizedBox(width: 6),
                _filterChip(
                  label: 'Sides',
                  icon: Icons.rice_bowl_rounded,
                  selected: _categoryFilter == 'Side',
                  onSelected: () => setState(() => _categoryFilter = 'Side'),
                ),
                const SizedBox(width: 12),
                Container(height: 20, width: 1, color: AppColors.border),
                const SizedBox(width: 12),

                // Tier Filter Pills
                _filterChip(
                  label: 'All Tiers',
                  selected: _tierFilter == null,
                  onSelected: () => setState(() => _tierFilter = null),
                ),
                const SizedBox(width: 6),
                for (final tier in PlanTier.values) ...[
                  _filterChip(
                    label: tier.prettyName,
                    color: tier.accent,
                    selected: _tierFilter == tier,
                    onSelected: () => setState(() => _tierFilter = tier),
                  ),
                  const SizedBox(width: 6),
                ],
                const SizedBox(width: 6),
                Container(height: 20, width: 1, color: AppColors.border),
                const SizedBox(width: 12),

                // Active only toggle
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () =>
                      setState(() => _onlyActiveFilter = !_onlyActiveFilter),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _onlyActiveFilter
                          ? AppColors.successSoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _onlyActiveFilter
                            ? AppColors.success
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _onlyActiveFilter
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 14,
                          color: _onlyActiveFilter
                              ? AppColors.success
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Active only',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _onlyActiveFilter
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    IconData? icon,
    Color? color,
  }) {
    final activeColor = color ?? AppColors.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? activeColor : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Dish List
  // ---------------------------------------------------------------------------

  Widget _buildDishList(List<Dish> allDishes) {
    if (allDishes.isEmpty) {
      return _buildEmptyState();
    }

    // Apply Filters
    final filtered = allDishes.where((dish) {
      if (_onlyActiveFilter && !dish.isActive) return false;

      if (_categoryFilter != 'All' &&
          dish.category.toLowerCase() != _categoryFilter.toLowerCase()) {
        return false;
      }

      if (_tierFilter != null && !dish.tiers.contains(_tierFilter)) {
        return false;
      }

      if (_searchQuery.trim().isNotEmpty) {
        final query = _searchQuery.trim().toLowerCase();
        final matchesName = dish.name.toLowerCase().contains(query);
        final matchesFamily = dish.family.toLowerCase().contains(query);
        final matchesProtein = dish.protein.toLowerCase().contains(query);
        if (!matchesName && !matchesFamily && !matchesProtein) return false;
      }

      return true;
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded,
                  size: 48, color: AppColors.textMuted.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              const Text(
                'No matching dishes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Try broadening your search query or filter selection.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final dish = filtered[index];
        return _buildDishCard(dish);
      },
    );
  }

  Widget _buildDishCard(Dish dish) {
    final isMain = dish.isMain;
    final catColor = isMain ? AppColors.primary : const Color(0xFF0EA5E9);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // Category Icon
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                isMain ? Icons.dinner_dining_rounded : Icons.rice_bowl_rounded,
                color: catColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),

            // Dish Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _titleCase(dish.name),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: dish.isActive
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            decoration: dish.isActive
                                ? null
                                : TextDecoration.lineThrough,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (dish.family.isNotEmpty &&
                          dish.family.toLowerCase() !=
                              dish.name.toLowerCase()) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            dish.family,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Tiers & Tags
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final tier in dish.tiers)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: tier.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            tier.prettyName,
                            style: TextStyle(
                              color: tier.accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (dish.isMain && dish.isSaucy)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Saucy',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (dish.protein.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            dish.protein,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Active Toggle
            Tooltip(
              message: dish.isActive ? 'Active in menu' : 'Disabled from menu',
              child: Switch.adaptive(
                value: dish.isActive,
                activeTrackColor: AppColors.success,
                activeThumbColor: Colors.white,
                onChanged: (val) async {
                  await ref
                      .read(firestoreServiceProvider)
                      .toggleDishActive(dish.id, val);
                },
              ),
            ),

            // More Options Menu
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded,
                  color: AppColors.textSecondary, size: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              onSelected: (value) {
                if (value == 'edit') {
                  _openDishDialog(context, dish: dish);
                } else if (value == 'delete') {
                  _confirmDelete(context, dish);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Edit Dish'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 18, color: AppColors.danger),
                      SizedBox(width: 8),
                      Text('Delete', style: TextStyle(color: AppColors.danger)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Empty State
  // ---------------------------------------------------------------------------

  Widget _buildEmptyState() {
    return Center(
      child: AppCard(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: const Icon(Icons.restaurant_menu_rounded,
                  color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 20),
            const Text(
              'No dishes in database yet',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your menu syncs automatically from your Google Sheet,\n'
              'or you can add dishes manually.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
            ),
            const SizedBox(height: 24),
            VoteButton(
              label: 'Add Manually',
              icon: Icons.add_rounded,
              isFilled: true,
              onPressed: () => _openDishDialog(context),
              height: 46,
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Add / Edit Dialog
  // ---------------------------------------------------------------------------

  Future<void> _openDishDialog(BuildContext context, {Dish? dish}) async {
    final isEditing = dish != null;
    final nameCtrl = TextEditingController(text: dish?.name ?? '');
    final familyCtrl = TextEditingController(text: dish?.family ?? '');
    final proteinCtrl = TextEditingController(text: dish?.protein ?? '');
    final styleCtrl = TextEditingController(text: dish?.cookingStyle ?? '');
    String category = dish?.category ?? 'Main';
    final Set<PlanTier> selectedTiers = dish != null
        ? dish.tiers.toSet()
        : {PlanTier.standard, PlanTier.premium};
    bool isActive = dish?.isActive ?? true;
    bool isSaucy = dish?.isSaucy ?? false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEditing ? 'Edit Dish' : 'Add New Dish',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isEditing
                            ? 'Update dish details and tier assignments'
                            : 'Enter the dish variation and lockout family',
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 20),

                      // Name Field
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Dish Name *',
                          hintText: 'e.g. Adobo Baboy, Beef Caldereta',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Family Field
                      TextField(
                        controller: familyCtrl,
                        decoration: InputDecoration(
                          labelText: 'Dish Family * (for 8-day lockout)',
                          hintText: 'e.g. Adobo, Caldereta, Sinigang',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Category (Main vs Side)
                      const Text(
                        'Course Category',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Main',
                            label: Text('Main Course'),
                            icon: Icon(Icons.dinner_dining_rounded),
                          ),
                          ButtonSegment(
                            value: 'Side',
                            label: Text('Side Dish'),
                            icon: Icon(Icons.rice_bowl_rounded),
                          ),
                        ],
                        selected: {category},
                        onSelectionChanged: (set) {
                          setModalState(() => category = set.first);
                        },
                      ),
                      if (category.toLowerCase() == 'main') ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.soup_kitchen_rounded,
                                  size: 18, color: AppColors.primary),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Saucy dish (side is optional)',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: isSaucy,
                                activeTrackColor: AppColors.primary,
                                activeThumbColor: Colors.white,
                                onChanged: (val) {
                                  setModalState(() => isSaucy = val);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Applicable Tiers
                      const Text(
                        'Available Tiers',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: PlanTier.values.map((tier) {
                          final isSelected = selectedTiers.contains(tier);
                          return FilterChip(
                            label: Text(tier.prettyName),
                            selected: isSelected,
                            selectedColor: tier.accent.withValues(alpha: 0.2),
                            checkmarkColor: tier.accent,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? tier.accent
                                  : AppColors.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 12,
                            ),
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  selectedTiers.add(tier);
                                } else {
                                  if (selectedTiers.length > 1) {
                                    selectedTiers.remove(tier);
                                  }
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Optional Protein & Cooking Style
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: proteinCtrl,
                              decoration: InputDecoration(
                                labelText: 'Protein (optional)',
                                hintText: 'Pork, Chicken, Fish…',
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: styleCtrl,
                              decoration: InputDecoration(
                                labelText: 'Cooking Style (optional)',
                                hintText: 'Stew, Fried, Soup…',
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Actions
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            onPressed: () async {
                              final name = nameCtrl.text.trim();
                              final family = familyCtrl.text.trim();
                              if (name.isEmpty) return;

                              final effectiveFamily =
                                  family.isEmpty ? name : family;

                              final newDish = Dish(
                                id: dish?.id ?? '',
                                name: name,
                                family: effectiveFamily,
                                category: category,
                                tiers: selectedTiers.toList(),
                                protein: proteinCtrl.text.trim(),
                                cookingStyle: styleCtrl.text.trim(),
                                isActive: isActive,
                                isSaucy:
                                    category.toLowerCase() == 'main' && isSaucy,
                              );

                              final firestore =
                                  ref.read(firestoreServiceProvider);
                              if (isEditing) {
                                await firestore.updateDish(newDish);
                              } else {
                                await firestore.addDish(newDish);
                              }

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                            },
                            child:
                                Text(isEditing ? 'Save Changes' : 'Add Dish'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Delete Confirmation
  // ---------------------------------------------------------------------------

  Future<void> _confirmDelete(BuildContext context, Dish dish) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Dish'),
        content: Text(
          'Are you sure you want to delete "${dish.name}"? '
          'This will permanently remove it from all tier menus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(firestoreServiceProvider).deleteDish(dish.id);
    }
  }

  // ---------------------------------------------------------------------------
  // Google Sheets One-Click Migration
  // ---------------------------------------------------------------------------

  Future<void> _syncFromSheets() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);

    try {
      final sheetService = ref.read(sheetServiceProvider);
      final firestoreService = ref.read(firestoreServiceProvider);

      // Fetch dishes for each tier and import into Firestore
      for (final tier in PlanTier.values) {
        final tierDishes = await sheetService.fetchMenuForTier(tier);
        if (tierDishes.isNotEmpty) {
          await firestoreService.importDishes(
            tierDishes,
            defaultTier: tier,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text('Failed to sync menu: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  static String _titleCase(String s) {
    if (s.isEmpty) return s;
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
