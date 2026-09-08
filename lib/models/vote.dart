import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model representing a single employee vote.
///
/// Each vote captures the employee's anonymous ID, their chosen main course
/// and side dish, and the date the vote was cast.
class Vote {
  /// Firebase Anonymous Auth UID.
  final String oderId;

  final String mainDish;
  final String sideDish;

  /// Date string in "yyyy-MM-dd" format.
  final String date;

  const Vote({
    required this.oderId,
    required this.mainDish,
    required this.sideDish,
    required this.date,
  });

  /// Converts this vote to a Firestore-compatible map.
  Map<String, dynamic> toFirestore() {
    return {
      'oderId': oderId,
      'mainDish': mainDish,
      'sideDish': sideDish,
      'date': date,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Creates a [Vote] from a Firestore document snapshot.
  factory Vote.fromFirestore(Map<String, dynamic> data) {
    return Vote(
      oderId: data['oderId'] as String,
      mainDish: data['mainDish'] as String,
      sideDish: data['sideDish'] as String,
      date: data['date'] as String,
    );
  }

  @override
  String toString() => 'Vote(oderId: $oderId, main: $mainDish, '
      'side: $sideDish, date: $date)';
}
