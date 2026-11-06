import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/plan_tier.dart';
import '../services/auth_service.dart';
import '../services/filter_service.dart';
import '../services/firestore_service.dart';
import '../services/sheet_service.dart';
import '../services/session_service.dart';

// -----------------------------------------------------------------------------
// Core Services
// -----------------------------------------------------------------------------

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final sessionServiceProvider = Provider<SessionService>((ref) => SessionService());
final firestoreServiceProvider =
    Provider<FirestoreService>((ref) => FirestoreService());
final sheetServiceProvider = Provider<SheetService>((ref) => SheetService());
final filterServiceProvider =
    Provider<FilterService>((ref) => FilterService());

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
// Menu Providers (Firestore with Sheets Fallback)
// -----------------------------------------------------------------------------

/// Live stream of all dishes in Firestore (used by Menu Management)
final allDishesStreamProvider = StreamProvider<List<Dish>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamDishes(onlyActive: false);
});

/// Master menu for legacy or fallback
final masterMenuProvider = FutureProvider<List<Dish>>((ref) async {
  final firestoreService = ref.read(firestoreServiceProvider);
  try {
    final firestoreDishes = await firestoreService.getDishes(onlyActive: true);
    if (firestoreDishes.isNotEmpty) return firestoreDishes;
  } catch (_) {}
  final sheetService = ref.read(sheetServiceProvider);
  return sheetService.fetchMenu();
});

/// Menu dishes for a specific plan tier (FastFood, Jen, Standard, Premium).
/// Pulls active dishes from Firestore first; if Firestore is empty, falls back
/// to Google Sheets so existing setup continues working seamlessly before import.
final tierMenuProvider =
    FutureProvider.family<List<Dish>, PlanTier>((ref, tier) async {
  final firestoreService = ref.read(firestoreServiceProvider);
  try {
    final firestoreDishes = await firestoreService.getDishes(
      tier: tier,
      onlyActive: true,
    );
    if (firestoreDishes.isNotEmpty) {
      return firestoreDishes;
    }
  } catch (_) {}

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
    StreamProvider<Map<PlanTier, MealPlan?>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestoreService = ref.read(firestoreServiceProvider);
  final today = firestoreService.todayString;

  yield* firestoreService.streamAllMealPlansForDate(today).map((plans) {
    final map = <PlanTier, MealPlan?>{
      PlanTier.fastFood: null,
      PlanTier.standard: null,
      PlanTier.premium: null,
    };
    for (final p in plans) {
      map[p.tier] = p;
    }
    return map;
  });
});

/// Live stream of all locked-in meal plans (History tab).
final mealPlanHistoryProvider = StreamProvider<List<MealPlan>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamMealPlanHistory();
});

// -----------------------------------------------------------------------------
// Meal Planning State Notifier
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

  String get _todayDateString => _firestoreService.todayString;

  String _mainsPrefKey(PlanTier tier) =>
      'seen_mains_${_todayDateString}_${tier.name}';
  String _sidesPrefKey(PlanTier tier) =>
      'seen_sides_${_todayDateString}_${tier.name}';

  Future<void> _loadSeenDishesForToday(PlanTier tier) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedMains = prefs.getStringList(_mainsPrefKey(tier)) ?? [];
      final storedSides = prefs.getStringList(_sidesPrefKey(tier)) ?? [];
      _seenMains.addAll(storedMains.map((s) => s.trim().toLowerCase()));
      _seenSides.addAll(storedSides.map((s) => s.trim().toLowerCase()));
    } catch (_) {}
  }

  Future<void> _saveSeenDishesForToday(PlanTier tier) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_mainsPrefKey(tier), _seenMains.toList());
      await prefs.setStringList(_sidesPrefKey(tier), _seenSides.toList());
    } catch (_) {}
  }

  /// Removes a deleted meal plan's dishes from today's seen cache so they can be rerolled immediately.
  Future<void> releaseDishesForReroll({
    required PlanTier tier,
    required String mainDish,
    required String sideDish,
  }) async {
    final mainKey = mainDish.trim().toLowerCase();
    final sideKey = sideDish.trim().toLowerCase();
    if (_tier == tier) {
      _seenMains.remove(mainKey);
      _seenSides.remove(sideKey);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final mainsKey = _mainsPrefKey(tier);
      final sidesKey = _sidesPrefKey(tier);
      final storedMains = (prefs.getStringList(mainsKey) ?? [])
          .where((s) => s.trim().toLowerCase() != mainKey)
          .toList();
      final storedSides = (prefs.getStringList(sidesKey) ?? [])
          .where((s) => s.trim().toLowerCase() != sideKey)
          .toList();
      await prefs.setStringList(mainsKey, storedMains);
      await prefs.setStringList(sidesKey, storedSides);
    } catch (_) {}
  }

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

    // Load persisted memory of dishes shown today for this tier
    _loadSeenDishesForToday(tier);

    if (existingPlan != null) {
      _seenMains.add(existingPlan.mainDish.trim().toLowerCase());
      _seenSides.add(existingPlan.sideDish.trim().toLowerCase());
      _saveSeenDishesForToday(tier);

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

  Dish? _pickRandomDish(
    String category,
    Set<String> seen, {
    String? currentDishName,
  }) {
    final effectiveExcludes = Set<String>.from(seen);
    if (currentDishName != null && currentDishName.trim().isNotEmpty) {
      effectiveExcludes.add(currentDishName.trim().toLowerCase());
    }

    // Try to find an unseen dish for today
    var dish = _filterService.getRandomDish(
      _eligibleDishes,
      category,
      excludeNames: effectiveExcludes,
      lastWinningVariationByFamily: _recentWinningVariations,
    );

    // If all dishes have already been seen today, reset the pool
    // BUT still exclude the currently displayed dish so it never repeats immediately
    if (dish == null) {
      seen.clear();
      final immediateExclude = <String>{};
      if (currentDishName != null && currentDishName.trim().isNotEmpty) {
        immediateExclude.add(currentDishName.trim().toLowerCase());
      }
      dish = _filterService.getRandomDish(
        _eligibleDishes,
        category,
        excludeNames: immediateExclude,
        lastWinningVariationByFamily: _recentWinningVariations,
      );
      // Absolute fallback if only 1 dish exists in the entire category
      dish ??= _filterService.getRandomDish(
        _eligibleDishes,
        category,
        lastWinningVariationByFamily: _recentWinningVariations,
      );
    }

    if (dish != null) {
      seen.add(dish.name.trim().toLowerCase());
      _saveSeenDishesForToday(_tier);
    }
    return dish;
  }

  /// Picks the next random Main dish without immediately updating state.
  Dish? pickNextMain({String? currentDishName}) {
    return _pickRandomDish(
      'Main',
      _seenMains,
      currentDishName: currentDishName ?? state.currentMain?.name,
    );
  }

  /// Picks the next random Side dish without immediately updating state.
  Dish? pickNextSide({String? currentDishName}) {
    return _pickRandomDish(
      'Side',
      _seenSides,
      currentDishName: currentDishName ?? state.currentSide?.name,
    );
  }

  /// Updates state with the newly selected Main dish.
  void setMain(Dish dish) {
    _seenMains.add(dish.name.trim().toLowerCase());
    _saveSeenDishesForToday(_tier);
    state = state.copyWith(currentMain: dish, isMainLocked: false);
  }

  /// Updates state with the newly selected Side dish.
  void setSide(Dish dish) {
    _seenSides.add(dish.name.trim().toLowerCase());
    _saveSeenDishesForToday(_tier);
    state = state.copyWith(currentSide: dish, isSideLocked: false);
  }

  /// Updates state with both dishes.
  void setBoth({Dish? main, Dish? side}) {
    if (main != null) _seenMains.add(main.name.trim().toLowerCase());
    if (side != null) _seenSides.add(side.name.trim().toLowerCase());
    _saveSeenDishesForToday(_tier);
    state = state.copyWith(
      currentMain: main ?? state.currentMain,
      currentSide: side ?? state.currentSide,
    );
  }

  /// Generates or rerolls the main course specifically.
  void rerollMain() {
    final main = pickNextMain();
    if (main != null) {
      setMain(main);
    }
  }

  /// Toggles the lock state of the main course and auto-submits if both are locked.
  Future<void> toggleLockMain({
    PlanTier? tierOverride,
    String? chefOverride,
  }) async {
    if (state.currentMain == null) return;
    final nextLocked = !state.isMainLocked;
    state = state.copyWith(isMainLocked: nextLocked);
    if (nextLocked && state.isSideLocked && state.currentSide != null) {
      await lockIn(tierOverride: tierOverride, chefOverride: chefOverride);
    }
  }

  /// Generates or rerolls the side dish specifically.
  void rerollSide() {
    final side = pickNextSide();
    if (side != null) {
      setSide(side);
    }
  }

  /// Toggles the lock state of the side dish and auto-submits if both are locked.
  Future<void> toggleLockSide({
    PlanTier? tierOverride,
    String? chefOverride,
  }) async {
    if (state.currentSide == null) return;
    final nextLocked = !state.isSideLocked;
    state = state.copyWith(isSideLocked: nextLocked);
    if (nextLocked && state.isMainLocked && state.currentMain != null) {
      await lockIn(tierOverride: tierOverride, chefOverride: chefOverride);
    }
  }

  /// Generates both dishes initially or rerolls all unlocked dishes.
  void rerollBoth() {
    Dish? nextMain = state.currentMain;
    Dish? nextSide = state.currentSide;

    if (!state.isMainLocked) {
      nextMain = pickNextMain() ?? state.currentMain;
    }
    if (!state.isSideLocked) {
      nextSide = pickNextSide() ?? state.currentSide;
    }

    setBoth(main: nextMain, side: nextSide);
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

      state = state.copyWith(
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
        errorMessage: 'Failed to lock in meal plan: $e',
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
