import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/chef_account.dart';
import '../models/dish.dart';
import '../models/meal_plan.dart';
import '../models/meal_slot.dart';
import '../models/plan_tier.dart';
import '../models/voting_session.dart';
import '../providers/providers.dart';
import '../widgets/smooth_motion.dart';
import 'notification_screen.dart';
import 'profile_screen.dart';

class _PoolOptionItem {
  final String id;
  final String dishName;
  final String tierLabel;
  final int voteCount;

  const _PoolOptionItem({
    required this.id,
    required this.dishName,
    required this.tierLabel,
    required this.voteCount,
  });

  factory _PoolOptionItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final rawTier = (d['tier'] as String?) ?? 'standard';
    final tierLabel = switch (rawTier.toLowerCase()) {
      'premium' => 'Premium',
      'fastfood' || 'fast_food' || 'fast food' => 'Fast Food',
      _ => 'Standard',
    };
    return _PoolOptionItem(
      id: doc.id,
      dishName: (d['dishName'] as String?) ?? 'Dish',
      tierLabel: tierLabel,
      voteCount: (d['voteCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Live stream of options for a given `yyyy-MM-dd` voting session.
final _memberPoolOptionsProvider =
    StreamProvider.family<List<_PoolOptionItem>, String>((ref, dateKey) {
  return FirebaseFirestore.instance
      .collection('voting_sessions')
      .doc(dateKey)
      .collection('options')
      .orderBy('voteCount', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(_PoolOptionItem.fromDoc).toList());
});

/// Live stream of the signed-in member's voted optionId for `yyyy-MM-dd`.
final _memberMyVoteProvider =
    StreamProvider.family<String?, String>((ref, dateKey) {
  final account = ref.watch(activeChefProvider);
  if (account == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('voting_sessions')
      .doc(dateKey)
      .collection('votes')
      .doc(account.id)
      .snapshots()
      .map((doc) {
    if (!doc.exists) return null;
    final data = doc.data();
    return (data?['optionId'] as String?) ?? (data?['dishName'] as String?);
  });
});

class MemberShell extends ConsumerStatefulWidget {
  const MemberShell({super.key});

  @override
  ConsumerState<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends ConsumerState<MemberShell> {
  static const _bgNavy = Color(0xFF15172E);
  static const _indigo = Color(0xFF463FD6);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _subtleBg = Color(0xFFF3F4F8);
  static const _cardBorder = Color(0xFFEAEBF3);
  static const _mutedText = Color(0xFF6B708A);

  int _tabIndex = 0; // 0 = Home, 1 = Request Pool, 2 = Suggest Dish
  late DateTime _selectedDate;
  final TextEditingController _suggestCtrl = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _suggestCtrl.dispose();
    super.dispose();
  }

  String _dateKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  String _relativeDateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = target.difference(today).inDays;
    final shortDate = DateFormat('MMM d').format(dt);
    if (diff == 0) return 'Today · $shortDate';
    if (diff == 1) return 'Tomorrow · $shortDate';
    return '${DateFormat('EEE').format(dt)} · $shortDate';
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _suggestDish(String dishName, {String tier = 'standard'}) async {
    final clean = dishName.trim();
    if (clean.isEmpty || _isSubmitting) return;
    final account = ref.read(activeChefProvider);
    final userId = account?.id ?? 'member';
    final userName = account?.name ?? 'Member';
    final dateKey = _dateKey(_selectedDate);

    setState(() => _isSubmitting = true);
    try {
      final db = FirebaseFirestore.instance;
      final sessionRef = db.collection('voting_sessions').doc(dateKey);
      await sessionRef.set(
        {
          'date': dateKey,
          'status': 'open',
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final existing = await sessionRef
          .collection('options')
          .where('dishName', isEqualTo: clean)
          .limit(1)
          .get();

      String optionId;
      if (existing.docs.isNotEmpty) {
        optionId = existing.docs.first.id;
      } else {
        final newDoc = await sessionRef.collection('options').add({
          'dishName': clean,
          'tier': tier,
          'voteCount': 0,
          'suggestedBy': userName,
          'suggestedById': userId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        optionId = newDoc.id;
      }

      await _castVote(dateKey, optionId, clean);
      _suggestCtrl.clear();
      if (!mounted) return;
      setState(() => _tabIndex = 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added "$clean" to ${_relativeDateLabel(_selectedDate)}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not suggest dish: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _castVote(
    String dateKey,
    String optionId,
    String dishName,
  ) async {
    final account = ref.read(activeChefProvider);
    if (account == null) return;
    final db = FirebaseFirestore.instance;
    final sessionRef = db.collection('voting_sessions').doc(dateKey);
    final voteRef = sessionRef.collection('votes').doc(account.id);
    final newOptionRef = sessionRef.collection('options').doc(optionId);

    try {
      final eligibleVoters = await ref
          .read(firestoreServiceProvider)
          .computeEligibleVoterCount(
            date: dateKey,
            mealSlot: MealSlot.lunch,
            householdId: account.householdId,
          );
      final threshold = VotingSession.computeMajorityThreshold(eligibleVoters);
      bool autoLockedNow = false;
      String lockedTierName = 'Standard';

      await db.runTransaction((tx) async {
        final prevVoteSnap = await tx.get(voteRef);
        final prevOptionId = prevVoteSnap.data()?['optionId'] as String?;

        if (prevOptionId == optionId) return;

        if (prevOptionId != null && prevOptionId.isNotEmpty) {
          final prevOptionRef = sessionRef.collection('options').doc(prevOptionId);
          final prevOptSnap = await tx.get(prevOptionRef);
          if (prevOptSnap.exists) {
            final currentCount =
                (prevOptSnap.data()?['voteCount'] as num?)?.toInt() ?? 0;
            tx.update(prevOptionRef, {
              'voteCount': currentCount > 0 ? currentCount - 1 : 0,
            });
          }
        }

        final newOptSnap = await tx.get(newOptionRef);
        int newVoteCount = 1;
        PlanTier optionTier = PlanTier.standard;
        if (newOptSnap.exists) {
          final optData = newOptSnap.data() ?? const <String, dynamic>{};
          final currentCount = (optData['voteCount'] as num?)?.toInt() ?? 0;
          newVoteCount = currentCount + 1;
          optionTier = PlanTier.fromString(
            (optData['tier'] as String?) ?? 'standard',
          );
          tx.update(newOptionRef, {'voteCount': newVoteCount});
        }

        tx.set(
          voteRef,
          {
            'userId': account.id,
            'userName': account.name,
            'optionId': optionId,
            'dishName': dishName,
            'selectedDishId': optionId,
            'selectedDishName': dishName,
            'selectedDishType': 'poll',
            'votedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        // Auto-lock the winning dish into the matching Meal Tier on Chef side
        // once members reach majority.
        if (newVoteCount >= threshold) {
          final now = DateTime.now();
          final winDocId = MealPlan.buildDocId(
            date: dateKey,
            mealSlot: MealSlot.lunch,
            tier: optionTier,
          );
          final plan = MealPlan(
            id: winDocId,
            date: dateKey,
            mealSlot: MealSlot.lunch,
            tier: optionTier,
            householdId: account.householdId,
            mainDish: dishName,
            sideDish: '',
            mainFamily: dishName,
            chefName: 'Members Vote',
            kitchenStatus: KitchenStatus.pending,
            lockSource: LockSource.majorityAutoLock,
            lockedAt: now,
          );
          tx.set(
            db.collection('winning_meals').doc(winDocId),
            {
              ...plan.toFirestore(),
              'cookingStatus': 'requested',
              'createdAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          tx.set(
            sessionRef,
            {
              'status': 'locked',
              'closedAt': Timestamp.fromDate(now),
              'winningOptionId': optionId,
              'winningDishName': dishName,
              'winningTier': optionTier.name,
              'lockSource': LockSource.majorityAutoLock.firestoreValue,
            },
            SetOptions(merge: true),
          );
          autoLockedNow = true;
          lockedTierName = optionTier.displayName;
        }
      });

      if (autoLockedNow && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"$dishName" won the vote and auto-locked $lockedTierName for the Chef!',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save vote: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(activeChefProvider);
    final dateKey = _dateKey(_selectedDate);
    final options =
        ref.watch(_memberPoolOptionsProvider(dateKey)).valueOrNull ??
            const <_PoolOptionItem>[];
    final myVoteId = ref.watch(_memberMyVoteProvider(dateKey)).valueOrNull;
    final dishes = (ref.watch(allDishesStreamProvider).valueOrNull ?? const <Dish>[])
        .where((d) => d.isActive)
        .toList();

    final title = switch (_tabIndex) {
      1 => 'Request Pool',
      2 => 'Suggest Dish',
      _ => 'Home',
    };

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Column(
            children: [
              _buildHeader(title, account),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (final entry in <int, Widget>{
                          0: _buildHomeTab(account, options, myVoteId, dishes),
                          1: _buildRequestPoolTab(dateKey, options, myVoteId),
                          2: _buildSuggestDishTab(dishes),
                        }.entries)
                          IgnorePointer(
                            ignoring: _tabIndex != entry.key,
                            child: AnimatedOpacity(
                              opacity: _tabIndex == entry.key ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: AnimatedScale(
                                scale: _tabIndex == entry.key ? 1.0 : 0.985,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: TickerMode(
                                  enabled: _tabIndex == entry.key,
                                  child: RepaintBoundary(child: entry.value),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: RepaintBoundary(child: _buildBottomNav()),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title, ChefAccount? account) {
    final initial = (account?.name.trim().isNotEmpty ?? false)
        ? account!.name.trim()[0].toUpperCase()
        : 'M';

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Container(
        width: double.infinity,
        color: _bgNavy,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/chomp_mascot.png',
                      width: 34,
                      height: 34,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const CircleAvatar(
                        radius: 17,
                        backgroundColor: _indigo,
                        child: Icon(Icons.local_fire_department_rounded,
                            color: Colors.white, size: 18),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: Align(
                          key: ValueKey<String>(title),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const NotificationScreen(),
                          ),
                        );
                      },
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.bell,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ProfileScreen(),
                          ),
                        );
                      },
                      child: CircleAvatar(
                        radius: 17,
                        backgroundColor: _periwinkle,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: _bgNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab(
    ChefAccount? account,
    List<_PoolOptionItem> options,
    String? myVoteId,
    List<Dish> dishes,
  ) {
    final firstName = (account?.name.trim().isNotEmpty ?? false)
        ? account!.name.trim().split(' ').first
        : 'Member';
    final totalVotes = options.fold<int>(0, (sum, o) => sum + o.voteCount);
    final leading = options.isNotEmpty ? options.first : null;
    final myVoteOption = myVoteId == null
        ? null
        : options.where((o) => o.id == myVoteId || o.dishName == myVoteId).firstOrNull;
    final shortTargetDate = DateFormat('MMM d').format(_selectedDate);
    final favorites = dishes.take(4).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            DateFormat('EEE, MMM d').format(DateTime.now()),
            style: const TextStyle(color: _mutedText, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            '${_greeting()}, $firstName',
            style: const TextStyle(
              color: _bgNavy,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 16),

          // Tomorrow's Request Pool summary card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      () {
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final diff = DateTime(_selectedDate.year,
                                _selectedDate.month, _selectedDate.day)
                            .difference(today)
                            .inDays;
                        if (diff == 0) return "Today's Request Pool";
                        if (diff == 1) return "Tomorrow's Request Pool";
                        return 'Request Pool';
                      }(),
                      style: const TextStyle(
                        color: _bgNavy,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _subtleBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        shortTargetDate,
                        style: const TextStyle(
                          color: _indigo,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$totalVotes votes',
                      style: const TextStyle(
                        color: _mutedText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Voting closes tonight at 8:00 PM',
                  style: TextStyle(color: _mutedText, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _subtleBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.trending_up_rounded,
                              size: 16, color: _bgNavy),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              leading?.dishName ?? 'No nominations yet',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _bgNavy,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (leading != null) ...[
                            const Text(
                              'Leading',
                              style: TextStyle(
                                color: _indigo,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${leading.voteCount} / ${totalVotes == 0 ? 1 : totalVotes}',
                              style: const TextStyle(
                                color: _bgNavy,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: leading != null && totalVotes > 0
                              ? leading.voteCount / totalVotes
                              : 0,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFDDE0EE),
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(_indigo),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        myVoteOption != null
                            ? 'Your vote: ${myVoteOption.dishName}'
                            : 'Tap Open Request Pool to vote',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _mutedText,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (options.length > 1)
                      Text(
                        '${options.length - 1} other dishes',
                        style: const TextStyle(
                          color: _mutedText,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SmoothTapScale(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => setState(() => _tabIndex = 1),
                    child: const Text(
                      'Open Request Pool',
                      style:
                          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Quick action tiles
          Row(
            children: [
              Expanded(
                child: _buildQuickTile(
                  icon: LucideIcons.circlePlus,
                  title: 'Request Pool',
                  subtitle: 'Vote on $shortTargetDate menu',
                  onTap: () => setState(() => _tabIndex = 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildQuickTile(
                  icon: LucideIcons.utensils,
                  title: 'Suggest Dish',
                  subtitle: 'Add to $shortTargetDate pool',
                  onTap: () => setState(() => _tabIndex = 2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Household Favorites
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Household Favorites',
                style: TextStyle(
                  color: _bgNavy,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _tabIndex = 2),
                child: const Text(
                  'Tap to Suggest Dish',
                  style: TextStyle(
                    color: _indigo,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildFavoritesGrid(favorites),
        ],
      ),
    );
  }

  Widget _buildQuickTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SmoothTapScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _subtleBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: _indigo, size: 18),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  color: _bgNavy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: _mutedText, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestPoolTab(
    String dateKey,
    List<_PoolOptionItem> options,
    String? myVoteId,
  ) {
    final totalVotes = options.fold<int>(0, (sum, o) => sum + o.voteCount);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWeekStrip(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _subtleBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.calendar, size: 15, color: _indigo),
                const SizedBox(width: 8),
                Text(
                  _relativeDateLabel(_selectedDate),
                  style: const TextStyle(
                    color: _indigo,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '$totalVotes total votes',
                  style: const TextStyle(
                    color: _mutedText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (options.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _cardBorder),
              ),
              child: const Text(
                'No dishes nominated for this date yet. Tap below to suggest one!',
                textAlign: TextAlign.center,
                style: TextStyle(color: _mutedText, fontSize: 13),
              ),
            )
          else
            for (var i = 0; i < options.length; i++) ...[
              _buildPoolOptionCard(
                dateKey: dateKey,
                option: options[i],
                totalVotes: totalVotes,
                isLeading: i == 0 && options[i].voteCount > 0,
                isMyVote: myVoteId == options[i].id ||
                    myVoteId == options[i].dishName,
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 4),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _indigo,
              side: const BorderSide(color: Color(0xFFD5D8EB)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => setState(() => _tabIndex = 2),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Suggest another dish for this date',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoolOptionCard({
    required String dateKey,
    required _PoolOptionItem option,
    required int totalVotes,
    required bool isLeading,
    required bool isMyVote,
  }) {
    final subtitleParts = <String>[
      option.tierLabel,
      if (isMyVote) 'Your vote' else if (isLeading) 'Leading',
    ];

    return SmoothTapScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _castVote(dateKey, option.id, option.dishName),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isMyVote ? _indigo : _cardBorder,
              width: isMyVote ? 1.6 : 1.1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.dishName,
                          style: const TextStyle(
                            color: _bgNavy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitleParts.join(' · '),
                          style: TextStyle(
                            color: isMyVote ? _indigo : _mutedText,
                            fontSize: 12,
                            fontWeight:
                                isMyVote ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: isMyVote ? _indigo : _subtleBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.thumbsUp,
                          size: 14,
                          color: isMyVote ? Colors.white : _bgNavy,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${option.voteCount}',
                          style: TextStyle(
                            color: isMyVote ? Colors.white : _bgNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: totalVotes > 0 ? option.voteCount / totalVotes : 0,
                  minHeight: 5,
                  backgroundColor: _subtleBg,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isMyVote ? _indigo : _periwinkle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestDishTab(List<Dish> dishes) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWeekStrip(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _subtleBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.calendar, size: 15, color: _indigo),
                const SizedBox(width: 8),
                Text(
                  'Suggesting for ${_relativeDateLabel(_selectedDate)}',
                  style: const TextStyle(
                    color: _indigo,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const Text(
                  'Lunch / Dinner',
                  style: TextStyle(color: _mutedText, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Suggest Dish',
            style: TextStyle(
              color: _bgNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _suggestCtrl,
                  decoration: InputDecoration(
                    hintText: 'Enter dish name (e.g., Pork Sinigang)',
                    hintStyle:
                        const TextStyle(color: _mutedText, fontSize: 13),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _indigo, width: 1.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SmoothTapScale(
                enabled: !_isSubmitting,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _indigo,
                    foregroundColor: Colors.white,
                    splashFactory: NoSplash.splashFactory,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSubmitting
                      ? null
                      : () => _suggestDish(_suggestCtrl.text),
                  child: const Text(
                    'Add',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Household Favorites (Based on Available Dishes)',
            style: TextStyle(
              color: _bgNavy,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _buildFavoritesGrid(dishes.take(8).toList()),
        ],
      ),
    );
  }

  Widget _buildFavoritesGrid(List<Dish> dishes) {
    if (dishes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _cardBorder),
        ),
        child: const Text(
          'No dishes available in the menu catalog yet.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _mutedText, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: dishes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
      ),
      itemBuilder: (_, index) {
        final dish = dishes[index];
        final primaryTier =
            dish.tiers.isNotEmpty ? dish.tiers.first : PlanTier.standard;
        final tierLabel = switch (primaryTier) {
          PlanTier.premium => 'Premium',
          PlanTier.fastFood => 'Fast Food',
          PlanTier.standard => 'Standard',
        };
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.utensils, size: 15, color: _indigo),
                  const Spacer(),
                  Text(
                    tierLabel,
                    style: const TextStyle(
                      color: _mutedText,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                dish.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _bgNavy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              SmoothTapScale(
                child: SizedBox(
                  height: 30,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _indigo,
                      side: const BorderSide(color: _cardBorder),
                      padding: EdgeInsets.zero,
                      splashFactory: NoSplash.splashFactory,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () =>
                        _suggestDish(dish.name, tier: primaryTier.name),
                    child: const Text(
                      '+ Suggest',
                      style:
                          TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWeekStrip() {
    final monday = _selectedDate
        .subtract(Duration(days: _selectedDate.weekday - DateTime.monday));
    final days = List<DateTime>.generate(
      7,
      (i) => monday.add(Duration(days: i)),
    );

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded, color: _bgNavy),
              onPressed: () => setState(
                () => _selectedDate =
                    _selectedDate.subtract(const Duration(days: 7)),
              ),
            ),
            Text(
              DateFormat('MMMM yyyy').format(_selectedDate),
              style: const TextStyle(
                color: _bgNavy,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded, color: _bgNavy),
              onPressed: () => setState(
                () =>
                    _selectedDate = _selectedDate.add(const Duration(days: 7)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: days.map((d) {
            final isSelected = d.year == _selectedDate.year &&
                d.month == _selectedDate.month &&
                d.day == _selectedDate.day;
            return SmoothTapScale(
              child: GestureDetector(
                onTap: () => setState(() => _selectedDate = d),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: 44,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? _bgNavy : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateFormat('EEE').format(d),
                        style: TextStyle(
                          color: isSelected ? Colors.white70 : _mutedText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${d.day}',
                        style: TextStyle(
                          color: isSelected ? Colors.white : _bgNavy,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildBottomNav() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _bgNavy,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: _bgNavy.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _navItem(0, LucideIcons.house),
                const SizedBox(width: 8),
                _navItem(1, LucideIcons.circlePlus),
                const SizedBox(width: 8),
                _navItem(2, LucideIcons.utensils),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon) {
    final selected = _tabIndex == index;
    return SmoothTapScale(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: selected ? _indigo : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Icon(
            icon,
            color:
                selected ? Colors.white : Colors.white.withValues(alpha: 0.72),
            size: 20,
          ),
        ),
      ),
    );
  }
}
