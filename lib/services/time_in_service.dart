import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TimeInResult {
  final bool success;
  final String message;
  final String? timeInFormatted;

  const TimeInResult({
    required this.success,
    required this.message,
    this.timeInFormatted,
  });
}

class TimeInService {
  static bool _promptedThisSession = false;
  static final ValueNotifier<String?> todayTimeInNotifier =
      ValueNotifier<String?>(null);

  static String _todayKey(String chefId) {
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return 'time_in_${chefId}_$dateStr';
  }

  /// Returns the formatted time-in string if the chef already timed in today.
  static Future<String?> getTodayTimeIn(String chefId) async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getString(_todayKey(chefId));
    todayTimeInNotifier.value = val;
    return val;
  }

  /// Prompts the chef once per session if they haven't timed in today.
  static Future<void> checkAndPromptTimeIn(
    BuildContext context, {
    required String chefId,
    required String chefName,
  }) async {
    if (_promptedThisSession) return;
    _promptedThisSession = true;

    final existing = await getTodayTimeIn(chefId);
    if (existing != null || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Daily Time In'),
        content: Text('Hi $chefName, would you like to Time In for today?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yes, Time In'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final result = await submitTimeIn(chefId: chefId, chefName: chefName);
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

  /// Records a Time-In for [chefName] and sends it to the Google Sheets
  /// Apps Script webhook configured in Firestore (`app_config/timesheet_config`).
  static Future<TimeInResult> submitTimeIn({
    required String chefId,
    required String chefName,
    String notes = '',
  }) async {
    final now = DateTime.now();
    final dateStr = DateFormat('yyyy-MM-dd').format(now);
    final dayStr = DateFormat('EEEE').format(now);
    final timeStr = DateFormat('hh:mm a').format(now);

    try {
      final configDoc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('timesheet_config')
          .get();

      final webhookUrl =
          (configDoc.data()?['webhookUrl'] as String?)?.trim() ?? '';
      final apiSecret =
          (configDoc.data()?['apiSecret'] as String?)?.trim() ?? '';

      if (webhookUrl.isEmpty) {
        return const TimeInResult(
          success: false,
          message:
              'Google Sheets webhook is not configured yet in Firestore (app_config/timesheet_config).',
        );
      }

      final parsedWebhook = Uri.tryParse(webhookUrl);
      if (parsedWebhook == null ||
          parsedWebhook.scheme.toLowerCase() != 'https') {
        return const TimeInResult(
          success: false,
          message: 'Invalid webhook URL: HTTPS is required.',
        );
      }

      final headers = <String, String>{
        'Content-Type': 'application/json',
        if (apiSecret.isNotEmpty) 'X-Api-Secret': apiSecret,
      };

      final payload = <String, dynamic>{
        'date': dateStr,
        'day': dayStr,
        'chefName': chefName,
        'timeIn': timeStr,
        'status': 'Present',
        'notes': notes,
        if (apiSecret.isNotEmpty) 'apiSecret': apiSecret,
      };

      final response = await http.post(
        parsedWebhook,
        headers: headers,
        body: jsonEncode(payload),
      );

      // Google Apps Script returns 200 or 302 redirect on success
      if (response.statusCode >= 200 && response.statusCode < 400) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_todayKey(chefId), timeStr);
        todayTimeInNotifier.value = timeStr;
        return TimeInResult(
          success: true,
          message: 'Timed in at $timeStr',
          timeInFormatted: timeStr,
        );
      }

      return TimeInResult(
        success: false,
        message: 'Sheet error (HTTP ${response.statusCode})',
      );
    } catch (e) {
      return TimeInResult(
        success: false,
        message: 'Failed to time in: $e',
      );
    }
  }
}
