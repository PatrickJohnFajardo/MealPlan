import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../models/vote.dart';
import '../services/auth_service.dart';
import '../services/filter_service.dart';
import '../services/firestore_service.dart';
import '../services/sheet_service.dart';
import '../services/tally_service.dart';

// -----------------------------------------------------------------------------
// Core Services
// -----------------------------------------------------------------------------

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final firestoreServiceProvider =
    Provider<FirestoreService>((ref) => FirestoreService());
final sheetServiceProvider = Provider<SheetService>((ref) => SheetService());
final filterServiceProvider =
    Provider<FilterService>((ref) => FilterService());
final tallyServiceProvider = Provider<TallyService>((ref) => TallyService());

// -----------------------------------------------------------------------------
// Chef Session & Tier Navigation State
// -----------------------------------------------------------------------------

/// Active logged-in Chef account (Chef 1 or Chef 2)
final activeChefProvider = StateProvider<ChefAccount?>((ref) => null);

/// Currently selected tier ("Jen", "Standard", "Premium")
final selectedTierProvider = StateProvider<PlanTier?>((ref) => null);

// -----------------------------------------------------------------------------
// Authentication (Anonymous for Firebase rules)
// -----------------------------------------------------------------------------

final authProvider = FutureProvider<String>((ref) async {
  final authService = ref.read(authServiceProvider);
  return authService.signInAnonymously();
});

// -----------------------------------------------------------------------------
// Menu Providers (Google Sheets per Tier)
// -----------------------------------------------------------------------------

/// Master menu for legacy or fallback
final masterMenuProvider = FutureProvider<List<Dish>>((ref) async {
  final sheetService = ref.read(sheetServiceProvider);
  return sheetService.fetchMenu();
});

/// Menu dishes for a specific plan tier (Jen, Standard, Premium)
final tierMenuProvider =
    FutureProvider.family<List<Dish>, PlanTier>((ref, tier) async {
  final sheetService = ref.read(sheetServiceProvider);
  return sheetService.fetchMenuForTier(tier);
});

// -----------------------------------------------------------------------------
// Recent Winners (Firestore - 8 Day Lockout)
// -----------------------------------------------------------------------------

final recentWinnersProvider = FutureProvider<List<String>>((ref) async {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getRecentWinningDishNames();
});

final recentWinningVariationsProvider =
    FutureProvider<Map<String, String>>((ref) async {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getMostRecentWinningVariationsByFamily();
});

// -----------------------------------------------------------------------------
// Eligible Dishes for a Tier
// -----------------------------------------------------------------------------

final eligibleDishesForTierProvider =
    FutureProvider.family<List<Dish>, PlanTier>((ref, tier) async {
  final allDishes = await ref.watch(tierMenuProvider(tier).future);
  final recentWinners = await ref.watch(recentWinnersProvider.future);
  final filterService = ref.read(filterServiceProvider);
  return filterService.filterEligible(allDishes, recentWinners);
});

// -----------------------------------------------------------------------------
// Today's Locked-in Meal Plans for All Tiers
// -----------------------------------------------------------------------------

final todayAllMealPlansProvider =
    FutureProvider<Map<PlanTier, MealPlan?>>((ref) async {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestoreService = ref.read(firestoreServiceProvider);
  final today = firestoreService.todayString;

  final map = <PlanTier, MealPlan?>{
    PlanTier.jen: null,
    PlanTier.standard: null,
    PlanTier.premium: null,
  };

  try {
    final plans = await firestoreService.getAllMealPlansForDate(today);
    for (final p in plans) {
      map[p.tier] = p;
    }
  } catch (_) {}

  return map;
});

// -----------------------------------------------------------------------------
// Legacy Existing Vote Check
// -----------------------------------------------------------------------------

final existingVoteProvider = FutureProvider<Vote?>((ref) async {
  final uid = await ref.watch(authProvider.future);
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getTodayVote(uid);
});

// -----------------------------------------------------------------------------
// Voting & Meal Planning State Notifier
// -----------------------------------------------------------------------------

enum VotingStep {
  loading,
  selectDish,
  submitting,
  submitted,
  error,
}

class VotingState {
  final VotingStep step;
  final PlanTier? tier;
  final Dish? currentMain;
  final Dish? currentSide;
  final bool isMainLocked;
  final bool isSideLocked;
  final String? errorMessage;
  final MealPlan? savedPlan;

  const VotingState({
    this.step = VotingStep.loading,
    this.tier,
    this.currentMain,
    this.currentSide,
    this.isMainLocked = false,
    this.isSideLocked = false,
    this.errorMessage,
    this.savedPlan,
  });

  Dish? get currentDish => currentMain;
  Dish? get lockedMain => currentMain;
  Dish? get lockedSide => currentSide;

  VotingState copyWith({
    VotingStep? step,
    PlanTier? tier,
    Dish? currentMain,
    Dish? currentSide,
    bool? isMainLocked,
    bool? isSideLocked,
    String? errorMessage,
    MealPlan? savedPlan,
  }) {
    return VotingState(
      step: step ?? this.step,
      tier: tier ?? this.tier,
      currentMain: currentMain ?? this.currentMain,
      currentSide: currentSide ?? this.currentSide,
      isMainLocked: isMainLocked ?? this.isMainLocked,
      isSideLocked: isSideLocked ?? this.isSideLocked,
      errorMessage: errorMessage ?? this.errorMessage,
      savedPlan: savedPlan ?? this.savedPlan,
    );
  }
}

class VotingNotifier extends StateNotifier<VotingState> {
  final FilterService _filterService;
  final FirestoreService _firestoreService;
  List<Dish> _eligibleDishes = [];
  String _chefName = 'Chef';
  PlanTier _tier = PlanTier.standard;
  Map<String, String> _recentWinningVariations = {};

  final Set<String> _seenMains = {};
  final Set<String> _seenSides = {};

  VotingNotifier({
    required FilterService filterService,
    required FirestoreService firestoreService,
  })  : _filterService = filterService,
        _firestoreService = firestoreService,
        super(const VotingState());

  /// Initializes planner for a specific tier, dishes, and chef
  void initializeForTier({
    required PlanTier tier,
    required List<Dish> eligibleDishes,
    required String chefName,
    Map<String, String>? recentWinningVariations,
    MealPlan? existingPlan,
  }) {
    _tier = tier;
    _eligibleDishes = eligibleDishes;
    _chefName = chefName;
    _recentWinningVariations = recentWinningVariations ?? {};
    _seenMains.clear();
    _seenSides.clear();

    if (existingPlan != null) {
      state = VotingState(
        step: VotingStep.submitted,
        tier: tier,
        currentMain: Dish(
          name: existingPlan.mainDish,
          family: '',
          category: 'Main',
        ),
        currentSide: Dish(
          name: existingPlan.sideDish,
          family: '',
          category: 'Side',
        ),
        isMainLocked: true,
        isSideLocked: true,
        savedPlan: existingPlan,
      );
    } else {
      state = VotingState(
        step: VotingStep.selectDish,
        tier: tier,
        currentMain: null,
        currentSide: null,
        isMainLocked: false,
        isSideLocked: false,
      );
    }
  }

  /// Legacy initialize
  void initialize(
    List<Dish> eligibleDishes,
    String uid, {
    Map<String, String>? recentWinningVariations,
  }) {
    initializeForTier(
      tier: PlanTier.standard,
      eligibleDishes: eligibleDishes,
      chefName: uid,
      recentWinningVariations: recentWinningVariations,
    );
  }

  void markAlreadyVoted(Vote existingVote) {
    state = VotingState(
      step: VotingStep.submitted,
      tier: _tier,
      currentMain: Dish(
        name: existingVote.mainDish,
        family: '',
        category: 'Main',
      ),
      currentSide: Dish(
        name: existingVote.sideDish,
        family: '',
        category: 'Side',
      ),
      isMainLocked: true,
      isSideLocked: true,
    );
  }

  void resetToVoteAgain() {
    _seenMains.clear();
    _seenSides.clear();
    state = VotingState(
      step: VotingStep.selectDish,
      tier: _tier,
      currentMain: null,
      currentSide: null,
      isMainLocked: false,
      isSideLocked: false,
    );
  }

  Dish? _pickRandomDish(String category, Set<String> seen) {
    final dish = _filterService.getRandomDish(
      _eligibleDishes,
      category,
      excludeNames: seen,
      lastWinningVariationByFamily: _recentWinningVariations,
    );
    if (dish == null) {
      seen.clear();
      final retry = _filterService.getRandomDish(
        _eligibleDishes,
        category,
        lastWinningVariationByFamily: _recentWinningVariations,
      );
      if (retry != null) {
        seen.add(retry.name);
      }
      return retry;
    }
    seen.add(dish.name);
    return dish;
  }

  /// Generates or rerolls the main course specifically.
  void rerollMain() {
    final main = _pickRandomDish('Main', _seenMains);
    if (main != null) {
      state = state.copyWith(currentMain: main, isMainLocked: false);
    }
  }

  /// Toggles the lock state of the main course.
  void toggleLockMain() {
    if (state.currentMain == null) return;
    state = state.copyWith(isMainLocked: !state.isMainLocked);
  }

  /// Generates or rerolls the side dish specifically.
  void rerollSide() {
    final side = _pickRandomDish('Side', _seenSides);
    if (side != null) {
      state = state.copyWith(currentSide: side, isSideLocked: false);
    }
  }

  /// Toggles the lock state of the side dish.
  void toggleLockSide() {
    if (state.currentSide == null) return;
    state = state.copyWith(isSideLocked: !state.isSideLocked);
  }

  /// Generates both dishes initially or rerolls all unlocked dishes.
  void rerollBoth() {
    Dish? nextMain = state.currentMain;
    Dish? nextSide = state.currentSide;

    if (!state.isMainLocked) {
      nextMain = _pickRandomDish('Main', _seenMains) ?? state.currentMain;
    }
    if (!state.isSideLocked) {
      nextSide = _pickRandomDish('Side', _seenSides) ?? state.currentSide;
    }

    state = state.copyWith(
      currentMain: nextMain,
      currentSide: nextSide,
    );
  }

  /// Alias for initial generate button.
  void generate() {
    rerollBoth();
  }

  /// Alias for global reroll button.
  void reroll() {
    rerollBoth();
  }

  /// Locks in meal plan for the current tier and chef.
  Future<void> lockIn({PlanTier? tierOverride, String? chefOverride}) async {
    final mainDish = state.currentMain;
    final sideDish = state.currentSide;
    if (mainDish == null || sideDish == null) return;

    final targetTier = tierOverride ?? _tier;
    final chefName = chefOverride ?? _chefName;

    state = state.copyWith(
      step: VotingStep.submitting,
      isMainLocked: true,
      isSideLocked: true,
    );

    try {
      final plan = MealPlan(
        date: _firestoreService.todayString,
        tier: targetTier,
        mainDish: mainDish.name,
        sideDish: sideDish.name,
        chefName: chefName,
        lockedAt: DateTime.now(),
      );

      await _firestoreService.saveMealPlan(plan);

      state = VotingState(
        step: VotingStep.submitted,
        tier: targetTier,
        currentMain: mainDish,
        currentSide: sideDish,
        isMainLocked: true,
        isSideLocked: true,
        savedPlan: plan,
      );
    } catch (e) {
      state = state.copyWith(
        step: VotingStep.error,
        errorMessage: 'Failed to lock in selection: $e',
      );
    }
  }

  /// Unlocks the meal plan for re-planning
  Future<void> unlockMealPlan() async {
    try {
      await _firestoreService.deleteMealPlan(
        date: _firestoreService.todayString,
        tier: _tier,
      );
      state = state.copyWith(
        step: VotingStep.selectDish,
        isMainLocked: false,
        isSideLocked: false,
        savedPlan: null,
      );
    } catch (e) {
      state = state.copyWith(
        step: VotingStep.error,
        errorMessage: 'Failed to unlock meal plan: $e',
      );
    }
  }
}

final votingProvider =
    StateNotifierProvider<VotingNotifier, VotingState>((ref) {
  final filterService = ref.read(filterServiceProvider);
  final firestoreService = ref.read(firestoreServiceProvider);
  return VotingNotifier(
    filterService: filterService,
    firestoreService: firestoreService,
  );
});
