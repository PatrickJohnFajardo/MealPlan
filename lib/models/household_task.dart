import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HouseholdTask {
  final String id;
  final String title;
  final String description;
  final String assignedToId;
  final String assignedToName;
  final String assignedById;
  final String assignedByName;
  final String badgeLabel;
  final bool isRecurring;
  final String? frequency; // 'daily', 'weekly', 'monthly', or null
  final List<int> weekdays; // 0 = Sun .. 6 = Sat
  final List<int> monthDays; // 1..31
  final String? scheduledTime;
  final String iconKey;
  final bool isCompleted;
  final DateTime? completedAt;
  final String? completedById;
  final String? completedByName;
  final DateTime createdAt;

  const HouseholdTask({
    required this.id,
    required this.title,
    required this.description,
    required this.assignedToId,
    required this.assignedToName,
    required this.assignedById,
    required this.assignedByName,
    required this.badgeLabel,
    required this.isRecurring,
    this.frequency,
    this.weekdays = const [],
    this.monthDays = const [],
    this.scheduledTime,
    this.iconKey = 'clipboard',
    this.isCompleted = false,
    this.completedAt,
    this.completedById,
    this.completedByName,
    required this.createdAt,
  });

  bool get isSharedPool =>
      assignedToId == 'any' ||
      assignedToName.toLowerCase() == 'any available chef';

  IconData get icon {
    switch (iconKey) {
      case 'trash':
        return LucideIcons.trash2;
      case 'cart':
        return LucideIcons.shoppingCart;
      case 'bill':
        return LucideIcons.receiptText;
      case 'water':
        return LucideIcons.droplet;
      case 'medicine':
        return LucideIcons.pill;
      case 'sparkles':
        return LucideIcons.sparkles;
      default:
        return LucideIcons.clipboardList;
    }
  }

  static String inferIconKey(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('trash') || lower.contains('garbage')) return 'trash';
    if (lower.contains('grocer') || lower.contains('buy') || lower.contains('market')) return 'cart';
    if (lower.contains('bill') || lower.contains('pay') || lower.contains('electric')) return 'bill';
    if (lower.contains('water') || lower.contains('refill')) return 'water';
    if (lower.contains('med') || lower.contains('vitamin')) return 'medicine';
    if (lower.contains('wipe') ||
        lower.contains('clean') ||
        lower.contains('table')) {
      return 'sparkles';
    }
    return 'clipboard';
  }

  factory HouseholdTask.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return HouseholdTask(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      assignedToId: (data['assignedToId'] as String?) ?? 'any',
      assignedToName:
          (data['assignedToName'] as String?) ?? 'Any Available Chef',
      assignedById: (data['assignedById'] as String?) ?? '',
      assignedByName: (data['assignedByName'] as String?) ?? 'VIP',
      badgeLabel: (data['badgeLabel'] as String?) ?? 'Today Only',
      isRecurring: (data['isRecurring'] as bool?) ?? false,
      frequency: data['frequency'] as String?,
      weekdays: (data['weekdays'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      monthDays: (data['monthDays'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      scheduledTime: data['scheduledTime'] as String?,
      iconKey: (data['iconKey'] as String?) ?? 'clipboard',
      isCompleted: (data['isCompleted'] as bool?) ?? false,
      completedAt: _parseDate(data['completedAt']),
      completedById: data['completedById'] as String?,
      completedByName: data['completedByName'] as String?,
      createdAt: _parseDate(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'assignedToId': assignedToId,
      'assignedToName': assignedToName,
      'assignedById': assignedById,
      'assignedByName': assignedByName,
      'badgeLabel': badgeLabel,
      'isRecurring': isRecurring,
      'frequency': frequency,
      'weekdays': weekdays,
      'monthDays': monthDays,
      'scheduledTime': scheduledTime,
      'iconKey': iconKey,
      'isCompleted': isCompleted,
      'completedAt':
          completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'completedById': completedById,
      'completedByName': completedByName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  HouseholdTask copyWith({
    String? id,
    String? title,
    String? description,
    String? assignedToId,
    String? assignedToName,
    String? assignedById,
    String? assignedByName,
    String? badgeLabel,
    bool? isRecurring,
    String? frequency,
    List<int>? weekdays,
    List<int>? monthDays,
    String? scheduledTime,
    String? iconKey,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? completedById,
    String? completedByName,
    DateTime? createdAt,
  }) {
    return HouseholdTask(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      assignedToId: assignedToId ?? this.assignedToId,
      assignedToName: assignedToName ?? this.assignedToName,
      assignedById: assignedById ?? this.assignedById,
      assignedByName: assignedByName ?? this.assignedByName,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      isRecurring: isRecurring ?? this.isRecurring,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      monthDays: monthDays ?? this.monthDays,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      iconKey: iconKey ?? this.iconKey,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      completedById:
          clearCompletedAt ? null : (completedById ?? this.completedById),
      completedByName:
          clearCompletedAt ? null : (completedByName ?? this.completedByName),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
