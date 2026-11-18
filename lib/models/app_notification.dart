import 'plan_tier.dart';

class AppNotification {
  final String id;
  final String title;
  final PlanTier tier;
  final String mainDish;
  final String sideDish;
  final String chefName;
  final DateTime timestamp;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.tier,
    required this.mainDish,
    required this.sideDish,
    required this.chefName,
    required this.timestamp,
    this.isRead = false,
  });

  bool get hasSide => sideDish.trim().isNotEmpty;
  String get sideDishDisplay => hasSide ? sideDish : 'None';

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      tier: tier,
      mainDish: mainDish,
      sideDish: sideDish,
      chefName: chefName,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}
