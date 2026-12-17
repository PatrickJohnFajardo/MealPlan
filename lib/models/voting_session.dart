import 'package:cloud_firestore/cloud_firestore.dart';
import 'dish.dart';
import 'meal_slot.dart';
import 'plan_tier.dart';

/// Represents a lightweight snapshot of a shortlisted dish inside a [VotingSession].
class ShortlistDish {
  final String id;
  final String name;
  final String family;
  final String category;

  const ShortlistDish({
    required this.id,
    required this.name,
    this.family = '',
    this.category = 'Main',
  });

  factory ShortlistDish.fromDish(Dish dish) {
    return ShortlistDish(
      id: dish.id,
      name: dish.name,
      family: dish.family,
      category: dish.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'family': family,
      'category': category,
    };
  }

  factory ShortlistDish.fromMap(Map<String, dynamic> map) {
    return ShortlistDish(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      family: (map['family'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'Main',
    );
  }
}

/// Represents a 2-dish voting session (1 Dry + 1 With Soup) scoped by
/// `{date}_{mealSlot}_{tier}` for shift-aware majority voting.
///
/// Stored in Firestore at `voting_sessions/{date}_{mealSlot}_{tier}`.
class VotingSession {
  final String id;
  final String date;
  final MealSlot mealSlot;
  final PlanTier tier;
  final String householdId;
  final ShortlistDish dryDish;
  final ShortlistDish soupDish;
  final int dryVotes;
  final int soupVotes;
  final int eligibleVoterCount;
  final int majorityThreshold;
  final DateTime? votingClosesAt;
  final String status; // 'open' | 'locked' | 'closed'
  final String createdBy;
  final DateTime createdAt;
  final DateTime? closedAt;
  final String? winningDishType; // 'dry' | 'soup' | 'poll'
  final String? winningOptionId;
  final String? winningDishName;
  final LockSource? lockSource;
  final bool isPublicPoll;
  final bool needsTieBreak;

  const VotingSession({
    this.id = '',
    required this.date,
    this.mealSlot = MealSlot.lunch,
    this.tier = PlanTier.standard,
    this.householdId = 'dish_family',
    required this.dryDish,
    required this.soupDish,
    this.dryVotes = 0,
    this.soupVotes = 0,
    this.eligibleVoterCount = 1,
    int? majorityThreshold,
    this.votingClosesAt,
    this.status = 'open',
    required this.createdBy,
    required this.createdAt,
    this.closedAt,
    this.winningDishType,
    this.winningOptionId,
    this.winningDishName,
    this.lockSource,
    this.isPublicPoll = false,
    this.needsTieBreak = false,
  }) : majorityThreshold = majorityThreshold ??
            (eligibleVoterCount <= 1 ? 1 : (eligibleVoterCount ~/ 2) + 1);

  /// Strict majority threshold: `floor(eligibleVoterCount / 2) + 1`.
  static int computeMajorityThreshold(int eligibleVoterCount) {
    if (eligibleVoterCount <= 1) return 1;
    return (eligibleVoterCount ~/ 2) + 1;
  }

  /// Canonical Firestore document ID: `{date}_{mealSlot}_{tier}`.
  static String buildSessionId({
    required String date,
    required MealSlot mealSlot,
    required PlanTier tier,
  }) {
    return '${date}_${mealSlot.name}_${tier.name}';
  }

  String get resolvedId => id.isNotEmpty
      ? id
      : buildSessionId(date: date, mealSlot: mealSlot, tier: tier);

  bool get isOpen => status == 'open';
  bool get isLocked => status == 'locked';
  bool get isClosed => status == 'closed' || status == 'locked';
  int get totalVotes => dryVotes + soupVotes;

  /// True when the voting cutoff time has passed while the session is still open.
  bool isExpiredAt(DateTime now) =>
      isOpen && votingClosesAt != null && !now.isBefore(votingClosesAt!);

  /// Returns `'dry'` or `'soup'` if either dish has reached strict majority,
  /// otherwise null.
  String? get majorityWinnerType {
    if (dryVotes >= majorityThreshold) return 'dry';
    if (soupVotes >= majorityThreshold) return 'soup';
    return null;
  }

  Map<String, dynamic> toFirestore() {
    return {
      'date': date,
      'mealSlot': mealSlot.name,
      'tier': tier.name,
      'householdId': householdId,
      'dryDish': dryDish.toMap(),
      'soupDish': soupDish.toMap(),
      'dryVotes': dryVotes,
      'soupVotes': soupVotes,
      'eligibleVoterCount': eligibleVoterCount,
      'majorityThreshold': majorityThreshold,
      if (votingClosesAt != null)
        'votingClosesAt': Timestamp.fromDate(votingClosesAt!),
      'status': status,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      if (closedAt != null) 'closedAt': Timestamp.fromDate(closedAt!),
      if (winningDishType != null) 'winningDishType': winningDishType,
      if (winningOptionId != null) 'winningOptionId': winningOptionId,
      if (winningDishName != null) 'winningDishName': winningDishName,
      if (lockSource != null) 'lockSource': lockSource!.firestoreValue,
      'isPublicPoll': isPublicPoll,
      'needsTieBreak': needsTieBreak,
    };
  }

  factory VotingSession.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic raw, {DateTime? fallback}) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) {
        return DateTime.tryParse(raw) ?? fallback ?? DateTime.now();
      }
      return fallback ?? DateTime.now();
    }

    final date = (data['date'] as String?) ?? id ?? '';
    final mealSlot = MealSlot.fromString(data['mealSlot'] as String?);
    final tier = PlanTier.fromString(data['tier'] as String? ?? 'standard');
    final eligibleCount = (data['eligibleVoterCount'] as num?)?.toInt() ?? 1;
    final threshold = (data['majorityThreshold'] as num?)?.toInt() ??
        computeMajorityThreshold(eligibleCount);

    return VotingSession(
      id: (id != null && id.isNotEmpty)
          ? id
          : buildSessionId(date: date, mealSlot: mealSlot, tier: tier),
      date: date,
      mealSlot: mealSlot,
      tier: tier,
      householdId: (data['householdId'] as String?) ?? 'dish_family',
      dryDish: ShortlistDish.fromMap(
        Map<String, dynamic>.from((data['dryDish'] as Map?) ?? const {}),
      ),
      soupDish: ShortlistDish.fromMap(
        Map<String, dynamic>.from((data['soupDish'] as Map?) ?? const {}),
      ),
      dryVotes: (data['dryVotes'] as num?)?.toInt() ?? 0,
      soupVotes: (data['soupVotes'] as num?)?.toInt() ?? 0,
      eligibleVoterCount: eligibleCount,
      majorityThreshold: threshold,
      votingClosesAt: data['votingClosesAt'] != null
          ? parseDate(data['votingClosesAt'])
          : null,
      status: (data['status'] as String?) ?? 'open',
      createdBy: (data['createdBy'] as String?) ?? 'Chef',
      createdAt: parseDate(data['createdAt']),
      closedAt: data['closedAt'] != null ? parseDate(data['closedAt']) : null,
      winningDishType: data['winningDishType'] as String?,
      winningOptionId: data['winningOptionId'] as String?,
      winningDishName: data['winningDishName'] as String?,
      lockSource: data['lockSource'] != null
          ? LockSource.fromString(data['lockSource'] as String?)
          : null,
      isPublicPoll: data['isPublicPoll'] as bool? ?? false,
      needsTieBreak: data['needsTieBreak'] as bool? ?? false,
    );
  }
}
