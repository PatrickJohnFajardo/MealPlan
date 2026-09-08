import 'package:flutter_test/flutter_test.dart';
import 'package:meal_voter/models/dish.dart';
import 'package:meal_voter/models/vote.dart';
import 'package:meal_voter/providers/providers.dart';
import 'package:meal_voter/services/filter_service.dart';
import 'package:meal_voter/services/firestore_service.dart';
import 'package:meal_voter/services/tally_service.dart';
class FakeFirestoreService extends Fake implements FirestoreService { @override String get todayString => '2026-09-08'; @override Future<void> submitVote(Vote vote) async {} }

void main() {
  group('Dish Horizontal Grid Parser Tests', () {
    test('parses horizontal grid rows into individual dishes sharing a family', () {
      final rows = [
        ['Family Name', 'Variation 1', 'Variation 2', 'Variation 3'],
        ['Adobo', 'Adobo Baboy', 'Adobo Manok', 'Adobo Atsuete'],
        ['Sinigang', 'Sinigang na Baboy', 'Sinigang na Bangus'],
        ['Fried Rice'], // Single item without variations
      ];

      final dishes = Dish.fromHorizontalGridRows(rows, category: 'Main');

      expect(dishes.length, 6);
      final adobos = dishes.where((d) => d.family == 'Adobo').toList();
      expect(adobos.length, 3);
      expect(adobos.map((d) => d.name), containsAll(['Adobo Baboy', 'Adobo Manok', 'Adobo Atsuete']));
    });

    test('automatically splits single-cell comma-separated pastes', () {
      final rows = [
        ['Family Name,Variation 1,Variation 2,Variation 3'],
        ['Curry,Chicken Curry,Beef Curry,Tofu Curry'],
      ];

      final dishes = Dish.fromHorizontalGridRows(rows, category: 'Main');

      expect(dishes.length, 3);
      expect(dishes.every((d) => d.family == 'Curry'), isTrue);
      expect(dishes.map((d) => d.name), containsAll(['Chicken Curry', 'Beef Curry', 'Tofu Curry']));
    });
  });

  group('FilterService Tests', () {
    final filterService = FilterService();

    final allDishes = [
      const Dish(name: 'Adobo Baboy', family: 'Adobo', category: 'Main'),
      const Dish(name: 'Adobo Manok', family: 'Adobo', category: 'Main'),
      const Dish(name: 'Adobo Atsuete', family: 'Adobo', category: 'Main'),
      const Dish(name: 'Sinigang na Baboy', family: 'Sinigang', category: 'Main'),
      const Dish(name: 'Sinigang na Bangus', family: 'Sinigang', category: 'Main'),
      const Dish(name: 'Garlic Kangkong', family: 'Kangkong', category: 'Side'),
      const Dish(name: 'Kangkong Oyster', family: 'Kangkong', category: 'Side'),
      const Dish(name: 'Fried Talong', family: 'Talong', category: 'Side'),
    ];

    test('8-day family lockout excludes all variations if any variation won', () {
      final recentWinners = ['Adobo Baboy'];
      final eligible = filterService.filterEligible(allDishes, recentWinners);

      expect(eligible.any((d) => d.family == 'Adobo'), isFalse);
      expect(eligible.any((d) => d.name == 'Adobo Manok'), isFalse);
      expect(eligible.any((d) => d.family == 'Sinigang'), isTrue);
    });

    test('8-day family lockout works if family name was directly stored as winner', () {
      final recentWinners = ['Sinigang'];
      final eligible = filterService.filterEligible(allDishes, recentWinners);

      expect(eligible.any((d) => d.family == 'Sinigang'), isFalse);
      expect(eligible.any((d) => d.family == 'Adobo'), isTrue);
    });

    test('Smart Variation Rotation: excludes the most recent winning variation', () {
      final lastWinnersByFamily = {'adobo': 'Adobo Baboy'};

      for (int i = 0; i < 50; i++) {
        final dish = filterService.getRandomDish(
          allDishes.where((d) => d.family == 'Adobo').toList(),
          'Main',
          lastWinningVariationByFamily: lastWinnersByFamily,
        );

        expect(dish, isNotNull);
        expect(dish!.name, isNot('Adobo Baboy'));
        expect(['Adobo Manok', 'Adobo Atsuete'], contains(dish.name));
      }
    });

    test('Smart Variation Rotation: Cycle 3 allows Baboy or Atsuete when Chicken was last winner', () {
      final lastWinnersByFamily = {'adobo': 'Adobo Manok'};

      final pickedNames = <String>{};
      for (int i = 0; i < 100; i++) {
        final dish = filterService.getRandomDish(
          allDishes.where((d) => d.family == 'Adobo').toList(),
          'Main',
          lastWinningVariationByFamily: lastWinnersByFamily,
        );
        pickedNames.add(dish!.name);
      }

      expect(pickedNames.contains('Adobo Manok'), isFalse);
      expect(pickedNames.contains('Adobo Baboy'), isTrue);
      expect(pickedNames.contains('Adobo Atsuete'), isTrue);
    });
  });

  group('TallyService Tests', () {
    final tallyService = TallyService();

    test('returns null for empty votes', () {
      final result = tallyService.tallyVotes([]);
      expect(result, isNull);
    });

    test('correctly tallies clear majority winner', () {
      final votes = [
        const Vote(oderId: 'u1', date: '2026-09-08', mainDish: 'Adobo Baboy', sideDish: 'Garlic Kangkong'),
        const Vote(oderId: 'u2', date: '2026-09-08', mainDish: 'Adobo Baboy', sideDish: 'Fried Talong'),
        const Vote(oderId: 'u3', date: '2026-09-08', mainDish: 'Sinigang', sideDish: 'Garlic Kangkong'),
      ];

      final result = tallyService.tallyVotes(votes);
      expect(result, isNotNull);
      expect(result!.winningMain, 'Adobo Baboy');
      expect(result.mainVoteCount, 2);
      expect(result.winningSide, 'Garlic Kangkong');
      expect(result.sideVoteCount, 2);
      expect(result.totalVotes, 3);
    });
  });

  group('VotingNotifier Flow Tests', () {
    test('independent controls and global reroll/lock in flow', () async {
      final filterService = FilterService();
      final firestoreService = FakeFirestoreService();
      final notifier = VotingNotifier(
        filterService: filterService,
        firestoreService: firestoreService,
      );

      final dishes = [
        const Dish(name: 'Adobo Baboy', family: 'Adobo', category: 'Main'),
        const Dish(name: 'Sinigang Baboy', family: 'Sinigang', category: 'Main'),
        const Dish(name: 'Ensaladang Talong', family: 'Ensalada', category: 'Side'),
        const Dish(name: 'Atchara', family: 'Atchara', category: 'Side'),
      ];

      // 1. Initialize: Starts empty and unlocked
      notifier.initialize(dishes, 'user1');
      expect(notifier.state.currentMain, isNull);
      expect(notifier.state.currentSide, isNull);
      expect(notifier.state.isMainLocked, isFalse);
      expect(notifier.state.isSideLocked, isFalse);

      // 2. Reroll Main specifically
      notifier.rerollMain();
      expect(notifier.state.currentMain, isNotNull);
      expect(notifier.state.currentSide, isNull);
      final rolledMain = notifier.state.currentMain!;

      // 3. Lock Main individually
      notifier.toggleLockMain();
      expect(notifier.state.isMainLocked, isTrue);

      // 4. Global Reroll Both: Main is locked, so only Side is rolled
      notifier.rerollBoth();
      expect(notifier.state.currentMain?.name, rolledMain.name);
      expect(notifier.state.currentSide, isNotNull);

      // 5. Lock Side individually
      notifier.toggleLockSide();
      expect(notifier.state.isSideLocked, isTrue);

      // 6. Global Lock In: Submits both
      await notifier.lockIn();
      expect(notifier.state.step, VotingStep.submitted);
      expect(notifier.state.currentMain, isNotNull);
      expect(notifier.state.currentSide, isNotNull);

      // 7. Reset
      notifier.resetToVoteAgain();
      expect(notifier.state.currentMain, isNull);
      expect(notifier.state.currentSide, isNull);
      expect(notifier.state.isMainLocked, isFalse);
      expect(notifier.state.isSideLocked, isFalse);
    });
  });
}
