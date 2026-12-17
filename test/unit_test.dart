import 'package:flutter_test/flutter_test.dart';
import 'package:meal_voter/models/chef_account.dart';
import 'package:meal_voter/models/dish.dart';
import 'package:meal_voter/models/meal_plan.dart';
import 'package:meal_voter/models/plan_tier.dart';
import 'package:meal_voter/providers/providers.dart';
import 'package:meal_voter/services/filter_service.dart';
import 'package:meal_voter/services/firestore_service.dart';

class FakeFirestoreService extends Fake implements FirestoreService {
  MealPlan? savedPlan;

  @override
  String get todayString => '2026-09-08';

  @override
  Future<void> saveMealPlan(MealPlan plan) async {
    savedPlan = plan;
  }

  @override
  Future<void> deleteMealPlan({
    required String date,
    required PlanTier tier,
    String? docId,
  }) async {
    savedPlan = null;
  }

  @override
  Future<MealPlanLockResult> lockMealPlanTransaction(MealPlan plan) async {
    if (savedPlan != null) {
      return MealPlanLockResult(plan: savedPlan!, lockedByOther: true);
    }
    savedPlan = plan;
    return MealPlanLockResult(plan: plan, lockedByOther: false);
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

      // 1. Initialize for Chef 1 and Tier Standard
      notifier.initializeForTier(
        tier: PlanTier.standard,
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

      // 6. Global Lock In: Submits both for Standard tier under Chef 1
      await notifier.lockIn();
      expect(notifier.state.step, VotingStep.submitted);
      expect(notifier.state.currentMain, isNotNull);
      expect(notifier.state.currentSide, isNotNull);
      expect(firestoreService.savedPlan?.tier, PlanTier.standard);
      expect(firestoreService.savedPlan?.chefName, 'VIP Scale');

      // 7. Unlock meal plan
      await notifier.unlockMealPlan();
      expect(notifier.state.isMainLocked, isFalse);
      expect(notifier.state.isSideLocked, isFalse);
      expect(firestoreService.savedPlan, isNull);
    });

    test('saucy main -> side None; non-saucy main -> side rolled; manual side reroll from None; None side lock-in', () async {
      final filterService = FilterService();
      final firestoreService = FakeFirestoreService();
      final notifier = VotingNotifier(
        filterService: filterService,
        firestoreService: firestoreService,
      );

      const saucyMain = Dish(
        name: 'Sarciadong Manok',
        family: 'Sarciado',
        category: 'Main',
        isSaucy: true,
      );
      const dryMain = Dish(
        name: 'Crispy Fried Chicken',
        family: 'Chicken',
        category: 'Main',
        isSaucy: false,
      );
      const side1 = Dish(
        name: 'Pancit Canton',
        family: 'Pancit',
        category: 'Side',
      );

      // 1. Saucy main -> side shows None (no side rolled)
      notifier.initializeForTier(
        tier: PlanTier.standard,
        eligibleDishes: [saucyMain, side1],
        chefName: ChefAccount.chef1.name,
      );
      notifier.generate();
      expect(notifier.state.currentMain?.name, 'Sarciadong Manok');
      expect(notifier.state.sideIsNone, isTrue);
      expect(notifier.state.currentSide, isNull);
      expect(notifier.state.sideDisplayName, 'None');

      // 2. Non-saucy main while side is in auto-None state -> rolls a real side
      notifier.setMain(dryMain);
      expect(notifier.state.currentMain?.name, 'Crispy Fried Chicken');
      expect(notifier.state.sideIsNone, isFalse);
      expect(notifier.state.currentSide?.name, 'Pancit Canton');

      // 3. Rerolling back to a saucy main when side was NOT manually chosen resets side to None
      notifier.setMain(saucyMain);
      expect(notifier.state.currentMain?.name, 'Sarciadong Manok');
      expect(notifier.state.sideIsNone, isTrue);
      expect(notifier.state.currentSide, isNull);

      // 4. Locking Main + locking None side triggers auto lock-in with empty string sideDish
      await notifier.toggleLockMain();
      expect(notifier.state.isMainLocked, isTrue);
      await notifier.toggleLockSide();
      expect(notifier.state.step, VotingStep.submitted);
      expect(firestoreService.savedPlan?.mainDish, 'Sarciadong Manok');
      expect(firestoreService.savedPlan?.sideDish, '');
      expect(firestoreService.savedPlan?.sideDishDisplay, 'None');

      // 5. Unlock and manually reroll side from None -> picks a real side and preserves it across saucy main rerolls
      await notifier.unlockMealPlan();
      expect(notifier.state.sideIsNone, isTrue);
      notifier.rerollSide();
      expect(notifier.state.sideIsNone, isFalse);
      expect(notifier.state.currentSide?.name, 'Pancit Canton');
      expect(notifier.state.sideManuallyChosen, isTrue);

      // Rerolling main to a saucy dish does not wipe the manually chosen side
      notifier.setMain(saucyMain);
      expect(notifier.state.sideIsNone, isFalse);
      expect(notifier.state.currentSide?.name, 'Pancit Canton');
    });

    test('empty side does not exclude dishes with empty family in FilterService', () {
      final filterService = FilterService();
      final dishes = [
        const Dish(name: 'Sarciadong Manok', family: 'Sarciado', category: 'Main', isSaucy: true),
        const Dish(name: 'Lumpia Shanghai', family: '', category: 'Side'),
        const Dish(name: 'Pancit Canton', family: 'Pancit', category: 'Side'),
      ];

      // Even if an empty string somehow appears in recentWinnerNames, it must not exclude dishes with empty family
      final eligible = filterService.filterEligible(dishes, ['Sarciadong Manok', '', '   ']);
      expect(eligible.map((d) => d.name), containsAll(['Lumpia Shanghai', 'Pancit Canton']));
      expect(eligible.any((d) => d.name == 'Sarciadong Manok'), isFalse);
    });
  });

  group('Cross-device lock-in sync Tests', () {
    const dishes = [
      Dish(name: 'Adobo Baboy', family: 'Adobo', category: 'Main'),
      Dish(name: 'Atchara', family: 'Atchara', category: 'Side'),
    ];

    MealPlan otherPhonePlan() => MealPlan(
          date: '2026-09-08',
          tier: PlanTier.standard,
          mainDish: 'Sinigang Baboy',
          sideDish: '',
          chefName: 'Jen',
          lockedAt: DateTime(2026, 9, 8, 10),
        );

    test('remote lock-in switches an open planner to the locked plan and ignores late spins', () {
      final notifier = VotingNotifier(
        filterService: FilterService(),
        firestoreService: FakeFirestoreService(),
      );
      notifier.initializeForTier(
        tier: PlanTier.standard,
        eligibleDishes: dishes,
        chefName: ChefAccount.chef1.name,
      );
      notifier.rerollMain();

      notifier.applyRemoteLockedPlan(otherPhonePlan());

      expect(notifier.state.step, VotingStep.submitted);
      expect(notifier.state.lockedByOther, isTrue);
      expect(notifier.state.savedPlan?.chefName, 'Jen');
      expect(notifier.state.currentMain?.name, 'Sinigang Baboy');
      expect(notifier.state.sideIsNone, isTrue);

      // A spin that finishes after the remote lock must not change the shown plan
      notifier.setMain(dishes.first);
      expect(notifier.state.currentMain?.name, 'Sinigang Baboy');
    });

    test('remote plan for a different tier is ignored', () {
      final notifier = VotingNotifier(
        filterService: FilterService(),
        firestoreService: FakeFirestoreService(),
      );
      notifier.initializeForTier(
        tier: PlanTier.premium,
        eligibleDishes: dishes,
        chefName: ChefAccount.chef1.name,
      );
      notifier.applyRemoteLockedPlan(otherPhonePlan()); // standard tier
      expect(notifier.state.step, VotingStep.selectDish);
    });

    test('lockIn does not overwrite a plan already locked by another device', () async {
      final firestoreService = FakeFirestoreService();
      final notifier = VotingNotifier(
        filterService: FilterService(),
        firestoreService: firestoreService,
      );
      notifier.initializeForTier(
        tier: PlanTier.standard,
        eligibleDishes: dishes,
        chefName: ChefAccount.chef1.name,
      );
      notifier.rerollBoth();

      // Another phone saved its plan after this planner was opened
      firestoreService.savedPlan = otherPhonePlan();

      await notifier.lockIn();

      expect(firestoreService.savedPlan?.chefName, 'Jen');
      expect(firestoreService.savedPlan?.mainDish, 'Sinigang Baboy');
      expect(notifier.state.step, VotingStep.submitted);
      expect(notifier.state.lockedByOther, isTrue);
      expect(notifier.state.savedPlan?.chefName, 'Jen');
    });
  });

  group('ChefAccount Admin & Phone Normalization / Inactive Rejection Tests', () {
    test('normalizePhone strips +63, leading 0, and non-digits consistently', () {
      expect(ChefAccount.normalizePhone('+639150411673'), '9150411673');
      expect(ChefAccount.normalizePhone('09150411673'), '9150411673');
      expect(ChefAccount.normalizePhone('915 041 1673'), '9150411673');
      expect(ChefAccount.normalizePhone('6309150411673'), '9150411673');
    });

    test('isDuplicatePhone detects duplicates across normalized formats and respects excludeChefId', () {
      final existing = [
        ChefAccount.chef1, // phone: 9150411673
        ChefAccount.chef2, // phone: 9072285409
      ];

      expect(ChefAccount.isDuplicatePhone('9150411673', existing), isTrue);
      expect(ChefAccount.isDuplicatePhone('+639150411673', existing), isTrue);
      expect(ChefAccount.isDuplicatePhone('09072285409', existing), isTrue);
      expect(ChefAccount.isDuplicatePhone('9998887777', existing), isFalse);

      // Editing chef_1 with their own phone is not treated as a duplicate
      expect(
        ChefAccount.isDuplicatePhone(
          '09150411673',
          existing,
          excludeChefId: 'chef_1',
        ),
        isFalse,
      );
    });

    test('inactive chefs are rejected by validateLoginEligibility and defaults are backward-compatible', () {
      expect(ChefAccount.chef1.isAdmin, isTrue);
      expect(ChefAccount.chef1.isActive, isTrue);
      expect(ChefAccount.chef1.validateLoginEligibility(), isNull);

      final deactivated = ChefAccount.chef2.copyWith(isActive: false);
      expect(deactivated.isActive, isFalse);
      expect(deactivated.validateLoginEligibility(), isNotNull);
      expect(
        deactivated.validateLoginEligibility(),
        contains('deactivated'),
      );

      // Missing fields in existing Firestore documents default safely
      final legacyChef1 = ChefAccount.fromFirestore({
        'id': 'chef_1',
        'name': 'VIP Scale',
        'phone': '9150411673',
        'pin': '1111',
      }, 'chef_1');
      expect(legacyChef1.isAdmin, isTrue);
      expect(legacyChef1.isActive, isTrue);

      final legacyOther = ChefAccount.fromFirestore({
        'id': 'chef_99',
        'name': 'New Chef',
        'phone': '9123456789',
        'pin': '4321',
      }, 'chef_99');
      expect(legacyOther.isAdmin, isFalse);
      expect(legacyOther.isActive, isTrue);

      final inactiveFromFirestore = ChefAccount.fromFirestore({
        'id': 'chef_2',
        'name': 'Jen',
        'phone': '9072285409',
        'pin': '2222',
        'isActive': false,
      }, 'chef_2');
      expect(inactiveFromFirestore.isActive, isFalse);
      expect(inactiveFromFirestore.validateLoginEligibility(), isNotNull);
    });
  });
}
