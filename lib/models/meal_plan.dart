import 'meal_slot.dart';
import 'plan_tier.dart';

class MealPlan {
  final String id;
  final String date;
  final MealSlot mealSlot;
  final PlanTier tier;
  final String householdId;
  final String mainDish;
  final String sideDish;
  final String mainFamily;
  final String sideFamily;
  final String chefName;
  final KitchenStatus kitchenStatus;
  final LockSource lockSource;
  final DateTime lockedAt;

  const MealPlan({
    this.id = '',
    required this.date,
    this.mealSlot = MealSlot.lunch,
    required this.tier,
    this.householdId = 'dish_family',
    required this.mainDish,
    required this.sideDish,
    this.mainFamily = '',
    this.sideFamily = '',
    required this.chefName,
    this.kitchenStatus = KitchenStatus.pending,
    this.lockSource = LockSource.chefManual,
    required this.lockedAt,
  });

  /// Canonical Firestore document ID: `{date}_{mealSlot}_{tier}`.
  static String buildDocId({
    required String date,
    required MealSlot mealSlot,
    required PlanTier tier,
  }) {
    return '${date}_${mealSlot.name}_${tier.name}';
  }

  /// Resolved document ID (preserves legacy `{date}_{tier}` IDs if already set).
  String get resolvedId => id.isNotEmpty
      ? id
      : buildDocId(date: date, mealSlot: mealSlot, tier: tier);

  /// True when a real side dish is present (not empty/None).
  bool get hasSide => sideDish.trim().isNotEmpty;

  /// Display text for the side dish ("None" when empty).
  String get sideDishDisplay => hasSide ? sideDish : 'None';

  MealPlan copyWith({
    String? id,
    String? date,
    MealSlot? mealSlot,
    PlanTier? tier,
    String? householdId,
    String? mainDish,
    String? sideDish,
    String? mainFamily,
    String? sideFamily,
    String? chefName,
    KitchenStatus? kitchenStatus,
    LockSource? lockSource,
    DateTime? lockedAt,
  }) {
    return MealPlan(
      id: id ?? this.id,
      date: date ?? this.date,
      mealSlot: mealSlot ?? this.mealSlot,
      tier: tier ?? this.tier,
      householdId: householdId ?? this.householdId,
      mainDish: mainDish ?? this.mainDish,
      sideDish: sideDish ?? this.sideDish,
      mainFamily: mainFamily ?? this.mainFamily,
      sideFamily: sideFamily ?? this.sideFamily,
      chefName: chefName ?? this.chefName,
      kitchenStatus: kitchenStatus ?? this.kitchenStatus,
      lockSource: lockSource ?? this.lockSource,
      lockedAt: lockedAt ?? this.lockedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'date': date,
      'mealSlot': mealSlot.name,
      'tier': tier.name,
      'householdId': householdId,
      'mainDish': mainDish,
      'sideDish': sideDish,
      'mainFamily': mainFamily.isNotEmpty ? mainFamily : mainDish,
      'sideFamily': sideFamily.isNotEmpty ? sideFamily : sideDish,
      'chefName': chefName,
      'kitchenStatus': kitchenStatus.name,
      'lockSource': lockSource.firestoreValue,
      'lockedAt': lockedAt.toIso8601String(),
    };
  }

  factory MealPlan.fromFirestore(Map<String, dynamic> data, {String id = ''}) {
    final date = data['date'] as String? ?? '';
    final mealSlot = MealSlot.fromString(data['mealSlot'] as String?);
    final tier = PlanTier.fromString(data['tier'] as String? ?? 'standard');
    final mainDish = data['mainDish'] as String? ?? '';
    final sideDish = data['sideDish'] as String? ?? '';
    return MealPlan(
      id: id.isNotEmpty
          ? id
          : buildDocId(date: date, mealSlot: mealSlot, tier: tier),
      date: date,
      mealSlot: mealSlot,
      tier: tier,
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      mainDish: mainDish,
      sideDish: sideDish,
      mainFamily: (data['mainFamily'] as String?) ?? mainDish,
      sideFamily: (data['sideFamily'] as String?) ?? sideDish,
      chefName: data['chefName'] as String? ?? '',
      kitchenStatus: KitchenStatus.fromString(data['kitchenStatus'] as String?),
      lockSource: LockSource.fromString(data['lockSource'] as String?),
      lockedAt:
          DateTime.tryParse(data['lockedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
