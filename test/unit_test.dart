import 'package:flutter_test/flutter_test.dart';
import 'package:meal_voter/models/chef_account.dart';
import 'package:meal_voter/models/dish.dart';
import 'package:meal_voter/models/meal_plan.dart';
import 'package:meal_voter/models/plan_tier.dart';
import 'package:meal_voter/models/vote.dart';
import 'package:meal_voter/providers/providers.dart';
import 'package:meal_voter/services/filter_service.dart';
import 'package:meal_voter/services/firestore_service.dart';
import 'package:meal_voter/services/tally_service.dart';

class FakeFirestoreService extends Fake implements FirestoreService {
  MealPlan? savedPlan;

  @override
  String get todayString => '2026-09-08';

  @override
  Future<void> submitVote(Vote vote) async {}

  @override
  Future<void> saveMealPlan(MealPlan plan) async {
    savedPlan = plan;
  }

  @override
  Future<void> deleteMealPlan({
    required String date,
    required PlanTier tier,
  }) async {
    savedPlan = null;
  }

  @override
  Future<MealPlan?> getMealPlan({
    required String date,
    required PlanTier tier,
  }) async {
    return savedPlan;
  }
}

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
      const Dish(name: 'Fried Rice', family: 'Fried Rice', category: 'Side'),
      const Dish(name: 'Steamed Kangkong', family: 'Kangkong', category: 'Side'),
    ];

    test('8-day family lockout excludes all variations if any variation won', () {
      final recentWinners = ['Adobo Baboy'];
      final eligible = filterService.filterEligible(allDishes, recentWinners);

      expect(eligible.any((d) => d.family == 'Adobo'), isFalse);
      expect(eligible.any((d) => d.family == 'Sinigang'), isTrue);
    });

    test('8-day family lockout works if family name was directly stored as winner', () {
      final recentWinners = ['Adobo'];
      final eligible = filterService.filterEligible(allDishes, recentWinners);

      expect(eligible.any((d) => d.family == 'Adobo'), isFalse);
    });

    test('Smart Variation Rotation: excludes the most recent winning variation', () {
      final adoboVariations = allDishes.where((d) => d.family == 'Adobo').toList();
      final lastWinningByFamily = {'adobo': 'Adobo Baboy'};

      for (var i = 0; i < 20; i++) {
        final chosen = filterService.getRandomDish(
          adoboVariations,
          'Main',
          lastWinningVariationByFamily: lastWinningByFamily,
        );
        expect(chosen?.name, isNot('Adobo Baboy'));
        expect(['Adobo Manok', 'Adobo Atsuete'], contains(chosen?.name));
      }
    });

    test('Smart Variation Rotation: Cycle 3 allows Baboy or Atsuete when Chicken was last winner', () {
      final adoboVariations = allDishes.where((d) => d.family == 'Adobo').toList();
      final lastWinningByFamily = {'adobo': 'Adobo Manok'};

      for (var i = 0; i < 20; i++) {
        final chosen = filterService.getRandomDish(
          adoboVariations,
          'Main',
          lastWinningVariationByFamily: lastWinningByFamily,
        );
        expect(chosen?.name, isNot('Adobo Manok'));
        expect(['Adobo Baboy', 'Adobo Atsuete'], contains(chosen?.name));
      }
    });
  });

  group('TallyService Tests', () {
    final tallyService = TallyService();

    test('correctly tallies and finds winning combination', () {
      final votes = [
        const Vote(oderId: '1', mainDish: 'Adobo', sideDish: 'Rice', date: '2026-09-08'),
        const Vote(oderId: '2', mainDish: 'Adobo', sideDish: 'Rice', date: '2026-09-08'),
        const Vote(oderId: '3', mainDish: 'Sinigang', sideDish: 'Kangkong', date: '2026-09-08'),
      ];

      final winner = tallyService.tallyVotes(votes);
      expect(winner?.winningMain, 'Adobo');
      expect(winner?.winningSide, 'Rice');
      expect(winner?.mainVoteCount, 2);
    });
  });

  group('VotingNotifier 2-Chef & Multi-Tier Flow Tests', () {
    test('independent controls and global reroll/lock in flow per tier and chef', () async {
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

      // 1. Initialize for Chef 1 and Tier Jen
      notifier.initializeForTier(
        tier: PlanTier.jen,
        eligibleDishes: dishes,
        chefName: ChefAccount.chef1.name,
      );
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

      // 6. Global Lock In: Submits both for Jen tier under Chef 1
      await notifier.lockIn();
      expect(notifier.state.step, VotingStep.submitted);
      expect(notifier.state.currentMain, isNotNull);
      expect(notifier.state.currentSide, isNotNull);
      expect(firestoreService.savedPlan?.tier, PlanTier.jen);
      expect(firestoreService.savedPlan?.chefName, 'CHEF 1');

      // 7. Unlock meal plan
      await notifier.unlockMealPlan();
      expect(notifier.state.isMainLocked, isFalse);
      expect(notifier.state.isSideLocked, isFalse);
      expect(firestoreService.savedPlan, isNull);
    });
  });
}
