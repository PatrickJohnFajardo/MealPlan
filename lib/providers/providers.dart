import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dish.dart';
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
// Authentication
// -----------------------------------------------------------------------------

final authProvider = FutureProvider<String>((ref) async {
  final authService = ref.read(authServiceProvider);
  return authService.signInAnonymously();
});

// -----------------------------------------------------------------------------
// Master Menu (Google Sheets)
// -----------------------------------------------------------------------------

final masterMenuProvider = FutureProvider<List<Dish>>((ref) async {
  final sheetService = ref.read(sheetServiceProvider);
  return sheetService.fetchMenu();
});

// -----------------------------------------------------------------------------
// Recent Winners (Firestore - 8 Day Lockout)
// -----------------------------------------------------------------------------

final recentWinnersProvider = FutureProvider<List<String>>((ref) async {
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getRecentWinningDishNames();
});

// -----------------------------------------------------------------------------
// Recent Winning Variations (Cycle-to-Cycle Rotation)
// -----------------------------------------------------------------------------

final recentWinningVariationsProvider =
    FutureProvider<Map<String, String>>((ref) async {
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getMostRecentWinningVariationsByFamily();
});

// -----------------------------------------------------------------------------
// Filtered / Eligible Dishes
// -----------------------------------------------------------------------------

final eligibleDishesProvider = FutureProvider<List<Dish>>((ref) async {
  final allDishes = await ref.watch(masterMenuProvider.future);
  final recentWinners = await ref.watch(recentWinnersProvider.future);
  final filterService = ref.read(filterServiceProvider);
  return filterService.filterEligible(allDishes, recentWinners);
});

// -----------------------------------------------------------------------------
// Existing Vote Check
// -----------------------------------------------------------------------------

final existingVoteProvider = FutureProvider<Vote?>((ref) async {
  final uid = await ref.watch(authProvider.future);
  final firestoreService = ref.read(firestoreServiceProvider);
  return firestoreService.getTodayVote(uid);
});

// -----------------------------------------------------------------------------
// Voting State & Notifier (Independent + Global Controls)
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
  final Dish? currentMain;
  final Dish? currentSide;
  final bool isMainLocked;
  final bool isSideLocked;
  final String? errorMessage;

  const VotingState({
    this.step = VotingStep.loading,
    this.currentMain,
    this.currentSide,
    this.isMainLocked = false,
    this.isSideLocked = false,
    this.errorMessage,
  });

  Dish? get currentDish => currentMain;
  Dish? get lockedMain => currentMain;
  Dish? get lockedSide => currentSide;

  VotingState copyWith({
    VotingStep? step,
    Dish? currentMain,
    Dish? currentSide,
    bool? isMainLocked,
    bool? isSideLocked,
    String? errorMessage,
  }) {
    return VotingState(
      step: step ?? this.step,
      currentMain: currentMain ?? this.currentMain,
      currentSide: currentSide ?? this.currentSide,
      isMainLocked: isMainLocked ?? this.isMainLocked,
      isSideLocked: isSideLocked ?? this.isSideLocked,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class VotingNotifier extends StateNotifier<VotingState> {
  final FilterService _filterService;
  final FirestoreService _firestoreService;
  List<Dish> _eligibleDishes = [];
  String _uid = '';
  Map<String, String> _recentWinningVariations = {};

  final Set<String> _seenMains = {};
  final Set<String> _seenSides = {};

  VotingNotifier({
    required FilterService filterService,
    required FirestoreService firestoreService,
  })  : _filterService = filterService,
        _firestoreService = firestoreService,
        super(const VotingState());

  void initialize(
    List<Dish> eligibleDishes,
    String uid, {
    Map<String, String>? recentWinningVariations,
  }) {
    _eligibleDishes = eligibleDishes;
    _uid = uid;
    _recentWinningVariations = recentWinningVariations ?? {};
    _seenMains.clear();
    _seenSides.clear();
    state = const VotingState(
      step: VotingStep.selectDish,
      currentMain: null,
      currentSide: null,
      isMainLocked: false,
      isSideLocked: false,
    );
  }

  void markAlreadyVoted(Vote existingVote) {
    state = VotingState(
      step: VotingStep.submitted,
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
    state = const VotingState(
      step: VotingStep.selectDish,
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

  /// Locks in both and submits the final meal selection.
  Future<void> lockIn() async {
    final mainDish = state.currentMain;
    final sideDish = state.currentSide;
    if (mainDish == null || sideDish == null) return;

    state = VotingState(
      step: VotingStep.submitting,
      currentMain: mainDish,
      currentSide: sideDish,
      isMainLocked: true,
      isSideLocked: true,
    );

    try {
      final vote = Vote(
        oderId: _uid,
        mainDish: mainDish.name,
        sideDish: sideDish.name,
        date: _firestoreService.todayString,
      );

      await _firestoreService.submitVote(vote);

      state = VotingState(
        step: VotingStep.submitted,
        currentMain: mainDish,
        currentSide: sideDish,
        isMainLocked: true,
        isSideLocked: true,
      );
    } catch (e) {
      state = VotingState(
        step: VotingStep.error,
        currentMain: mainDish,
        currentSide: sideDish,
        isMainLocked: state.isMainLocked,
        isSideLocked: state.isSideLocked,
        errorMessage: 'Failed to lock in selection: ',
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
