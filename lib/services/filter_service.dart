import 'dart:math';
import '../models/dish.dart';

/// Pure Dart functions for filtering and randomizing dishes.
///
/// Features:
/// 1. 8-day family lockout: if any variation in a dish family won recently,
///    the entire family is locked out.
/// 2. Smart variation rotation: when a family becomes eligible, excludes
///    the variation that won most recently so dishes rotate across cycles.
class FilterService {
  final Random _random;

  FilterService({Random? random}) : _random = random ?? Random();

  /// Removes dishes whose names OR families appear in the [recentWinnerNames] list.
  ///
  /// This implements the 8-day family lockout: if any variation of "Adobo" won
  /// in the past 8 days, all Adobo variations are excluded from the eligible pool.
  List<Dish> filterEligible(
    List<Dish> allDishes,
    List<String> recentWinnerNames,
  ) {
    final excludedNamesOrFamilies = recentWinnerNames
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();

    // Identify all families associated with the recent winners
    final excludedFamilies = <String>{};
    for (final dish in allDishes) {
      final nameLower = dish.name.trim().toLowerCase();
      final familyLower = dish.family.trim().toLowerCase();
      if (excludedNamesOrFamilies.contains(nameLower) ||
          (familyLower.isNotEmpty &&
              excludedNamesOrFamilies.contains(familyLower))) {
        if (familyLower.isNotEmpty) {
          excludedFamilies.add(familyLower);
        }
      }
    }

    return allDishes.where((dish) {
      final nameLower = dish.name.trim().toLowerCase();
      final familyLower = dish.family.trim().toLowerCase();
      return !excludedNamesOrFamilies.contains(nameLower) &&
          !(familyLower.isNotEmpty && excludedFamilies.contains(familyLower));
    }).toList();
  }

  /// Returns the normalized (lowercase) dish names and dish families that are
  /// currently locked out under the 8-day family lockout rule.
  ///
  /// Shared between the Chef Spinner and the Public Poll / Request Food UI.
  Set<String> getLockedOutKeys(
    List<Dish> allDishes,
    List<String> recentWinnerNames,
  ) {
    final excluded = recentWinnerNames
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();

    for (final dish in allDishes) {
      final nameLower = dish.name.trim().toLowerCase();
      final familyLower = dish.family.trim().toLowerCase();
      if (excluded.contains(nameLower) ||
          (familyLower.isNotEmpty && excluded.contains(familyLower))) {
        excluded.add(nameLower);
        if (familyLower.isNotEmpty) {
          excluded.add(familyLower);
        }
      }
    }
    return excluded;
  }

  /// True if [dish] (or its family) is currently in the 8-day lockout window.
  bool isDishLockedOut(Dish dish, Set<String> lockedOutKeys) {
    if (lockedOutKeys.isEmpty) return false;
    final nameLower = dish.name.trim().toLowerCase();
    final familyLower = dish.family.trim().toLowerCase();
    return lockedOutKeys.contains(nameLower) ||
        (familyLower.isNotEmpty && lockedOutKeys.contains(familyLower));
  }

  /// Returns a random dish from the [eligible] list for the given [category].
  ///
  /// [category] should be "Main" or "Side" (case-insensitive).
  /// [excludeNames] optionally excludes specific dish names (for session rerolls).
  /// [lastWinningVariationByFamily] maps family (lowercase) -> the variation name that won most recently.
  /// If a family has multiple variations, the most recent winning variation is excluded so it
  /// does not repeat back-to-back across cycles.
  Dish? getRandomDish(
    List<Dish> eligible,
    String category, {
    Set<String>? excludeNames,
    Map<String, String>? lastWinningVariationByFamily,
  }) {
    var pool = eligible
        .where((d) => d.category.toLowerCase() == category.toLowerCase())
        .toList();

    if (excludeNames != null && excludeNames.isNotEmpty) {
      final lowerExcludes =
          excludeNames.map((e) => e.trim().toLowerCase()).toSet();
      pool = pool
          .where((d) => !lowerExcludes.contains(d.name.trim().toLowerCase()))
          .toList();
    }

    if (pool.isEmpty) return null;

    // Apply smart variation rotation:
    // If a family has multiple variations, exclude the variation that won most recently.
    if (lastWinningVariationByFamily != null &&
        lastWinningVariationByFamily.isNotEmpty) {
      // Count total variations per family in the eligible pool
      final familyVariationCounts = <String, int>{};
      for (final d in eligible.where((d) => d.category.toLowerCase() == category.toLowerCase())) {
        final fKey = d.family.trim().toLowerCase();
        familyVariationCounts[fKey] = (familyVariationCounts[fKey] ?? 0) + 1;
      }

      final rotatedPool = pool.where((dish) {
        final fKey = dish.family.trim().toLowerCase();
        final count = familyVariationCounts[fKey] ?? 1;
        // If family only has 1 variation, keep it
        if (count <= 1) return true;

        final lastWinner =
            lastWinningVariationByFamily[fKey]?.trim().toLowerCase();
        if (lastWinner == null) return true;

        // Exclude the most recent winning variation
        return dish.name.trim().toLowerCase() != lastWinner;
      }).toList();

      if (rotatedPool.isNotEmpty) {
        pool = rotatedPool;
      }
    }

    pool.shuffle(_random);
    return pool.first;
  }

  /// Returns all eligible dishes for the given [category].
  List<Dish> getEligibleByCategory(List<Dish> eligible, String category) {
    return eligible
        .where((d) => d.category.toLowerCase() == category.toLowerCase())
        .toList();
  }
}