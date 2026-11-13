import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_notification.dart';
import '../services/push_notification_service.dart';
import 'providers.dart';

class NotificationSettingsNotifier extends StateNotifier<bool> {
  static const String _prefKey = 'push_notifications_enabled';

  NotificationSettingsNotifier() : super(false) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey);
      if (saved != null) {
        state = saved;
        if (saved) {
          await PushNotificationService.instance.requestPermission();
        }
      } else {
        final granted =
            await PushNotificationService.instance.requestPermission();
        state = granted;
        await prefs.setBool(_prefKey, granted);
      }
    } catch (_) {}
  }

  Future<bool> setEnabled(bool enabled) async {
    if (enabled) {
      final granted =
          await PushNotificationService.instance.requestPermission();
      state = granted;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefKey, granted);
      } catch (_) {}
      if (granted) {
        await PushNotificationService.instance.showNotification(
          id: 100,
          title: 'Notifications Enabled',
          body: 'You will now receive alerts when meal plans are locked in.',
        );
      }
      return granted;
    } else {
      state = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefKey, false);
      } catch (_) {}
      return false;
    }
  }
}

final notificationsEnabledProvider =
    StateNotifierProvider<NotificationSettingsNotifier, bool>((ref) {
  return NotificationSettingsNotifier();
});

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
