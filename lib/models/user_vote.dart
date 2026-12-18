import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single user's vote for a [VotingSession].
///
/// Stored at `voting_sessions/{date}/votes/{userId}` to enforce
/// one vote per user per day.
class UserVote {
  final String userId;
  final String userName;
  final String selectedDishId;
  final String selectedDishName;
  final String selectedDishType; // 'dry' | 'soup'
  final DateTime votedAt;
  final List<String> allergens;
  final String chefNote;

  const UserVote({
    required this.userId,
    required this.userName,
    required this.selectedDishId,
    required this.selectedDishName,
    required this.selectedDishType,
    required this.votedAt,
    this.allergens = const [],
    this.chefNote = '',
  });

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'selectedDishId': selectedDishId,
      'selectedDishName': selectedDishName,
      'selectedDishType': selectedDishType,
      'votedAt': Timestamp.fromDate(votedAt),
    };
  }

  factory UserVote.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    final rawAllergens = data['allergens'];
    final allergens = rawAllergens is List
        ? rawAllergens
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    return UserVote(
      userId: (data['userId'] as String?) ?? id ?? '',
      userName: (data['userName'] as String?) ?? 'User',
      selectedDishId: (data['selectedDishId'] as String?) ?? '',
      selectedDishName: (data['selectedDishName'] as String?) ?? '',
      selectedDishType: (data['selectedDishType'] as String?) ?? 'dry',
      votedAt: parseDate(data['votedAt']),
      allergens: allergens,
      chefNote: ((data['chefNote'] ?? data['note']) as String?)?.trim() ?? '',
    );
  }
}
