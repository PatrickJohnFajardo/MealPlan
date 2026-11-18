import 'plan_tier.dart';

class MealPlan {
  final String id;
  final String date;
  final PlanTier tier;
  final String mainDish;
  final String sideDish;
  final String chefName;
  final DateTime lockedAt;

  const MealPlan({
    this.id = '',
    required this.date,
    required this.tier,
    required this.mainDish,
    required this.sideDish,
    required this.chefName,
    required this.lockedAt,
  });

  /// True when a real side dish is present (not empty/None).
  bool get hasSide => sideDish.trim().isNotEmpty;

  /// Display text for the side dish ("None" when empty).
  String get sideDishDisplay => hasSide ? sideDish : 'None';

  Map<String, dynamic> toFirestore() {
    return {
      'date': date,
      'tier': tier.name,
      'mainDish': mainDish,
      'sideDish': sideDish,
      'chefName': chefName,
      'lockedAt': lockedAt.toIso8601String(),
    };
  }

  factory MealPlan.fromFirestore(Map<String, dynamic> data, {String id = ''}) {
    final date = data['date'] as String? ?? '';
    final tier = PlanTier.fromString(data['tier'] as String? ?? 'standard');
    return MealPlan(
      id: id.isNotEmpty ? id : '${date}_${tier.name}',
      date: date,
      tier: tier,
      mainDish: data['mainDish'] as String? ?? '',
      sideDish: data['sideDish'] as String? ?? '',
      chefName: data['chefName'] as String? ?? '',
      lockedAt:
          DateTime.tryParse(data['lockedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
