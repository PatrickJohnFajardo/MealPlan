import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_voter/data/fast_food_menu.dart';
import 'package:meal_voter/data/filipino_premium_menu.dart';
import 'package:meal_voter/data/ilonggo_standard_menu.dart';
import 'package:meal_voter/models/attendance_record.dart';
import 'package:meal_voter/models/chef_account.dart';
import 'package:meal_voter/models/dish.dart';
import 'package:meal_voter/models/meal_plan.dart';
import 'package:meal_voter/models/meal_slot.dart';
import 'package:meal_voter/models/pantry_item.dart';
import 'package:meal_voter/models/plan_tier.dart';
import 'package:meal_voter/models/poll_option.dart';
import 'package:meal_voter/models/voting_session.dart';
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
    MealSlot mealSlot = MealSlot.lunch,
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
    MealSlot mealSlot = MealSlot.lunch,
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

  group('Spark Backend: Shift Attendance, Meal Slots & Majority Voting Tests', () {
    test('AttendanceRecord shift eligibility for Lunch and Dinner', () {
      final now = DateTime(2026, 12, 16, 8, 30);
      final fullDay = AttendanceRecord(
        chefId: 'chef_3',
        chefName: 'Chef 3',
        date: '2026-12-16',
        shiftType: ShiftType.fullDay,
        clockedInAt: now,
        updatedAt: now,
      );
      final halfDayLunch = AttendanceRecord(
        chefId: 'chef_2',
        chefName: 'Jen',
        date: '2026-12-16',
        shiftType: ShiftType.halfDay,
        halfDaySlot: MealSlot.lunch,
        clockedInAt: now,
        updatedAt: now,
      );
      final halfDayDinner = AttendanceRecord(
        chefId: 'chef_4',
        chefName: 'Chef 4',
        date: '2026-12-16',
        shiftType: ShiftType.halfDay,
        halfDaySlot: MealSlot.dinner,
        clockedInAt: now,
        updatedAt: now,
      );

      expect(fullDay.isEligibleForSlot(MealSlot.lunch), isTrue);
      expect(fullDay.isEligibleForSlot(MealSlot.dinner), isTrue);
      expect(halfDayLunch.isEligibleForSlot(MealSlot.lunch), isTrue);
      expect(halfDayLunch.isEligibleForSlot(MealSlot.dinner), isFalse);
      expect(halfDayDinner.isEligibleForSlot(MealSlot.lunch), isFalse);
      expect(halfDayDinner.isEligibleForSlot(MealSlot.dinner), isTrue);
    });

    test('VotingSession computes strict majority threshold and winner accurately', () {
      expect(VotingSession.computeMajorityThreshold(1), 1);
      expect(VotingSession.computeMajorityThreshold(2), 2);
      expect(VotingSession.computeMajorityThreshold(3), 2);
      expect(VotingSession.computeMajorityThreshold(4), 3);
      expect(VotingSession.computeMajorityThreshold(5), 3);
      expect(VotingSession.computeMajorityThreshold(6), 4);

      final session = VotingSession(
        date: '2026-12-16',
        mealSlot: MealSlot.lunch,
        tier: PlanTier.fastFood,
        dryDish: const ShortlistDish(id: '1', name: 'Classic Cheeseburger'),
        soupDish: const ShortlistDish(id: '2', name: 'Sinigang na Baboy'),
        dryVotes: 3,
        soupVotes: 2,
        eligibleVoterCount: 6,
        votingClosesAt: DateTime(2026, 12, 16, 10, 30),
        createdBy: 'Chef 3',
        createdAt: DateTime(2026, 12, 16, 8, 0),
      );

      expect(session.resolvedId, '2026-12-16_lunch_fastFood');
      expect(session.majorityThreshold, 4);
      expect(session.majorityWinnerType, isNull);
      expect(session.isExpiredAt(DateTime(2026, 12, 16, 10, 0)), isFalse);
      expect(session.isExpiredAt(DateTime(2026, 12, 16, 10, 30)), isTrue);

      final majoritySession = VotingSession(
        date: '2026-12-16',
        mealSlot: MealSlot.lunch,
        tier: PlanTier.fastFood,
        dryDish: const ShortlistDish(id: '1', name: 'Classic Cheeseburger'),
        soupDish: const ShortlistDish(id: '2', name: 'Sinigang na Baboy'),
        dryVotes: 4,
        soupVotes: 1,
        eligibleVoterCount: 6,
        createdBy: 'Chef 3',
        createdAt: DateTime(2026, 12, 16, 8, 0),
      );
      expect(majoritySession.majorityWinnerType, 'dry');
    });

    test('MealPlan includes mealSlot, kitchenStatus, and lockSource', () {
      final plan = MealPlan(
        date: '2026-12-16',
        mealSlot: MealSlot.dinner,
        tier: PlanTier.premium,
        mainDish: 'Beef Caldereta',
        sideDish: 'Chop Suey',
        chefName: 'Chef 3',
        kitchenStatus: KitchenStatus.cooking,
        lockSource: LockSource.majorityAutoLock,
        lockedAt: DateTime(2026, 12, 16, 15, 33),
      );

      expect(plan.resolvedId, '2026-12-16_dinner_premium');
      expect(plan.kitchenStatus.badgeLabel, 'In Progress');
      expect(plan.kitchenStatus.headline, 'Your request is Cooking');
      expect(plan.kitchenStatus.subtitleForSlot(plan.mealSlot),
          'Dinner preparation is underway.');

      final roundTripped = MealPlan.fromFirestore(
        plan.toFirestore(),
        id: plan.resolvedId,
      );
      expect(roundTripped.mealSlot, MealSlot.dinner);
      expect(roundTripped.kitchenStatus, KitchenStatus.cooking);
      expect(roundTripped.lockSource, LockSource.majorityAutoLock);
    });
  });

  group('CHOMP Phase 2: Dual-Role Auth & View Mode Switcher Tests', () {
    test('ChefAccount role helpers distinguish admin, chef, and voter', () {
      const voter = ChefAccount(
        id: 'user_9171234567',
        name: 'Alex Santos',
        phone: '9171234567',
        pin: '4321',
        role: 'voter',
        firebaseUid: 'anon_uid_123',
      );
      const chef = ChefAccount(
        id: 'chef_2',
        name: 'Jen',
        phone: '9072285409',
        pin: '2222',
        role: 'chef',
      );

      expect(voter.isVoter, isTrue);
      expect(voter.isChefOrAdmin, isFalse);
      expect(voter.roleDisplayLabel, 'User');

      expect(chef.isVoter, isFalse);
      expect(chef.isChefOrAdmin, isTrue);
      expect(chef.roleDisplayLabel, 'Chef');

      expect(ChefAccount.chef1.isChefOrAdmin, isTrue);
      expect(ChefAccount.chef1.roleDisplayLabel, 'Admin');

      final roundTripped = ChefAccount.fromFirestore(voter.toFirestore(), voter.id);
      expect(roundTripped.role, 'voter');
      expect(roundTripped.firebaseUid, 'anon_uid_123');
      expect(roundTripped.isVoter, isTrue);
    });

    test('effectiveViewModeProvider locks CHOMP Chef App to chef mode', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(activeChefProvider.notifier).state = ChefAccount.chef2;
      expect(container.read(effectiveViewModeProvider), AppViewMode.chef);

      // Even if activeViewModeProvider changes, dedicated Chef/Household App stays in chef mode
      container.read(activeViewModeProvider.notifier).state = AppViewMode.user;
      expect(container.read(effectiveViewModeProvider), AppViewMode.chef);
    });

    test('SmartDishMatch auto-disables dishes when required pantry item is out of stock', () {
      const sinigang = Dish(
        id: 'd1',
        name: 'Pork Sinigang',
        family: 'Sinigang',
        category: 'Main',
        requiredIngredients: ['Pork Belly', 'Kangkong'],
      );
      const adobo = Dish(
        id: 'd2',
        name: 'Chicken Adobo',
        family: 'Adobo',
        category: 'Main',
        requiredIngredients: ['Chicken'],
      );

      final pantry = [
        PantryItem(id: 'p1', name: 'Pork Belly', status: StockStatus.outOfStock),
        PantryItem(id: 'p2', name: 'Kangkong', status: StockStatus.inStock),
        PantryItem(id: 'p3', name: 'Chicken', status: StockStatus.inStock),
      ];

      final sinigangMatch = SmartDishMatch.evaluate(sinigang, pantry);
      final adoboMatch = SmartDishMatch.evaluate(adobo, pantry);

      expect(sinigangMatch.isCookableNow, isFalse);
      expect(sinigangMatch.missingIngredients, ['Pork Belly']);
      expect(adoboMatch.isCookableNow, isTrue);
    });

    test('SmartDishMatch matches singular and plural ingredient names accurately', () {
      const omelette = Dish(
        id: 'd3',
        name: 'Tomato Omelette',
        family: 'Egg',
        category: 'Main',
        requiredIngredients: ['Eggs', 'Tomatoes', 'Berries'],
      );
      final pantry = [
        PantryItem(id: 'p1', name: 'Egg', status: StockStatus.inStock),
        PantryItem(id: 'p2', name: 'Tomato', status: StockStatus.inStock),
        PantryItem(id: 'p3', name: 'Berry', status: StockStatus.inStock),
      ];

      expect(PantryItem.canonicalIngredientKey('Lemongrass'), 'lemongrass');
      final match = SmartDishMatch.evaluate(omelette, pantry);
      expect(match.isCookableNow, isTrue);
      expect(match.missingIngredients, isEmpty);
    });

    test('FilterService.getLockedOutKeys flags entire dish family for poll warnings', () {
      final filter = FilterService();
      const dishes = [
        Dish(id: '1', name: 'Adobo Manok', family: 'Adobo', category: 'Main'),
        Dish(id: '2', name: 'Adobo Baboy', family: 'Adobo', category: 'Main'),
        Dish(id: '3', name: 'Pork Sinigang', family: 'Sinigang', category: 'Main'),
      ];

      final locked = filter.getLockedOutKeys(dishes, ['Adobo Manok']);
      expect(filter.isDishLockedOut(dishes[0], locked), isTrue);
      expect(filter.isDishLockedOut(dishes[1], locked), isTrue);
      expect(filter.isDishLockedOut(dishes[2], locked), isFalse);
    });

    test('FilipinoPremiumMenu provides valid servable Main and Side dishes for Premium Spinner', () {
      final dishes = FilipinoPremiumMenu.dishes;
      final ids = dishes.map((d) => d.id).toSet();
      final mains = dishes.where((d) => d.isMain).toList();
      final sides = dishes.where((d) => d.isSide).toList();

      expect(ids.length, dishes.length); // All IDs unique
      expect(mains.length, greaterThanOrEqualTo(15));
      expect(sides.length, greaterThanOrEqualTo(6));
      expect(dishes.every((d) => d.tiers.contains(PlanTier.premium)), isTrue);
      expect(dishes.every((d) => d.family.trim().isNotEmpty), isTrue);
      expect(mains.any((d) => d.isSaucy), isTrue);
      expect(mains.any((d) => !d.isSaucy), isTrue);
    });

    test('IlonggoStandardMenu provides valid everyday Ilonggo Main and Side dishes for Standard Spinner', () {
      final dishes = IlonggoStandardMenu.dishes;
      final ids = dishes.map((d) => d.id).toSet();
      final mains = dishes.where((d) => d.isMain).toList();
      final sides = dishes.where((d) => d.isSide).toList();

      expect(ids.length, dishes.length);
      expect(mains.length, greaterThanOrEqualTo(10));
      expect(sides.length, greaterThanOrEqualTo(4));
      expect(dishes.every((d) => d.tiers.contains(PlanTier.standard)), isTrue);
      expect(dishes.every((d) => d.family.trim().isNotEmpty), isTrue);
      expect(mains.any((d) => d.isSaucy), isTrue);
      expect(mains.any((d) => !d.isSaucy), isTrue);
    });

    test('FastFoodMenu provides valid Filipino Fast Food Main and Side dishes', () {
      final dishes = FastFoodMenu.dishes;
      final ids = dishes.map((d) => d.id).toSet();
      final mains = dishes.where((d) => d.isMain).toList();
      final sides = dishes.where((d) => d.isSide).toList();

      expect(ids.length, dishes.length);
      expect(mains.length, greaterThanOrEqualTo(10));
      expect(sides.length, greaterThanOrEqualTo(4));
      expect(dishes.every((d) => d.tiers.contains(PlanTier.fastFood)), isTrue);
      expect(dishes.every((d) => d.family.trim().isNotEmpty), isTrue);
    });
  });

  group('CHOMP Phase 3: Public Poll Option & Cutoff Resolution Tests', () {
    test('PollOption normalizes dish names and round-trips Firestore map', () {
      expect(PollOption.normalizeDishName('  Pork   Sinigang  '), 'pork sinigang');
      expect(PollOption.normalizeDishName('SINIGANG'), 'sinigang');

      final opt = PollOption(
        id: 'opt_1',
        dishName: 'Pork Sinigang',
        dishId: 'dish_10',
        requestedById: 'user_1',
        requestedByName: 'Alex',
        notes: 'Extra sour please',
        voteCount: 3,
        createdAt: DateTime(2026, 12, 17, 9, 30),
      );
      expect(opt.isFromMenu, isTrue);
      expect(opt.isActive, isTrue);

      final roundTripped = PollOption.fromFirestore(opt.toFirestore(), id: opt.id);
      expect(roundTripped.dishName, 'Pork Sinigang');
      expect(roundTripped.normalizedName, 'pork sinigang');
      expect(roundTripped.dishId, 'dish_10');
      expect(roundTripped.voteCount, 3);
      expect(roundTripped.notes, 'Extra sour please');
    });

    test('PublicPollCutoffResolution detects majority, clear winner, ties, and ignores removed options', () {
      final now = DateTime(2026, 12, 17, 10, 0);
      final optA = PollOption(
        id: 'a',
        dishName: 'Adobo',
        requestedById: 'u1',
        requestedByName: 'Alex',
        voteCount: 2,
        createdAt: now,
      );
      final optB = PollOption(
        id: 'b',
        dishName: 'Sinigang',
        requestedById: 'u2',
        requestedByName: 'Bea',
        voteCount: 3,
        createdAt: now.add(const Duration(minutes: 1)),
      );
      final optRemoved = PollOption(
        id: 'c',
        dishName: 'Lechon',
        requestedById: 'u3',
        requestedByName: 'Carl',
        voteCount: 5,
        isRemovedByChef: true,
        removedReason: 'No ingredients',
        createdAt: now,
      );

      // Majority threshold = 3 -> Sinigang wins; removed Lechon is ignored
      final majority = PublicPollCutoffResolution.findMajorityWinner(
        [optA, optB, optRemoved],
        3,
      );
      expect(majority?.id, 'b');

      // Clear cutoff leader
      final clear = PublicPollCutoffResolution.resolveAtCutoff([optA, optB, optRemoved]);
      expect(clear.hasClearWinner, isTrue);
      expect(clear.winner?.id, 'b');
      expect(clear.isTie, isFalse);

      // Tie at cutoff -> flagged for Chef tie-break
      final optATied = optA.copyWith(voteCount: 3);
      final tied = PublicPollCutoffResolution.resolveAtCutoff([optATied, optB, optRemoved]);
      expect(tied.isTie, isTrue);
      expect(tied.hasClearWinner, isFalse);
      expect(tied.tiedOptions.map((o) => o.id).toList(), ['a', 'b']);

      // Zero votes
      final empty = PublicPollCutoffResolution.resolveAtCutoff([
        optA.copyWith(voteCount: 0),
      ]);
      expect(empty.hasNoVotes, isTrue);
    });
  });
}
