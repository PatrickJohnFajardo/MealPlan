import 'plan_tier.dart';

class MealPlan {
  final String date;
  final PlanTier tier;
  final String mainDish;
  final String sideDish;
  final String chefName;
  final DateTime lockedAt;

  const MealPlan({
    required this.date,
    required this.tier,
    required this.mainDish,
    required this.sideDish,
    required this.chefName,
    required this.lockedAt,
  });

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

  factory MealPlan.fromFirestore(Map<String, dynamic> data) {
    return MealPlan(
      date: data['date'] as String? ?? '',
      tier: PlanTier.fromString(data['tier'] as String? ?? 'standard'),
      mainDish: data['mainDish'] as String? ?? '',
      sideDish: data['sideDish'] as String? ?? '',
      chefName: data['chefName'] as String? ?? '',
      lockedAt:
          DateTime.tryParse(data['lockedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
