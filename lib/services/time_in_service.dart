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

    const navy = Color(0xFF181A33);
    const periwinkleSoft = Color(0xFFE6E9FF);
    const indigo = Color(0xFF463FD6);
    const mutedText = Color(0xFF6B708A);

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: periwinkleSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.schedule_rounded,
                        color: indigo,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'Daily Time In',
                        style: TextStyle(
                          color: navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Hi $chefName, would you like to Time In for today?',
                  style: const TextStyle(
                    color: mutedText,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: mutedText,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                            side: const BorderSide(
                              color: Color(0xFFD5D8E4),
                              width: 1.1,
                            ),
                          ),
                        ),
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(false),
                        child: const Text(
                          'No',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(true),
                        child: const Text(
                          'Yes, Time In',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
