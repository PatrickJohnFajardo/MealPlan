import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';

/// Handles all Firestore read/write operations for meal plans, lockout history, dishes, and chef accounts.
///
/// Collections:
/// - `winning_meals`: Daily winning combos and chef plans.
/// - `meal_plans`: Dedicated collection for meal plans.
/// - `dishes`: Master menu catalog.
/// - `chefs`: Chef accounts, phone numbers, and PINs.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  /// Returns today's date as a "yyyy-MM-dd" string.
  String get todayString => _dateFmt.format(DateTime.now());

  // ---------------------------------------------------------------------------
  // Chef Accounts & Authentication
  // ---------------------------------------------------------------------------

  /// Seeds default chef accounts (VIP Scale and Jen) to Firestore if not already present,
  /// and migrates legacy "CHEF 1" / "CHEF 2" names.
  Future<void> seedChefsIfNeeded() async {
    try {
      for (final chef in ChefAccount.defaultChefs) {
        final docRef = _db.collection('chefs').doc(chef.id);
        final snapshot = await docRef.get();
        if (!snapshot.exists) {
          await docRef.set(chef.toFirestore());
        } else {
          final existingName = (snapshot.data()?['name'] as String? ?? '').toUpperCase();
          if (existingName == 'CHEF 1' || existingName == 'CHEF 2') {
            await docRef.update({'name': chef.name});
          }
        }
      }
    } catch (_) {}
  }

  /// Finds a chef account by their mobile number.
  /// Normalizes input (e.g., handles +63, leading 0, or plain 10-digit).
  Future<ChefAccount?> getChefByPhone(String rawPhone) async {
    String normalized = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (normalized.startsWith('63')) {
      normalized = normalized.substring(2);
    }
    while (normalized.startsWith('0')) {
      normalized = normalized.substring(1);
    }

    try {
      // 1. Query Firestore chefs collection
      final querySnapshot = await _db
          .collection('chefs')
          .where('phone', whereIn: [
            normalized,
            '+63$normalized',
            '0$normalized',
          ])
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        return ChefAccount.fromFirestore(doc.data(), doc.id);
      }
    } catch (_) {}

    // 2. Fallback to default in-memory chefs (ensures instant offline/demo resilience)
    for (final chef in ChefAccount.defaultChefs) {
      if (chef.phone == normalized ||
          '+63${chef.phone}' == rawPhone ||
          chef.phone == rawPhone) {
        return chef;
      }
    }

    return null;
  }

  /// Finds a chef account by their unique ID.
  Future<ChefAccount?> getChefById(String chefId) async {
    try {
      final doc = await _db.collection('chefs').doc(chefId).get();
      if (doc.exists && doc.data() != null) {
        return ChefAccount.fromFirestore(doc.data()!, doc.id);
      }
    } catch (_) {}

    for (final chef in ChefAccount.defaultChefs) {
      if (chef.id == chefId) {
        return chef;
      }
    }

    return null;
  }

  /// Saves or updates a chef account in Firestore.
  Future<void> saveChef(ChefAccount chef) async {
    await _db
        .collection('chefs')
        .doc(chef.id)
        .set(chef.toFirestore(), SetOptions(merge: true));
  }

  /// Updates the refresh token for a chef in Firestore.
  Future<void> updateChefRefreshToken(String chefId, String refreshToken) async {
    try {
      await _db.collection('chefs').doc(chefId).set({
        'refreshToken': refreshToken,
        'lastLoginAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Updates the 4-digit PIN for a chef in Firestore.
  Future<void> updateChefPin(String chefId, String newPin) async {
    await _db.collection('chefs').doc(chefId).update({'pin': newPin});
  }

  // ---------------------------------------------------------------------------
  // Chef Meal Plans (Jen, Standard, Premium)
  // ---------------------------------------------------------------------------

  /// Saves or updates the locked-in meal plan for a specific date and tier.
  Future<void> saveMealPlan(MealPlan plan) async {
    final docId = '${plan.date}_${plan.tier.name}';
    final data = {
      'date': plan.date,
      'tier': plan.tier.name,
      'mainDish': plan.mainDish,
      'sideDish': plan.sideDish,
      'chefName': plan.chefName,
      'lockedAt': plan.lockedAt.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    // Primary: Save to winning_meals (matches deployed Firestore rules)
    await _db.collection('winning_meals').doc(docId).set(data);

    // Also attempt saving to meal_plans collection
    try {
      await _db.collection('meal_plans').doc(docId).set(plan.toFirestore());
    } catch (_) {}
  }

  /// Retrieves the meal plan for a specific date and tier, if one exists.
  Future<MealPlan?> getMealPlan({
    required String date,
    required PlanTier tier,
  }) async {
    final docId = '${date}_${tier.name}';

    try {
      final doc = await _db.collection('winning_meals').doc(docId).get();
      if (doc.exists && doc.data() != null) {
        return MealPlan.fromFirestore(doc.data()!);
      }
    } catch (_) {}

    try {
      final doc = await _db.collection('meal_plans').doc(docId).get();
      if (doc.exists && doc.data() != null) {
        return MealPlan.fromFirestore(doc.data()!);
      }
    } catch (_) {}

    return null;
  }

  /// Realtime stream of all meal plans locked in for a specific date.
  Stream<List<MealPlan>> streamAllMealPlansForDate(String date) {
    return _db
        .collection('winning_meals')
        .where('date', isEqualTo: date)
        .snapshots()
        .map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final tierStr = (data['tier'] as String? ?? '').toLowerCase();
        if (tierStr != 'jen' &&
            data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data));
        }
      }
      return plans;
    });
  }

  /// Realtime stream of recent locked meal plans across all dates, sorted newest first.
  Stream<List<MealPlan>> streamRecentMealPlans({int limit = 30}) {
    return _db
        .collection('winning_meals')
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data));
        }
      }
      plans.sort((a, b) => b.lockedAt.compareTo(a.lockedAt));
      return plans;
    });
  }

  /// Retrieves all meal plans locked in for a specific date.
  Future<List<MealPlan>> getAllMealPlansForDate(String date) async {
    final plans = <MealPlan>[];

    try {
      final snapshot = await _db
          .collection('winning_meals')
          .where('date', isEqualTo: date)
          .get();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final tierStr = (data['tier'] as String? ?? '').toLowerCase();
        if (tierStr != 'jen' &&
            data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data));
        }
      }
    } catch (_) {}

    if (plans.isEmpty) {
      try {
        final snapshot = await _db
            .collection('meal_plans')
            .where('date', isEqualTo: date)
            .get();

        for (final doc in snapshot.docs) {
          plans.add(MealPlan.fromFirestore(doc.data()));
        }
      } catch (_) {}
    }

    return plans;
  }

  /// Deletes a locked-in meal plan (for unlocking or re-planning).
  Future<void> deleteMealPlan({
    required String date,
    required PlanTier tier,
    String? docId,
  }) async {
    final targetId = (docId != null && docId.isNotEmpty)
        ? docId
        : '${date}_${tier.name}';
    try {
      await _db.collection('winning_meals').doc(targetId).delete();
    } catch (_) {}
    try {
      await _db.collection('meal_plans').doc(targetId).delete();
    } catch (_) {}
  }

  /// Realtime stream of meal plan history (newest first).
  Stream<List<MealPlan>> streamMealPlanHistory() {
    return _db.collection('winning_meals').snapshots().map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final tierStr = (data['tier'] as String? ?? '').toLowerCase();
        if (tierStr == 'jen') continue;
        if (data['mainDish'] != null && data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
        }
      }
      plans.sort((a, b) {
        final dateCmp = b.date.compareTo(a.date);
        if (dateCmp != 0) return dateCmp;
        return b.lockedAt.compareTo(a.lockedAt);
      });
      return plans;
    });
  }

  // ---------------------------------------------------------------------------
  // Lockout / History Tracking
  // ---------------------------------------------------------------------------

  /// Fetches the dish and family names that won in the last 8 calendar days.
  Future<List<String>> getRecentWinningDishNames({PlanTier? tier}) async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 8));
      final cutoffStr = _dateFmt.format(cutoff);

      Query<Map<String, dynamic>> query = _db
          .collection('winning_meals')
          .where('date', isGreaterThanOrEqualTo: cutoffStr);

      if (tier != null) {
        query = query.where('tier', isEqualTo: tier.name);
      }

      final snapshot = await query.get();

      final names = <String>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['mainDish'] != null) names.add(data['mainDish'] as String);
        if (data['sideDish'] != null) names.add(data['sideDish'] as String);
        if (data['mainFamily'] != null) names.add(data['mainFamily'] as String);
        if (data['sideFamily'] != null) names.add(data['sideFamily'] as String);
      }
      return names;
    } catch (_) {
      return [];
    }
  }

  /// Fetches the most recent winning variation for each dish family.
  Future<Map<String, String>> getMostRecentWinningVariationsByFamily() async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 60));
      final cutoffStr = _dateFmt.format(cutoff);

      final snapshot = await _db
          .collection('winning_meals')
          .where('date', isGreaterThanOrEqualTo: cutoffStr)
          .orderBy('date', descending: true)
          .get();

      final result = <String, String>{};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final mainDish = data['mainDish'] as String?;
        final mainFamily = (data['mainFamily'] as String?) ?? mainDish;
        if (mainDish != null && mainFamily != null) {
          final key = mainFamily.toLowerCase().trim();
          if (!result.containsKey(key)) {
            result[key] = mainDish;
          }
        }

        final sideDish = data['sideDish'] as String?;
        final sideFamily = (data['sideFamily'] as String?) ?? sideDish;
        if (sideDish != null && sideFamily != null) {
          final key = sideFamily.toLowerCase().trim();
          if (!result.containsKey(key)) {
            result[key] = sideDish;
          }
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  /// Saves the winning meal combo for today with family metadata.
  Future<void> saveWinningMeal({
    required String mainDish,
    required String sideDish,
    String? mainFamily,
    String? sideFamily,
  }) async {
    try {
      final date = todayString;
      await _db.collection('winning_meals').doc(date).set({
        'date': date,
        'mainDish': mainDish,
        'sideDish': sideDish,
        'mainFamily': mainFamily ?? mainDish,
        'sideFamily': sideFamily ?? sideDish,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Dishes Catalog CRUD & Management
  // ---------------------------------------------------------------------------

  /// Streams dishes with optional filtering by [tier] and [onlyActive].
  Stream<List<Dish>> streamDishes({
    PlanTier? tier,
    bool onlyActive = false,
  }) {
    return _db.collection('dishes').snapshots().map((snapshot) {
      var dishes = snapshot.docs.map((doc) {
        return Dish.fromFirestore(doc.data(), id: doc.id);
      }).toList();

      if (onlyActive) {
        dishes = dishes.where((d) => d.isActive).toList();
      }

      if (tier != null) {
        dishes = dishes.where((d) => d.tiers.contains(tier)).toList();
      }

      dishes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return dishes;
    });
  }

  /// One-time fetch of dishes with optional filtering.
  Future<List<Dish>> getDishes({
    PlanTier? tier,
    bool onlyActive = true,
  }) async {
    final snapshot = await _db.collection('dishes').get();
    var dishes = snapshot.docs.map((doc) {
      return Dish.fromFirestore(doc.data(), id: doc.id);
    }).toList();

    if (onlyActive) {
      dishes = dishes.where((d) => d.isActive).toList();
    }

    if (tier != null) {
      dishes = dishes.where((d) => d.tiers.contains(tier)).toList();
    }

    dishes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return dishes;
  }

  /// Adds a new dish to Firestore. Returns the generated document ID.
  Future<String> addDish(Dish dish) async {
    final docRef = _db.collection('dishes').doc();
    final toSave = dish.copyWith(id: docRef.id);
    await docRef.set(toSave.toFirestore());
    return docRef.id;
  }

  /// Updates an existing dish document.
  Future<void> updateDish(Dish dish) async {
    if (dish.id.isEmpty) {
      throw ArgumentError('Cannot update dish without a valid id');
    }
    await _db.collection('dishes').doc(dish.id).update(dish.toFirestore());
  }

  /// Toggles the active status of a dish.
  Future<void> toggleDishActive(String dishId, bool isActive) async {
    await _db.collection('dishes').doc(dishId).update({
      'isActive': isActive,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  /// Deletes a dish by ID.
  Future<void> deleteDish(String dishId) async {
    await _db.collection('dishes').doc(dishId).delete();
  }

  /// Batch imports a list of dishes (e.g. from Google Sheets).
  /// Merges by name (case-insensitive) so existing dishes aren't duplicated.
  /// Returns the number of imported/updated dishes.
  Future<int> importDishes(List<Dish> newDishes, {PlanTier? defaultTier}) async {
    if (newDishes.isEmpty) return 0;

    final existingSnapshot = await _db.collection('dishes').get();
    final existingMap = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final doc in existingSnapshot.docs) {
      final name = (doc.data()['name'] ?? '').toString().trim().toLowerCase();
      if (name.isNotEmpty) {
        existingMap[name] = doc;
      }
    }

    int count = 0;
    var batch = _db.batch();
    int opsInBatch = 0;

    for (final dish in newDishes) {
      final key = dish.name.trim().toLowerCase();
      if (key.isEmpty) continue;

      final existingDoc = existingMap[key];
      final targetTier = defaultTier ?? (dish.tiers.isNotEmpty ? dish.tiers.first : PlanTier.standard);

      if (existingDoc != null) {
        final existingTiersRaw = existingDoc.data()?['tiers'] as List<dynamic>? ?? [];
        final existingTiers = existingTiersRaw.map((e) => e.toString()).toSet();
        existingTiers.add(targetTier.name);

        batch.update(existingDoc.reference, {
          'tiers': existingTiers.toList(),
          'category': dish.category,
          'family': dish.family.isNotEmpty ? dish.family : (existingDoc.data()?['family'] ?? ''),
          'updatedAt': DateTime.now().toIso8601String(),
        });
      } else {
        final docRef = _db.collection('dishes').doc();
        final toSave = dish.copyWith(
          id: docRef.id,
          tiers: [targetTier],
        );
        batch.set(docRef, toSave.toFirestore());
      }

      count++;
      opsInBatch++;

      if (opsInBatch >= 400) {
        await batch.commit();
        batch = _db.batch();
        opsInBatch = 0;
      }
    }

    if (opsInBatch > 0) {
      await batch.commit();
    }

    return count;
  }
}
