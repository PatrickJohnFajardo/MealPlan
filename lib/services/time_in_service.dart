import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/attendance_record.dart';
import '../models/meal_slot.dart';
import 'firestore_service.dart';

class TimeInResult {
  final bool success;
  final String message;
  final String? timeInFormatted;
  final AttendanceRecord? record;

  const TimeInResult({
    required this.success,
    required this.message,
    this.timeInFormatted,
    this.record,
  });
}

/// Manages daily Clock-in (`Full Day` / `Half Day`) backed directly by
/// Cloud Firestore (`attendance/{chefId}_{yyyy-MM-dd}`), with local cache for
/// instant display on the Profile screen. No Excel/Google Sheets webhook used.
class TimeInService {
  static bool _promptedThisSession = false;
  static final FirestoreService _firestore = FirestoreService();

  static final ValueNotifier<String?> todayTimeInNotifier =
      ValueNotifier<String?>(null);
  static final ValueNotifier<ShiftType?> todayShiftTypeNotifier =
      ValueNotifier<ShiftType?>(null);

  static String _todayKey(String chefId) {
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return 'time_in_${chefId}_$dateStr';
  }

  /// Returns the formatted time-in string if the chef already clocked in today.
  /// Checks Firestore first (cross-device source of truth), falling back to cache.
  static Future<String?> getTodayTimeIn(String chefId) async {
    final todayStr = _firestore.todayString;
    final record = await _firestore.getAttendanceForDate(
      chefId: chefId,
      date: todayStr,
    );

    if (record != null) {
      final formatted = DateFormat('hh:mm a').format(record.clockedInAt);
      todayTimeInNotifier.value = formatted;
      todayShiftTypeNotifier.value = record.shiftType;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_todayKey(chefId), formatted);
      } catch (_) {}
      return formatted;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_todayKey(chefId));
      todayTimeInNotifier.value = val;
      return val;
    } catch (_) {
      return null;
    }
  }

  /// Prompts the user once per session if they haven't clocked in today,
  /// offering Full Day, Half Day, or No, but Continue (matching Figma).
  static Future<void> checkAndPromptTimeIn(
    BuildContext context, {
    required String chefId,
    required String chefName,
    String householdId = 'dish_family',
  }) async {
    if (_promptedThisSession) return;
    _promptedThisSession = true;

    final existing = await getTodayTimeIn(chefId);
    if (existing != null || !context.mounted) return;

    final selectedShift = await showDialog<ShiftType?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clock-in for Today'),
        content: Text('Hi $chefName, select your shift for today:'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: const Text('No, but Continue'),
          ),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(ShiftType.halfDay),
            child: const Text('Half Day'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(ShiftType.fullDay),
            child: const Text('Full Day'),
          ),
        ],
      ),
    );

    if (selectedShift != null && context.mounted) {
      final result = await submitTimeIn(
        chefId: chefId,
        chefName: chefName,
        shiftType: selectedShift,
        householdId: householdId,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: result.success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  /// Records a Clock-in (`Full Day` or `Half Day`) directly to Firestore
  /// (`attendance/{chefId}_{yyyy-MM-dd}`).
  static Future<TimeInResult> submitTimeIn({
    required String chefId,
    required String chefName,
    ShiftType shiftType = ShiftType.fullDay,
    MealSlot? halfDaySlot,
    String householdId = 'dish_family',
    String? date,
  }) async {
    try {
      final record = await _firestore.recordAttendance(
        chefId: chefId,
        chefName: chefName,
        shiftType: shiftType,
        halfDaySlot: halfDaySlot,
        householdId: householdId,
        date: date,
      );

      final timeStr = DateFormat('hh:mm a').format(record.clockedInAt);
      if (date == null || date == _firestore.todayString) {
        todayTimeInNotifier.value = timeStr;
        todayShiftTypeNotifier.value = record.shiftType;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_todayKey(chefId), timeStr);
        } catch (_) {}
      }

      return TimeInResult(
        success: true,
        message: 'Clocked in (${shiftType.displayName}) at $timeStr',
        timeInFormatted: timeStr,
        record: record,
      );
    } catch (e) {
      return TimeInResult(
        success: false,
        message: 'Failed to clock in: $e',
      );
    }
  }

  /// Toggles Full Time / Half Day for a specific calendar [date] (`yyyy-MM-dd`).
  static Future<TimeInResult> toggleDateShift({
    required String chefId,
    required String chefName,
    required String date,
    String householdId = 'dish_family',
  }) async {
    try {
      final record = await _firestore.toggleAttendanceShift(
        chefId: chefId,
        chefName: chefName,
        date: date,
        householdId: householdId,
      );

      final timeStr = DateFormat('hh:mm a').format(record.clockedInAt);
      if (date == _firestore.todayString) {
        todayTimeInNotifier.value = timeStr;
        todayShiftTypeNotifier.value = record.shiftType;
      }

      return TimeInResult(
        success: true,
        message: 'Updated $date to ${record.shiftType.calendarLabel}',
        timeInFormatted: timeStr,
        record: record,
      );
    } catch (e) {
      return TimeInResult(
        success: false,
        message: 'Failed to update shift: $e',
      );
    }
  }
}
