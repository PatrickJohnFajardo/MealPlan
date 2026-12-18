import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/household_member.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';

/// Result of a transactional meal-plan lock attempt.
class MealPlanLockResult {
  final MealPlan plan;
  final bool lockedByOther;

  const MealPlanLockResult({
    required this.plan,
    required this.lockedByOther,
  });
}

/// Handles all Firestore read/write operations for meal plans, lockout history,
/// dishes, voting sessions, and chef accounts.
///
/// Collections:
/// - `winning_meals`: Canonical daily winning combos and locked-in chef plans.
/// - `voting_sessions`: Chef-selected 2-dish shortlists (1 Dry, 1 With Soup) for tomorrow.
/// - `voting_sessions/{date}/votes`: User votes (1 doc per user UID).
/// - `dishes`: Master menu catalog.
/// - `chefs`: Chef accounts and profiles.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  /// Returns today's date as a "yyyy-MM-dd" string.
  String get todayString => _dateFmt.format(DateTime.now());

  /// Returns tomorrow's date as a "yyyy-MM-dd" string.
  String get tomorrowString =>
      _dateFmt.format(DateTime.now().add(const Duration(days: 1)));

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
  // Chef Meal Plans (FastFood, Standard, Premium) — Canonical: `winning_meals`
  // ---------------------------------------------------------------------------

  /// Atomically locks in [plan] if no plan exists yet for `{date}_{tier}`.
  ///
  /// If another device already locked in a plan for the same date & tier,
  /// returns that existing plan with `lockedByOther: true` without overwriting.
  Future<MealPlanLockResult> lockMealPlanTransaction(MealPlan plan) async {
    final docId = '${plan.date}_${plan.tier.name}';
    final docRef = _db.collection('winning_meals').doc(docId);

    return _db.runTransaction<MealPlanLockResult>((tx) async {
      final snapshot = await tx.get(docRef);
      if (snapshot.exists && snapshot.data() != null) {
        return MealPlanLockResult(
          plan: MealPlan.fromFirestore(snapshot.data()!, id: snapshot.id),
          lockedByOther: true,
        );
      }

      tx.set(docRef, {
        'date': plan.date,
        'tier': plan.tier.name,
        'mainDish': plan.mainDish,
        'sideDish': plan.sideDish,
        'chefName': plan.chefName,
        'lockedAt': plan.lockedAt.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return MealPlanLockResult(
        plan: plan,
        lockedByOther: false,
      );
    });
  }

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

    await _db.collection('winning_meals').doc(docId).set(data);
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
        return MealPlan.fromFirestore(doc.data()!, id: doc.id);
      }
    } catch (e) {
      debugPrint('FirestoreService.getMealPlan failed ($docId): $e');
    }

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
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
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
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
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
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
        }
      }
    } catch (e) {
      debugPrint('FirestoreService.getAllMealPlansForDate failed ($date): $e');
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
    await _db.collection('winning_meals').doc(targetId).delete();
  }

  /// Realtime stream of meal plan history (newest first).
  Stream<List<MealPlan>> streamMealPlanHistory() {
    return _db.collection('winning_meals').snapshots().map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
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
  // Tomorrow's 2-Dish Shortlist Voting (1 Dry + 1 With Soup)
  // ---------------------------------------------------------------------------

  /// Publishes (or updates) a Chef-selected 2-dish shortlist for [date]
  /// (defaults to tomorrow).
  Future<VotingSession> publishTomorrowShortlist({
    required Dish dryDish,
    required Dish soupDish,
    required String chefName,
    String? date,
  }) async {
    final targetDate = (date != null && date.isNotEmpty) ? date : tomorrowString;
    final session = VotingSession(
      date: targetDate,
      dryDish: ShortlistDish.fromDish(dryDish),
      soupDish: ShortlistDish.fromDish(soupDish),
      status: 'open',
      createdBy: chefName,
      createdAt: DateTime.now(),
    );

    await _db
        .collection('voting_sessions')
        .doc(targetDate)
        .set(session.toFirestore());

    return session;
  }

  /// Streams the voting session for [date] (e.g. tomorrow).
  Stream<VotingSession?> streamVotingSession(String date) {
    return _db.collection('voting_sessions').doc(date).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return VotingSession.fromFirestore(doc.data()!, id: doc.id);
    });
  }

  /// Streams all user votes for a given voting session [date].
  Stream<List<UserVote>> streamVotesForSession(String date) {
    return _db
        .collection('voting_sessions')
        .doc(date)
        .collection('votes')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserVote.fromFirestore(doc.data(), id: doc.id))
          .toList();
    });
  }

  /// Casts or updates a user's vote for [date].
  ///
  /// Uses `vote.userId` as the document ID to enforce 1 vote per user per day.
  Future<void> castVote({
    required String date,
    required UserVote vote,
  }) async {
    if (vote.userId.isEmpty) {
      throw ArgumentError('UserVote.userId cannot be empty');
    }
    await _db
        .collection('voting_sessions')
        .doc(date)
        .collection('votes')
        .doc(vote.userId)
        .set(vote.toFirestore());
  }

  /// Closes the voting session for [date], tallies the votes, and atomically
  /// locks in the winning dish into `winning_meals/{date}_{tier}`.
  Future<MealPlan> closeVotingAndLockWinner({
    required String date,
    PlanTier tier = PlanTier.standard,
    String? lockedByChefName,
  }) async {
    final sessionRef = _db.collection('voting_sessions').doc(date);
    final votesSnap = await sessionRef.collection('votes').get();

    int dryVotes = 0;
    int soupVotes = 0;
    for (final doc in votesSnap.docs) {
      final type = (doc.data()['selectedDishType'] as String? ?? '').toLowerCase();
      if (type == 'soup') {
        soupVotes++;
      } else {
        dryVotes++;
      }
    }

    return _db.runTransaction<MealPlan>((tx) async {
      final sessionDoc = await tx.get(sessionRef);
      if (!sessionDoc.exists || sessionDoc.data() == null) {
        throw StateError('No voting session found for $date');
      }

      final session =
          VotingSession.fromFirestore(sessionDoc.data()!, id: sessionDoc.id);
      final soupWins = soupVotes > dryVotes;
      final winningDish = soupWins ? session.soupDish : session.dryDish;
      final winningType = soupWins ? 'soup' : 'dry';
      final now = DateTime.now();

      final plan = MealPlan(
        date: date,
        tier: tier,
        mainDish: winningDish.name,
        sideDish: '',
        chefName: lockedByChefName ?? session.createdBy,
        lockedAt: now,
      );

      final winRef = _db.collection('winning_meals').doc('${date}_${tier.name}');
      tx.set(winRef, {
        'date': plan.date,
        'tier': plan.tier.name,
        'mainDish': plan.mainDish,
        'sideDish': plan.sideDish,
        'mainFamily': winningDish.family.isNotEmpty
            ? winningDish.family
            : winningDish.name,
        'chefName': plan.chefName,
        'lockedAt': plan.lockedAt.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(sessionRef, {
        'status': 'closed',
        'closedAt': Timestamp.fromDate(now),
        'winningDishType': winningType,
        'winningDishName': winningDish.name,
      });

      return plan;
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

  // ---------------------------------------------------------------------------
  // Chomp User Sync: Household Members, Cooking Status, Kitchen Updates & Voting
  // ---------------------------------------------------------------------------

  /// Streams all household members (allergens & eatingLunch/eatingDinner headcount).
  Stream<List<HouseholdMember>> streamHouseholdMembers() {
    return _db.collection('household_members').snapshots().map((snap) {
      return snap.docs
          .map((doc) => HouseholdMember.fromFirestore(doc.data(), uid: doc.id))
          .toList();
    });
  }

  /// Writes a notification to `kitchen_updates` for Chomp User's bell & sheet.
  Future<void> addKitchenUpdate({
    required String title,
    required String body,
    required String type, // 'cooking' | 'locked' | 'chef_clock_in' | 'unlocked'
  }) async {
    try {
      await _db.collection('kitchen_updates').add({
        'title': title,
        'body': body,
        'type': type,
        'createdAt': DateTime.now().toIso8601String(),
        'readBy': <String>[],
      });
    } catch (_) {}
  }

  /// Updates `cookingStatus` ("cooking" | "ready") and `mealSlot` ("lunch" | "dinner")
  /// on today's `winning_meals` docs and posts a `kitchen_updates` alert.
  Future<void> updateTodayCookingStatus({
    required String cookingStatus,
    required String mealSlot,
    required String chefName,
  }) async {
    final slotLower = mealSlot.toLowerCase();
    final today = todayString;
    final snap = await _db
        .collection('winning_meals')
        .where('date', isEqualTo: today)
        .get();

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.set(
        doc.reference,
        {
          'cookingStatus': cookingStatus,
          'mealSlot': slotLower,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );
    }
    if (snap.docs.isNotEmpty) {
      await batch.commit();
    }

    final isReady = cookingStatus == 'ready';
    await addKitchenUpdate(
      title: isReady ? '$mealSlot is Ready!' : '$mealSlot is Cooking',
      body: isReady
          ? '$chefName finished preparing $mealSlot. Time to eat!'
          : '$chefName started cooking $mealSlot.',
      type: 'cooking',
    );
  }

  /// Closes today's voting session (`status: "closed"`), locks the winning dish
  /// into `winning_meals` + `meal_plans`, and notifies Chomp User.
  Future<void> closeTodayVotingAndLockWinner({
    required String winningDishName,
    required String chefName,
    required String mealSlot,
    PlanTier tier = PlanTier.standard,
  }) async {
    final today = todayString;
    final slotLower = mealSlot.toLowerCase();
    final now = DateTime.now();

    final sessionRef = _db.collection('voting_sessions').doc(today);
    await sessionRef.set(
      {
        'date': today,
        'status': 'closed',
        'closedAt': Timestamp.fromDate(now),
        'winningDishName': winningDishName,
        'lockedBy': chefName,
      },
      SetOptions(merge: true),
    );

    final docId = '${today}_${tier.name}';
    final payload = {
      'date': today,
      'tier': tier.name,
      'mainDish': winningDishName,
      'sideDish': '',
      'mainFamily': winningDishName,
      'chefName': chefName,
      'mealSlot': slotLower,
      'cookingStatus': 'requested',
      'lockedAt': now.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _db.collection('winning_meals').doc(docId).set(payload, SetOptions(merge: true));
    await _db.collection('meal_plans').doc(docId).set(payload, SetOptions(merge: true));

    await addKitchenUpdate(
      title: 'Voting Closed — Winner Locked In!',
      body: '$winningDishName won for $mealSlot and was locked in by $chefName.',
      type: 'locked',
    );
  }
}
