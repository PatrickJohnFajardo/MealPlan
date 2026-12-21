import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/dish.dart';
import '../models/plan_tier.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/meal_loading_animation.dart';
import '../widgets/smooth_motion.dart';
import 'main_shell.dart';

class MenuManagementScreen extends ConsumerStatefulWidget {
  const MenuManagementScreen({super.key});

  @override
  ConsumerState<MenuManagementScreen> createState() =>
      _MenuManagementScreenState();
}

class _MenuManagementScreenState extends ConsumerState<MenuManagementScreen> {
  static const _bgNavy = Color(0xFF15172E);
  static const _borderIndigo = Color(0xFF4A5399);
  static const _indigo = Color(0xFF463FD6);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _subtleBg = Color(0xFFF3F4F8);
  static const _cardBorder = Color(0xFFEAEBF3);
  static const _mutedText = Color(0xFF7A7F9A);

  String _searchQuery = '';
  String _categoryFilter = 'All'; // 'All', 'Main', 'Side'
  PlanTier? _tierFilter;
  bool _isImporting = false;
  final Set<String> _collapsedFamilies = <String>{};

  @override
  Widget build(BuildContext context) {
    final dishesAsync = ref.watch(allDishesStreamProvider);

    ref.listen<int>(addDishTriggerProvider, (prev, next) {
      if (prev != next) _openAddFamilyDialog(context);
    });

    ref.listen<int>(navIndexProvider, (prev, next) {
      if (next == 1 && prev != 1) _syncFromSheets();
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildCourseSegmentedBar(),
                      const SizedBox(height: 12),
                      _buildTierPills(),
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
                                data: (dishes) => _buildCatalogBody(dishes),
                                loading: () => const Center(
                                  child: MealLoadingAnimation(
                                    message: 'LOADING CATALOG',
                                    width: 150,
                                    height: 95,
                                  ),
                                ),
                                error: (err, _) => Center(
                                  child: Text(
                                    'Error loading dishes: $err',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: _mutedText),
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
  // Curved Deep-Navy Header with Search Bar
  // ---------------------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        width: double.infinity,
        color: _bgNavy,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SmoothTapScale(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                ref.read(navIndexProvider.notifier).state = 0,
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _borderIndigo,
                                  width: 1.2,
                                ),
                              ),
                              child: const Icon(
                                Icons.arrow_back_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Menu Catalog',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Manage dishes, tiers, and availability.',
                                style: TextStyle(
                                  color: _periwinkleMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SmoothTapScale(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _periwinkle,
                              foregroundColor: _bgNavy,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _openAddFamilyDialog(context),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text(
                              'Add',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Search dish or family (e.g., Adobo, Sitaw)',
                        hintStyle: const TextStyle(
                          color: _periwinkleMuted,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: _periwinkleMuted,
                          size: 19,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  size: 18,
                                  color: _periwinkleMuted,
                                ),
                                onPressed: () =>
                                    setState(() => _searchQuery = ''),
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.04),
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: _borderIndigo, width: 1.1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: _periwinkle, width: 1.4),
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
  // Course Segmented Control & Tier Pills
  // ---------------------------------------------------------------------------

  Widget _buildCourseSegmentedBar() {
    Widget tab(String label, String value) {
      final selected = _categoryFilter == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _categoryFilter = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _bgNavy : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _bgNavy,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          tab('All Courses', 'All'),
          tab('Mains', 'Main'),
          tab('Sides', 'Side'),
        ],
      ),
    );
  }

  Widget _buildTierPills() {
    Widget pill(String label, PlanTier? tier) {
      final selected = _tierFilter == tier;
      return SmoothTapScale(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _tierFilter = tier),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? _indigo : _subtleBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _bgNavy,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          pill('All Tiers', null),
          const SizedBox(width: 8),
          for (final tier in PlanTier.values) ...[
            pill(tier.prettyName, tier),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Grouped Dish Family List
  // ---------------------------------------------------------------------------

  Widget _buildCatalogBody(List<Dish> allDishes) {
    final filtered = allDishes.where((dish) {
      if (_categoryFilter != 'All' &&
          dish.category.toLowerCase() != _categoryFilter.toLowerCase()) {
        return false;
      }
      if (_tierFilter != null && !dish.tiers.contains(_tierFilter)) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        if (!dish.name.toLowerCase().contains(q) &&
            !dish.family.toLowerCase().contains(q) &&
            !dish.protein.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    // Group by Dish Family
    final Map<String, List<Dish>> grouped = {};
    for (final dish in filtered) {
      final fam = dish.family.trim().isNotEmpty
          ? _titleCase(dish.family.trim())
          : _titleCase(dish.name.trim());
      grouped.putIfAbsent(fam, () => []).add(dish);
    }
    final familyKeys = grouped.keys.toList()..sort();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Showing ${filtered.length} ${filtered.length == 1 ? 'dish' : 'dishes'}',
              style: const TextStyle(
                color: _mutedText,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Text(
              'Availability',
              style: TextStyle(
                color: _bgNavy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 112),
                    child: Text(
                      'No matching dishes',
                      style: TextStyle(color: _mutedText, fontSize: 14),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 112),
                  itemCount: familyKeys.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final famName = familyKeys[index];
                    final dishes = grouped[famName]!;
                    if (dishes.length == 1) {
                      return _buildSingleDishCard(famName, dishes.first);
                    }
                    return _buildFamilyGroupCard(famName, dishes);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFamilyGroupCard(String familyName, List<Dish> dishes) {
    final isExpanded = !_collapsedFamilies.contains(familyName);
    final template = dishes.first;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _collapsedFamilies.add(familyName);
                } else {
                  _collapsedFamilies.remove(familyName);
                }
              });
            },
            child: Row(
              children: [
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  color: _bgNavy,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: _subtleBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_dishIcon(template), color: _bgNavy, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              familyName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _bgNavy,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _subtleBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${dishes.length}',
                              style: const TextStyle(
                                color: _mutedText,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Text(
                        'Dish Family',
                        style: TextStyle(color: _mutedText, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add subdish to $familyName',
                  icon: const Icon(Icons.add_rounded, color: _indigo, size: 20),
                  onPressed: () =>
                      _openAddSubdishDialog(context, familyName, template),
                ),
              ],
            ),
          ),
          if (isExpanded) ...[
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.only(left: 14),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: _cardBorder, width: 1.5),
                ),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < dishes.length; i++) ...[
                    _buildSubdishRow(dishes[i]),
                    if (i < dishes.length - 1) const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubdishRow(Dish dish) {
    final parts = <String>[
      if (!dish.isMain) 'Side',
      for (final t in dish.tiers) t.prettyName,
      if (dish.isMain && dish.isSaucy) 'Saucy',
      if (!dish.isActive) 'Unavailable',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleCase(dish.name),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: dish.isActive ? _bgNavy : _mutedText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  parts.join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _mutedText, fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit dish',
            icon: const Icon(Icons.edit_outlined, color: _indigo, size: 18),
            onPressed: () => _openEditDishDialog(context, dish),
          ),
          Switch(
            value: dish.isActive,
            activeTrackColor: _indigo,
            activeThumbColor: Colors.white,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFE5E7EB),
            onChanged: (val) async {
              await ref
                  .read(firestoreServiceProvider)
                  .toggleDishActive(dish.id, val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSingleDishCard(String familyName, Dish dish) {
    final parts = <String>[
      if (dish.family.isNotEmpty &&
          dish.family.toLowerCase() != dish.name.toLowerCase())
        _titleCase(dish.family),
      for (final t in dish.tiers) t.prettyName,
      if (dish.cookingStyle.isNotEmpty) _titleCase(dish.cookingStyle),
      if (dish.isMain && dish.isSaucy) 'Saucy',
      if (!dish.isActive) 'Unavailable',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: _subtleBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _dishIcon(dish),
              color: dish.isActive ? _bgNavy : _mutedText,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleCase(dish.name),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: dish.isActive ? _bgNavy : _mutedText,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  parts.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _mutedText, fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Add subdish',
            icon: Icon(
              Icons.add_rounded,
              color: dish.isActive ? _indigo : _mutedText,
              size: 19,
            ),
            onPressed: () => _openAddSubdishDialog(context, familyName, dish),
          ),
          IconButton(
            tooltip: 'Edit dish',
            icon: Icon(
              Icons.edit_outlined,
              color: dish.isActive ? _indigo : _mutedText,
              size: 18,
            ),
            onPressed: () => _openEditDishDialog(context, dish),
          ),
          Switch(
            value: dish.isActive,
            activeTrackColor: _indigo,
            activeThumbColor: Colors.white,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFE5E7EB),
            onChanged: (val) async {
              await ref
                  .read(firestoreServiceProvider)
                  .toggleDishActive(dish.id, val);
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Modal 1: Add Subdish (Screenshot 2)
  // ---------------------------------------------------------------------------

  Future<void> _openAddSubdishDialog(
    BuildContext context,
    String familyName,
    Dish template,
  ) async {
    final subdishCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            familyName,
                            style: const TextStyle(
                              color: _bgNavy,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Inherits category, tier, and 8-day lockout.',
                            style: TextStyle(color: _mutedText, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: _subtleBg,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(ctx).pop(),
                        child: const SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(Icons.close_rounded,
                              color: _mutedText, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Subdish Name *',
                  style: TextStyle(
                    color: _bgNavy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: subdishCtrl,
                  autofocus: true,
                  style: const TextStyle(color: _bgNavy, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'e.g., Pork $familyName with Egg',
                    hintStyle: const TextStyle(color: _mutedText, fontSize: 13.5),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _indigo, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: _subtleBg,
                          foregroundColor: _bgNavy,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _indigo,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          final name = subdishCtrl.text.trim();
                          if (name.isEmpty) return;
                          final newDish = Dish(
                            id: '',
                            name: name,
                            family: familyName,
                            category: template.category,
                            tiers: template.tiers,
                            isActive: true,
                            isSaucy: template.isSaucy,
                          );
                          await ref
                              .read(firestoreServiceProvider)
                              .addDish(newDish);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Add Subdish',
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
  }

  // ---------------------------------------------------------------------------
  // Modal 2: Add New Dish Family / Edit Dish (Screenshot 3)
  // ---------------------------------------------------------------------------

  Future<void> _openAddFamilyDialog(BuildContext context) =>
      _openEditDishDialog(context, null);

  Future<void> _openEditDishDialog(BuildContext context, Dish? dish) async {
    final isEditing = dish != null;
    final nameCtrl = TextEditingController(text: dish?.name ?? '');
    String category = dish?.category ?? 'Main';
    final Set<PlanTier> selectedTiers = dish != null
        ? dish.tiers.toSet()
        : {PlanTier.standard, PlanTier.premium};
    bool isSaucy = dish?.isSaucy ?? true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: Colors.white,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEditing ? 'Edit Dish' : 'Add New Dish Family',
                                style: const TextStyle(
                                  color: _bgNavy,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isEditing
                                    ? 'Update dish details & availability'
                                    : 'Create a dish family',
                                style: const TextStyle(
                                  color: _mutedText,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: _subtleBg,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(ctx).pop(),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(Icons.close_rounded,
                                  color: _mutedText, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isEditing ? 'Dish Name *' : 'Dish Family Name *',
                      style: const TextStyle(
                        color: _bgNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: _bgNavy, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Adobo',
                        hintStyle: const TextStyle(color: _mutedText),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: _indigo, width: 1.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Shares an 8-day lockout across all subdishes.',
                      style: TextStyle(color: _mutedText, fontSize: 11.5),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Course Category',
                      style: TextStyle(
                        color: _bgNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => category = 'Main'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color:
                                    category == 'Main' ? _indigo : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: category == 'Main'
                                      ? _indigo
                                      : _cardBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    category == 'Main'
                                        ? Icons.check_rounded
                                        : Icons.restaurant_rounded,
                                    size: 16,
                                    color: category == 'Main'
                                        ? Colors.white
                                        : _bgNavy,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Main Course',
                                    style: TextStyle(
                                      color: category == 'Main'
                                          ? Colors.white
                                          : _bgNavy,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => category = 'Side'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color:
                                    category == 'Side' ? _indigo : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: category == 'Side'
                                      ? _indigo
                                      : _cardBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    category == 'Side'
                                        ? Icons.check_rounded
                                        : Icons.rice_bowl_outlined,
                                    size: 16,
                                    color: category == 'Side'
                                        ? Colors.white
                                        : _bgNavy,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Side Dish',
                                    style: TextStyle(
                                      color: category == 'Side'
                                          ? Colors.white
                                          : _bgNavy,
                                      fontSize: 13,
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
                    const SizedBox(height: 16),
                    const Text(
                      'Available Tiers',
                      style: TextStyle(
                        color: _bgNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (int i = 0; i < PlanTier.values.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final tier = PlanTier.values[i];
                                final selected = selectedTiers.contains(tier);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () {
                                    setModalState(() {
                                      if (!selected) {
                                        selectedTiers.add(tier);
                                      } else if (selectedTiers.length > 1) {
                                        selectedTiers.remove(tier);
                                      }
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 10),
                                    decoration: BoxDecoration(
                                      color:
                                          selected ? _bgNavy : Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color:
                                            selected ? _bgNavy : _cardBorder,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (selected) ...[
                                          const Icon(Icons.check_rounded,
                                              size: 14, color: Colors.white),
                                          const SizedBox(width: 4),
                                        ],
                                        Flexible(
                                          child: Text(
                                            tier.prettyName,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: selected
                                                  ? Colors.white
                                                  : _bgNavy,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (category == 'Main') ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Cooking Style',
                        style: TextStyle(
                          color: _bgNavy,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<bool>(
                            value: isSaucy,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: _mutedText,
                              size: 20,
                            ),
                            dropdownColor: Colors.white,
                            style: const TextStyle(
                              color: _bgNavy,
                              fontSize: 13.5,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: true,
                                child: Text('Saucy (side dish optional)'),
                              ),
                              DropdownMenuItem(
                                value: false,
                                child: Text('Dry (side dish required)'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setModalState(() => isSaucy = v);
                            },
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (isEditing)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(firestoreServiceProvider)
                                  .deleteDish(dish.id);
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            },
                            child: const Text('Delete'),
                          ),
                        const Spacer(),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: _subtleBg,
                            foregroundColor: _bgNavy,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _indigo,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) return;
                            final newDish = Dish(
                              id: dish?.id ?? '',
                              name: name,
                              family: dish?.family.isNotEmpty == true
                                  ? dish!.family
                                  : name,
                              category: category,
                              tiers: selectedTiers.toList(),
                              protein: dish?.protein ?? '',
                              cookingStyle: dish?.cookingStyle ?? '',
                              isActive: dish?.isActive ?? true,
                              isSaucy: category == 'Main' && isSaucy,
                            );
                            final firestore =
                                ref.read(firestoreServiceProvider);
                            if (isEditing) {
                              await firestore.updateDish(newDish);
                            } else {
                              await firestore.addDish(newDish);
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          child: Text(
                            isEditing ? 'Save' : 'Add',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<void> _syncFromSheets() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      final sheetService = ref.read(sheetServiceProvider);
      final firestore = ref.read(firestoreServiceProvider);
      for (final tier in PlanTier.values) {
        final dishes = await sheetService.fetchMenuForTier(tier);
        if (dishes.isNotEmpty) {
          await firestore.importDishes(dishes, defaultTier: tier);
        }
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  IconData _dishIcon(Dish dish) {
    final text =
        '${dish.name} ${dish.family} ${dish.protein} ${dish.cookingStyle}'
            .toLowerCase();
    if (text.contains('fish') ||
        text.contains('bangus') ||
        text.contains('tilapia') ||
        text.contains('seafood')) {
      return LucideIcons.fish;
    }
    if (text.contains('chicken') || text.contains('manok')) {
      return LucideIcons.drumstick;
    }
    if (text.contains('beef') ||
        text.contains('pork') ||
        text.contains('baboy')) {
      return LucideIcons.beef;
    }
    if (text.contains('soup') ||
        text.contains('sinigang') ||
        text.contains('curry') ||
        text.contains('adobo')) {
      return LucideIcons.soup;
    }
    return dish.isMain ? LucideIcons.utensils : LucideIcons.salad;
  }

  static String _titleCase(String s) {
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
