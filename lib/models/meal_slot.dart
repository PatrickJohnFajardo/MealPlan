/// Represents the meal slot for a given day (Lunch or Dinner), matching the
/// Home screen switcher and Food Plan session header.
enum MealSlot {
  lunch,
  dinner;

  String get displayName {
    switch (this) {
      case MealSlot.lunch:
        return 'Lunch';
      case MealSlot.dinner:
        return 'Dinner';
    }
  }

  /// Default daily voting cutoff time for this meal slot on [date].
  /// Lunch closes at 10:30 AM; Dinner closes at 4:00 PM.
  DateTime defaultCutoffForDate(DateTime date) {
    switch (this) {
      case MealSlot.lunch:
        return DateTime(date.year, date.month, date.day, 10, 30);
      case MealSlot.dinner:
        return DateTime(date.year, date.month, date.day, 16, 0);
    }
  }

  static MealSlot fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'dinner':
        return MealSlot.dinner;
      case 'lunch':
      default:
        return MealSlot.lunch;
    }
  }
}

/// Kitchen preparation status shown on the Home screen's active request card.
enum KitchenStatus {
  pending,
  cooking,
  ready,
  served;

  String get badgeLabel {
    switch (this) {
      case KitchenStatus.pending:
        return 'Pending';
      case KitchenStatus.cooking:
        return 'In Progress';
      case KitchenStatus.ready:
        return 'Ready';
      case KitchenStatus.served:
        return 'Served';
    }
  }

  String get headline {
    switch (this) {
      case KitchenStatus.pending:
        return 'Meal Plan Locked';
      case KitchenStatus.cooking:
        return 'Your request is Cooking';
      case KitchenStatus.ready:
        return 'Your meal is Ready';
      case KitchenStatus.served:
        return 'Meal Served';
    }
  }

  String subtitleForSlot(MealSlot slot) {
    final slotName = slot.displayName;
    switch (this) {
      case KitchenStatus.pending:
        return '$slotName plan is locked and waiting for kitchen prep.';
      case KitchenStatus.cooking:
        return '$slotName preparation is underway.';
      case KitchenStatus.ready:
        return '$slotName is ready to serve.';
      case KitchenStatus.served:
        return '$slotName has been served.';
    }
  }

  static KitchenStatus fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'cooking':
      case 'in_progress':
        return KitchenStatus.cooking;
      case 'ready':
        return KitchenStatus.ready;
      case 'served':
        return KitchenStatus.served;
      case 'pending':
      default:
        return KitchenStatus.pending;
    }
  }
}

/// Indicates how a meal plan was locked in.
enum LockSource {
  chefManual,
  majorityAutoLock,
  cutoffAutoLock;

  String get firestoreValue {
    switch (this) {
      case LockSource.chefManual:
        return 'chef_manual';
      case LockSource.majorityAutoLock:
        return 'majority_auto_lock';
      case LockSource.cutoffAutoLock:
        return 'cutoff_auto_lock';
    }
  }

  static LockSource fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'majority_auto_lock':
        return LockSource.majorityAutoLock;
      case 'cutoff_auto_lock':
        return LockSource.cutoffAutoLock;
      case 'chef_manual':
      default:
        return LockSource.chefManual;
    }
  }
}
