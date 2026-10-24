import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_notification.dart';
import 'providers.dart';

class ReadNotificationsNotifier extends StateNotifier<Set<String>> {
  static const String _prefKey = 'read_notification_ids';

  ReadNotificationsNotifier() : super(<String>{}) {
    _loadReadIds();
  }

  Future<void> _loadReadIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefKey) ?? [];
      state = list.toSet();
    } catch (_) {}
  }

  Future<void> markAsRead(String id) async {
    if (state.contains(id)) return;
    final updated = Set<String>.from(state)..add(id);
    state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefKey, updated.toList());
    } catch (_) {}
  }

  Future<void> markAllAsRead(List<String> ids) async {
    final updated = Set<String>.from(state)..addAll(ids);
    state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefKey, updated.toList());
    } catch (_) {}
  }

  Future<void> clearAll() async {
    state = <String>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
  }
}

final readNotificationIdsProvider =
    StateNotifierProvider<ReadNotificationsNotifier, Set<String>>((ref) {
  return ReadNotificationsNotifier();
});

/// Realtime stream of notifications derived from locked-in meal plans.
final notificationsStreamProvider =
    StreamProvider<List<AppNotification>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestore = ref.read(firestoreServiceProvider);

  yield* firestore.streamRecentMealPlans(limit: 40).map((plans) {
    return plans.map((plan) {
      final id = 'locked_${plan.date}_${plan.tier.name}';
      return AppNotification(
        id: id,
        title: '${plan.tier.displayName} Meal Plan Locked',
        tier: plan.tier,
        mainDish: plan.mainDish,
        sideDish: plan.sideDish,
        chefName: plan.chefName.isNotEmpty ? plan.chefName : 'Chef',
        timestamp: plan.lockedAt,
        isRead: false,
      );
    }).toList();
  });
});

/// Combined provider that returns notifications from the last 24 hours only.
final notificationsProvider = Provider<List<AppNotification>>((ref) {
  final notifsAsync = ref.watch(notificationsStreamProvider);
  final readIds = ref.watch(readNotificationIdsProvider);

  final cutoff = DateTime.now().subtract(const Duration(hours: 24));

  return notifsAsync.maybeWhen(
    data: (list) {
      return list
          .where((n) => n.timestamp.isAfter(cutoff))
          .map((n) => n.copyWith(isRead: readIds.contains(n.id)))
          .toList();
    },
    orElse: () => const [],
  );
});

/// Notifications older than 24 hours for the History view.
final historyNotificationsProvider = Provider<List<AppNotification>>((ref) {
  final notifsAsync = ref.watch(notificationsStreamProvider);
  final readIds = ref.watch(readNotificationIdsProvider);

  final cutoff = DateTime.now().subtract(const Duration(hours: 24));

  return notifsAsync.maybeWhen(
    data: (list) {
      return list
          .where((n) => !n.timestamp.isAfter(cutoff))
          .map((n) => n.copyWith(isRead: readIds.contains(n.id)))
          .toList();
    },
    orElse: () => const [],
  );
});

/// Count of unread notifications from the last 24 hours.
final unreadNotificationCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider);
  return list.where((n) => !n.isRead).length;
});

/// Boolean flag for showing the red circle notification badge.
final hasUnreadNotificationsProvider = Provider<bool>((ref) {
  return ref.watch(unreadNotificationCountProvider) > 0;
});
