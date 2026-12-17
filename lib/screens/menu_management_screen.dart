import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/dish.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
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

  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _fieldBorder = Color(0xFFD5D8E4);
  static const _mutedText = Color(0xFF7A7F9A);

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
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Deep navy curved header
          _buildTopBar(context),

          // Search, Filters & Dish List on white background
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFiltersCard(),
                      const SizedBox(height: 14),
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
                                  child: Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: _navy.withValues(alpha: 0.2),
                                      ),
                                    ),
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
                                              color: _mutedText),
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

  // ---------------------------------------------------------------------------
  // Top App Bar (Curved Deep Navy Header)
  // ---------------------------------------------------------------------------

  Widget _buildTopBar(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        width: double.infinity,
        color: _navy,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: -20,
                    bottom: -40,
                    child: IgnorePointer(
                      child: FlameMascot(
                        size: 126,
                        showGlow: false,
                        peekIn: true,
                        state: _isImporting
                            ? MascotState.loading
                            : MascotState.idle,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SmoothTapScale(
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => ref
                                    .read(navIndexProvider.notifier)
                                    .state = 0,
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: _navy,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.45),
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
                            Tooltip(
                              message: 'Add Dish',
                              child: SmoothTapScale(
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => _openDishDialog(context),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: const BoxDecoration(
                                      color: _periwinkle,
                                      shape: BoxShape.circle,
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
                        ),
                        const SizedBox(height: 20),
                        const Padding(
                          padding: EdgeInsets.only(right: 116),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Menu Catalog',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Manage all dishes, tier assignments, and availability',
                                style: TextStyle(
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

  // ---------------------------------------------------------------------------
  // Search & Filters
  // ---------------------------------------------------------------------------

  Widget _buildFiltersCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search input
        TextField(
          onChanged: (val) => setState(() => _searchQuery = val),
          style: const TextStyle(color: _navy, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search dishes or family (e.g. Adobo, Stew, Curry)',
            hintStyle: const TextStyle(color: _mutedText, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded,
                color: _mutedText, size: 20),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded,
                        size: 18, color: _mutedText),
                    onPressed: () => setState(() => _searchQuery = ''),
                  )
                : IconButton(
                    tooltip: _onlyActiveFilter
                        ? 'Showing active dishes only'
                        : 'Show active dishes only',
                    icon: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: _onlyActiveFilter ? _periwinkle : _mutedText,
                    ),
                    onPressed: () =>
                        setState(() => _onlyActiveFilter = !_onlyActiveFilter),
                  ),
            filled: true,
            fillColor: const Color(0xFFF8F9FC),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _fieldBorder, width: 1.1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _periwinkle, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Category & Tier Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip(
                label: 'All Courses',
                selected: _categoryFilter == 'All',
                onSelected: () => setState(() => _categoryFilter = 'All'),
              ),
              const SizedBox(width: 8),
              _filterChip(
                label: 'Mains',
                icon: Icons.restaurant_rounded,
                selected: _categoryFilter == 'Main',
                onSelected: () => setState(() => _categoryFilter = 'Main'),
              ),
              const SizedBox(width: 8),
              _filterChip(
                label: 'Sides',
                icon: Icons.rice_bowl_rounded,
                selected: _categoryFilter == 'Side',
                onSelected: () => setState(() => _categoryFilter = 'Side'),
              ),
              const SizedBox(width: 10),
              Container(height: 22, width: 1, color: _fieldBorder),
              const SizedBox(width: 10),

              // All Tiers dropdown pill
              PopupMenuButton<PlanTier?>(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: _fieldBorder),
                ),
                onSelected: (tier) => setState(() => _tierFilter = tier),
                itemBuilder: (_) => [
                  const PopupMenuItem<PlanTier?>(
                    value: null,
                    child: Text('All Tiers',
                        style: TextStyle(
                            color: _navy, fontWeight: FontWeight.w600)),
                  ),
                  for (final tier in PlanTier.values)
                    PopupMenuItem<PlanTier?>(
                      value: tier,
                      child: Text(tier.prettyName,
                          style: const TextStyle(
                              color: _navy, fontWeight: FontWeight.w500)),
                    ),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: _tierFilter != null ? _navy : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _tierFilter != null ? _navy : _fieldBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _tierFilter == null
                            ? 'All Tiers'
                            : _tierFilter!.prettyName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _tierFilter != null ? Colors.white : _navy,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: _tierFilter != null ? Colors.white : _navy,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    IconData? icon,
    Color? color,
  }) {
    return SmoothTapScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onSelected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? _navy : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? _navy : _fieldBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : _mutedText,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : _navy,
                ),
              ),
            ],
          ),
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
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 112),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded,
                  size: 48, color: _mutedText.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              const Text(
                'No matching dishes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Try broadening your search query or filter selection.',
                style: TextStyle(color: _mutedText, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 112),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final dish = filtered[index];
        return _buildDishCard(dish);
      },
    );
  }

  IconData _dishIcon(Dish dish) {
    final text =
        '${dish.name} ${dish.family} ${dish.protein} ${dish.cookingStyle}'
            .toLowerCase();

    if (text.contains('fish') ||
        text.contains('bangus') ||
        text.contains('tilapia') ||
        text.contains('salmon') ||
        text.contains('tuna') ||
        text.contains('galunggong') ||
        text.contains('seafood')) {
      return LucideIcons.fish;
    }
    if (text.contains('shrimp') ||
        text.contains('prawn') ||
        text.contains('hipon') ||
        text.contains('squid') ||
        text.contains('pusit')) {
      return LucideIcons.shrimp;
    }
    if (text.contains('chicken') ||
        text.contains('manok') ||
        text.contains('wings') ||
        text.contains('inasal')) {
      return LucideIcons.drumstick;
    }
    if (text.contains('beef') ||
        text.contains('baka') ||
        text.contains('steak') ||
        text.contains('pork') ||
        text.contains('baboy') ||
        text.contains('liempo') ||
        text.contains('lechon') ||
        text.contains('sisig') ||
        text.contains('tapa') ||
        text.contains('tocino')) {
      return LucideIcons.beef;
    }
    if (text.contains('burger') || text.contains('sandwich')) {
      return LucideIcons.sandwich;
    }
    if (text.contains('pizza')) {
      return LucideIcons.pizza;
    }
    if (text.contains('egg') || text.contains('itlog') || text.contains('omelet')) {
      return LucideIcons.eggFried;
    }
    if (text.contains('soup') ||
        text.contains('sinigang') ||
        text.contains('tinola') ||
        text.contains('nilaga') ||
        text.contains('bulalo') ||
        text.contains('curry') ||
        text.contains('stew') ||
        text.contains('kaldereta') ||
        text.contains('menudo') ||
        text.contains('kare')) {
      return LucideIcons.soup;
    }
    if (text.contains('salad') ||
        text.contains('veggie') ||
        text.contains('vegetable') ||
        text.contains('sitaw') ||
        text.contains('kangkong') ||
        text.contains('pinakbet') ||
        text.contains('chopsuey') ||
        text.contains('gulay')) {
      return LucideIcons.salad;
    }
    return dish.isMain ? LucideIcons.utensils : LucideIcons.salad;
  }

  Widget _buildDishCard(Dish dish) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          // White rounded square icon badge
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _dishIcon(dish),
              color: _navy,
              size: 22,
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
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: dish.isActive ? Colors.white : _periwinkleMuted,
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
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B2F52),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          dish.family,
                          style: const TextStyle(
                            color: Color(0xFFB6BCD9),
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
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final tier in dish.tiers)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2D3161),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tier.prettyName,
                          style: const TextStyle(
                            color: _periwinkle,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (dish.isMain && dish.isSaucy)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF473325),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Saucy',
                          style: TextStyle(
                            color: Color(0xFFE59A4B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (dish.protein.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B2F52),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          dish.protein,
                          style: const TextStyle(
                            color: _periwinkleMuted,
                            fontSize: 11,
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
            child: Switch(
              value: dish.isActive,
              activeTrackColor: _periwinkle,
              activeThumbColor: Colors.white,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFF32365A),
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
                color: Color(0xFFB6BCD9), size: 20),
            color: Colors.white,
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
                    Icon(Icons.edit_outlined, size: 18, color: _navy),
                    SizedBox(width: 8),
                    Text('Edit Dish', style: TextStyle(color: _navy)),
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

    const navy = Color(0xFF181A33);
    const periwinkle = Color(0xFF7C8BFF);
    const periwinkleSoft = Color(0xFFE6E9FF);
    const mutedText = Color(0xFF7A7F9A);
    const fieldBorder = Color(0xFFD5D8E4);
    const subtleBg = Color(0xFFF4F5FA);

    InputDecoration lightInputDecoration(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: mutedText, fontSize: 14),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: fieldBorder, width: 1.1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: periwinkle, width: 1.5),
          ),
        );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                margin: EdgeInsets.only(bottom: bottomInset),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Drag handle
                        Center(
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1D5DB),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Header row: Title + Subtitle + Close X button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isEditing ? 'Edit Dish' : 'Add New Dish',
                                    style: const TextStyle(
                                      color: navy,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isEditing
                                        ? 'Update dish details and tier assignments'
                                        : 'Enter the dish variation and lockout family',
                                    style: const TextStyle(
                                      color: mutedText,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Material(
                              color: subtleBg,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => Navigator.of(ctx).pop(),
                                child: const SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: Icon(
                                    Icons.close_rounded,
                                    color: mutedText,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Dish Name
                        const Text(
                          'Dish Name *',
                          style: TextStyle(
                            color: navy,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameCtrl,
                          style: const TextStyle(color: navy, fontSize: 14.5),
                          decoration:
                              lightInputDecoration('e.g. Chicken Adobo'),
                        ),
                        const SizedBox(height: 16),

                        // Dish Family
                        const Text(
                          'Dish Family * (8-day lockout)',
                          style: TextStyle(
                            color: navy,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: familyCtrl,
                          style: const TextStyle(color: navy, fontSize: 14.5),
                          decoration: lightInputDecoration('e.g. Adobo, Stew'),
                        ),
                        const SizedBox(height: 18),

                        // Course Category pill toggle
                        const Text(
                          'Course Category',
                          style: TextStyle(
                            color: navy,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: subtleBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setModalState(() => category = 'Main'),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                    decoration: BoxDecoration(
                                      color: category == 'Main'
                                          ? navy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          category == 'Main'
                                              ? Icons.check_rounded
                                              : Icons.dinner_dining_rounded,
                                          size: 18,
                                          color: category == 'Main'
                                              ? Colors.white
                                              : navy,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Main Course',
                                          style: TextStyle(
                                            color: category == 'Main'
                                                ? Colors.white
                                                : navy,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setModalState(() => category = 'Side'),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                    decoration: BoxDecoration(
                                      color: category == 'Side'
                                          ? navy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          category == 'Side'
                                              ? Icons.check_rounded
                                              : Icons.rice_bowl_rounded,
                                          size: 18,
                                          color: category == 'Side'
                                              ? Colors.white
                                              : navy,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Side Dish',
                                          style: TextStyle(
                                            color: category == 'Side'
                                                ? Colors.white
                                                : navy,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Saucy dish navy card
                        if (category.toLowerCase() == 'main') ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: navy,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.soup_kitchen_rounded,
                                    color: navy,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Saucy dish',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Side is optional',
                                        style: TextStyle(
                                          color: Color(0xFF9EA4C4),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: isSaucy,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: periwinkle,
                                  inactiveThumbColor: Colors.white,
                                  inactiveTrackColor: const Color(0xFF32365A),
                                  onChanged: (val) {
                                    setModalState(() => isSaucy = val);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),

                        // Available Tiers
                        const Text(
                          'Available Tiers',
                          style: TextStyle(
                            color: navy,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: PlanTier.values.map((tier) {
                            final isSelected = selectedTiers.contains(tier);
                            return InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () {
                                setModalState(() {
                                  if (!isSelected) {
                                    selectedTiers.add(tier);
                                  } else if (selectedTiers.length > 1) {
                                    selectedTiers.remove(tier);
                                  }
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? periwinkleSoft
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color:
                                        isSelected ? periwinkle : fieldBorder,
                                    width: 1.2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isSelected) ...[
                                      const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: navy,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      tier.prettyName,
                                      style: const TextStyle(
                                        color: navy,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 18),

                        // Optional Protein & Cooking Style
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Protein',
                                    style: TextStyle(
                                      color: navy,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: proteinCtrl,
                                    style: const TextStyle(
                                        color: navy, fontSize: 14),
                                    decoration:
                                        lightInputDecoration('Optional'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Cooking Style',
                                    style: TextStyle(
                                      color: navy,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: styleCtrl,
                                    style: const TextStyle(
                                        color: navy, fontSize: 14),
                                    decoration:
                                        lightInputDecoration('Optional'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Actions
                        Row(
                          children: [
                            Expanded(
                              child: SmoothTapScale(
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF4B506B),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 15),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SmoothTapScale(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: navy,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 15),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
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
                                          category.toLowerCase() == 'main' &&
                                              isSaucy,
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
                                  child: Text(
                                    isEditing ? 'Save Changes' : 'Add Dish',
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
                      ],
                    ),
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
