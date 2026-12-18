import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single household member's vote inside a voting session.
///
/// Stored in Firestore at `voting_sessions/{sessionId}/votes/{userId}`,
/// guaranteeing 1 vote per user per session via the document ID.
class UserVote {
  final String userId;
  final String userName;
  final String optionId;
  final String selectedDishId;
  final String selectedDishName;
  final String selectedDishType; // 'dry' | 'soup' | 'poll'
  final DateTime votedAt;
  final List<String> allergens;
  final String chefNote;

  const UserVote({
    required this.userId,
    required this.userName,
    String? optionId,
    required this.selectedDishId,
    required this.selectedDishName,
    required this.selectedDishType,
    required this.votedAt,
    this.allergens = const [],
    this.chefNote = '',
  }) : optionId = optionId ?? selectedDishId;

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'optionId': optionId,
      'selectedDishId': selectedDishId,
      'selectedDishName': selectedDishName,
      'selectedDishType': selectedDishType,
      'votedAt': Timestamp.fromDate(votedAt),
      if (allergens.isNotEmpty) 'allergens': allergens,
      if (chefNote.isNotEmpty) 'chefNote': chefNote,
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

    final dishId = (data['selectedDishId'] as String?) ?? '';
    return UserVote(
      userId: (data['userId'] as String?) ?? id ?? '',
      userName: (data['userName'] as String?) ?? 'User',
      optionId: (data['optionId'] as String?) ?? dishId,
      selectedDishId: dishId,
      selectedDishName: (data['selectedDishName'] as String?) ?? '',
      selectedDishType: (data['selectedDishType'] as String?) ?? 'dry',
      votedAt: parseDate(data['votedAt']),
      allergens: allergens,
      chefNote: ((data['chefNote'] ?? data['note']) as String?)?.trim() ?? '',
    );
  }
}
