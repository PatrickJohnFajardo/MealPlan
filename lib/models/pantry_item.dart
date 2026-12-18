import 'package:cloud_firestore/cloud_firestore.dart';
import 'dish.dart';

/// Inventory categories supported across CHOMP Kitchen and User pantry views.
enum PantryCategory {
  vegetables,
  fruits,
  meatSeafood,
  dairyEggs,
  condimentsDry,
  frozenReady,
  other;

  String get firestoreValue {
    switch (this) {
      case PantryCategory.vegetables:
        return 'vegetables';
      case PantryCategory.fruits:
        return 'fruits';
      case PantryCategory.meatSeafood:
        return 'meat_seafood';
      case PantryCategory.dairyEggs:
        return 'dairy_eggs';
      case PantryCategory.condimentsDry:
        return 'condiments_dry';
      case PantryCategory.frozenReady:
        return 'frozen_ready';
      case PantryCategory.other:
        return 'other';
    }
  }

  String get displayName {
    switch (this) {
      case PantryCategory.vegetables:
        return 'Vegetables';
      case PantryCategory.fruits:
        return 'Fruits';
      case PantryCategory.meatSeafood:
        return 'Meat & Seafood';
      case PantryCategory.dairyEggs:
        return 'Dairy & Eggs';
      case PantryCategory.condimentsDry:
        return 'Condiments & Dry Goods';
      case PantryCategory.frozenReady:
        return 'Frozen & Ready-to-Cook';
      case PantryCategory.other:
        return 'Other';
    }
  }

  static PantryCategory fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'vegetables':
        return PantryCategory.vegetables;
      case 'fruits':
        return PantryCategory.fruits;
      case 'meat_seafood':
      case 'meat & seafood':
        return PantryCategory.meatSeafood;
      case 'dairy_eggs':
      case 'dairy & eggs':
        return PantryCategory.dairyEggs;
      case 'condiments_dry':
      case 'condiments & dry goods':
        return PantryCategory.condimentsDry;
      case 'frozen_ready':
      case 'frozen & ready-to-cook':
        return PantryCategory.frozenReady;
      default:
        return PantryCategory.other;
    }
  }
}

/// Stock status for a [PantryItem].
enum StockStatus {
  inStock,
  lowStock,
  outOfStock;

  String get firestoreValue {
    switch (this) {
      case StockStatus.inStock:
        return 'in_stock';
      case StockStatus.lowStock:
        return 'low_stock';
      case StockStatus.outOfStock:
        return 'out_of_stock';
    }
  }

  String get displayName {
    switch (this) {
      case StockStatus.inStock:
        return 'In Stock';
      case StockStatus.lowStock:
        return 'Low Stock';
      case StockStatus.outOfStock:
        return 'Out of Stock';
    }
  }

  bool get isAvailable =>
      this == StockStatus.inStock || this == StockStatus.lowStock;

  bool get needsRestock =>
      this == StockStatus.lowStock || this == StockStatus.outOfStock;

  static StockStatus fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'low_stock':
      case 'low':
        return StockStatus.lowStock;
      case 'out_of_stock':
      case 'out':
        return StockStatus.outOfStock;
      case 'in_stock':
      case 'in':
      default:
        return StockStatus.inStock;
    }
  }
}

/// A single kitchen stock/ingredient stored in `pantry_items/{itemId}`.
class PantryItem {
  final String id;
  final String name;
  final String normalizedName;
  final PantryCategory category;
  final StockStatus status;
  final double? quantity;
  final String unit;
  final DateTime? expiresAt;
  final String householdId;
  final String updatedBy;
  final DateTime updatedAt;

  PantryItem({
    required this.id,
    required this.name,
    String? normalizedName,
    this.category = PantryCategory.other,
    this.status = StockStatus.inStock,
    this.quantity,
    this.unit = '',
    this.expiresAt,
    this.householdId = 'dish_family',
    this.updatedBy = 'Chef',
    DateTime? updatedAt,
  })  : normalizedName = normalizedName ?? normalizeName(name),
        updatedAt = updatedAt ?? DateTime.now();

  static String normalizeName(String raw) {
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  /// Canonical singular/plural-tolerant key used by [SmartDishMatch] so
  /// e.g. `"Eggs"` matches `"Egg"`, `"Tomatoes"` matches `"Tomato"`, and
  /// `"Berries"` matches `"Berry"` without breaking words like `"lemongrass"`.
  static String canonicalIngredientKey(String raw) {
    final norm = normalizeName(raw);
    if (norm.length <= 3) return norm;
    if (norm.endsWith('ies') && norm.length > 4) {
      return '${norm.substring(0, norm.length - 3)}y';
    }
    if (norm.endsWith('oes') && norm.length > 4) {
      return norm.substring(0, norm.length - 2);
    }
    if (norm.endsWith('s') &&
        !norm.endsWith('ss') &&
        !norm.endsWith('us') &&
        !norm.endsWith('is')) {
      return norm.substring(0, norm.length - 1);
    }
    return norm;
  }

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && expiresAt!.isBefore(DateTime(now.year, now.month, now.day));

  bool isExpiringSoonAt(DateTime now, {int days = 2}) {
    if (expiresAt == null || !status.isAvailable) return false;
    final today = DateTime(now.year, now.month, now.day);
    final diff = expiresAt!.difference(today).inDays;
    return diff >= 0 && diff <= days;
  }

  String get quantityLabel {
    if (quantity == null) return '';
    final q = quantity! % 1 == 0
        ? quantity!.toInt().toString()
        : quantity!.toStringAsFixed(1);
    return unit.trim().isEmpty ? q : '$q ${unit.trim()}';
  }

  PantryItem copyWith({
    String? id,
    String? name,
    PantryCategory? category,
    StockStatus? status,
    double? quantity,
    bool clearQuantity = false,
    String? unit,
    DateTime? expiresAt,
    bool clearExpiry = false,
    String? householdId,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    final resolvedName = name ?? this.name;
    return PantryItem(
      id: id ?? this.id,
      name: resolvedName,
      normalizedName: normalizeName(resolvedName),
      category: category ?? this.category,
      status: status ?? this.status,
      quantity: clearQuantity ? null : (quantity ?? this.quantity),
      unit: unit ?? this.unit,
      expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
      householdId: householdId ?? this.householdId,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name.trim(),
      'normalizedName': normalizedName,
      'category': category.firestoreValue,
      'status': status.firestoreValue,
      if (quantity != null) 'quantity': quantity,
      'unit': unit.trim(),
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
      'householdId': householdId,
      'updatedBy': updatedBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory PantryItem.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime? parseOptDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw);
      return null;
    }

    final name = (data['name'] as String?) ?? '';
    return PantryItem(
      id: (id != null && id.isNotEmpty) ? id : (data['id'] as String?) ?? '',
      name: name,
      normalizedName:
          (data['normalizedName'] as String?) ?? normalizeName(name),
      category: PantryCategory.fromString(data['category'] as String?),
      status: StockStatus.fromString(data['status'] as String?),
      quantity: (data['quantity'] as num?)?.toDouble(),
      unit: (data['unit'] as String?) ?? '',
      expiresAt: parseOptDate(data['expiresAt']),
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      updatedBy: (data['updatedBy'] as String?) ?? 'Chef',
      updatedAt: parseOptDate(data['updatedAt']) ?? DateTime.now(),
    );
  }
}

/// Manual or pantry-linked restock item in `shopping_list/{itemId}`.
class ShoppingListItem {
  final String id;
  final String? pantryItemId;
  final String name;
  final PantryCategory category;
  final String quantityNeeded;
  final bool isPurchased;
  final String addedBy;
  final DateTime updatedAt;

  ShoppingListItem({
    required this.id,
    this.pantryItemId,
    required this.name,
    this.category = PantryCategory.other,
    this.quantityNeeded = '',
    this.isPurchased = false,
    this.addedBy = 'Chef',
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      if (pantryItemId != null) 'pantryItemId': pantryItemId,
      'name': name.trim(),
      'category': category.firestoreValue,
      'quantityNeeded': quantityNeeded.trim(),
      'isPurchased': isPurchased,
      'addedBy': addedBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ShoppingListItem.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
  }) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    return ShoppingListItem(
      id: (id != null && id.isNotEmpty) ? id : (data['id'] as String?) ?? '',
      pantryItemId: data['pantryItemId'] as String?,
      name: (data['name'] as String?) ?? '',
      category: PantryCategory.fromString(data['category'] as String?),
      quantityNeeded: (data['quantityNeeded'] as String?) ?? '',
      isPurchased: data['isPurchased'] as bool? ?? false,
      addedBy: (data['addedBy'] as String?) ?? 'Chef',
      updatedAt: parseDate(data['updatedAt']),
    );
  }
}

/// Result of matching a [Dish] against the current [PantryItem] inventory.
///
/// Powers both **Auto-Disable Dishes** and the **"What Can I Cook Right Now?"**
/// smart chef recommender.
class SmartDishMatch {
  final Dish dish;
  final List<String> availableIngredients;
  final List<String> missingIngredients;
  final List<String> expiringSoonIngredients;

  const SmartDishMatch({
    required this.dish,
    required this.availableIngredients,
    required this.missingIngredients,
    required this.expiringSoonIngredients,
  });

  bool get hasIngredientRecipe => dish.requiredIngredients.isNotEmpty;

  /// True if the dish has no missing required ingredients (or no recipe constraints set).
  bool get isCookableNow => missingIngredients.isEmpty;

  /// True if a dish with a recipe is missing 1–2 ingredients ("Almost Ready").
  bool get isAlmostReady =>
      hasIngredientRecipe &&
      missingIngredients.isNotEmpty &&
      missingIngredients.length <= 2;

  bool get usesExpiringSoon => expiringSoonIngredients.isNotEmpty;

  double get matchRatio {
    final total = dish.requiredIngredients.length;
    if (total == 0) return 1.0;
    return (availableIngredients.length / total).clamp(0.0, 1.0);
  }

  /// Evaluates a single [dish] against [pantryItems].
  static SmartDishMatch evaluate(
    Dish dish,
    Iterable<PantryItem> pantryItems, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final byCanonical = <String, PantryItem>{};
    for (final item in pantryItems) {
      byCanonical[PantryItem.canonicalIngredientKey(item.name)] = item;
    }

    final available = <String>[];
    final missing = <String>[];
    final expiring = <String>[];

    for (final rawReq in dish.requiredIngredients) {
      final key = PantryItem.canonicalIngredientKey(rawReq);
      if (key.isEmpty) continue;
      final item = byCanonical[key];
      if (item != null && item.status.isAvailable && !item.isExpiredAt(clock)) {
        available.add(item.name);
        if (item.isExpiringSoonAt(clock)) {
          expiring.add(item.name);
        }
      } else {
        missing.add(rawReq.trim());
      }
    }

    return SmartDishMatch(
      dish: dish,
      availableIngredients: available,
      missingIngredients: missing,
      expiringSoonIngredients: expiring,
    );
  }

  /// Ranks all active dishes by:
  /// 1. Cookable now (100% match) first
  /// 2. Dishes using expiring-soon ingredients boosted to top
  /// 3. Highest match ratio / fewest missing ingredients
  static List<SmartDishMatch> rankDishes(
    Iterable<Dish> dishes,
    Iterable<PantryItem> pantryItems, {
    DateTime? now,
  }) {
    final matches = dishes
        .where((d) => d.isActive)
        .map((d) => evaluate(d, pantryItems, now: now))
        .toList();

    matches.sort((a, b) {
      if (a.isCookableNow != b.isCookableNow) {
        return a.isCookableNow ? -1 : 1;
      }
      if (a.usesExpiringSoon != b.usesExpiringSoon) {
        return a.usesExpiringSoon ? -1 : 1;
      }
      final ratioCmp = b.matchRatio.compareTo(a.matchRatio);
      if (ratioCmp != 0) return ratioCmp;
      final missingCmp =
          a.missingIngredients.length.compareTo(b.missingIngredients.length);
      if (missingCmp != 0) return missingCmp;
      return a.dish.name.compareTo(b.dish.name);
    });

    return matches;
  }
}
