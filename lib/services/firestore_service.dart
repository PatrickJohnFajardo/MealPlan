import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/vote.dart';

/// Handles all Firestore read/write operations for votes and winning meals.
///
/// Collections:
/// - `votes`: Individual employee votes. Document ID = `{uid}_{date}`.
/// - `winning_meals`: Daily winning combos. Document ID = `{date}`.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  /// Returns today's date as a "yyyy-MM-dd" string.
  String get todayString => _dateFmt.format(DateTime.now());

  // ---------------------------------------------------------------------------
  // Winning Meals
  // ---------------------------------------------------------------------------

  /// Fetches the dish and family names that won in the last 8 calendar days.
  ///
  /// Returns a flat list containing both winning dish names and family names
  /// so the 8-day lockout can exclude entire dish families.
  Future<List<String>> getRecentWinningDishNames() async {
    final cutoff = DateTime.now().subtract(const Duration(days: 8));
    final cutoffStr = _dateFmt.format(cutoff);

    final snapshot = await _db
        .collection('winning_meals')
        .where('date', isGreaterThanOrEqualTo: cutoffStr)
        .get();

    final names = <String>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['mainDish'] != null) names.add(data['mainDish'] as String);
      if (data['sideDish'] != null) names.add(data['sideDish'] as String);
      if (data['mainFamily'] != null) names.add(data['mainFamily'] as String);
      if (data['sideFamily'] != null) names.add(data['sideFamily'] as String);
    }
    return names;
  }

  /// Fetches the most recent winning variation for each dish family.
  ///
  /// Used to rotate variations across weeks (e.g. If Adobo Baboy won last time,
  /// exclude it on the next cycle so Adobo Manok or Atsuete is chosen).
  Future<Map<String, String>> getMostRecentWinningVariationsByFamily() async {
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
  }

  /// Saves the winning meal combo for today with family metadata.
  Future<void> saveWinningMeal({
    required String mainDish,
    required String sideDish,
    String? mainFamily,
    String? sideFamily,
  }) async {
    final date = todayString;
    await _db.collection('winning_meals').doc(date).set({
      'date': date,
      'mainDish': mainDish,
      'sideDish': sideDish,
      'mainFamily': mainFamily ?? mainDish,
      'sideFamily': sideFamily ?? sideDish,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // Votes
  // ---------------------------------------------------------------------------

  /// Submits a vote for the current user. Uses a composite document ID
  /// (`{uid}_{date}`) to enforce one vote per user per day at the
  /// Firestore level.
  Future<void> submitVote(Vote vote) async {
    final docId = '${vote.oderId}_${vote.date}';
    await _db.collection('votes').doc(docId).set(vote.toFirestore());
  }

  /// Checks whether the given user has already voted today.
  Future<bool> hasVotedToday(String uid) async {
    final docId = '${uid}_$todayString';
    final doc = await _db.collection('votes').doc(docId).get();
    return doc.exists;
  }

  /// Retrieves the user's vote for today, if it exists.
  Future<Vote?> getTodayVote(String uid) async {
    final docId = '${uid}_$todayString';
    final doc = await _db.collection('votes').doc(docId).get();
    if (!doc.exists) return null;
    return Vote.fromFirestore(doc.data()!);
  }

  /// Fetches all votes for a given date string ("yyyy-MM-dd").
  Future<List<Vote>> getVotesForDate(String date) async {
    final snapshot = await _db
        .collection('votes')
        .where('date', isEqualTo: date)
        .get();

    return snapshot.docs
        .map((doc) => Vote.fromFirestore(doc.data()))
        .toList();
  }

  /// Deletes today's vote for this user (convenient for testing/development).
  Future<void> deleteTodayVote(String uid) async {
    final docId = '${uid}_$todayString';
    await _db.collection('votes').doc(docId).delete();
  }
}