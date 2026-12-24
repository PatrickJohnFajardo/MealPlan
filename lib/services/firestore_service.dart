import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../data/fast_food_menu.dart';
import '../data/filipino_premium_menu.dart';
import '../data/ilonggo_standard_menu.dart';
import '../models/app_notification.dart';
import '../models/attendance_record.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/household_member.dart';
import '../models/household_task.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/pantry_item.dart';
import '../models/plan_tier.dart';
import '../models/poll_option.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';

/// Result of submitting a user food request into a public poll.
class FoodRequestResult {
  final String sessionId;
  final PollOption option;
  final bool wasDuplicateUpvoted;
  final bool autoLockedNow;
  final MealPlan? lockedPlan;

  const FoodRequestResult({
    required this.sessionId,
    required this.option,
    this.wasDuplicateUpvoted = false,
    this.autoLockedNow = false,
    this.lockedPlan,
  });
}

/// Result of casting or switching a vote on a multi-option public poll.
class PublicPollVoteResult {
  final String sessionId;
  final String optionId;
  final int newOptionVoteCount;
  final bool autoLockedNow;
  final bool alreadyLocked;
  final MealPlan? lockedPlan;

  const PublicPollVoteResult({
    required this.sessionId,
    required this.optionId,
    this.newOptionVoteCount = 0,
    this.autoLockedNow = false,
    this.alreadyLocked = false,
    this.lockedPlan,
  });
}

/// Result of a transactional meal-plan lock attempt.
class MealPlanLockResult {
  final MealPlan plan;
  final bool lockedByOther;

  const MealPlanLockResult({
    required this.plan,
    required this.lockedByOther,
  });
}

/// Result of a transactional vote cast with automatic majority-lock evaluation.
class VoteCastResult {
  final VotingSession session;
  final bool autoLockedNow;
  final bool alreadyLocked;
  final MealPlan? lockedPlan;

  const VoteCastResult({
    required this.session,
    this.autoLockedNow = false,
    this.alreadyLocked = false,
    this.lockedPlan,
  });
}

/// Handles all Firestore read/write operations on Firebase Spark (Free) Plan:
/// - `chefs`: Chef/member accounts, household, and notification preferences.
/// - `attendance`: Daily shift records (`full_day` / `half_day`) for Clock-in & Calendar.
/// - `dishes`: Master menu catalog.
/// - `voting_sessions`: Shift-aware 2-dish voting sessions (`{date}_{mealSlot}_{tier}`).
/// - `voting_sessions/{sessionId}/votes`: User votes (1 doc per user UID).
/// - `winning_meals`: Canonical locked-in meals & kitchen status (`{date}_{mealSlot}_{tier}`).
/// - `notifications`: 24-hour live notification feed.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  /// Returns today's date as a "yyyy-MM-dd" string.
  String get todayString => _dateFmt.format(DateTime.now());

  /// Returns tomorrow's date as a "yyyy-MM-dd" string.
  String get tomorrowString =>
      _dateFmt.format(DateTime.now().add(const Duration(days: 1)));

  /// Formats any [DateTime] as "yyyy-MM-dd".
  String formatDate(DateTime date) => _dateFmt.format(date);

  // ---------------------------------------------------------------------------
  // Chef Accounts & Profile Preferences
  // ---------------------------------------------------------------------------

  /// Seeds default chef accounts to Firestore if not already present.
  Future<void> seedChefsIfNeeded() async {
    try {
      for (final chef in ChefAccount.defaultChefs) {
        final docRef = _db.collection('chefs').doc(chef.id);
        final snapshot = await docRef.get();
        if (!snapshot.exists) {
          await docRef.set(chef.toFirestore());
        } else {
          final data = snapshot.data() ?? {};
          final existingName = (data['name'] as String? ?? '').toUpperCase();
          final updates = <String, dynamic>{};
          if (existingName == 'CHEF 1' || existingName == 'CHEF 2') {
            updates['name'] = chef.name;
          }
          if (chef.id == 'chef_1' && data['isAdmin'] == null) {
            updates['isAdmin'] = true;
          }
          if (data['householdId'] == null) {
            updates['householdId'] = chef.householdId;
            updates['householdName'] = chef.householdName;
          }
          if (updates.isNotEmpty) {
            await docRef.update(updates);
          }
        }
      }
    } catch (_) {}
  }

  /// Realtime stream of all chef accounts in Firestore.
  Stream<List<ChefAccount>> streamChefs() {
    return _db.collection('chefs').snapshots().map((snapshot) {
      final byId = <String, ChefAccount>{};
      for (final doc in snapshot.docs) {
        final chef = ChefAccount.fromFirestore(doc.data(), doc.id);
        byId[chef.id] = chef;
      }
      for (final def in ChefAccount.defaultChefs) {
        byId.putIfAbsent(def.id, () => def);
      }
      final list = byId.values.toList();
      list.sort((a, b) {
        if (a.id == 'chef_1') return -1;
        if (b.id == 'chef_1') return 1;
        if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list;
    });
  }

  /// Fetches all chef accounts from Firestore (with unseeded default fallback).
  Future<List<ChefAccount>> getAllChefs() async {
    final byId = <String, ChefAccount>{};
    try {
      final snapshot = await _db.collection('chefs').get();
      for (final doc in snapshot.docs) {
        final chef = ChefAccount.fromFirestore(doc.data(), doc.id);
        byId[chef.id] = chef;
      }
    } catch (_) {}
    for (final def in ChefAccount.defaultChefs) {
      byId.putIfAbsent(def.id, () => def);
    }
    final list = byId.values.toList();
    list.sort((a, b) {
      if (a.id == 'chef_1') return -1;
      if (b.id == 'chef_1') return 1;
      if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// Finds a chef account by their mobile number.
  Future<ChefAccount?> getChefByPhone(String rawPhone) async {
    final normalized = ChefAccount.normalizePhone(rawPhone);
    if (normalized.isEmpty) return null;

    try {
      final querySnapshot = await _db
          .collection('chefs')
          .where('phone', whereIn: [
            normalized,
            '+63$normalized',
            '0$normalized',
          ])
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        return ChefAccount.fromFirestore(doc.data(), doc.id);
      }

      for (final def in ChefAccount.defaultChefs) {
        if (ChefAccount.normalizePhone(def.phone) == normalized) {
          final doc = await _db.collection('chefs').doc(def.id).get();
          if (doc.exists && doc.data() != null) {
            final fromDb = ChefAccount.fromFirestore(doc.data()!, doc.id);
            if (ChefAccount.normalizePhone(fromDb.phone) == normalized) {
              return fromDb;
            }
            return null;
          }
          return def;
        }
      }
      return null;
    } catch (_) {}

    for (final chef in ChefAccount.defaultChefs) {
      if (ChefAccount.normalizePhone(chef.phone) == normalized) {
        return chef;
      }
    }

    return null;
  }

  /// Finds a chef account by their unique ID.
  Future<ChefAccount?> getChefById(String chefId) async {
    try {
      final doc = await _db.collection('chefs').doc(chefId).get();
      if (doc.exists && doc.data() != null) {
        return ChefAccount.fromFirestore(doc.data()!, doc.id);
      }
    } catch (_) {}

    for (final chef in ChefAccount.defaultChefs) {
      if (chef.id == chefId) {
        return chef;
      }
    }

    return null;
  }

  /// Looks up a chef/household/member account or pending Gmail invite by email.
  Future<ChefAccount?> getChefByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    try {
      final inviteDoc =
          await _db.collection('chefs').doc('invite_$normalized').get();
      if (inviteDoc.exists && inviteDoc.data() != null) {
        return ChefAccount.fromFirestore(inviteDoc.data()!, inviteDoc.id);
      }
      final query = await _db
          .collection('chefs')
          .where('email', isEqualTo: normalized)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        return ChefAccount.fromFirestore(
            query.docs.first.data(), query.docs.first.id);
      }
    } catch (_) {}
    return null;
  }

  /// Saves or updates a chef account in Firestore.
  Future<void> saveChef(ChefAccount chef) async {
    await _db
        .collection('chefs')
        .doc(chef.id)
        .set(chef.toFirestore(), SetOptions(merge: true));
  }

  /// Registers a new self-service User ('voter') account in Firestore.
  ///
  /// Enforces unique normalized phone numbers and always assigns `role: 'voter'`
  /// and `isAdmin: false` so users cannot self-elevate to Chef/Admin.
  Future<ChefAccount> registerVoterAccount({
    required String name,
    required String rawPhone,
    required String pin,
    String password = '',
    String firebaseUid = '',
    String householdId = 'dish_family',
    String householdName = 'Dish Family',
  }) async {
    final trimmedName = name.trim();
    final normalizedPhone = ChefAccount.normalizePhone(rawPhone);
    final trimmedPin = pin.trim();

    if (trimmedName.isEmpty) {
      throw ArgumentError('Please enter your name.');
    }
    if (normalizedPhone.length < 10) {
      throw ArgumentError('Please enter a valid 10-digit mobile number.');
    }
    if (!RegExp(r'^\d{4}$').hasMatch(trimmedPin)) {
      throw ArgumentError('Please enter a 4-digit numeric PIN.');
    }

    final existing = await getChefByPhone(normalizedPhone);
    if (existing != null) {
      throw StateError('This mobile number is already registered. Please log in instead.');
    }

    final accountId = 'user_$normalizedPhone';
    final account = ChefAccount(
      id: accountId,
      name: trimmedName,
      phone: normalizedPhone,
      pin: trimmedPin,
      password: password.trim(),
      isAdmin: false,
      isActive: true,
      householdId: householdId,
      householdName: householdName,
      role: 'voter',
      pushNotificationsEnabled: true,
      firebaseUid: firebaseUid,
    );

    await _db.collection('chefs').doc(accountId).set({
      ...account.toFirestore(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    return account;
  }

  /// Links the current device's Firebase Auth UID to an account document.
  Future<void> linkFirebaseUid(String accountId, String firebaseUid) async {
    if (accountId.isEmpty || firebaseUid.isEmpty) return;
    try {
      await _db.collection('chefs').doc(accountId).set({
        'firebaseUid': firebaseUid,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Updates the refresh token for a chef in Firestore.
  Future<void> updateChefRefreshToken(String chefId, String refreshToken) async {
    try {
      await _db.collection('chefs').doc(chefId).set({
        'refreshToken': refreshToken,
        'lastLoginAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Updates the 4-digit PIN for a chef in Firestore.
  Future<void> updateChefPin(String chefId, String newPin) async {
    await _db.collection('chefs').doc(chefId).update({'pin': newPin});
  }

  /// Persists the Profile "Push Notifications" toggle on the chef's document.
  Future<void> updateChefPushNotificationsEnabled(
    String chefId,
    bool enabled,
  ) async {
    await _db.collection('chefs').doc(chefId).set({
      'pushNotificationsEnabled': enabled,
    }, SetOptions(merge: true));
  }

  /// Updates the chef's selected household/group (e.g. "Dish Family").
  Future<void> updateChefHousehold({
    required String chefId,
    required String householdId,
    required String householdName,
  }) async {
    await _db.collection('chefs').doc(chefId).set({
      'householdId': householdId,
      'householdName': householdName,
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // Attendance & Calendar (`attendance/{chefId}_{yyyy-MM-dd}`)
  // ---------------------------------------------------------------------------

  /// Records or updates a member's shift (`full_day` or `half_day`) for [date]
  /// (defaults to today). Used by both the Clock-in screen and Calendar tab.
  Future<AttendanceRecord> recordAttendance({
    required String chefId,
    required String chefName,
    required ShiftType shiftType,
    String? date,
    MealSlot? halfDaySlot,
    String householdId = 'dish_family',
  }) async {
    final targetDate = (date != null && date.isNotEmpty) ? date : todayString;
    final docId = AttendanceRecord.buildDocId(chefId, targetDate);
    final docRef = _db.collection('attendance').doc(docId);
    final now = DateTime.now();

    final existing = await docRef.get();
    final clockedInAt = (existing.exists && existing.data() != null)
        ? AttendanceRecord.fromFirestore(existing.data()!, id: existing.id)
            .clockedInAt
        : now;

    final record = AttendanceRecord(
      id: docId,
      chefId: chefId,
      chefName: chefName,
      householdId: householdId,
      date: targetDate,
      shiftType: shiftType,
      halfDaySlot: shiftType == ShiftType.halfDay
          ? (halfDaySlot ?? MealSlot.lunch)
          : null,
      clockedInAt: clockedInAt,
      updatedAt: now,
    );

    await docRef.set(record.toFirestore(), SetOptions(merge: true));
    return record;
  }

  /// Toggles a calendar date between `full_day` and `half_day` for [chefId].
  /// If no record exists yet for [date], creates a `full_day` record.
  Future<AttendanceRecord> toggleAttendanceShift({
    required String chefId,
    required String chefName,
    required String date,
    String householdId = 'dish_family',
  }) async {
    final existing = await getAttendanceForDate(chefId: chefId, date: date);
    final nextShift = existing == null
        ? ShiftType.fullDay
        : (existing.shiftType == ShiftType.fullDay
            ? ShiftType.halfDay
            : ShiftType.fullDay);
    return recordAttendance(
      chefId: chefId,
      chefName: chefName,
      shiftType: nextShift,
      date: date,
      householdId: householdId,
    );
  }

  /// Fetches a single attendance record for [chefId] on [date].
  Future<AttendanceRecord?> getAttendanceForDate({
    required String chefId,
    required String date,
  }) async {
    try {
      final docId = AttendanceRecord.buildDocId(chefId, date);
      final doc = await _db.collection('attendance').doc(docId).get();
      if (doc.exists && doc.data() != null) {
        return AttendanceRecord.fromFirestore(doc.data()!, id: doc.id);
      }
    } catch (e) {
      debugPrint('FirestoreService.getAttendanceForDate failed: $e');
    }
    return null;
  }

  /// Realtime stream of [chefId]'s attendance record for today (Profile screen).
  Stream<AttendanceRecord?> streamTodayAttendance(String chefId) {
    final docId = AttendanceRecord.buildDocId(chefId, todayString);
    return _db.collection('attendance').doc(docId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return AttendanceRecord.fromFirestore(doc.data()!, id: doc.id);
    });
  }

  /// Realtime stream of [chefId]'s attendance records for a given month
  /// (powers the Calendar tab Full Time / Half Day dots).
  Stream<Map<String, AttendanceRecord>> streamAttendanceForMonth({
    required String chefId,
    required int year,
    required int month,
  }) {
    final monthStr = month.toString().padLeft(2, '0');
    final startDate = '$year-$monthStr-01';
    final endDate = '$year-$monthStr-31';

    return _db
        .collection('attendance')
        .where('chefId', isEqualTo: chefId)
        .snapshots()
        .map((snapshot) {
      final byDate = <String, AttendanceRecord>{};
      for (final doc in snapshot.docs) {
        final record = AttendanceRecord.fromFirestore(doc.data(), id: doc.id);
        if (record.date.compareTo(startDate) >= 0 &&
            record.date.compareTo(endDate) <= 0) {
          byDate[record.date] = record;
        }
      }
      return byDate;
    });
  }

  /// Computes how many active household **voters** (`role == 'voter'`) are
  /// eligible to vote for [date] and [mealSlot], excluding kitchen staff
  /// (`admin`, `chef`, `helper`) so the majority threshold reflects real voters.
  ///
  /// If a voter has a shift attendance record for [date], respects Full Day /
  /// Half Day slot eligibility; otherwise treats active voters as eligible.
  Future<int> computeEligibleVoterCount({
    required String date,
    required MealSlot mealSlot,
    String householdId = 'dish_family',
  }) async {
    try {
      final allAccounts = await getAllChefs();
      final activeVoters = allAccounts
          .where((c) => c.isActive && c.isVoter && c.householdId == householdId)
          .toList();

      if (activeVoters.isEmpty) return 1;

      final attSnap = await _db
          .collection('attendance')
          .where('date', isEqualTo: date)
          .get();

      final attendanceByUser = <String, AttendanceRecord>{};
      for (final doc in attSnap.docs) {
        final record = AttendanceRecord.fromFirestore(doc.data(), id: doc.id);
        if (record.householdId == householdId) {
          attendanceByUser[record.chefId] = record;
        }
      }

      int eligible = 0;
      for (final voter in activeVoters) {
        final record = attendanceByUser[voter.id];
        if (record == null || record.isEligibleForSlot(mealSlot)) {
          eligible++;
        }
      }
      return eligible > 0 ? eligible : 1;
    } catch (e) {
      debugPrint('FirestoreService.computeEligibleVoterCount failed: $e');
      return 1;
    }
  }

  // ---------------------------------------------------------------------------
  // Chef Meal Plans (FastFood, Standard, Premium) — Canonical: `winning_meals`
  // ---------------------------------------------------------------------------

  /// Atomically locks in [plan] if no plan exists yet for `{date}_{mealSlot}_{tier}`.
  ///
  /// Also writes a notification document in the same transaction when locked.
  /// If another device or voting session already locked in a plan for the same
  /// date, meal slot, and tier, returns that existing plan with `lockedByOther: true`.
  Future<MealPlanLockResult> lockMealPlanTransaction(MealPlan plan) async {
    final docId = MealPlan.buildDocId(
      date: plan.date,
      mealSlot: plan.mealSlot,
      tier: plan.tier,
    );
    final docRef = _db.collection('winning_meals').doc(docId);

    return _db.runTransaction<MealPlanLockResult>((tx) async {
      final snapshot = await tx.get(docRef);
      if (snapshot.exists && snapshot.data() != null) {
        return MealPlanLockResult(
          plan: MealPlan.fromFirestore(snapshot.data()!, id: snapshot.id),
          lockedByOther: true,
        );
      }

      final normalizedPlan = plan.copyWith(id: docId);
      tx.set(docRef, {
        ...normalizedPlan.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      final notifRef = _db.collection('notifications').doc('locked_$docId');
      final notif = AppNotification(
        id: 'locked_$docId',
        type: 'meal_locked',
        title:
            '${normalizedPlan.tier.displayName} ${normalizedPlan.mealSlot.displayName} Locked',
        body: normalizedPlan.hasSide
            ? '${normalizedPlan.mainDish} + ${normalizedPlan.sideDish}'
            : normalizedPlan.mainDish,
        householdId: normalizedPlan.householdId,
        date: normalizedPlan.date,
        mealSlot: normalizedPlan.mealSlot,
        tier: normalizedPlan.tier,
        mainDish: normalizedPlan.mainDish,
        sideDish: normalizedPlan.sideDish,
        chefName: normalizedPlan.chefName,
        timestamp: normalizedPlan.lockedAt,
      );
      tx.set(notifRef, notif.toFirestore());

      return MealPlanLockResult(
        plan: normalizedPlan,
        lockedByOther: false,
      );
    });
  }

  /// Saves or updates the locked-in meal plan for a specific date, meal slot, and tier.
  Future<void> saveMealPlan(MealPlan plan) async {
    final docId = plan.resolvedId;
    await _db.collection('winning_meals').doc(docId).set({
      ...plan.toFirestore(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Updates the kitchen preparation status (`pending` -> `cooking` -> `ready` -> `served`)
  /// for a locked-in meal plan, powering the Home screen's "In Progress" card.
  Future<void> updateKitchenStatus({
    required String date,
    required PlanTier tier,
    required KitchenStatus status,
    MealSlot mealSlot = MealSlot.lunch,
    String? docId,
  }) async {
    final targetId = (docId != null && docId.isNotEmpty)
        ? docId
        : MealPlan.buildDocId(date: date, mealSlot: mealSlot, tier: tier);
    final docRef = _db.collection('winning_meals').doc(targetId);

    final cookingStatusStr = status == KitchenStatus.pending
        ? 'requested'
        : (status == KitchenStatus.served ? 'ready' : status.name);
    await docRef.update({
      'kitchenStatus': status.name,
      'cookingStatus': cookingStatusStr,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (status == KitchenStatus.cooking || status == KitchenStatus.ready) {
      final snap = await docRef.get();
      if (snap.exists && snap.data() != null) {
        final plan = MealPlan.fromFirestore(snap.data()!, id: snap.id);
        final notifId = '${status.name}_$targetId';
        final notif = AppNotification(
          id: notifId,
          type: status == KitchenStatus.cooking
              ? 'cooking_started'
              : 'meal_ready',
          title: status.headline,
          body: status.subtitleForSlot(plan.mealSlot),
          householdId: plan.householdId,
          date: plan.date,
          mealSlot: plan.mealSlot,
          tier: plan.tier,
          mainDish: plan.mainDish,
          sideDish: plan.sideDish,
          chefName: plan.chefName,
          timestamp: DateTime.now(),
        );
        await _db
            .collection('notifications')
            .doc(notifId)
            .set(notif.toFirestore());
      }
    }
  }

  /// Retrieves the meal plan for a specific date, meal slot, and tier.
  /// Falls back to legacy `{date}_{tier}` doc IDs for Lunch if not found.
  Future<MealPlan?> getMealPlan({
    required String date,
    required PlanTier tier,
    MealSlot mealSlot = MealSlot.lunch,
  }) async {
    final docId =
        MealPlan.buildDocId(date: date, mealSlot: mealSlot, tier: tier);

    try {
      final doc = await _db.collection('winning_meals').doc(docId).get();
      if (doc.exists && doc.data() != null) {
        return MealPlan.fromFirestore(doc.data()!, id: doc.id);
      }
      if (mealSlot == MealSlot.lunch) {
        final legacyDoc =
            await _db.collection('winning_meals').doc('${date}_${tier.name}').get();
        if (legacyDoc.exists && legacyDoc.data() != null) {
          return MealPlan.fromFirestore(legacyDoc.data()!, id: legacyDoc.id);
        }
      }
    } catch (e) {
      debugPrint('FirestoreService.getMealPlan failed ($docId): $e');
    }

    return null;
  }

  /// Realtime stream of all meal plans locked in for a specific date,
  /// optionally filtered by [mealSlot] (Lunch / Dinner).
  Stream<List<MealPlan>> streamAllMealPlansForDate(
    String date, {
    MealSlot? mealSlot,
  }) {
    return _db
        .collection('winning_meals')
        .where('date', isEqualTo: date)
        .snapshots()
        .map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          final plan = MealPlan.fromFirestore(data, id: doc.id);
          if (mealSlot == null || plan.mealSlot == mealSlot) {
            plans.add(plan);
          }
        }
      }
      return plans;
    });
  }

  /// Realtime stream of recent locked meal plans across all dates, sorted newest first.
  Stream<List<MealPlan>> streamRecentMealPlans({int limit = 30}) {
    return _db
        .collection('winning_meals')
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
        }
      }
      plans.sort((a, b) => b.lockedAt.compareTo(a.lockedAt));
      return plans;
    });
  }

  /// Retrieves all meal plans locked in for a specific date (optionally filtered by [mealSlot]).
  Future<List<MealPlan>> getAllMealPlansForDate(
    String date, {
    MealSlot? mealSlot,
  }) async {
    final plans = <MealPlan>[];

    try {
      final snapshot = await _db
          .collection('winning_meals')
          .where('date', isEqualTo: date)
          .get();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['tier'] != null &&
            data['mainDish'] != null &&
            data['sideDish'] != null) {
          final plan = MealPlan.fromFirestore(data, id: doc.id);
          if (mealSlot == null || plan.mealSlot == mealSlot) {
            plans.add(plan);
          }
        }
      }
    } catch (e) {
      debugPrint('FirestoreService.getAllMealPlansForDate failed ($date): $e');
    }

    return plans;
  }

  /// Deletes a locked-in meal plan (for unlocking or re-planning).
  Future<void> deleteMealPlan({
    required String date,
    required PlanTier tier,
    MealSlot mealSlot = MealSlot.lunch,
    String? docId,
  }) async {
    final targetId = (docId != null && docId.isNotEmpty)
        ? docId
        : MealPlan.buildDocId(date: date, mealSlot: mealSlot, tier: tier);
    await _db.collection('winning_meals').doc(targetId).delete();
  }

  /// Realtime stream of meal plan history (newest first).
  Stream<List<MealPlan>> streamMealPlanHistory() {
    return _db.collection('winning_meals').snapshots().map((snapshot) {
      final plans = <MealPlan>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['mainDish'] != null && data['sideDish'] != null) {
          plans.add(MealPlan.fromFirestore(data, id: doc.id));
        }
      }
      plans.sort((a, b) {
        final dateCmp = b.date.compareTo(a.date);
        if (dateCmp != 0) return dateCmp;
        return b.lockedAt.compareTo(a.lockedAt);
      });
      return plans;
    });
  }

  // ---------------------------------------------------------------------------
  // Shift-Aware 2-Dish Majority Voting (`voting_sessions/{date}_{mealSlot}_{tier}`)
  // ---------------------------------------------------------------------------

  /// Publishes a 2-dish voting session (1 Dry + 1 With Soup) for [date],
  /// [mealSlot], and [tier], computing shift-aware eligible voters and
  /// strict majority threshold.
  Future<VotingSession> publishVotingSession({
    required Dish dryDish,
    required Dish soupDish,
    required String chefName,
    MealSlot mealSlot = MealSlot.lunch,
    PlanTier tier = PlanTier.standard,
    String? date,
    DateTime? votingClosesAt,
    String householdId = 'dish_family',
  }) async {
    final targetDate = (date != null && date.isNotEmpty) ? date : todayString;
    final parsedTargetDate = DateTime.tryParse(targetDate) ?? DateTime.now();
    final sessionId = VotingSession.buildSessionId(
      date: targetDate,
      mealSlot: mealSlot,
      tier: tier,
    );

    final eligibleVoters = await computeEligibleVoterCount(
      date: targetDate,
      mealSlot: mealSlot,
      householdId: householdId,
    );

    final now = DateTime.now();
    final session = VotingSession(
      id: sessionId,
      date: targetDate,
      mealSlot: mealSlot,
      tier: tier,
      householdId: householdId,
      dryDish: ShortlistDish.fromDish(dryDish),
      soupDish: ShortlistDish.fromDish(soupDish),
      dryVotes: 0,
      soupVotes: 0,
      eligibleVoterCount: eligibleVoters,
      majorityThreshold: VotingSession.computeMajorityThreshold(eligibleVoters),
      votingClosesAt:
          votingClosesAt ?? mealSlot.defaultCutoffForDate(parsedTargetDate),
      status: 'open',
      createdBy: chefName,
      createdAt: now,
    );

    await _db
        .collection('voting_sessions')
        .doc(sessionId)
        .set(session.toFirestore());

    final notifId = 'vote_open_$sessionId';
    final notif = AppNotification(
      id: notifId,
      type: 'vote_opened',
      title: '${mealSlot.displayName} Vote Open (${tier.displayName})',
      body: '${dryDish.name} vs ${soupDish.name}',
      householdId: householdId,
      date: targetDate,
      mealSlot: mealSlot,
      tier: tier,
      mainDish: dryDish.name,
      sideDish: soupDish.name,
      chefName: chefName,
      timestamp: now,
    );
    await _db.collection('notifications').doc(notifId).set(notif.toFirestore());

    return session;
  }

  /// Backward-compatible alias for publishing tomorrow's Lunch Standard shortlist.
  Future<VotingSession> publishTomorrowShortlist({
    required Dish dryDish,
    required Dish soupDish,
    required String chefName,
    String? date,
    MealSlot mealSlot = MealSlot.lunch,
    PlanTier tier = PlanTier.standard,
  }) {
    return publishVotingSession(
      dryDish: dryDish,
      soupDish: soupDish,
      chefName: chefName,
      mealSlot: mealSlot,
      tier: tier,
      date: (date != null && date.isNotEmpty) ? date : tomorrowString,
    );
  }

  /// Streams a voting session by its canonical `{date}_{mealSlot}_{tier}` key.
  Stream<VotingSession?> streamVotingSessionByKey({
    required String date,
    required MealSlot mealSlot,
    PlanTier tier = PlanTier.standard,
  }) {
    final sessionId = VotingSession.buildSessionId(
      date: date,
      mealSlot: mealSlot,
      tier: tier,
    );
    return streamVotingSession(sessionId);
  }

  /// Streams all voting sessions for a specific [date] and optional [mealSlot].
  Stream<List<VotingSession>> streamVotingSessionsForDate(
    String date, {
    MealSlot? mealSlot,
  }) {
    return _db
        .collection('voting_sessions')
        .where('date', isEqualTo: date)
        .snapshots()
        .map((snapshot) {
      final sessions = snapshot.docs
          .map((doc) => VotingSession.fromFirestore(doc.data(), id: doc.id))
          .where((s) => mealSlot == null || s.mealSlot == mealSlot)
          .toList();
      return sessions;
    });
  }

  /// Streams a voting session by document ID (`sessionId` or legacy `date`).
  Stream<VotingSession?> streamVotingSession(String sessionId) {
    return _db
        .collection('voting_sessions')
        .doc(sessionId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return VotingSession.fromFirestore(doc.data()!, id: doc.id);
    });
  }

  /// Streams all user votes for a given voting session [sessionId].
  Stream<List<UserVote>> streamVotesForSession(String sessionId) {
    return _db
        .collection('voting_sessions')
        .doc(sessionId)
        .collection('votes')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserVote.fromFirestore(doc.data(), id: doc.id))
          .toList();
    });
  }

  /// Atomically casts or switches a user's vote for [sessionId], updates the
  /// vote tallies, and automatically locks the winning meal into `winning_meals`
  /// the instant strict majority (`>= majorityThreshold`) is reached.
  ///
  /// Also respects pre-existing locks: if a meal is already locked in
  /// `winning_meals/{sessionId}`, returns `alreadyLocked: true` without overwriting.
  Future<VoteCastResult> castVoteAndCheckMajority({
    required String sessionId,
    required UserVote vote,
  }) async {
    if (vote.userId.isEmpty) {
      throw ArgumentError('UserVote.userId cannot be empty');
    }

    final sessionRef = _db.collection('voting_sessions').doc(sessionId);
    final voteRef = sessionRef.collection('votes').doc(vote.userId);

    return _db.runTransaction<VoteCastResult>((tx) async {
      final sessionSnap = await tx.get(sessionRef);
      if (!sessionSnap.exists || sessionSnap.data() == null) {
        throw StateError('No voting session found for $sessionId');
      }

      final session = VotingSession.fromFirestore(
        sessionSnap.data()!,
        id: sessionSnap.id,
      );

      final winDocId = MealPlan.buildDocId(
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
      );
      final winRef = _db.collection('winning_meals').doc(winDocId);
      final winSnap = await tx.get(winRef);

      // Auto-sync: if a meal is already locked for this slot & tier, close vote
      // and return the existing locked meal without overwriting.
      if (winSnap.exists && winSnap.data() != null) {
        final existingPlan =
            MealPlan.fromFirestore(winSnap.data()!, id: winSnap.id);
        if (session.isOpen) {
          tx.update(sessionRef, {
            'status': 'locked',
            'closedAt': Timestamp.fromDate(existingPlan.lockedAt),
            'winningDishName': existingPlan.mainDish,
            'lockSource': existingPlan.lockSource.firestoreValue,
          });
        }
        return VoteCastResult(
          session: session,
          alreadyLocked: true,
          lockedPlan: existingPlan,
        );
      }

      if (!session.isOpen) {
        return VoteCastResult(
          session: session,
          alreadyLocked: true,
        );
      }

      final existingVoteSnap = await tx.get(voteRef);
      int nextDry = session.dryVotes;
      int nextSoup = session.soupVotes;

      if (existingVoteSnap.exists && existingVoteSnap.data() != null) {
        final prevType =
            (existingVoteSnap.data()!['selectedDishType'] as String? ?? '')
                .toLowerCase();
        if (prevType == 'soup' && nextSoup > 0) {
          nextSoup--;
        } else if (prevType == 'dry' && nextDry > 0) {
          nextDry--;
        }
      }

      final newType = vote.selectedDishType.toLowerCase() == 'soup'
          ? 'soup'
          : 'dry';
      if (newType == 'soup') {
        nextSoup++;
      } else {
        nextDry++;
      }

      tx.set(voteRef, vote.toFirestore());

      final now = DateTime.now();
      final soupReachedMajority = nextSoup >= session.majorityThreshold;
      final dryReachedMajority = nextDry >= session.majorityThreshold;

      if (soupReachedMajority || dryReachedMajority) {
        final soupWins = soupReachedMajority && !dryReachedMajority;
        final winningDish = soupWins ? session.soupDish : session.dryDish;
        final winningType = soupWins ? 'soup' : 'dry';

        final lockedPlan = MealPlan(
          id: winDocId,
          date: session.date,
          mealSlot: session.mealSlot,
          tier: session.tier,
          householdId: session.householdId,
          mainDish: winningDish.name,
          sideDish: '',
          mainFamily: winningDish.family.isNotEmpty
              ? winningDish.family
              : winningDish.name,
          chefName: session.createdBy,
          kitchenStatus: KitchenStatus.pending,
          lockSource: LockSource.majorityAutoLock,
          lockedAt: now,
        );

        tx.set(winRef, {
          ...lockedPlan.toFirestore(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        tx.update(sessionRef, {
          'dryVotes': nextDry,
          'soupVotes': nextSoup,
          'status': 'locked',
          'closedAt': Timestamp.fromDate(now),
          'winningDishType': winningType,
          'winningDishName': winningDish.name,
          'lockSource': LockSource.majorityAutoLock.firestoreValue,
        });

        final notifRef = _db.collection('notifications').doc('locked_$winDocId');
        final notif = AppNotification(
          id: 'locked_$winDocId',
          type: 'meal_locked',
          title:
              '${session.tier.displayName} ${session.mealSlot.displayName} Auto-Locked',
          body: '${winningDish.name} won by majority vote',
          householdId: session.householdId,
          date: session.date,
          mealSlot: session.mealSlot,
          tier: session.tier,
          mainDish: winningDish.name,
          sideDish: '',
          chefName: session.createdBy,
          timestamp: now,
        );
        tx.set(notifRef, notif.toFirestore());

        return VoteCastResult(
          session: VotingSession(
            id: session.resolvedId,
            date: session.date,
            mealSlot: session.mealSlot,
            tier: session.tier,
            householdId: session.householdId,
            dryDish: session.dryDish,
            soupDish: session.soupDish,
            dryVotes: nextDry,
            soupVotes: nextSoup,
            eligibleVoterCount: session.eligibleVoterCount,
            majorityThreshold: session.majorityThreshold,
            votingClosesAt: session.votingClosesAt,
            status: 'locked',
            createdBy: session.createdBy,
            createdAt: session.createdAt,
            closedAt: now,
            winningDishType: winningType,
            winningDishName: winningDish.name,
            lockSource: LockSource.majorityAutoLock,
          ),
          autoLockedNow: true,
          lockedPlan: lockedPlan,
        );
      }

      tx.update(sessionRef, {
        'dryVotes': nextDry,
        'soupVotes': nextSoup,
      });

      return VoteCastResult(
        session: VotingSession(
          id: session.resolvedId,
          date: session.date,
          mealSlot: session.mealSlot,
          tier: session.tier,
          householdId: session.householdId,
          dryDish: session.dryDish,
          soupDish: session.soupDish,
          dryVotes: nextDry,
          soupVotes: nextSoup,
          eligibleVoterCount: session.eligibleVoterCount,
          majorityThreshold: session.majorityThreshold,
          votingClosesAt: session.votingClosesAt,
          status: session.status,
          createdBy: session.createdBy,
          createdAt: session.createdAt,
        ),
      );
    });
  }

  /// Spark-plan cutoff auto-lock: if [sessionId] is still open past its
  /// `votingClosesAt` timestamp and has at least 1 vote, atomically closes
  /// the session and locks whichever dish leads.
  Future<MealPlan?> tryAutoCloseExpiredSession(String sessionId) async {
    final sessionRef = _db.collection('voting_sessions').doc(sessionId);

    return _db.runTransaction<MealPlan?>((tx) async {
      final sessionSnap = await tx.get(sessionRef);
      if (!sessionSnap.exists || sessionSnap.data() == null) return null;

      final session = VotingSession.fromFirestore(
        sessionSnap.data()!,
        id: sessionSnap.id,
      );
      final now = DateTime.now();
      if (!session.isExpiredAt(now)) return null;
      if (session.totalVotes == 0) return null;

      final winDocId = MealPlan.buildDocId(
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
      );
      final winRef = _db.collection('winning_meals').doc(winDocId);
      final winSnap = await tx.get(winRef);
      if (winSnap.exists && winSnap.data() != null) {
        tx.update(sessionRef, {
          'status': 'locked',
          'closedAt': Timestamp.fromDate(now),
        });
        return MealPlan.fromFirestore(winSnap.data()!, id: winSnap.id);
      }

      final soupWins = session.soupVotes > session.dryVotes;
      final winningDish = soupWins ? session.soupDish : session.dryDish;
      final winningType = soupWins ? 'soup' : 'dry';

      final plan = MealPlan(
        id: winDocId,
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
        householdId: session.householdId,
        mainDish: winningDish.name,
        sideDish: '',
        mainFamily: winningDish.family.isNotEmpty
            ? winningDish.family
            : winningDish.name,
        chefName: session.createdBy,
        kitchenStatus: KitchenStatus.pending,
        lockSource: LockSource.cutoffAutoLock,
        lockedAt: now,
      );

      tx.set(winRef, {
        ...plan.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(sessionRef, {
        'status': 'closed',
        'closedAt': Timestamp.fromDate(now),
        'winningDishType': winningType,
        'winningDishName': winningDish.name,
        'lockSource': LockSource.cutoffAutoLock.firestoreValue,
      });

      final notifRef = _db.collection('notifications').doc('locked_$winDocId');
      final notif = AppNotification(
        id: 'locked_$winDocId',
        type: 'meal_locked',
        title:
            '${session.tier.displayName} ${session.mealSlot.displayName} Locked (Cutoff)',
        body: '${winningDish.name} won at voting cutoff',
        householdId: session.householdId,
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
        mainDish: winningDish.name,
        sideDish: '',
        chefName: session.createdBy,
        timestamp: now,
      );
      tx.set(notifRef, notif.toFirestore());

      return plan;
    });
  }

  /// Backward-compatible wrapper around [castVoteAndCheckMajority].
  Future<void> castVote({
    required String date,
    required UserVote vote,
  }) async {
    await castVoteAndCheckMajority(sessionId: date, vote: vote);
  }

  /// Manually closes the voting session, tallies votes, and atomically locks in
  /// the winning dish into `winning_meals`.
  Future<MealPlan> closeVotingAndLockWinner({
    required String date,
    MealSlot mealSlot = MealSlot.lunch,
    PlanTier tier = PlanTier.standard,
    String? sessionId,
    String? lockedByChefName,
  }) async {
    final targetSessionId = (sessionId != null && sessionId.isNotEmpty)
        ? sessionId
        : VotingSession.buildSessionId(
            date: date,
            mealSlot: mealSlot,
            tier: tier,
          );
    final sessionRef = _db.collection('voting_sessions').doc(targetSessionId);
    final votesSnap = await sessionRef.collection('votes').get();

    int dryVotes = 0;
    int soupVotes = 0;
    for (final doc in votesSnap.docs) {
      final type =
          (doc.data()['selectedDishType'] as String? ?? '').toLowerCase();
      if (type == 'soup') {
        soupVotes++;
      } else {
        dryVotes++;
      }
    }

    return _db.runTransaction<MealPlan>((tx) async {
      final sessionDoc = await tx.get(sessionRef);
      if (!sessionDoc.exists || sessionDoc.data() == null) {
        throw StateError('No voting session found for $targetSessionId');
      }

      final session =
          VotingSession.fromFirestore(sessionDoc.data()!, id: sessionDoc.id);
      final soupWins = soupVotes > dryVotes;
      final winningDish = soupWins ? session.soupDish : session.dryDish;
      final winningType = soupWins ? 'soup' : 'dry';
      final now = DateTime.now();

      final winDocId = MealPlan.buildDocId(
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
      );

      final plan = MealPlan(
        id: winDocId,
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
        householdId: session.householdId,
        mainDish: winningDish.name,
        sideDish: '',
        mainFamily: winningDish.family.isNotEmpty
            ? winningDish.family
            : winningDish.name,
        chefName: lockedByChefName ?? session.createdBy,
        kitchenStatus: KitchenStatus.pending,
        lockSource: LockSource.chefManual,
        lockedAt: now,
      );

      final winRef = _db.collection('winning_meals').doc(winDocId);
      tx.set(winRef, {
        ...plan.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(sessionRef, {
        'dryVotes': dryVotes,
        'soupVotes': soupVotes,
        'status': 'closed',
        'closedAt': Timestamp.fromDate(now),
        'winningDishType': winningType,
        'winningDishName': winningDish.name,
        'lockSource': LockSource.chefManual.firestoreValue,
      });

      return plan;
    });
  }

  // ---------------------------------------------------------------------------
  // CHOMP Public Poll & User Food Requests
  // (`voting_sessions/{date}_{mealSlot}_{tier}/options/{optionId}`)
  // ---------------------------------------------------------------------------

  /// Streams all options in a public poll sorted by votes desc, then oldest first.
  Stream<List<PollOption>> streamPollOptions(String sessionId) {
    return _db
        .collection('voting_sessions')
        .doc(sessionId)
        .collection('options')
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PollOption.fromFirestore(d.data(), id: d.id))
          .toList();
      list.sort((a, b) {
        if (a.isRemovedByChef != b.isRemovedByChef) {
          return a.isRemovedByChef ? 1 : -1;
        }
        final cmp = b.voteCount.compareTo(a.voteCount);
        if (cmp != 0) return cmp;
        return a.createdAt.compareTo(b.createdAt);
      });
      return list;
    });
  }

  /// Streams the current user's vote document for [sessionId], if any.
  Stream<UserVote?> streamUserVoteForSession({
    required String sessionId,
    required String userId,
  }) {
    if (userId.isEmpty) return Stream.value(null);
    return _db
        .collection('voting_sessions')
        .doc(sessionId)
        .collection('votes')
        .doc(userId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserVote.fromFirestore(doc.data()!, id: doc.id);
    });
  }

  /// Ensures a public poll session document exists for `{date}_{mealSlot}_{tier}`.
  Future<VotingSession> ensurePublicPollSession({
    String? date,
    required MealSlot mealSlot,
    required PlanTier tier,
    String householdId = 'dish_family',
    String createdBy = 'CHOMP Poll',
    DateTime? votingClosesAt,
  }) async {
    final targetDate = date ?? todayString;
    final sessionId = VotingSession.buildSessionId(
      date: targetDate,
      mealSlot: mealSlot,
      tier: tier,
    );
    final ref = _db.collection('voting_sessions').doc(sessionId);
    final existing = await ref.get();
    if (existing.exists && existing.data() != null) {
      return VotingSession.fromFirestore(existing.data()!, id: existing.id);
    }

    final parsedDate = DateTime.tryParse(targetDate) ?? DateTime.now();
    final eligibleCount = await computeEligibleVoterCount(
      date: targetDate,
      mealSlot: mealSlot,
      householdId: householdId,
    );
    final threshold = VotingSession.computeMajorityThreshold(eligibleCount);
    final now = DateTime.now();
    final defaultCutoff = mealSlot.defaultCutoffForDate(parsedDate);
    // If a poll is opened after today's standard cutoff (e.g. evening/late test),
    // keep it open for 2 hours instead of immediately expiring.
    final resolvedClosesAt = votingClosesAt ??
        (now.isBefore(defaultCutoff)
            ? defaultCutoff
            : now.add(const Duration(hours: 2)));

    final session = VotingSession(
      id: sessionId,
      date: targetDate,
      mealSlot: mealSlot,
      tier: tier,
      householdId: householdId,
      dryDish: const ShortlistDish(id: '', name: ''),
      soupDish: const ShortlistDish(id: '', name: ''),
      eligibleVoterCount: eligibleCount,
      majorityThreshold: threshold,
      votingClosesAt: resolvedClosesAt,
      status: 'open',
      createdBy: createdBy,
      createdAt: now,
      isPublicPoll: true,
    );

    await ref.set(session.toFirestore(), SetOptions(merge: true));
    return session;
  }

  /// Submits a user food request (from the Chef's menu or free-text) straight
  /// into the public poll for `{date}_{mealSlot}_{tier}`.
  ///
  /// - If a matching active option already exists (case/whitespace-insensitive),
  ///   casts/switches the user's vote to that option instead of duplicating.
  /// - Otherwise enforces [maxRequestsPerUser] active requests per user per poll,
  ///   creates the option, and casts the requester's vote atomically.
  Future<FoodRequestResult> submitFoodRequest({
    String? date,
    required MealSlot mealSlot,
    required PlanTier tier,
    required String dishName,
    String? dishId,
    String notes = '',
    required String requesterId,
    required String requesterName,
    String householdId = 'dish_family',
    bool isChefPick = false,
    int maxRequestsPerUser = 2,
  }) async {
    final cleanedName = dishName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanedName.isEmpty) {
      throw ArgumentError('Please enter or select a dish name.');
    }

    final session = await ensurePublicPollSession(
      date: date,
      mealSlot: mealSlot,
      tier: tier,
      householdId: householdId,
      createdBy: requesterName,
    );

    if (!session.isOpen) {
      throw StateError('Voting for this meal slot is already locked.');
    }

    final sessionId = session.resolvedId;
    final optionsCol = _db
        .collection('voting_sessions')
        .doc(sessionId)
        .collection('options');
    final existingSnap = await optionsCol.get();
    final existingOptions = existingSnap.docs
        .map((d) => PollOption.fromFirestore(d.data(), id: d.id))
        .toList();

    final targetNorm = PollOption.normalizeDishName(cleanedName);
    for (final opt in existingOptions) {
      if (opt.isActive && opt.normalizedName == targetNorm) {
        final voteRes = await castPublicPollVote(
          sessionId: sessionId,
          optionId: opt.id,
          userId: requesterId,
          userName: requesterName,
        );
        return FoodRequestResult(
          sessionId: sessionId,
          option: opt.copyWith(voteCount: voteRes.newOptionVoteCount),
          wasDuplicateUpvoted: true,
          autoLockedNow: voteRes.autoLockedNow,
          lockedPlan: voteRes.lockedPlan,
        );
      }
    }

    final userRequestCount = existingOptions
        .where((o) => o.isActive && o.requestedById == requesterId)
        .length;
    if (userRequestCount >= maxRequestsPerUser) {
      throw StateError(
        'You can only request up to $maxRequestsPerUser dishes per meal slot.',
      );
    }

    final newDoc = optionsCol.doc();
    final newOption = PollOption(
      id: newDoc.id,
      dishName: cleanedName,
      normalizedName: targetNorm,
      dishId: dishId,
      requestedById: requesterId,
      requestedByName: requesterName,
      notes: notes.trim(),
      voteCount: 0,
      isChefPick: isChefPick,
      createdAt: DateTime.now(),
    );
    await newDoc.set(newOption.toFirestore());

    final voteRes = await castPublicPollVote(
      sessionId: sessionId,
      optionId: newOption.id,
      userId: requesterId,
      userName: requesterName,
    );

    return FoodRequestResult(
      sessionId: sessionId,
      option: newOption.copyWith(voteCount: voteRes.newOptionVoteCount),
      wasDuplicateUpvoted: false,
      autoLockedNow: voteRes.autoLockedNow,
      lockedPlan: voteRes.lockedPlan,
    );
  }

  /// Atomically casts or switches a user's vote on a public poll option.
  ///
  /// Enforces 1 active vote per user (`votes/{userId}`). If the option reaches
  /// `majorityThreshold`, automatically locks the poll, writes the winner into
  /// `winning_meals/{sessionId}`, and broadcasts a household notification.
  Future<PublicPollVoteResult> castPublicPollVote({
    required String sessionId,
    required String optionId,
    required String userId,
    required String userName,
  }) async {
    final sessionRef = _db.collection('voting_sessions').doc(sessionId);
    final optionRef = sessionRef.collection('options').doc(optionId);
    final voteRef = sessionRef.collection('votes').doc(userId);

    return _db.runTransaction<PublicPollVoteResult>((tx) async {
      final sessionSnap = await tx.get(sessionRef);
      if (!sessionSnap.exists || sessionSnap.data() == null) {
        throw StateError('Voting session $sessionId does not exist.');
      }
      final session =
          VotingSession.fromFirestore(sessionSnap.data()!, id: sessionSnap.id);

      if (!session.isOpen) {
        return PublicPollVoteResult(
          sessionId: sessionId,
          optionId: optionId,
          alreadyLocked: true,
        );
      }

      final optionSnap = await tx.get(optionRef);
      if (!optionSnap.exists || optionSnap.data() == null) {
        throw StateError('Poll option no longer exists.');
      }
      final option =
          PollOption.fromFirestore(optionSnap.data()!, id: optionSnap.id);
      if (option.isRemovedByChef) {
        throw StateError('This dish was removed by the chef.');
      }

      final existingVoteSnap = await tx.get(voteRef);
      String? prevOptionId;
      DocumentSnapshot<Map<String, dynamic>>? prevOptionSnap;
      if (existingVoteSnap.exists && existingVoteSnap.data() != null) {
        final prevVote = UserVote.fromFirestore(
          existingVoteSnap.data()!,
          id: existingVoteSnap.id,
        );
        prevOptionId = prevVote.optionId;
        if (prevOptionId == optionId) {
          return PublicPollVoteResult(
            sessionId: sessionId,
            optionId: optionId,
            newOptionVoteCount: option.voteCount,
          );
        }
        if (prevOptionId.isNotEmpty) {
          prevOptionSnap =
              await tx.get(sessionRef.collection('options').doc(prevOptionId));
        }
      }

      final now = DateTime.now();
      final newVoteCount = option.voteCount + 1;

      if (prevOptionId != null &&
          prevOptionId.isNotEmpty &&
          prevOptionSnap != null &&
          prevOptionSnap.exists &&
          prevOptionSnap.data() != null) {
        final prevCount = (prevOptionSnap.data()!['voteCount'] as num?)?.toInt() ?? 0;
        tx.update(prevOptionSnap.reference, {
          'voteCount': prevCount > 0 ? prevCount - 1 : 0,
        });
      }

      tx.update(optionRef, {'voteCount': newVoteCount});

      final vote = UserVote(
        userId: userId,
        userName: userName,
        optionId: optionId,
        selectedDishId: option.dishId ?? optionId,
        selectedDishName: option.dishName,
        selectedDishType: 'poll',
        votedAt: now,
      );
      tx.set(voteRef, vote.toFirestore());

      final bool reachedMajority = newVoteCount >= session.majorityThreshold;
      MealPlan? lockedPlan;

      if (reachedMajority) {
        final winDocId = MealPlan.buildDocId(
          date: session.date,
          mealSlot: session.mealSlot,
          tier: session.tier,
        );
        lockedPlan = MealPlan(
          id: winDocId,
          date: session.date,
          mealSlot: session.mealSlot,
          tier: session.tier,
          householdId: session.householdId,
          mainDish: option.dishName,
          sideDish: '',
          mainFamily: option.dishName,
          chefName: option.requestedByName,
          kitchenStatus: KitchenStatus.pending,
          lockSource: LockSource.majorityAutoLock,
          lockedAt: now,
        );

        final winRef = _db.collection('winning_meals').doc(winDocId);
        tx.set(winRef, {
          ...lockedPlan.toFirestore(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        tx.update(sessionRef, {
          'status': 'locked',
          'closedAt': Timestamp.fromDate(now),
          'winningDishType': 'poll',
          'winningOptionId': optionId,
          'winningDishName': option.dishName,
          'lockSource': LockSource.majorityAutoLock.firestoreValue,
          'needsTieBreak': false,
        });

        final notifRef = _db.collection('notifications').doc();
        tx.set(notifRef, {
          'type': 'poll_locked',
          'title': '${session.mealSlot.displayName} Meal Auto-Locked!',
          'body': '${option.dishName} won the public poll ($newVoteCount votes).',
          'date': session.date,
          'mealSlot': session.mealSlot.name,
          'tier': session.tier.name,
          'householdId': session.householdId,
          'mainDish': option.dishName,
          'sideDish': '',
          'chefName': option.requestedByName,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return PublicPollVoteResult(
        sessionId: sessionId,
        optionId: optionId,
        newOptionVoteCount: newVoteCount,
        autoLockedNow: reachedMajority,
        lockedPlan: lockedPlan,
      );
    });
  }

  /// Allows a requester to withdraw/delete their own poll option as long as
  /// the poll is still open and no other user has voted for it (`voteCount <= 1`).
  Future<void> withdrawOwnPollOption({
    required String sessionId,
    required String optionId,
    required String userId,
  }) async {
    final sessionRef = _db.collection('voting_sessions').doc(sessionId);
    final optionRef = sessionRef.collection('options').doc(optionId);
    final voteRef = sessionRef.collection('votes').doc(userId);

    await _db.runTransaction<void>((tx) async {
      final sessionSnap = await tx.get(sessionRef);
      if (!sessionSnap.exists || sessionSnap.data() == null) return;
      final session =
          VotingSession.fromFirestore(sessionSnap.data()!, id: sessionSnap.id);
      if (!session.isOpen) {
        throw StateError('Poll is already locked and cannot be modified.');
      }

      final optionSnap = await tx.get(optionRef);
      if (!optionSnap.exists || optionSnap.data() == null) return;
      final option =
          PollOption.fromFirestore(optionSnap.data()!, id: optionSnap.id);
      if (option.requestedById != userId) {
        throw StateError('Only the requester can withdraw this dish.');
      }
      if (option.voteCount > 1) {
        throw StateError(
          'Cannot withdraw — other users have already voted for this dish.',
        );
      }

      final voteSnap = await tx.get(voteRef);
      if (voteSnap.exists && voteSnap.data() != null) {
        final vote = UserVote.fromFirestore(voteSnap.data()!, id: voteSnap.id);
        if (vote.optionId == optionId) {
          tx.delete(voteRef);
        }
      }
      tx.delete(optionRef);
    });
  }

  /// Chef moderation: removes an unavailable option from a public poll and
  /// notifies the household.
  Future<void> chefRemovePollOption({
    required String sessionId,
    required String optionId,
    required String chefName,
    String reason = 'Ingredients unavailable',
  }) async {
    final optionRef = _db
        .collection('voting_sessions')
        .doc(sessionId)
        .collection('options')
        .doc(optionId);
    final snap = await optionRef.get();
    if (!snap.exists || snap.data() == null) return;
    final option = PollOption.fromFirestore(snap.data()!, id: snap.id);

    await optionRef.update({
      'isRemovedByChef': true,
      'removedReason': reason,
    });

    try {
      await _db.collection('notifications').add({
        'type': 'poll_option_removed',
        'title': 'Dish Removed from Poll',
        'body': '$chefName removed ${option.dishName}: $reason',
        'mainDish': option.dishName,
        'sideDish': '',
        'chefName': chefName,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Locks a public poll with [optionId] as the winning meal (used for Chef
  /// manual lock, tie-breaking, or cutoff auto-lock) and syncs `winning_meals`.
  Future<MealPlan> chefLockPublicPollWinner({
    required String sessionId,
    required String optionId,
    required String chefName,
    LockSource lockSource = LockSource.chefManual,
  }) async {
    final sessionRef = _db.collection('voting_sessions').doc(sessionId);
    final optionRef = sessionRef.collection('options').doc(optionId);

    return _db.runTransaction<MealPlan>((tx) async {
      final sessionSnap = await tx.get(sessionRef);
      if (!sessionSnap.exists || sessionSnap.data() == null) {
        throw StateError('Voting session $sessionId does not exist.');
      }
      final session =
          VotingSession.fromFirestore(sessionSnap.data()!, id: sessionSnap.id);

      final optionSnap = await tx.get(optionRef);
      if (!optionSnap.exists || optionSnap.data() == null) {
        throw StateError('Selected poll option does not exist.');
      }
      final option =
          PollOption.fromFirestore(optionSnap.data()!, id: optionSnap.id);

      final now = DateTime.now();
      final winDocId = MealPlan.buildDocId(
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
      );

      final plan = MealPlan(
        id: winDocId,
        date: session.date,
        mealSlot: session.mealSlot,
        tier: session.tier,
        householdId: session.householdId,
        mainDish: option.dishName,
        sideDish: '',
        mainFamily: option.dishName,
        chefName: chefName,
        kitchenStatus: KitchenStatus.pending,
        lockSource: lockSource,
        lockedAt: now,
      );

      final winRef = _db.collection('winning_meals').doc(winDocId);
      tx.set(winRef, {
        ...plan.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(sessionRef, {
        'status': 'locked',
        'closedAt': Timestamp.fromDate(now),
        'winningDishType': 'poll',
        'winningOptionId': optionId,
        'winningDishName': option.dishName,
        'lockSource': lockSource.firestoreValue,
        'needsTieBreak': false,
      });

      final notifRef = _db.collection('notifications').doc();
      tx.set(notifRef, {
        'type': 'poll_locked',
        'title': '${session.mealSlot.displayName} Meal Locked!',
        'body': '${option.dishName} is locked in by $chefName.',
        'date': session.date,
        'mealSlot': session.mealSlot.name,
        'tier': session.tier.name,
        'householdId': session.householdId,
        'mainDish': option.dishName,
        'sideDish': '',
        'chefName': chefName,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return plan;
    });
  }

  /// Checks if a public poll has passed its cutoff time.
  ///
  /// - If there is a single clear leader, auto-locks it into `winning_meals`.
  /// - If there is a tie, flags `needsTieBreak: true` for the Chef.
  Future<MealPlan?> tryAutoLockPublicPollAtCutoff(String sessionId) async {
    final sessionRef = _db.collection('voting_sessions').doc(sessionId);
    final sessionSnap = await sessionRef.get();
    if (!sessionSnap.exists || sessionSnap.data() == null) return null;

    final session =
        VotingSession.fromFirestore(sessionSnap.data()!, id: sessionSnap.id);
    if (!session.isExpiredAt(DateTime.now())) return null;

    final optionsSnap = await sessionRef.collection('options').get();
    final options = optionsSnap.docs
        .map((d) => PollOption.fromFirestore(d.data(), id: d.id))
        .toList();

    final resolution = PublicPollCutoffResolution.resolveAtCutoff(options);
    if (resolution.hasClearWinner) {
      return chefLockPublicPollWinner(
        sessionId: sessionId,
        optionId: resolution.winner!.id,
        chefName: session.createdBy,
        lockSource: LockSource.cutoffAutoLock,
      );
    }
    if (resolution.isTie && !session.needsTieBreak) {
      await sessionRef.update({'needsTieBreak': true});
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Notifications (`notifications`) — 24-Hour Live Feed
  // ---------------------------------------------------------------------------

  /// Streams notifications created within [window] (default 24 hours),
  /// sorted newest first.
  Stream<List<AppNotification>> streamRecentNotifications({
    String householdId = 'dish_family',
    Duration window = const Duration(hours: 24),
  }) {
    final cutoff = DateTime.now().subtract(window);
    return _db
        .collection('notifications')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(cutoff))
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => AppNotification.fromFirestore(doc.data(), id: doc.id))
          .where((n) => n.householdId == householdId)
          .toList();
    });
  }

  /// Marks a Firestore notification as read by [chefId].
  Future<void> markNotificationRead({
    required String notificationId,
    required String chefId,
  }) async {
    try {
      await _db.collection('notifications').doc(notificationId).update({
        'readBy': FieldValue.arrayUnion([chefId]),
      });
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Lockout / History Tracking
  // ---------------------------------------------------------------------------

  /// Fetches the dish and family names that won in the last 8 calendar days
  /// (strictly greater than `today - 8 days`, so dishes unlock on day 9).
  Future<List<String>> getRecentWinningDishNames({PlanTier? tier}) async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 8));
      final cutoffStr = _dateFmt.format(cutoff);

      Query<Map<String, dynamic>> query = _db
          .collection('winning_meals')
          .where('date', isGreaterThan: cutoffStr);

      if (tier != null) {
        query = query.where('tier', isEqualTo: tier.name);
      }

      final snapshot = await query.get();

      final names = <String>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final mainDish = (data['mainDish'] as String?)?.trim() ?? '';
        final sideDish = (data['sideDish'] as String?)?.trim() ?? '';
        final mainFamily = (data['mainFamily'] as String?)?.trim() ?? '';
        final sideFamily = (data['sideFamily'] as String?)?.trim() ?? '';
        if (mainDish.isNotEmpty) names.add(mainDish);
        if (sideDish.isNotEmpty) names.add(sideDish);
        if (mainFamily.isNotEmpty) names.add(mainFamily);
        if (sideFamily.isNotEmpty) names.add(sideFamily);
      }
      return names;
    } catch (_) {
      return [];
    }
  }

  /// Fetches the most recent winning variation for each dish family.
  Future<Map<String, String>> getMostRecentWinningVariationsByFamily() async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 60));
      final cutoffStr = _dateFmt.format(cutoff);

      final snapshot = await _db
          .collection('winning_meals')
          .where('date', isGreaterThanOrEqualTo: cutoffStr)
          .orderBy('date', descending: true)
          .get();

      final result = <String, String>{};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final mainDish = (data['mainDish'] as String?)?.trim();
        final mainFamily = ((data['mainFamily'] as String?) ?? mainDish)?.trim();
        if (mainDish != null &&
            mainDish.isNotEmpty &&
            mainFamily != null &&
            mainFamily.isNotEmpty) {
          final key = mainFamily.toLowerCase();
          if (!result.containsKey(key)) {
            result[key] = mainDish;
          }
        }

        final sideDish = (data['sideDish'] as String?)?.trim();
        final sideFamily = ((data['sideFamily'] as String?) ?? sideDish)?.trim();
        if (sideDish != null &&
            sideDish.isNotEmpty &&
            sideFamily != null &&
            sideFamily.isNotEmpty) {
          final key = sideFamily.toLowerCase();
          if (!result.containsKey(key)) {
            result[key] = sideDish;
          }
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  /// Saves the winning meal combo for today with family metadata.
  Future<void> saveWinningMeal({
    required String mainDish,
    required String sideDish,
    String? mainFamily,
    String? sideFamily,
  }) async {
    try {
      final date = todayString;
      await _db.collection('winning_meals').doc(date).set({
        'date': date,
        'mainDish': mainDish,
        'sideDish': sideDish,
        'mainFamily': mainFamily ?? mainDish,
        'sideFamily': sideFamily ?? sideDish,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Dishes Catalog CRUD & Management
  // ---------------------------------------------------------------------------

  /// Streams dishes with optional filtering by [tier] and [onlyActive].
  Stream<List<Dish>> streamDishes({
    PlanTier? tier,
    bool onlyActive = false,
  }) {
    return _db.collection('dishes').snapshots().map((snapshot) {
      var dishes = snapshot.docs.map((doc) {
        return Dish.fromFirestore(doc.data(), id: doc.id);
      }).toList();

      if (onlyActive) {
        dishes = dishes.where((d) => d.isActive).toList();
      }

      if (tier != null) {
        dishes = dishes.where((d) => d.tiers.contains(tier)).toList();
      }

      dishes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return dishes;
    });
  }

  /// One-time fetch of dishes with optional filtering.
  Future<List<Dish>> getDishes({
    PlanTier? tier,
    bool onlyActive = true,
  }) async {
    final snapshot = await _db.collection('dishes').get();
    var dishes = snapshot.docs.map((doc) {
      return Dish.fromFirestore(doc.data(), id: doc.id);
    }).toList();

    if (onlyActive) {
      dishes = dishes.where((d) => d.isActive).toList();
    }

    if (tier != null) {
      dishes = dishes.where((d) => d.tiers.contains(tier)).toList();
    }

    dishes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return dishes;
  }

  /// Adds a new dish to Firestore. Returns the generated document ID.
  Future<String> addDish(Dish dish) async {
    final docRef = _db.collection('dishes').doc();
    final toSave = dish.copyWith(id: docRef.id);
    await docRef.set(toSave.toFirestore());
    return docRef.id;
  }

  /// Updates an existing dish document.
  Future<void> updateDish(Dish dish) async {
    if (dish.id.isEmpty) {
      throw ArgumentError('Cannot update dish without a valid id');
    }
    await _db.collection('dishes').doc(dish.id).update(dish.toFirestore());
  }

  /// Toggles the active status of a dish.
  Future<void> toggleDishActive(String dishId, bool isActive) async {
    await _db.collection('dishes').doc(dishId).update({
      'isActive': isActive,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  /// Deletes a dish by ID.
  Future<void> deleteDish(String dishId) async {
    await _db.collection('dishes').doc(dishId).delete();
  }

  /// Batch imports a list of dishes into Firestore.
  /// Merges by name (case-insensitive) so existing dishes aren't duplicated.
  Future<int> importDishes(List<Dish> newDishes, {PlanTier? defaultTier}) async {
    if (newDishes.isEmpty) return 0;

    final existingSnapshot = await _db.collection('dishes').get();
    final existingMap = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final doc in existingSnapshot.docs) {
      final name = (doc.data()['name'] ?? '').toString().trim().toLowerCase();
      if (name.isNotEmpty) {
        existingMap[name] = doc;
      }
    }

    int count = 0;
    var batch = _db.batch();
    int opsInBatch = 0;

    for (final dish in newDishes) {
      final key = dish.name.trim().toLowerCase();
      if (key.isEmpty) continue;

      final existingDoc = existingMap[key];
      final targetTier = defaultTier ??
          (dish.tiers.isNotEmpty ? dish.tiers.first : PlanTier.standard);

      if (existingDoc != null) {
        final existingTiersRaw =
            existingDoc.data()?['tiers'] as List<dynamic>? ?? [];
        final existingTiers = existingTiersRaw.map((e) => e.toString()).toSet();
        existingTiers.add(targetTier.name);

        batch.update(existingDoc.reference, {
          'tiers': existingTiers.toList(),
          'category': dish.category,
          'family': dish.family.isNotEmpty
              ? dish.family
              : (existingDoc.data()?['family'] ?? ''),
          'updatedAt': DateTime.now().toIso8601String(),
        });
      } else {
        final docRef = _db.collection('dishes').doc();
        final toSave = dish.copyWith(
          id: docRef.id,
          tiers: [targetTier],
        );
        batch.set(docRef, toSave.toFirestore());
      }

      count++;
      opsInBatch++;

      if (opsInBatch >= 400) {
        await batch.commit();
        batch = _db.batch();
        opsInBatch = 0;
      }
    }

    if (opsInBatch > 0) {
      await batch.commit();
    }

    return count;
  }

  // ---------------------------------------------------------------------------
  // Read-Only Pantry Inventory Stream (Synced with CHOMP Kitchen)
  // ---------------------------------------------------------------------------

  /// Streams all kitchen stock/ingredients from `pantry_items` in real time.
  Stream<List<PantryItem>> streamPantryItems() {
    return _db.collection('pantry_items').snapshots().map((snap) {
      final list = snap.docs
          .map((d) => PantryItem.fromFirestore(d.data(), id: d.id))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  static bool _premiumMenuSeeded = false;
  static bool _standardIlonggoSeeded = false;
  static bool _fastFoodSeeded = false;

  /// Ensures the curated **Filipino Fast Food** dishes (`FastFoodMenu.dishes`)
  /// exist in Firestore `dishes` for the `PlanTier.fastFood` Spinner.
  Future<int> seedFastFoodDishesIfNeeded() async {
    if (_fastFoodSeeded) return 0;
    try {
      final snap = await _db.collection('dishes').get();
      final byId = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      final byName = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final doc in snap.docs) {
        byId[doc.id] = doc;
        final name = (doc.data()['name'] as String? ?? '').trim().toLowerCase();
        if (name.isNotEmpty) byName[name] = doc;
      }

      final batch = _db.batch();
      int changed = 0;
      for (final dish in FastFoodMenu.dishes) {
        final normName = dish.name.trim().toLowerCase();
        final existing = byId[dish.id] ?? byName[normName];
        if (existing != null) {
          final tiers = ((existing.data()?['tiers'] as List<dynamic>?) ?? [])
              .map((e) => e.toString())
              .toSet();
          if (!tiers.contains(PlanTier.fastFood.name)) {
            tiers.add(PlanTier.fastFood.name);
            batch.update(existing.reference, {'tiers': tiers.toList()});
            changed++;
          }
          continue;
        }
        batch.set(_db.collection('dishes').doc(dish.id), dish.toFirestore());
        changed++;
      }
      if (changed > 0) {
        await batch.commit();
      }
      _fastFoodSeeded = true;
      return changed;
    } catch (e) {
      debugPrint('FirestoreService.seedFastFoodDishesIfNeeded failed: $e');
      return 0;
    }
  }

  /// Ensures the curated **Ilonggo Standard** dishes (`IlonggoStandardMenu.dishes`)
  /// exist in Firestore `dishes` for the `PlanTier.standard` Spinner.
  ///
  /// Idempotent & non-destructive: if a dish with the same name already exists
  /// (e.g. in Premium), appends `PlanTier.standard` to its `tiers` array rather
  /// than duplicating it.
  Future<int> seedIlonggoStandardDishesIfNeeded() async {
    if (_standardIlonggoSeeded) return 0;
    try {
      final snap = await _db.collection('dishes').get();
      final byId = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      final byName = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final doc in snap.docs) {
        byId[doc.id] = doc;
        final name = (doc.data()['name'] as String? ?? '').trim().toLowerCase();
        if (name.isNotEmpty) byName[name] = doc;
      }

      final batch = _db.batch();
      int changed = 0;
      for (final dish in IlonggoStandardMenu.dishes) {
        final normName = dish.name.trim().toLowerCase();
        final existing = byId[dish.id] ?? byName[normName];
        if (existing != null) {
          final tiers = ((existing.data()?['tiers'] as List<dynamic>?) ?? [])
              .map((e) => e.toString())
              .toSet();
          if (!tiers.contains(PlanTier.standard.name)) {
            tiers.add(PlanTier.standard.name);
            batch.update(existing.reference, {'tiers': tiers.toList()});
            changed++;
          }
          continue;
        }
        batch.set(
          _db.collection('dishes').doc(dish.id),
          dish.toFirestore(),
        );
        changed++;
      }
      if (changed > 0) {
        await batch.commit();
      }
      _standardIlonggoSeeded = true;
      return changed;
    } catch (e) {
      debugPrint('FirestoreService.seedIlonggoStandardDishesIfNeeded failed: $e');
      return 0;
    }
  }

  /// Ensures the curated, kitchen-servable **Filipino Premium** dishes
  /// (`FilipinoPremiumMenu.dishes`) exist in Firestore `dishes` for the
  /// `PlanTier.premium` Spinner.
  ///
  /// Idempotent & non-destructive: skips any dish that already exists by ID or
  /// normalized name so Chef edits or deactivations are never overwritten.
  Future<int> seedFilipinoPremiumDishesIfNeeded() async {
    if (_premiumMenuSeeded) return 0;
    try {
      final snap = await _db.collection('dishes').get();
      final existingIds = snap.docs.map((d) => d.id).toSet();
      final existingNames = snap.docs
          .map((d) => (d.data()['name'] as String? ?? '').trim().toLowerCase())
          .where((n) => n.isNotEmpty)
          .toSet();

      final batch = _db.batch();
      int added = 0;
      for (final dish in FilipinoPremiumMenu.dishes) {
        final normName = dish.name.trim().toLowerCase();
        if (existingIds.contains(dish.id) || existingNames.contains(normName)) {
          continue;
        }
        batch.set(
          _db.collection('dishes').doc(dish.id),
          dish.toFirestore(),
        );
        added++;
      }
      if (added > 0) {
        await batch.commit();
      }
      _premiumMenuSeeded = true;
      return added;
    } catch (e) {
      debugPrint('FirestoreService.seedFilipinoPremiumDishesIfNeeded failed: $e');
      return 0;
    }
  }

  // ---------------------------------------------------------------------------
  // Chomp User Sync: Household Members, Cooking Status, Kitchen Updates & Voting
  // ---------------------------------------------------------------------------

  /// Streams all household members (allergens & eatingLunch/eatingDinner headcount).
  Stream<List<HouseholdMember>> streamHouseholdMembers() {
    return _db.collection('household_members').snapshots().map((snap) {
      return snap.docs
          .map((doc) => HouseholdMember.fromFirestore(doc.data(), uid: doc.id))
          .toList();
    });
  }

  /// Writes a notification to `kitchen_updates` for Chomp User's bell & sheet.
  Future<void> addKitchenUpdate({
    required String title,
    required String body,
    required String type, // 'cooking' | 'locked' | 'chef_clock_in' | 'unlocked'
  }) async {
    try {
      await _db.collection('kitchen_updates').add({
        'title': title,
        'body': body,
        'type': type,
        'createdAt': DateTime.now().toIso8601String(),
        'readBy': <String>[],
      });
    } catch (_) {}
  }

  /// Updates `cookingStatus` ("cooking" | "ready") and `mealSlot` ("lunch" | "dinner")
  /// on today's `winning_meals` docs and posts a `kitchen_updates` alert.
  Future<void> updateTodayCookingStatus({
    required String cookingStatus,
    required String mealSlot,
    required String chefName,
  }) async {
    final slotLower = mealSlot.toLowerCase();
    final today = todayString;
    final snap = await _db
        .collection('winning_meals')
        .where('date', isEqualTo: today)
        .get();

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.set(
        doc.reference,
        {
          'cookingStatus': cookingStatus,
          'mealSlot': slotLower,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );
    }
    if (snap.docs.isNotEmpty) {
      await batch.commit();
    }

    final isReady = cookingStatus == 'ready';
    await addKitchenUpdate(
      title: isReady ? '$mealSlot is Ready!' : '$mealSlot is Cooking',
      body: isReady
          ? '$chefName finished preparing $mealSlot. Time to eat!'
          : '$chefName started cooking $mealSlot.',
      type: 'cooking',
    );
  }

  /// Closes today's voting session (`status: "closed"`), locks the winning dish
  /// into `winning_meals` + `meal_plans`, and notifies Chomp User.
  Future<void> closeTodayVotingAndLockWinner({
    required String winningDishName,
    required String chefName,
    required String mealSlot,
    PlanTier tier = PlanTier.standard,
  }) async {
    final today = todayString;
    final slotLower = mealSlot.toLowerCase();
    final now = DateTime.now();

    final sessionRef = _db.collection('voting_sessions').doc(today);
    await sessionRef.set(
      {
        'date': today,
        'status': 'closed',
        'closedAt': Timestamp.fromDate(now),
        'winningDishName': winningDishName,
        'lockedBy': chefName,
      },
      SetOptions(merge: true),
    );

    final docId = '${today}_${tier.name}';
    final payload = {
      'date': today,
      'tier': tier.name,
      'mainDish': winningDishName,
      'sideDish': '',
      'mainFamily': winningDishName,
      'chefName': chefName,
      'mealSlot': slotLower,
      'cookingStatus': 'requested',
      'lockedAt': now.toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _db.collection('winning_meals').doc(docId).set(payload, SetOptions(merge: true));
    await _db.collection('meal_plans').doc(docId).set(payload, SetOptions(merge: true));

    await addKitchenUpdate(
      title: 'Voting Closed — Winner Locked In!',
      body: '$winningDishName won for $mealSlot and was locked in by $chefName.',
      type: 'locked',
    );
  }

  // ---------------------------------------------------------------------------
  // Household Tasks (`household_tasks/{taskId}` — VIP Admin & Chefs Live Sync)
  // ---------------------------------------------------------------------------

  Stream<List<HouseholdTask>> streamHouseholdTasks() {
    return _db
        .collection('household_tasks')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => HouseholdTask.fromFirestore(doc)).toList());
  }

  Future<String> addHouseholdTask(HouseholdTask task) async {
    final docRef = _db.collection('household_tasks').doc();
    await docRef.set(task.toMap());

    // Notify assigned chef(s) in the app notification feed
    try {
      await _db.collection('notifications').add({
        'type': 'task_assigned',
        'title': 'New Task: ${task.title}',
        'body':
            'Assigned to ${task.assignedToName} by ${task.assignedByName} (${task.badgeLabel})',
        'chefName': task.assignedByName,
        'createdAt': FieldValue.serverTimestamp(),
        'readBy': <String>[],
      });
    } catch (_) {}

    return docRef.id;
  }

  Future<void> updateHouseholdTask(HouseholdTask task) async {
    await _db
        .collection('household_tasks')
        .doc(task.id)
        .set(task.toMap(), SetOptions(merge: true));
  }

  Future<void> toggleHouseholdTaskCompletion(
    String taskId, {
    required bool isCompleted,
    String? completedById,
    String? completedByName,
    String? taskTitle,
  }) async {
    await _db.collection('household_tasks').doc(taskId).update({
      'isCompleted': isCompleted,
      'completedAt': isCompleted ? Timestamp.fromDate(DateTime.now()) : null,
      'completedById': isCompleted ? completedById : null,
      'completedByName': isCompleted ? completedByName : null,
    });

    if (isCompleted && taskTitle != null && completedByName != null) {
      try {
        await _db.collection('notifications').add({
          'type': 'task_completed',
          'title': 'Task Completed: $taskTitle',
          'body': '$completedByName marked "$taskTitle" as done.',
          'chefName': completedByName,
          'createdAt': FieldValue.serverTimestamp(),
          'readBy': <String>[],
        });
      } catch (_) {}
    }
  }

  Future<void> deleteHouseholdTask(String taskId) async {
    await _db.collection('household_tasks').doc(taskId).delete();
  }
}
