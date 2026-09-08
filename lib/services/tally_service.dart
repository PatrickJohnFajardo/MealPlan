import 'dart:math';
import '../models/vote.dart';

/// Pure Dart vote tallying logic.
///
/// No AI, no external services. Aggregates votes using simple counting
/// and breaks ties with random selection.

class TallyResult {
  final String winningMain;
  final String winningSide;
  final int mainVoteCount;
  final int sideVoteCount;
  final int totalVotes;

  const TallyResult({
    required this.winningMain,
    required this.winningSide,
    required this.mainVoteCount,
    required this.sideVoteCount,
    required this.totalVotes,
  });

  @override
  String toString() =>
      'TallyResult(main: $winningMain [$mainVoteCount], '
      'side: $winningSide [$sideVoteCount], total: $totalVotes)';
}

class TallyService {
  final Random _random = Random();

  /// Tallies all [votes] and returns the winning main and side dish.
  ///
  /// Algorithm:
  /// 1. Count occurrences of each main dish name across all votes.
  /// 2. Count occurrences of each side dish name across all votes.
  /// 3. Find the maximum vote count for mains; collect all tied candidates.
  /// 4. If tied, pick one at random. Same process for sides.
  /// 5. Return the winning pair.
  ///
  /// Returns `null` if [votes] is empty.
  TallyResult? tallyVotes(List<Vote> votes) {
    if (votes.isEmpty) return null;

    // Count main dish votes.
    final mainCounts = <String, int>{};
    for (final vote in votes) {
      mainCounts[vote.mainDish] = (mainCounts[vote.mainDish] ?? 0) + 1;
    }

    // Count side dish votes.
    final sideCounts = <String, int>{};
    for (final vote in votes) {
      sideCounts[vote.sideDish] = (sideCounts[vote.sideDish] ?? 0) + 1;
    }

    // Determine winning main.
    final winningMain = _pickWinner(mainCounts);

    // Determine winning side.
    final winningSide = _pickWinner(sideCounts);

    return TallyResult(
      winningMain: winningMain,
      winningSide: winningSide,
      mainVoteCount: mainCounts[winningMain]!,
      sideVoteCount: sideCounts[winningSide]!,
      totalVotes: votes.length,
    );
  }

  /// Picks the winner from a vote count map. Ties are broken randomly.
  String _pickWinner(Map<String, int> counts) {
    final maxCount = counts.values.reduce((a, b) => a > b ? a : b);
    final tied = counts.entries
        .where((e) => e.value == maxCount)
        .map((e) => e.key)
        .toList();

    if (tied.length == 1) return tied.first;

    // Break tie with random selection.
    tied.shuffle(_random);
    return tied.first;
  }
}
