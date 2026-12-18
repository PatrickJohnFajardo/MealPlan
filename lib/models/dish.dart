import 'plan_tier.dart';

/// Data model representing a single dish from the master menu catalog.
///
/// Can be loaded from Firestore (`dishes` collection) or parsed from legacy
/// Google Sheets CSV exports.
class Dish {
  /// Firestore document ID or unique identifier.
  final String id;

  /// The specific variation name shown to users (e.g. "Adobo Baboy").
  final String name;

  /// The dish group/family name used for 8-day lockout (e.g. "Adobo").
  final String family;

  /// Either "Main" or "Side".
  final String category;

  final String protein;
  final String cookingStyle;

  /// The tiers this dish is available in.
  final List<PlanTier> tiers;

  /// Whether the dish is currently active/available in the menu.
  final bool isActive;

  /// Whether this main dish is saucy (making the side dish optional).
  final bool isSaucy;

  /// Normalized ingredient names (or pantry item names) required to cook this dish.
  /// If any required ingredient is `out_of_stock` in the pantry, the dish auto-disables.
  final List<String> requiredIngredients;

  /// Optional garnishes/ingredients that don't block cooking.
  final List<String> optionalIngredients;

  const Dish({
    this.id = '',
    required this.name,
    required this.family,
    required this.category,
    this.protein = '',
    this.cookingStyle = '',
    this.tiers = const [PlanTier.standard],
    this.isActive = true,
    this.isSaucy = false,
    this.requiredIngredients = const [],
    this.optionalIngredients = const [],
  });

  bool get isMain => category.toLowerCase() == 'main';
  bool get isSide => category.toLowerCase() == 'side';

  /// Creates a copy of this dish with the given fields replaced.
  Dish copyWith({
    String? id,
    String? name,
    String? family,
    String? category,
    String? protein,
    String? cookingStyle,
    List<PlanTier>? tiers,
    bool? isActive,
    bool? isSaucy,
    List<String>? requiredIngredients,
    List<String>? optionalIngredients,
  }) {
    return Dish(
      id: id ?? this.id,
      name: name ?? this.name,
      family: family ?? this.family,
      category: category ?? this.category,
      protein: protein ?? this.protein,
      cookingStyle: cookingStyle ?? this.cookingStyle,
      tiers: tiers ?? this.tiers,
      isActive: isActive ?? this.isActive,
      isSaucy: isSaucy ?? this.isSaucy,
      requiredIngredients: requiredIngredients ?? this.requiredIngredients,
      optionalIngredients: optionalIngredients ?? this.optionalIngredients,
    );
  }

  /// Converts this dish into a Firestore-compatible map.
  Map<String, dynamic> toFirestore() {
    return {
      'name': name.trim(),
      'family': family.trim(),
      'category': category.trim(),
      'protein': protein.trim(),
      'cookingStyle': cookingStyle.trim(),
      'tiers': tiers.map((t) => t.name).toList(),
      'isActive': isActive,
      'isSaucy': isSaucy,
      'requiredIngredients': requiredIngredients,
      'optionalIngredients': optionalIngredients,
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  /// Creates a [Dish] instance from Firestore document data.
  factory Dish.fromFirestore(Map<String, dynamic> data, {String id = ''}) {
    final rawTiers = data['tiers'];
    final List<PlanTier> parsedTiers = [];

    if (rawTiers is List) {
      for (final t in rawTiers) {
        final str = t.toString();
        if (str.toLowerCase() == 'jen') continue;
        final tier = PlanTier.fromString(str);
        if (!parsedTiers.contains(tier)) {
          parsedTiers.add(tier);
        }
      }
    }

    return Dish(
      id: id,
      name: data['name'] as String? ?? '',
      family: data['family'] as String? ?? '',
      category: data['category'] as String? ?? 'Main',
      protein: data['protein'] as String? ?? '',
      cookingStyle: data['cookingStyle'] as String? ?? '',
      tiers: parsedTiers.isEmpty ? const [PlanTier.standard] : parsedTiers,
      isActive: data['isActive'] as bool? ?? true,
      isSaucy: data['isSaucy'] as bool? ?? false,
      requiredIngredients: (data['requiredIngredients'] as List?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      optionalIngredients: (data['optionalIngredients'] as List?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
    );
  }

  /// Parses rows where Column 0 is the Family Name, and Columns 1..N are variations.
  ///
  /// Handles both multi-column cells and single-cell comma-separated pastes.
  /// Example: `['Adobo', 'Adobo Baboy', 'Adobo Manok']` or `['Adobo,Adobo Baboy,Adobo Manok']`
  static List<Dish> fromHorizontalGridRows(
    List<List<dynamic>> rows, {
    required String category,
    PlanTier tier = PlanTier.standard,
  }) {
    if (rows.isEmpty) return [];

    final dishes = <Dish>[];
    // Skip the header row if there are multiple rows
    final dataRows = rows.length > 1 ? rows.skip(1) : rows;

    for (final rawRow in dataRows) {
      if (rawRow.isEmpty) continue;

      // Normalize row: if user pasted all CSV values into Column A as a single text cell,
      // split it by commas automatically.
      final row = <dynamic>[];
      if (rawRow.length == 1 && rawRow[0].toString().contains(',')) {
        row.addAll(rawRow[0].toString().split(','));
      } else {
        row.addAll(rawRow);
      }

      final family = row[0].toString().trim();
      if (family.isEmpty) continue;

      final variations = <String>[];
      for (int i = 1; i < row.length; i++) {
        final val = row[i].toString().trim();
        if (val.isNotEmpty) {
          variations.add(val);
        }
      }

      if (variations.isEmpty) {
        // If no variations specified, use family name as the dish name
        dishes.add(Dish(
          name: family,
          family: family,
          category: category,
          tiers: [tier],
        ));
      } else {
        for (final variation in variations) {
          dishes.add(Dish(
            name: variation,
            family: family,
            category: category,
            tiers: [tier],
          ));
        }
      }
    }
    return dishes;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Dish &&
          runtimeType == other.runtimeType &&
          name.toLowerCase() == other.name.toLowerCase() &&
          category.toLowerCase() == other.category.toLowerCase();

  @override
  int get hashCode => name.toLowerCase().hashCode ^ category.toLowerCase().hashCode;

  @override
  String toString() => 'Dish(id: $id, name: $name, family: $family, category: $category, active: $isActive)';
}