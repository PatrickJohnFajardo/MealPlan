import 'package:cloud_firestore/cloud_firestore.dart';
import 'dish.dart';

/// Represents a lightweight snapshot of a shortlisted dish inside a [VotingSession].
class ShortlistDish {
  final String id;
  final String name;
  final String family;
  final String category;

  const ShortlistDish({
    required this.id,
    required this.name,
    this.family = '',
    this.category = 'Main',
  });

  factory ShortlistDish.fromDish(Dish dish) {
    return ShortlistDish(
      id: dish.id,
      name: dish.name,
      family: dish.family,
      category: dish.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'family': family,
      'category': category,
    };
  }

  factory ShortlistDish.fromMap(Map<String, dynamic> map) {
    return ShortlistDish(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      family: (map['family'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'Main',
    );
  }
}

/// Represents a Chef-selected 2-dish shortlist (1 Dry + 1 With Soup)
/// for users to vote on for tomorrow's meal.
///
/// Stored in Firestore at `voting_sessions/{date}` (`yyyy-MM-dd`).
class VotingSession {
  final String date;
  final ShortlistDish dryDish;
  final ShortlistDish soupDish;
  final String status; // 'open' | 'closed'
  final String createdBy;
  final DateTime createdAt;
  final DateTime? closedAt;
  final String? winningDishType; // 'dry' | 'soup'
  final String? winningDishName;

  const VotingSession({
    required this.date,
    required this.dryDish,
    required this.soupDish,
    this.status = 'open',
    required this.createdBy,
    required this.createdAt,
    this.closedAt,
    this.winningDishType,
    this.winningDishName,
  });

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';

  Map<String, dynamic> toFirestore() {
    return {
      'date': date,
      'dryDish': dryDish.toMap(),
      'soupDish': soupDish.toMap(),
      'status': status,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      if (closedAt != null) 'closedAt': Timestamp.fromDate(closedAt!),
      if (winningDishType != null) 'winningDishType': winningDishType,
      if (winningDishName != null) 'winningDishName': winningDishName,
    };
  }

  factory VotingSession.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic raw, {DateTime? fallback}) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? fallback ?? DateTime.now();
      return fallback ?? DateTime.now();
    }

    return VotingSession(
      date: (data['date'] as String?) ?? id ?? '',
      dryDish: ShortlistDish.fromMap(
        Map<String, dynamic>.from((data['dryDish'] as Map?) ?? const {}),
      ),
      soupDish: ShortlistDish.fromMap(
        Map<String, dynamic>.from((data['soupDish'] as Map?) ?? const {}),
      ),
      status: (data['status'] as String?) ?? 'open',
      createdBy: (data['createdBy'] as String?) ?? 'Chef',
      createdAt: parseDate(data['createdAt']),
      closedAt: data['closedAt'] != null ? parseDate(data['closedAt']) : null,
      winningDishType: data['winningDishType'] as String?,
      winningDishName: data['winningDishName'] as String?,
    );
  }
}
