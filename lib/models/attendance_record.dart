import 'package:cloud_firestore/cloud_firestore.dart';
import 'meal_slot.dart';

/// Shift type selected on the Clock-in screen and Calendar tab.
enum ShiftType {
  fullDay,
  halfDay;

  String get firestoreValue {
    switch (this) {
      case ShiftType.fullDay:
        return 'full_day';
      case ShiftType.halfDay:
        return 'half_day';
    }
  }

  String get displayName {
    switch (this) {
      case ShiftType.fullDay:
        return 'Full Day';
      case ShiftType.halfDay:
        return 'Half Day';
    }
  }

  String get calendarLabel {
    switch (this) {
      case ShiftType.fullDay:
        return 'Full Time';
      case ShiftType.halfDay:
        return 'Half Day';
    }
  }

  static ShiftType fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'half_day':
      case 'halfday':
      case 'half day':
        return ShiftType.halfDay;
      case 'full_day':
      case 'fullday':
      case 'full day':
      case 'full_time':
      default:
        return ShiftType.fullDay;
    }
  }
}

/// Daily attendance record stored in Firestore at `attendance/{chefId}_{date}`.
///
/// Powers the Clock-in screen, the monthly Calendar view (Full Time / Half Day
/// dots + tap-to-toggle), Profile Daily Time In status, and shift-aware
/// eligible-voter counts for Lunch/Dinner voting sessions.
class AttendanceRecord {
  final String id;
  final String chefId;
  final String chefName;
  final String householdId;
  final String date; // yyyy-MM-dd
  final ShiftType shiftType;
  final MealSlot? halfDaySlot; // Optional slot for half-day shifts (default lunch)
  final DateTime clockedInAt;
  final DateTime updatedAt;

  const AttendanceRecord({
    this.id = '',
    required this.chefId,
    required this.chefName,
    this.householdId = 'dish_family',
    required this.date,
    required this.shiftType,
    this.halfDaySlot,
    required this.clockedInAt,
    required this.updatedAt,
  });

  static String buildDocId(String chefId, String date) => '${chefId}_$date';

  String get resolvedId => id.isNotEmpty ? id : buildDocId(chefId, date);

  /// Whether this member's shift makes them eligible to vote for [slot].
  /// Full Day members are eligible for both Lunch and Dinner.
  /// Half Day members are eligible for their assigned [halfDaySlot] (defaults to Lunch).
  bool isEligibleForSlot(MealSlot slot) {
    if (shiftType == ShiftType.fullDay) return true;
    return (halfDaySlot ?? MealSlot.lunch) == slot;
  }

  AttendanceRecord copyWith({
    String? id,
    String? chefId,
    String? chefName,
    String? householdId,
    String? date,
    ShiftType? shiftType,
    MealSlot? halfDaySlot,
    DateTime? clockedInAt,
    DateTime? updatedAt,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      chefId: chefId ?? this.chefId,
      chefName: chefName ?? this.chefName,
      householdId: householdId ?? this.householdId,
      date: date ?? this.date,
      shiftType: shiftType ?? this.shiftType,
      halfDaySlot: halfDaySlot ?? this.halfDaySlot,
      clockedInAt: clockedInAt ?? this.clockedInAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'chefId': chefId,
      'chefName': chefName,
      'householdId': householdId,
      'date': date,
      'shiftType': shiftType.firestoreValue,
      if (halfDaySlot != null) 'halfDaySlot': halfDaySlot!.name,
      'clockedInAt': Timestamp.fromDate(clockedInAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory AttendanceRecord.fromFirestore(
    Map<String, dynamic> data, {
    String id = '',
  }) {
    DateTime parseDate(dynamic raw, {DateTime? fallback}) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? fallback ?? DateTime.now();
      return fallback ?? DateTime.now();
    }

    final chefId = (data['chefId'] as String?) ?? '';
    final date = (data['date'] as String?) ?? '';
    final clockedIn = parseDate(data['clockedInAt']);

    return AttendanceRecord(
      id: id.isNotEmpty ? id : buildDocId(chefId, date),
      chefId: chefId,
      chefName: (data['chefName'] as String?) ?? '',
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      date: date,
      shiftType: ShiftType.fromString(data['shiftType'] as String?),
      halfDaySlot: data['halfDaySlot'] != null
          ? MealSlot.fromString(data['halfDaySlot'] as String?)
          : null,
      clockedInAt: clockedIn,
      updatedAt: parseDate(data['updatedAt'], fallback: clockedIn),
    );
  }
}
