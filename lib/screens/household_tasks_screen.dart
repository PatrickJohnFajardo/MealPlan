import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/chef_account.dart';
import '../models/household_task.dart';
import '../providers/providers.dart';
import '../widgets/smooth_motion.dart';
import 'assign_task_screen.dart';

class HouseholdTasksScreen extends ConsumerStatefulWidget {
  const HouseholdTasksScreen({super.key});

  @override
  ConsumerState<HouseholdTasksScreen> createState() =>
      _HouseholdTasksScreenState();
}

class _HouseholdTasksScreenState extends ConsumerState<HouseholdTasksScreen> {
  static const _bgNavy = Color(0xFF15172E);
  static const _indigo = Color(0xFF463FD6);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _subtleBg = Color(0xFFF3F4F8);
  static const _cardBorder = Color(0xFFEAEBF3);
  static const _mutedText = Color(0xFF6B708A);
  static const _greenDark = Color(0xFF15803D);
  static const _greenBg = Color(0xFFE9F7EF);
  static const _greenBorder = Color(0xFF22C55E);

  bool _showRecurring = false;
  bool _isManageMode = false;
  bool _filterOpen = false;
  bool _filterInitialized = false;
  String _filterSearch = '';
  final Set<String> _selectedAssigneeKeys = <String>{};
  final Set<String> _expandedIds = <String>{};
  final Set<String> _locallyCompletedIds = <String>{};
  final TextEditingController _filterSearchController = TextEditingController();

  @override
  void dispose() {
    _filterSearchController.dispose();
    super.dispose();
  }

  Future<void> _setTaskCompleted(HouseholdTask task, bool completed) async {
    final activeChef = ref.read(activeChefProvider);
    if (completed) {
      setState(() => _locallyCompletedIds.add(task.id));
    } else {
      setState(() => _locallyCompletedIds.remove(task.id));
    }
    try {
      await ref.read(firestoreServiceProvider).toggleHouseholdTaskCompletion(
            task.id,
            isCompleted: completed,
            completedById: activeChef?.id,
            completedByName: activeChef?.name,
            taskTitle: task.title,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (completed) {
          _locallyCompletedIds.remove(task.id);
        } else {
          _locallyCompletedIds.add(task.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update task: $e')),
      );
    }
  }

  Future<void> _deleteTask(HouseholdTask task) async {
    try {
      await ref.read(firestoreServiceProvider).deleteHouseholdTask(task.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete task: $e')),
      );
    }
  }

  static const String _meKey = '__me__';

  bool _isTaskAssignedToMe(HouseholdTask task, ChefAccount? activeChef) {
    if (activeChef == null) return false;
    if (task.isSharedPool) return true;
    return task.assignedToId == activeChef.id ||
        task.assignedToName.trim().toLowerCase() ==
            activeChef.name.trim().toLowerCase();
  }

  String _assigneeKeyForTask(HouseholdTask task, ChefAccount? activeChef) {
    if (_isTaskAssignedToMe(task, activeChef)) return _meKey;
    final name = task.assignedToName.trim();
    return name.isNotEmpty ? name.toLowerCase() : task.assignedToId;
  }

  List<_AssigneeFilterOption> _buildAssigneeOptions(
    List<HouseholdTask> tabTasks,
    List<ChefAccount> householdStaff,
    ChefAccount? activeChef,
  ) {
    final counts = <String, int>{};
    final labels = <String, String>{};

    if (activeChef != null) {
      counts[_meKey] = 0;
      labels[_meKey] = 'Me';
    }

    for (final staff in householdStaff) {
      if (!staff.isActive || staff.isAdmin || staff.role != 'chef') continue;
      final isMe = activeChef != null &&
          (staff.id == activeChef.id ||
              staff.name.trim().toLowerCase() ==
                  activeChef.name.trim().toLowerCase());
      if (isMe) continue;
      final name = staff.name.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      counts.putIfAbsent(key, () => 0);
      labels.putIfAbsent(key, () => name);
    }

    for (final task in tabTasks) {
      final key = _assigneeKeyForTask(task, activeChef);
      counts[key] = (counts[key] ?? 0) + 1;
      if (key != _meKey) {
        labels.putIfAbsent(
          key,
          () => task.assignedToName.trim().isNotEmpty
              ? task.assignedToName.trim()
              : 'Household',
        );
      }
    }

    final options = <_AssigneeFilterOption>[];
    if (counts.containsKey(_meKey)) {
      options.add(_AssigneeFilterOption(
        key: _meKey,
        label: 'Me',
        count: counts[_meKey] ?? 0,
      ));
    }
    final otherKeys = counts.keys.where((k) => k != _meKey).toList()
      ..sort((a, b) => (labels[a] ?? a).compareTo(labels[b] ?? b));
    for (final k in otherKeys) {
      options.add(_AssigneeFilterOption(
        key: k,
        label: labels[k] ?? k,
        count: counts[k] ?? 0,
      ));
    }
    return options;
  }

  String _filterButtonLabel(
    List<_AssigneeFilterOption> options,
    int totalCount,
  ) {
    if (options.isEmpty) return 'To Me';
    final allKeys = options.map((o) => o.key).toSet();
    final selected = _selectedAssigneeKeys.intersection(allKeys);
    if (selected.length == 1 && selected.contains(_meKey)) {
      return 'To Me';
    }
    if (selected.isEmpty || selected.length == allKeys.length) {
      return 'All Household ($totalCount)';
    }
    if (selected.length == 1) {
      final opt = options.firstWhere((o) => o.key == selected.first);
      return '${opt.label} (${opt.count})';
    }
    return '${selected.length} Selected';
  }

  @override
  Widget build(BuildContext context) {
    final activeChef = ref.watch(activeChefProvider);
    final isVip = activeChef != null &&
        (activeChef.isAdmin || activeChef.role == 'admin');
    final tasksAsync = ref.watch(householdTasksStreamProvider);
    final allTasks = tasksAsync.valueOrNull ?? const <HouseholdTask>[];
    final householdStaff =
        ref.watch(allChefsStreamProvider).valueOrNull ?? ChefAccount.defaultChefs;
    final tabTasks =
        allTasks.where((t) => t.isRecurring == _showRecurring).toList();
    final options = _buildAssigneeOptions(tabTasks, householdStaff, activeChef);

    if (!_filterInitialized) {
      _filterInitialized = true;
      if (activeChef != null) {
        _selectedAssigneeKeys.add(_meKey);
      } else {
        _selectedAssigneeKeys.addAll(options.map((o) => o.key));
      }
    }

    final allOptionKeys = options.map((o) => o.key).toSet();
    final effectiveSelected = _selectedAssigneeKeys.intersection(allOptionKeys);
    final tasks = isVip
        ? tabTasks
        : tabTasks.where((t) {
            if (effectiveSelected.isEmpty) return true;
            return effectiveSelected
                .contains(_assigneeKeyForTask(t, activeChef));
          }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(isVip: isVip),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSegmentedToggle(),
                      SizedBox(height: isVip ? 4 : 16),
                      if (isVip)
                        _buildVipSectionRow()
                      else
                        _buildFilterRow(
                          options: options,
                          totalCount: tabTasks.length,
                          isVip: isVip,
                        ),
                      SizedBox(height: isVip ? 4 : 16),
                      Expanded(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            tasksAsync.isLoading && allTasks.isEmpty
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 112),
                                      child: CircularProgressIndicator(
                                        color: _indigo,
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  )
                                : tasks.isEmpty
                                    ? Center(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                              bottom: 112),
                                          child: Text(
                                            isVip
                                                ? 'No tasks assigned yet. Tap + Assign Task to create one.'
                                                : 'No tasks for this filter right now.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: _mutedText,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      )
                                    : ScrollConfiguration(
                                        behavior: ScrollConfiguration.of(context)
                                            .copyWith(
                                          dragDevices: const {
                                            PointerDeviceKind.touch,
                                            PointerDeviceKind.mouse,
                                            PointerDeviceKind.trackpad,
                                          },
                                        ),
                                        child: ListView.separated(
                                          padding: const EdgeInsets.only(
                                              bottom: 112),
                                          itemCount: tasks.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 12),
                                          itemBuilder: (_, index) =>
                                              _buildTaskCard(
                                            tasks[index],
                                            isVip: isVip,
                                          ),
                                        ),
                                      ),
                            if (!isVip && _filterOpen) ...[
                              Positioned.fill(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onTap: () =>
                                      setState(() => _filterOpen = false),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                width: 255,
                                child: _buildFilterPopover(
                                  options: options,
                                  totalCount: tabTasks.length,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVipSectionRow() {
    return Row(
      children: [
        Icon(
          _showRecurring ? Icons.sync_rounded : Icons.event_available_outlined,
          size: 16,
          color: _bgNavy,
        ),
        const SizedBox(width: 8),
        Text(
          _showRecurring ? 'Recurring Tasks' : 'One-Time Tasks',
          style: const TextStyle(
            color: _bgNavy,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: _isManageMode ? 'Done Editing' : 'Edit / Delete Tasks',
          visualDensity: VisualDensity.compact,
          icon: Icon(
            _isManageMode ? Icons.check_rounded : Icons.edit_square,
            color: _isManageMode ? _indigo : _bgNavy,
            size: 19,
          ),
          onPressed: () => setState(() => _isManageMode = !_isManageMode),
        ),
      ],
    );
  }

  Widget _buildFilterRow({
    required List<_AssigneeFilterOption> options,
    required int totalCount,
    required bool isVip,
  }) {
    final label = _filterButtonLabel(options, totalCount);
    return Row(
      children: [
        const Text(
          'Assigned To',
          style: TextStyle(
            color: _bgNavy,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => setState(() => _filterOpen = !_filterOpen),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _filterOpen ? _indigo : _cardBorder,
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.filter_list_rounded,
                  size: 16,
                  color: _indigo,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: const TextStyle(
                    color: _bgNavy,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  _filterOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _bgNavy,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPopover({
    required List<_AssigneeFilterOption> options,
    required int totalCount,
  }) {
    final allKeys = options.map((o) => o.key).toSet();
    final isAllSelected = allKeys.isNotEmpty &&
        allKeys.every((k) => _selectedAssigneeKeys.contains(k));
    final query = _filterSearch.trim().toLowerCase();
    final filteredOptions = query.isEmpty
        ? options
        : options
            .where((o) => o.label.toLowerCase().contains(query))
            .toList();

    return Material(
      color: Colors.white,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _cardBorder, width: 1.1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _filterSearchController,
              onChanged: (v) => setState(() => _filterSearch = v),
              style: const TextStyle(fontSize: 12.5, color: _bgNavy),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search household...',
                hintStyle: const TextStyle(
                  color: _periwinkleMuted,
                  fontSize: 12.5,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 17,
                  color: _mutedText,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 34,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _indigo),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildFilterCheckRow(
              label: 'All Household',
              count: totalCount,
              checked: isAllSelected,
              highlight: isAllSelected,
              leadingIcon: Icons.groups_outlined,
              onTap: () {
                setState(() {
                  if (isAllSelected) {
                    _selectedAssigneeKeys
                      ..clear()
                      ..add(_meKey);
                  } else {
                    _selectedAssigneeKeys
                      ..clear()
                      ..addAll(allKeys);
                  }
                });
              },
            ),
            const Divider(height: 14, color: _cardBorder),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final opt in filteredOptions) ...[
                      _buildFilterCheckRow(
                        label: opt.label,
                        count: opt.count,
                        checked: _selectedAssigneeKeys.contains(opt.key),
                        onTap: () {
                          setState(() {
                            if (_selectedAssigneeKeys.contains(opt.key)) {
                              if (_selectedAssigneeKeys.length > 1) {
                                _selectedAssigneeKeys.remove(opt.key);
                              }
                            } else {
                              _selectedAssigneeKeys.add(opt.key);
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _bgNavy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: () => setState(() => _filterOpen = false),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterCheckRow({
    required String label,
    required int count,
    required bool checked,
    bool highlight = false,
    IconData? leadingIcon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: highlight ? const Color(0xFFEEF0FF) : _subtleBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: checked ? _indigo : Colors.white,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: checked ? _indigo : _periwinkleMuted,
                  width: 1.4,
                ),
              ),
              child: checked
                  ? const Icon(Icons.check_rounded,
                      size: 13, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 9),
            if (leadingIcon != null) ...[
              Icon(leadingIcon, size: 16, color: _indigo),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: highlight ? _indigo : _bgNavy,
                  fontSize: 12.5,
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: highlight ? _indigo : _mutedText,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({required bool isVip}) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Household Tasks',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isVip
                                ? 'Delegate tasks to household'
                                : 'Assigned by VIP · Swipe right to complete',
                            style: const TextStyle(
                              color: _periwinkleMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isVip) ...[
                      const SizedBox(width: 12),
                      SmoothTapScale(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _indigo,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _openAssignTaskDialog(context),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'Assign Task',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedToggle() {
    Widget tab({
      required String label,
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? _bgNavy : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : _bgNavy,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : _bgNavy,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          tab(
            label: 'One-Time',
            icon: Icons.event_available_outlined,
            selected: !_showRecurring,
            onTap: () => setState(() => _showRecurring = false),
          ),
          tab(
            label: 'Recurring',
            icon: Icons.sync_rounded,
            selected: _showRecurring,
            onTap: () => setState(() => _showRecurring = true),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(HouseholdTask task, {required bool isVip}) {
    final isExpanded = _expandedIds.contains(task.id);

    final isDone = task.isCompleted || _locallyCompletedIds.contains(task.id);
    if (isDone) {
      return _buildCompletedCard(task, isVip: isVip);
    }

    // Swipe-to-complete is for Household Helpers only (not Admin/VIP).
    if (isVip) {
      return _buildPendingCard(task, isExpanded, isVip: true);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Dismissible(
        key: ValueKey<String>(task.id),
        direction: DismissDirection.startToEnd,
        dismissThresholds: const {
          DismissDirection.startToEnd: 0.18,
        },
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          decoration: BoxDecoration(
            color: _greenBorder,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
              SizedBox(width: 8),
              Text(
                'Complete',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            _setTaskCompleted(task, true);
          }
          return false;
        },
        child: _buildPendingCard(task, isExpanded, isVip: false),
      ),
    );
  }

  String _assigneeSubtitle(HouseholdTask task, {required bool isVip}) {
    final target = task.isSharedPool
        ? 'Shared Pool'
        : (task.assignedToName.trim().isNotEmpty
            ? task.assignedToName.trim()
            : 'Me');
    if (isVip) {
      return 'Assigned: $target';
    }
    return 'Assigned: $target · From: ${task.assignedByName}';
  }

  Widget _buildPendingCard(
    HouseholdTask task,
    bool isExpanded, {
    required bool isVip,
  }) {
    final isTodayBadge =
        !task.isRecurring && task.badgeLabel.trim().toLowerCase() == 'today only';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _bgNavy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(task.icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        task.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _bgNavy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isTodayBadge ? _indigo : _subtleBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        task.badgeLabel,
                        style: TextStyle(
                          color: isTodayBadge ? Colors.white : _mutedText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _assigneeSubtitle(task, isVip: isVip),
                  style: const TextStyle(
                    color: _indigo,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  task.description,
                  maxLines: isExpanded ? null : 2,
                  overflow: isExpanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _mutedText,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                if (task.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedIds.remove(task.id);
                        } else {
                          _expandedIds.add(task.id);
                        }
                      });
                    },
                    child: Text(
                      isExpanded ? 'See less' : 'See more',
                      style: const TextStyle(
                        color: _indigo,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: _indigo,
                      ),
                    ),
                  ),
                ],
                if (isVip && _isManageMode) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: _indigo,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () =>
                            _openAssignTaskDialog(context, existingTask: task),
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const Text('Edit',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _deleteTask(task),
                        icon: const Icon(Icons.delete_outline_rounded, size: 15),
                        label: const Text('Delete',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedCard(HouseholdTask task, {required bool isVip}) {
    final finishedTime = task.completedAt != null
        ? DateFormat('h:mm a').format(task.completedAt!)
        : 'Just now';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _greenBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _greenBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _greenDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        task.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _greenDark,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: _greenDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        task.badgeLabel,
                        style: const TextStyle(
                          color: _greenDark,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: _greenDark,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _assigneeSubtitle(task, isVip: isVip),
                  style: const TextStyle(
                    color: _greenDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Finished · $finishedTime${isVip && task.completedByName != null ? ' by ${task.completedByName}' : ''}',
                  style: TextStyle(
                    color: _greenDark.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
                if (isVip && _isManageMode) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _deleteTask(task),
                    icon: const Icon(Icons.delete_outline_rounded, size: 15),
                    label: const Text('Delete',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAssignTaskDialog(
    BuildContext context, {
    HouseholdTask? existingTask,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AssignTaskScreen(
          initialRecurring: existingTask?.isRecurring ?? _showRecurring,
          existingTask: existingTask,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _showRecurring = result);
    }
  }
}

class _AssigneeFilterOption {
  final String key;
  final String label;
  final int count;

  const _AssigneeFilterOption({
    required this.key,
    required this.label,
    required this.count,
  });
}
