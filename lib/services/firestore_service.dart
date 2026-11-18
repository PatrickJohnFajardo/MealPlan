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
  /// and migrates legacy "CHEF 1" / "CHEF 2" names without overwriting isActive/PIN changes.
  Future<void> seedChefsIfNeeded() async {
    try {
      for (final chef in ChefAccount.defaultChefs) {
        final docRef = _db.collection('chefs').doc(chef.id);
        final snapshot = await docRef.get();
        if (!snapshot.exists) {
          await docRef.set(chef.toFirestore());
        } else {
          final data = snapshot.data() ?? {};
          final existingName = (data['name'] as String? ?? '').toUpperCase();
          final updates = <String, dynamic>{};
          if (existingName == 'CHEF 1' || existingName == 'CHEF 2') {
            updates['name'] = chef.name;
          }
          if (chef.id == 'chef_1' && data['isAdmin'] == null) {
            updates['isAdmin'] = true;
          }
          if (updates.isNotEmpty) {
            await docRef.update(updates);
          }
        }
      }
    } catch (_) {}
  }

  /// Realtime stream of all chef accounts in Firestore.
  Stream<List<ChefAccount>> streamChefs() {
    return _db.collection('chefs').snapshots().map((snapshot) {
      final byId = <String, ChefAccount>{};
      for (final doc in snapshot.docs) {
        final chef = ChefAccount.fromFirestore(doc.data(), doc.id);
        byId[chef.id] = chef;
      }
      // Include default chefs only if their document hasn't been seeded yet
      for (final def in ChefAccount.defaultChefs) {
        byId.putIfAbsent(def.id, () => def);
      }
      final list = byId.values.toList();
      list.sort((a, b) {
        if (a.id == 'chef_1') return -1;
        if (b.id == 'chef_1') return 1;
        if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list;
    });
  }

  /// Fetches all chef accounts from Firestore (with unseeded default fallback).
  Future<List<ChefAccount>> getAllChefs() async {
    final byId = <String, ChefAccount>{};
    try {
      final snapshot = await _db.collection('chefs').get();
      for (final doc in snapshot.docs) {
        final chef = ChefAccount.fromFirestore(doc.data(), doc.id);
        byId[chef.id] = chef;
      }
    } catch (_) {}
    for (final def in ChefAccount.defaultChefs) {
      byId.putIfAbsent(def.id, () => def);
    }
    final list = byId.values.toList();
    list.sort((a, b) {
      if (a.id == 'chef_1') return -1;
      if (b.id == 'chef_1') return 1;
      if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// Finds a chef account by their mobile number.
  /// Normalizes input (e.g., handles +63, leading 0, or plain 10-digit).
  Future<ChefAccount?> getChefByPhone(String rawPhone) async {
    final normalized = ChefAccount.normalizePhone(rawPhone);
    if (normalized.isEmpty) return null;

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

      // Check if a default chef matches this phone; if their doc exists in
      // Firestore, always use the Firestore doc so deactivated status is respected.
      for (final def in ChefAccount.defaultChefs) {
        if (ChefAccount.normalizePhone(def.phone) == normalized) {
          final doc = await _db.collection('chefs').doc(def.id).get();
          if (doc.exists && doc.data() != null) {
            final fromDb = ChefAccount.fromFirestore(doc.data()!, doc.id);
            if (ChefAccount.normalizePhone(fromDb.phone) == normalized) {
              return fromDb;
            }
            return null;
          }
          return def;
        }
      }
      return null;
    } catch (_) {}

    // 2. Offline fallback to default in-memory chefs when Firestore is unreachable
    for (final chef in ChefAccount.defaultChefs) {
      if (ChefAccount.normalizePhone(chef.phone) == normalized) {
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
        final mainDish = (data['mainDish'] as String?)?.trim() ?? '';
        final sideDish = (data['sideDish'] as String?)?.trim() ?? '';
        final mainFamily = (data['mainFamily'] as String?)?.trim() ?? '';
        final sideFamily = (data['sideFamily'] as String?)?.trim() ?? '';
        if (mainDish.isNotEmpty) names.add(mainDish);
        if (sideDish.isNotEmpty) names.add(sideDish);
        if (mainFamily.isNotEmpty) names.add(mainFamily);
        if (sideFamily.isNotEmpty) names.add(sideFamily);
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
        final mainDish = (data['mainDish'] as String?)?.trim();
        final mainFamily = ((data['mainFamily'] as String?) ?? mainDish)?.trim();
        if (mainDish != null &&
            mainDish.isNotEmpty &&
            mainFamily != null &&
            mainFamily.isNotEmpty) {
          final key = mainFamily.toLowerCase();
          if (!result.containsKey(key)) {
            result[key] = mainDish;
          }
        }

        final sideDish = (data['sideDish'] as String?)?.trim();
        final sideFamily = ((data['sideFamily'] as String?) ?? sideDish)?.trim();
        if (sideDish != null &&
            sideDish.isNotEmpty &&
            sideFamily != null &&
            sideFamily.isNotEmpty) {
          final key = sideFamily.toLowerCase();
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

        // Preserve existing isSaucy (and isActive) when re-importing from Google Sheets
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
