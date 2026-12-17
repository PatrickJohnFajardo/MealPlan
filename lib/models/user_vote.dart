import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single user's vote for a [VotingSession].
///
/// Stored at `voting_sessions/{date}/votes/{userId}` to enforce
/// one vote per user per day.
class UserVote {
  final String userId;
  final String userName;
  final String optionId;
  final String selectedDishId;
  final String selectedDishName;
  final String selectedDishType; // 'dry' | 'soup' | 'poll'
  final DateTime votedAt;

  const UserVote({
    required this.userId,
    required this.userName,
    String? optionId,
    required this.selectedDishId,
    required this.selectedDishName,
    required this.selectedDishType,
    required this.votedAt,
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
    };
  }

  factory UserVote.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    final dishId = (data['selectedDishId'] as String?) ?? '';
    return UserVote(
      userId: (data['userId'] as String?) ?? id ?? '',
      userName: (data['userName'] as String?) ?? 'User',
      optionId: (data['optionId'] as String?) ?? dishId,
      selectedDishId: dishId,
      selectedDishName: (data['selectedDishName'] as String?) ?? '',
      selectedDishType: (data['selectedDishType'] as String?) ?? 'dry',
      votedAt: parseDate(data['votedAt']),
    );
  }
}
