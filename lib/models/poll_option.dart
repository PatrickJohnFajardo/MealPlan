import 'package:cloud_firestore/cloud_firestore.dart';

/// A single dish option inside a public [VotingSession] poll, stored at
/// `voting_sessions/{sessionId}/options/{optionId}`.
///
/// Created when a user submits a food request (either from the Chef's menu
/// catalog or as a free-text craving) or when a Chef seeds options.
class PollOption {
  final String id;
  final String dishName;
  final String normalizedName;
  final String? dishId;
  final String requestedById;
  final String requestedByName;
  final String notes;
  final int voteCount;
  final bool isChefPick;
  final bool isRemovedByChef;
  final String? removedReason;
  final DateTime createdAt;

  PollOption({
    required this.id,
    required this.dishName,
    String? normalizedName,
    this.dishId,
    required this.requestedById,
    required this.requestedByName,
    this.notes = '',
    this.voteCount = 0,
    this.isChefPick = false,
    this.isRemovedByChef = false,
    this.removedReason,
    required this.createdAt,
  }) : normalizedName = normalizedName ?? normalizeDishName(dishName);

  /// Normalizes a dish name for case- and whitespace-insensitive duplicate checks.
  static String normalizeDishName(String raw) {
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  bool get isFromMenu => dishId != null && dishId!.isNotEmpty;
  bool get isActive => !isRemovedByChef;

  PollOption copyWith({
    String? id,
    String? dishName,
    String? normalizedName,
    String? dishId,
    String? requestedById,
    String? requestedByName,
    String? notes,
    int? voteCount,
    bool? isChefPick,
    bool? isRemovedByChef,
    String? removedReason,
    DateTime? createdAt,
  }) {
    final resolvedName = dishName ?? this.dishName;
    return PollOption(
      id: id ?? this.id,
      dishName: resolvedName,
      normalizedName: normalizedName ?? normalizeDishName(resolvedName),
      dishId: dishId ?? this.dishId,
      requestedById: requestedById ?? this.requestedById,
      requestedByName: requestedByName ?? this.requestedByName,
      notes: notes ?? this.notes,
      voteCount: voteCount ?? this.voteCount,
      isChefPick: isChefPick ?? this.isChefPick,
      isRemovedByChef: isRemovedByChef ?? this.isRemovedByChef,
      removedReason: removedReason ?? this.removedReason,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'dishName': dishName,
      'normalizedName': normalizedName,
      if (dishId != null && dishId!.isNotEmpty) 'dishId': dishId,
      'requestedById': requestedById,
      'requestedByName': requestedByName,
      'notes': notes,
      'voteCount': voteCount,
      'isChefPick': isChefPick,
      'isRemovedByChef': isRemovedByChef,
      if (removedReason != null && removedReason!.isNotEmpty)
        'removedReason': removedReason,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory PollOption.fromFirestore(Map<String, dynamic> data, {String? id}) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    final dishName = (data['dishName'] as String?) ?? '';
    return PollOption(
      id: (id != null && id.isNotEmpty) ? id : (data['id'] as String?) ?? '',
      dishName: dishName,
      normalizedName: (data['normalizedName'] as String?) ??
          normalizeDishName(dishName),
      dishId: data['dishId'] as String?,
      requestedById: (data['requestedById'] as String?) ?? '',
      requestedByName: (data['requestedByName'] as String?) ?? 'User',
      notes: (data['notes'] as String?) ?? '',
      voteCount: (data['voteCount'] as num?)?.toInt() ?? 0,
      isChefPick: data['isChefPick'] as bool? ?? false,
      isRemovedByChef: data['isRemovedByChef'] as bool? ?? false,
      removedReason: data['removedReason'] as String?,
      createdAt: parseDate(data['createdAt']),
    );
  }
}

/// Outcome of resolving a public poll's leader at cutoff time.
class PublicPollCutoffResolution {
  final PollOption? winner;
  final List<PollOption> tiedOptions;

  const PublicPollCutoffResolution({
    this.winner,
    this.tiedOptions = const [],
  });

  bool get hasClearWinner => winner != null && tiedOptions.isEmpty;
  bool get isTie => tiedOptions.length >= 2;
  bool get hasNoVotes => winner == null && tiedOptions.isEmpty;

  /// Returns the first active option that has reached [majorityThreshold], or null.
  static PollOption? findMajorityWinner(
    Iterable<PollOption> options,
    int majorityThreshold,
  ) {
    final active = options.where((o) => o.isActive).toList();
    if (active.isEmpty) return null;
    active.sort((a, b) {
      final cmp = b.voteCount.compareTo(a.voteCount);
      if (cmp != 0) return cmp;
      return a.createdAt.compareTo(b.createdAt);
    });
    if (active.first.voteCount >= majorityThreshold && active.first.voteCount > 0) {
      return active.first;
    }
    return null;
  }

  /// Resolves the top-voted active option(s) when the voting cutoff expires.
  static PublicPollCutoffResolution resolveAtCutoff(
    Iterable<PollOption> options,
  ) {
    final activeWithVotes =
        options.where((o) => o.isActive && o.voteCount > 0).toList();
    if (activeWithVotes.isEmpty) {
      return const PublicPollCutoffResolution();
    }

    int maxVotes = 0;
    for (final opt in activeWithVotes) {
      if (opt.voteCount > maxVotes) maxVotes = opt.voteCount;
    }

    final leaders =
        activeWithVotes.where((o) => o.voteCount == maxVotes).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    if (leaders.length == 1) {
      return PublicPollCutoffResolution(winner: leaders.first);
    }
    return PublicPollCutoffResolution(tiedOptions: leaders);
  }
}
