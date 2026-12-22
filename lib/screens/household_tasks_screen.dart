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
  final Set<String> _expandedIds = <String>{};

  Future<void> _setTaskCompleted(HouseholdTask task, bool completed) async {
    final activeChef = ref.read(activeChefProvider);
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

  bool _isVisibleToUser(
    HouseholdTask task,
    ChefAccount? activeChef,
    bool isVip,
  ) {
    if (isVip) return true;
    if (task.isSharedPool) return true;
    if (activeChef == null) return false;
    return task.assignedToId == activeChef.id ||
        task.assignedToName.trim().toLowerCase() ==
            activeChef.name.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final activeChef = ref.watch(activeChefProvider);
    final isVip = activeChef != null &&
        (activeChef.isAdmin || activeChef.role == 'admin');
    final tasksAsync = ref.watch(householdTasksStreamProvider);
    final allTasks = tasksAsync.valueOrNull ?? const <HouseholdTask>[];
    final tasks = allTasks
        .where((t) =>
            t.isRecurring == _showRecurring &&
            _isVisibleToUser(t, activeChef, isVip))
        .toList();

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
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSegmentedToggle(),
                      if (isVip) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Icon(
                              _showRecurring
                                  ? Icons.repeat_rounded
                                  : Icons.calendar_today_outlined,
                              size: 16,
                              color: _bgNavy,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _showRecurring
                                  ? 'Recurring Tasks'
                                  : 'One-Time Tasks',
                              style: const TextStyle(
                                color: _bgNavy,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: _isManageMode
                                  ? 'Done Editing'
                                  : 'Edit / Delete Tasks',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                _isManageMode
                                    ? Icons.check_rounded
                                    : Icons.edit_note_rounded,
                                color: _isManageMode ? _indigo : _bgNavy,
                                size: 20,
                              ),
                              onPressed: () =>
                                  setState(() => _isManageMode = !_isManageMode),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ] else
                        const SizedBox(height: 16),
                      Expanded(
                        child: tasksAsync.isLoading && allTasks.isEmpty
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
                                      padding: const EdgeInsets.only(bottom: 112),
                                      child: Text(
                                        isVip
                                            ? 'No tasks assigned yet. Tap + Assign Task to create one.'
                                            : 'No tasks assigned to you right now.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: _mutedText,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.only(bottom: 112),
                                    itemCount: tasks.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (_, index) => _buildTaskCard(
                                      tasks[index],
                                      isVip: isVip,
                                    ),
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
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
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
            icon: Icons.calendar_today_outlined,
            selected: !_showRecurring,
            onTap: () => setState(() => _showRecurring = false),
          ),
          tab(
            label: 'Recurring',
            icon: Icons.repeat_rounded,
            selected: _showRecurring,
            onTap: () => setState(() => _showRecurring = true),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(HouseholdTask task, {required bool isVip}) {
    final isExpanded = _expandedIds.contains(task.id);

    return Dismissible(
      key: ValueKey<String>(task.id),
      direction: task.isCompleted
          ? DismissDirection.endToStart
          : DismissDirection.startToEnd,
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
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: _indigo,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Undo',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.undo_rounded, color: Colors.white, size: 20),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd && !task.isCompleted) {
          await _setTaskCompleted(task, true);
        } else if (direction == DismissDirection.endToStart &&
            task.isCompleted) {
          await _setTaskCompleted(task, false);
        }
        return false;
      },
      child: task.isCompleted
          ? _buildCompletedCard(task, isVip: isVip)
          : _buildPendingCard(task, isExpanded, isVip: isVip),
    );
  }

  String _assigneeSubtitle(HouseholdTask task, {required bool isVip}) {
    if (isVip) {
      return 'Assigned: ${task.assignedToName}';
    }
    final target = task.isSharedPool ? 'Shared Pool' : 'You';
    return 'Assigned: $target · From: ${task.assignedByName}';
  }

  Widget _buildPendingCard(
    HouseholdTask task,
    bool isExpanded, {
    required bool isVip,
  }) {
    final isTodayBadge = !task.isRecurring;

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
                if (task.description.length > 70) ...[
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
                  'Finished · $finishedTime${isVip && task.completedByName != null ? ' by ${task.completedByName}' : ''} (Swipe left to undo)',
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
