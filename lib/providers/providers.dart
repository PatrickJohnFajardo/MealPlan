import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/attendance_record.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/household_member.dart';
import '../models/household_task.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/pantry_item.dart';
import '../models/plan_tier.dart';
import '../models/poll_option.dart';
import '../models/user_vote.dart';
import '../models/voting_session.dart';
import '../services/auth_service.dart';
import '../services/filter_service.dart';
import '../services/firestore_service.dart';
import '../services/session_service.dart';

// -----------------------------------------------------------------------------
// Core Services
// -----------------------------------------------------------------------------

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final sessionServiceProvider = Provider<SessionService>((ref) => SessionService());
final firestoreServiceProvider =
    Provider<FirestoreService>((ref) => FirestoreService());
final filterServiceProvider =
    Provider<FilterService>((ref) => FilterService());

// -----------------------------------------------------------------------------
// Chef Session & Tier Navigation State
// -----------------------------------------------------------------------------

/// Active logged-in account (Admin, Chef, or User/Voter)
final activeChefProvider = StateProvider<ChefAccount?>((ref) => null);

/// Active UI mode in the unified CHOMP app.
enum AppViewMode { chef, user }

/// Selected view mode for Chef/Admin accounts (defaults to Chef Console).
final activeViewModeProvider =
    StateProvider<AppViewMode>((ref) => AppViewMode.chef);

/// Effective view mode enforced across the unified CHOMP App.
///
/// Routes `voter` / `member` accounts to the Household Member UI (`MemberShell`)
/// and `admin`, `chef`, `helper` accounts to the Kitchen Staff Console.
final effectiveViewModeProvider = Provider<AppViewMode>((ref) {
  final account = ref.watch(activeChefProvider);
  if (account != null &&
      !account.isAdmin &&
      (account.role == 'voter' || account.role == 'member')) {
    return AppViewMode.user;
  }
  return AppViewMode.chef;
});

/// Live stream of all chef accounts in Firestore (used by Manage Chefs)
final allChefsStreamProvider = StreamProvider<List<ChefAccount>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamChefs();
});

/// Currently selected tier ("Fast Food", "Standard", "Premium")
final selectedTierProvider = StateProvider<PlanTier?>((ref) => null);

/// Currently selected meal slot on the Home & Food Plan screens (Lunch / Dinner)
final selectedMealSlotProvider = StateProvider<MealSlot>((ref) => MealSlot.lunch);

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

/// Master menu directly from Cloud Firestore (no Excel/Sheets fallback).
final masterMenuProvider = FutureProvider<List<Dish>>((ref) async {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getDishes(onlyActive: true);
});

/// Menu dishes for a specific plan tier (FastFood, Standard, Premium) from Firestore.
final tierMenuProvider =
    FutureProvider.family<List<Dish>, PlanTier>((ref, tier) async {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  if (tier == PlanTier.premium) {
    await firestoreService.seedFilipinoPremiumDishesIfNeeded();
  } else if (tier == PlanTier.standard) {
    await firestoreService.seedIlonggoStandardDishesIfNeeded();
  } else if (tier == PlanTier.fastFood) {
    await firestoreService.seedFastFoodDishesIfNeeded();
  }
  return firestoreService.getDishes(
    tier: tier,
    onlyActive: true,
  );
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

/// Normalized dish names and families currently in the 8-day family lockout window.
final lockedOutDishKeysProvider = Provider<Set<String>>((ref) {
  final allDishes = ref.watch(allDishesStreamProvider).valueOrNull ?? const [];
  final recentWinners =
      ref.watch(recentWinnersProvider).valueOrNull ?? const <String>[];
  if (recentWinners.isEmpty) return const {};
  return ref
      .read(filterServiceProvider)
      .getLockedOutKeys(allDishes, recentWinners);
});

// -----------------------------------------------------------------------------
// Today's Locked-in Meal Plans (Scoped by Lunch / Dinner Meal Slot)
// -----------------------------------------------------------------------------

final todayAllMealPlansProvider =
    StreamProvider<Map<PlanTier, MealPlan?>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestoreService = ref.read(firestoreServiceProvider);
  final selectedSlot = ref.watch(selectedMealSlotProvider);
  final today = firestoreService.todayString;

  yield* firestoreService
      .streamAllMealPlansForDate(today, mealSlot: selectedSlot)
      .map((plans) {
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

/// Active kitchen request for the Home screen's "Your request is Cooking" card.
/// Prioritizes any plan currently in `cooking`, then `pending`, then `ready`.
final activeKitchenRequestProvider = Provider<MealPlan?>((ref) {
  final plansAsync = ref.watch(todayAllMealPlansProvider);
  return plansAsync.maybeWhen(
    data: (map) {
      final locked = map.values.whereType<MealPlan>().toList();
      if (locked.isEmpty) return null;
      for (final status in const [
        KitchenStatus.cooking,
        KitchenStatus.pending,
        KitchenStatus.ready,
        KitchenStatus.served,
      ]) {
        final match = locked.where((p) => p.kitchenStatus == status);
        if (match.isNotEmpty) return match.first;
      }
      return locked.first;
    },
    orElse: () => null,
  );
});

/// Live stream of today's 2-dish voting sessions for the selected meal slot.
final todayVotingSessionsProvider =
    StreamProvider<List<VotingSession>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}

  final firestoreService = ref.read(firestoreServiceProvider);
  final selectedSlot = ref.watch(selectedMealSlotProvider);
  final today = firestoreService.todayString;

  yield* firestoreService.streamVotingSessionsForDate(
    today,
    mealSlot: selectedSlot,
  );
});

/// Live stream of the active chef's attendance record for today (Profile screen).
final todayAttendanceStreamProvider =
    StreamProvider<AttendanceRecord?>((ref) async* {
  final chef = ref.watch(activeChefProvider);
  if (chef == null) {
    yield null;
    return;
  }
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamTodayAttendance(chef.id);
});

/// Live stream of a chef's attendance records for a specific month (Calendar tab).
final monthlyAttendanceStreamProvider = StreamProvider.family<
    Map<String, AttendanceRecord>,
    ({String chefId, int year, int month})>((ref, args) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamAttendanceForMonth(
    chefId: args.chefId,
    year: args.year,
    month: args.month,
  );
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
  static const Dish noneSideDish = Dish(
    id: '__none_side__',
    name: 'None',
    family: '',
    category: 'Side',
  );

  final VotingStep step;
  final PlanTier? tier;
  final Dish? currentMain;
  final Dish? currentSide;
  final bool sideIsNone;
  final bool sideManuallyChosen;
  final bool isMainLocked;
  final bool isSideLocked;
  final String? errorMessage;
  final MealPlan? savedPlan;

  /// True when the shown locked plan was locked in from another device
  /// (detected live, or found already saved when this phone tried to lock in).
  final bool lockedByOther;

  const VotingState({
    this.step = VotingStep.loading,
    this.tier,
    this.currentMain,
    this.currentSide,
    this.sideIsNone = false,
    this.sideManuallyChosen = false,
    this.isMainLocked = false,
    this.isSideLocked = false,
    this.errorMessage,
    this.savedPlan,
    this.lockedByOther = false,
  });

  Dish? get currentDish => currentMain;
  Dish? get lockedMain => currentMain;
  Dish? get lockedSide => currentSide;

  /// Display text for the current side state ("None" when sideIsNone is true).
  String get sideDisplayName =>
      sideIsNone ? 'None' : (currentSide?.name ?? '-');

  VotingState copyWith({
    VotingStep? step,
    PlanTier? tier,
    Dish? currentMain,
    Dish? currentSide,
    bool clearSide = false,
    bool? sideIsNone,
    bool? sideManuallyChosen,
    bool? isMainLocked,
    bool? isSideLocked,
    String? errorMessage,
    MealPlan? savedPlan,
    bool clearSavedPlan = false,
    bool? lockedByOther,
  }) {
    return VotingState(
      lockedByOther: lockedByOther ?? this.lockedByOther,
      step: step ?? this.step,
      tier: tier ?? this.tier,
      currentMain: currentMain ?? this.currentMain,
      currentSide: clearSide ? null : (currentSide ?? this.currentSide),
      sideIsNone: sideIsNone ?? this.sideIsNone,
      sideManuallyChosen: sideManuallyChosen ?? this.sideManuallyChosen,
      isMainLocked: isMainLocked ?? this.isMainLocked,
      isSideLocked: isSideLocked ?? this.isSideLocked,
      errorMessage: errorMessage ?? this.errorMessage,
      savedPlan: clearSavedPlan ? null : (savedPlan ?? this.savedPlan),
    );
  }
}

class VotingNotifier extends StateNotifier<VotingState> {
  final FilterService _filterService;
  final FirestoreService _firestoreService;
  List<Dish> _eligibleDishes = [];
  String _chefName = 'Chef';
  PlanTier _tier = PlanTier.standard;
  MealSlot _mealSlot = MealSlot.lunch;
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
      if (mainKey.isNotEmpty) _seenMains.remove(mainKey);
      if (sideKey.isNotEmpty) _seenSides.remove(sideKey);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final mainsKey = _mainsPrefKey(tier);
      final sidesKey = _sidesPrefKey(tier);
      if (mainKey.isNotEmpty) {
        final storedMains = (prefs.getStringList(mainsKey) ?? [])
            .where((s) => s.trim().toLowerCase() != mainKey)
            .toList();
        await prefs.setStringList(mainsKey, storedMains);
      }
      if (sideKey.isNotEmpty) {
        final storedSides = (prefs.getStringList(sidesKey) ?? [])
            .where((s) => s.trim().toLowerCase() != sideKey)
            .toList();
        await prefs.setStringList(sidesKey, storedSides);
      }
    } catch (_) {}
  }

  /// Initializes planner for a specific tier, meal slot, dishes, and chef
  void initializeForTier({
    required PlanTier tier,
    required List<Dish> eligibleDishes,
    required String chefName,
    MealSlot mealSlot = MealSlot.lunch,
    Map<String, String>? recentWinningVariations,
    MealPlan? existingPlan,
  }) {
    _tier = tier;
    _mealSlot = mealSlot;
    _eligibleDishes = eligibleDishes;
    _chefName = chefName;
    _recentWinningVariations = recentWinningVariations ?? {};
    _seenMains.clear();
    _seenSides.clear();

    // Load persisted memory of dishes shown today for this tier
    _loadSeenDishesForToday(tier);

    if (existingPlan != null) {
      state = _lockedStateFor(existingPlan);
    } else {
      state = VotingState(
        step: VotingStep.selectDish,
        tier: tier,
        currentMain: null,
        currentSide: null,
        sideIsNone: false,
        sideManuallyChosen: false,
        isMainLocked: false,
        isSideLocked: false,
      );
    }
  }

  /// Builds the "locked in" planner state for an already-saved [plan] and
  /// marks its dishes as seen today. Shared by initial load, live sync from
  /// another device, and the pre-save overwrite check in [lockIn].
  VotingState _lockedStateFor(MealPlan plan, {bool lockedByOther = false}) {
    final hasSide = plan.hasSide;
    if (plan.mainDish.trim().isNotEmpty) {
      _seenMains.add(plan.mainDish.trim().toLowerCase());
    }
    if (hasSide) {
      _seenSides.add(plan.sideDish.trim().toLowerCase());
    }
    _saveSeenDishesForToday(plan.tier);

    return VotingState(
      step: VotingStep.submitted,
      tier: plan.tier,
      currentMain: Dish(
        name: plan.mainDish,
        family: '',
        category: 'Main',
      ),
      currentSide: hasSide
          ? Dish(
              name: plan.sideDish,
              family: '',
              category: 'Side',
            )
          : null,
      sideIsNone: !hasSide,
      isMainLocked: true,
      isSideLocked: true,
      savedPlan: plan,
      lockedByOther: lockedByOther,
    );
  }

  /// Live sync: called when another device locks in today's plan for the tier
  /// this planner is showing. Only switches over while the chef is still
  /// choosing dishes; an in-flight local [lockIn] handles its own check.
  void applyRemoteLockedPlan(MealPlan plan) {
    if (plan.tier != _tier) return;
    if (plan.mealSlot != _mealSlot) return;
    if (plan.date != _todayDateString) return;
    if (state.step != VotingStep.selectDish) return;
    state = _lockedStateFor(plan, lockedByOther: true);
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
  ///
  /// Saucy main / optional side rule:
  /// - If the picked Main is saucy and the side is unlocked and was not manually
  ///   chosen by the chef, set the side to the explicit None state (`sideIsNone: true`).
  /// - If the picked Main is NOT saucy and the side is currently in the auto-None
  ///   state (and unlocked), roll a real side dish (`autoRolledSide` if provided by
  ///   the UI spinner, otherwise `pickNextSide()`).
  /// - If the chef manually rerolled the side (`sideManuallyChosen: true`), rerolling
  ///   the main preserves the chef's chosen side dish.
  void setMain(Dish dish, {Dish? autoRolledSide}) {
    // Ignore late spin results once the plan is locked (e.g. by another device).
    if (state.step != VotingStep.selectDish) return;
    _seenMains.add(dish.name.trim().toLowerCase());

    if (!state.isSideLocked) {
      if (dish.isSaucy && !state.sideManuallyChosen) {
        _saveSeenDishesForToday(_tier);
        state = state.copyWith(
          currentMain: dish,
          isMainLocked: false,
          clearSide: true,
          sideIsNone: true,
        );
        return;
      } else if (!dish.isSaucy && state.sideIsNone) {
        final rolledSide = autoRolledSide ?? pickNextSide();
        if (rolledSide != null) {
          _seenSides.add(rolledSide.name.trim().toLowerCase());
        }
        _saveSeenDishesForToday(_tier);
        state = state.copyWith(
          currentMain: dish,
          isMainLocked: false,
          currentSide: rolledSide,
          clearSide: rolledSide == null,
          sideIsNone: false,
        );
        return;
      }
    }

    _saveSeenDishesForToday(_tier);
    state = state.copyWith(currentMain: dish, isMainLocked: false);
  }

  /// Updates state with the newly selected Side dish.
  /// When [isManual] is true (default), marks the side as manually chosen so
  /// subsequent main rerolls will not reset it to None.
  void setSide(Dish dish, {bool isManual = true}) {
    if (state.step != VotingStep.selectDish) return;
    _seenSides.add(dish.name.trim().toLowerCase());
    _saveSeenDishesForToday(_tier);
    state = state.copyWith(
      currentSide: dish,
      sideIsNone: false,
      sideManuallyChosen: isManual ? true : state.sideManuallyChosen,
      isSideLocked: false,
    );
  }

  /// Updates state with both dishes.
  void setBoth({Dish? main, Dish? side, bool sideIsNone = false}) {
    if (state.step != VotingStep.selectDish) return;
    if (main != null) _seenMains.add(main.name.trim().toLowerCase());
    if (side != null && !sideIsNone) {
      _seenSides.add(side.name.trim().toLowerCase());
    }
    _saveSeenDishesForToday(_tier);
    state = state.copyWith(
      currentMain: main ?? state.currentMain,
      currentSide: sideIsNone ? null : (side ?? state.currentSide),
      clearSide: sideIsNone,
      sideIsNone: sideIsNone,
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
    if (nextLocked &&
        state.isSideLocked &&
        (state.currentSide != null || state.sideIsNone)) {
      await lockIn(tierOverride: tierOverride, chefOverride: chefOverride);
    }
  }

  /// Generates or rerolls the side dish specifically (manual side choice).
  void rerollSide() {
    final side = pickNextSide();
    if (side != null) {
      setSide(side, isManual: true);
    }
  }

  /// Toggles the lock state of the side dish and auto-submits if both are locked.
  Future<void> toggleLockSide({
    PlanTier? tierOverride,
    String? chefOverride,
  }) async {
    if (state.currentSide == null && !state.sideIsNone) return;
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
      if (nextMain != null && nextMain.isSaucy && !state.sideManuallyChosen) {
        setBoth(main: nextMain, side: null, sideIsNone: true);
        return;
      }
      nextSide = pickNextSide() ?? state.currentSide;
      setBoth(main: nextMain, side: nextSide, sideIsNone: false);
      return;
    }

    setBoth(
      main: nextMain,
      side: nextSide,
      sideIsNone: state.sideIsNone,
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

  /// Locks in meal plan for the current tier, meal slot, and chef.
  Future<void> lockIn({
    PlanTier? tierOverride,
    MealSlot? mealSlotOverride,
    String? chefOverride,
  }) async {
    final mainDish = state.currentMain;
    final sideDish = state.currentSide;
    final isSideNone = state.sideIsNone;
    if (mainDish == null || (sideDish == null && !isSideNone)) return;

    final targetTier = tierOverride ?? _tier;
    final targetSlot = mealSlotOverride ?? _mealSlot;
    final chefName = chefOverride ?? _chefName;

    state = state.copyWith(
      step: VotingStep.submitting,
      isMainLocked: true,
      isSideLocked: true,
    );

    try {
      final plan = MealPlan(
        date: _firestoreService.todayString,
        mealSlot: targetSlot,
        tier: targetTier,
        mainDish: mainDish.name,
        sideDish: isSideNone ? '' : (sideDish?.name ?? ''),
        mainFamily: mainDish.family,
        sideFamily: isSideNone ? '' : (sideDish?.family ?? ''),
        chefName: chefName,
        kitchenStatus: KitchenStatus.pending,
        lockSource: LockSource.chefManual,
        lockedAt: DateTime.now(),
      );

      final result = await _firestoreService.lockMealPlanTransaction(plan);
      if (result.lockedByOther) {
        state = _lockedStateFor(result.plan, lockedByOther: true);
        return;
      }

      state = state.copyWith(
        step: VotingStep.submitted,
        tier: targetTier,
        currentMain: mainDish,
        currentSide: isSideNone ? null : sideDish,
        clearSide: isSideNone,
        sideIsNone: isSideNone,
        isMainLocked: true,
        isSideLocked: true,
        savedPlan: result.plan,
        lockedByOther: false,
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
        mealSlot: _mealSlot,
        docId: state.savedPlan?.id,
      );
      state = state.copyWith(
        step: VotingStep.selectDish,
        isMainLocked: false,
        isSideLocked: false,
        clearSavedPlan: true,
        lockedByOther: false,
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

// -----------------------------------------------------------------------------
// CHOMP Public Poll & Food Request Providers
// -----------------------------------------------------------------------------

/// Live stream of all dish options in a public poll (`voting_sessions/{sessionId}/options`).
final pollOptionsStreamProvider =
    StreamProvider.family<List<PollOption>, String>((ref, sessionId) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamPollOptions(sessionId);
});

/// Live stream of today's public poll session for the currently selected [MealSlot]
/// and given [PlanTier].
final activePublicPollSessionProvider =
    StreamProvider.family<VotingSession?, PlanTier>((ref, tier) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final mealSlot = ref.watch(selectedMealSlotProvider);
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamVotingSessionByKey(
    date: firestoreService.todayString,
    mealSlot: mealSlot,
    tier: tier,
  );
});

/// Live stream of the currently logged-in account's vote for [sessionId].
final currentUserPollVoteProvider =
    StreamProvider.family<UserVote?, String>((ref, sessionId) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final account = ref.watch(activeChefProvider);
  if (account == null) {
    yield null;
    return;
  }
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamUserVoteForSession(
    sessionId: sessionId,
    userId: account.id,
  );
});

// -----------------------------------------------------------------------------
// Live Kitchen Pantry Sync & Auto-Disable Dish Availability
// -----------------------------------------------------------------------------

/// Live stream of all kitchen ingredients synced from **CHOMP Kitchen** (`pantry_items`).
final pantryItemsStreamProvider = StreamProvider<List<PantryItem>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestoreService = ref.read(firestoreServiceProvider);
  yield* firestoreService.streamPantryItems();
});

/// Only currently available (In Stock / Low Stock, not expired) kitchen ingredients
/// for the read-only **"In the Kitchen Today"** voter view.
final availablePantryItemsProvider = Provider<List<PantryItem>>((ref) {
  final all = ref.watch(pantryItemsStreamProvider).valueOrNull ?? const [];
  final now = DateTime.now();
  return all
      .where((item) => item.status.isAvailable && !item.isExpiredAt(now))
      .toList();
});

/// Real-time ranked dish availability evaluated against live kitchen stocks.
final smartDishMatchesProvider = Provider<List<SmartDishMatch>>((ref) {
  final dishes = ref.watch(allDishesStreamProvider).valueOrNull ?? const [];
  final pantry = ref.watch(pantryItemsStreamProvider).valueOrNull ?? const [];
  return SmartDishMatch.rankDishes(dishes, pantry);
});

/// Live stream of today's household votes from `voting_sessions/{today}/votes`.
final todayVotesProvider = StreamProvider<List<UserVote>>((ref) {
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.streamVotesForSession(firestore.todayString);
});

/// Live stream of household members (allergens & Lunch/Dinner headcount).
final householdMembersProvider = StreamProvider<List<HouseholdMember>>((ref) {
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.streamHouseholdMembers();
});

/// Live stream of household tasks assigned by VIP Admin to Chefs.
final householdTasksStreamProvider = StreamProvider<List<HouseholdTask>>((ref) async* {
  try {
    await ref.watch(authProvider.future);
  } catch (_) {}
  final firestore = ref.read(firestoreServiceProvider);
  yield* firestore.streamHouseholdTasks();
});
