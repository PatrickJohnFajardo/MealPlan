import 'package:cloud_firestore/cloud_firestore.dart';
import 'meal_slot.dart';
import 'plan_tier.dart';

class AppNotification {
  final String id;
  final String type; // 'meal_locked' | 'cooking_started' | 'vote_opened'
  final String title;
  final String body;
  final String householdId;
  final String date;
  final MealSlot mealSlot;
  final PlanTier tier;
  final String mainDish;
  final String sideDish;
  final String chefName;
  final DateTime timestamp;
  final List<String> readBy;
  final bool isRead;

  const AppNotification({
    required this.id,
    this.type = 'meal_locked',
    required this.title,
    this.body = '',
    this.householdId = 'dish_family',
    this.date = '',
    this.mealSlot = MealSlot.lunch,
    required this.tier,
    required this.mainDish,
    required this.sideDish,
    required this.chefName,
    required this.timestamp,
    this.readBy = const [],
    this.isRead = false,
  });

  bool get hasSide => sideDish.trim().isNotEmpty;
  String get sideDishDisplay => hasSide ? sideDish : 'None';

  AppNotification copyWith({bool? isRead, List<String>? readBy}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      householdId: householdId,
      date: date,
      mealSlot: mealSlot,
      tier: tier,
      mainDish: mainDish,
      sideDish: sideDish,
      chefName: chefName,
      timestamp: timestamp,
      readBy: readBy ?? this.readBy,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'type': type,
      'title': title,
      'body': body,
      'householdId': householdId,
      'date': date,
      'mealSlot': mealSlot.name,
      'tier': tier.name,
      'mainDish': mainDish,
      'sideDish': sideDish,
      'chefName': chefName,
      'createdAt': Timestamp.fromDate(timestamp),
      'readBy': readBy,
    };
  }

  factory AppNotification.fromFirestore(
    Map<String, dynamic> data, {
    required String id,
  }) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    final rawReadBy = data['readBy'] as List<dynamic>? ?? const [];
    return AppNotification(
      id: id,
      type: (data['type'] as String?) ?? 'meal_locked',
      title: (data['title'] as String?) ?? 'Meal Plan Update',
      body: (data['body'] as String?) ?? '',
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      date: (data['date'] as String?) ?? '',
      mealSlot: MealSlot.fromString(data['mealSlot'] as String?),
      tier: PlanTier.fromString(data['tier'] as String? ?? 'standard'),
      mainDish: (data['mainDish'] as String?) ?? '',
      sideDish: (data['sideDish'] as String?) ?? '',
      chefName: (data['chefName'] as String?) ?? 'Chef',
      timestamp: parseDate(data['createdAt']),
      readBy: rawReadBy.map((e) => e.toString()).toList(),
      isRead: false,
    );
  }
}
