import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../models/vote.dart';

/// Handles all Firestore read/write operations for meal plans, votes, and lockout history.
///
/// Collections:
/// - `winning_meals`: Daily winning combos and chef plans (compatible with existing security rules).
/// - `meal_plans`: Dedicated collection for meal plans.
/// - `votes`: (Legacy) Individual employee votes. Document ID = `{uid}_{date}`.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  /// Returns today's date as a "yyyy-MM-dd" string.
  String get todayString => _dateFmt.format(DateTime.now());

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
  }) async {
    final docId = '${date}_${tier.name}';
    try {
      await _db.collection('winning_meals').doc(docId).delete();
    } catch (_) {}
    try {
      await _db.collection('meal_plans').doc(docId).delete();
    } catch (_) {}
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
  // Legacy Votes Support
  // ---------------------------------------------------------------------------

  Future<void> submitVote(Vote vote) async {
    final docId = '${vote.oderId}_${vote.date}';
    await _db.collection('votes').doc(docId).set(vote.toFirestore());
  }

  Future<bool> hasVotedToday(String uid) async {
    final docId = '${uid}_$todayString';
    final doc = await _db.collection('votes').doc(docId).get();
    return doc.exists;
  }

  Future<Vote?> getTodayVote(String uid) async {
    final docId = '${uid}_$todayString';
    final doc = await _db.collection('votes').doc(docId).get();
    if (!doc.exists) return null;
    return Vote.fromFirestore(doc.data()!);
  }

  Future<List<Vote>> getVotesForDate(String date) async {
    final snapshot = await _db
        .collection('votes')
        .where('date', isEqualTo: date)
        .get();

    return snapshot.docs
        .map((doc) => Vote.fromFirestore(doc.data()))
        .toList();
  }

  Future<void> deleteTodayVote(String uid) async {
    final docId = '${uid}_$todayString';
    await _db.collection('votes').doc(docId).delete();
  }
}
