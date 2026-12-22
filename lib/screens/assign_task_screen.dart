import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chef_account.dart';
import '../models/household_task.dart';
import '../providers/providers.dart';
import '../widgets/smooth_motion.dart';

enum _RepeatFrequency { daily, weekly, monthly }

class AssignTaskScreen extends ConsumerStatefulWidget {
  final bool initialRecurring;
  final HouseholdTask? existingTask;

  const AssignTaskScreen({
    super.key,
    this.initialRecurring = true,
    this.existingTask,
  });

  @override
  ConsumerState<AssignTaskScreen> createState() => _AssignTaskScreenState();
}

class _AssignTaskScreenState extends ConsumerState<AssignTaskScreen> {
  static const _bgNavy = Color(0xFF15172E);
  static const _borderIndigo = Color(0xFF4A5399);
  static const _indigo = Color(0xFF463FD6);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _subtleBg = Color(0xFFF3F4F8);
  static const _cardBorder = Color(0xFFEAEBF3);
  static const _mutedText = Color(0xFF7A7F9A);

  final _titleCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  late bool _isRecurring;
  _RepeatFrequency _frequency = _RepeatFrequency.daily;
  final Set<int> _selectedWeekdays = {1}; // 0=S, 1=M, 2=T, 3=W, 4=T, 5=F, 6=S
  final Set<int> _selectedMonthDays = {1, 15};
  TimeOfDay _selectedTime = const TimeOfDay(hour: 8, minute: 0);
  String? _selectedAssignee;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTask;
    if (existing != null) {
      _titleCtrl.text = existing.title;
      _instructionsCtrl.text = existing.description;
      _isRecurring = existing.isRecurring;
      _selectedAssignee = existing.assignedToName;
      if (existing.frequency == 'weekly') {
        _frequency = _RepeatFrequency.weekly;
      } else if (existing.frequency == 'monthly') {
        _frequency = _RepeatFrequency.monthly;
      } else {
        _frequency = _RepeatFrequency.daily;
      }
      if (existing.weekdays.isNotEmpty) {
        _selectedWeekdays
          ..clear()
          ..addAll(existing.weekdays);
      }
      if (existing.monthDays.isNotEmpty) {
        _selectedMonthDays
          ..clear()
          ..addAll(existing.monthDays);
      }
    } else {
      _isRecurring = widget.initialRecurring;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final hStr = hour.toString().padLeft(2, '0');
    final mStr = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hStr : $mStr $period';
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  String _buildBadgeLabel() {
    if (!_isRecurring) return 'Today Only';
    switch (_frequency) {
      case _RepeatFrequency.daily:
        return 'Daily · ${_formatTime(_selectedTime).replaceAll(' : ', ':')}';
      case _RepeatFrequency.weekly:
        const labels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
        final days = (_selectedWeekdays.toList()..sort())
            .map((i) => labels[i])
            .join(', ');
        return days.isEmpty ? 'Weekly' : 'Weekly ($days)';
      case _RepeatFrequency.monthly:
        final dates = (_selectedMonthDays.toList()..sort()).join(', ');
        return dates.isEmpty ? 'Monthly' : 'Monthly ($dates)';
    }
  }

  Future<void> _submit(List<ChefAccount> chefs) async {
    if (_isSaving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a Task Title')),
      );
      return;
    }

    final assigneeName = _selectedAssignee ??
        (chefs.isNotEmpty ? chefs.first.name : 'Any Available Chef');
    String assigneeId = 'any';
    if (assigneeName != 'Any Available Chef') {
      final matched = chefs.where(
        (c) => c.name.trim().toLowerCase() == assigneeName.trim().toLowerCase(),
      );
      if (matched.isNotEmpty) {
        assigneeId = matched.first.id;
      }
    }

    final activeUser = ref.read(activeChefProvider);
    final assignedById = activeUser?.id ?? 'vip';
    final assignedByName = activeUser?.name ?? 'VIP';
    final instructions = _instructionsCtrl.text.trim();

    final task = HouseholdTask(
      id: widget.existingTask?.id ?? '',
      title: title,
      description: instructions.isNotEmpty
          ? instructions
          : 'Assigned by $assignedByName to $assigneeName.',
      assignedToId: assigneeId,
      assignedToName: assigneeName,
      assignedById: assignedById,
      assignedByName: assignedByName,
      badgeLabel: _buildBadgeLabel(),
      isRecurring: _isRecurring,
      frequency: _isRecurring ? _frequency.name : null,
      weekdays: _isRecurring && _frequency == _RepeatFrequency.weekly
          ? (_selectedWeekdays.toList()..sort())
          : const [],
      monthDays: _isRecurring && _frequency == _RepeatFrequency.monthly
          ? (_selectedMonthDays.toList()..sort())
          : const [],
      scheduledTime: _formatTime(_selectedTime),
      iconKey: HouseholdTask.inferIconKey(title),
      isCompleted: widget.existingTask?.isCompleted ?? false,
      completedAt: widget.existingTask?.completedAt,
      completedById: widget.existingTask?.completedById,
      completedByName: widget.existingTask?.completedByName,
      createdAt: widget.existingTask?.createdAt ?? DateTime.now(),
    );

    setState(() => _isSaving = true);
    try {
      final firestore = ref.read(firestoreServiceProvider);
      if (widget.existingTask != null) {
        await firestore.updateHouseholdTask(task);
      } else {
        await firestore.addHouseholdTask(task);
      }
      if (!mounted) return;
      Navigator.of(context).pop(_isRecurring);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save task: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawChefs = (ref.watch(allChefsStreamProvider).valueOrNull ??
            ChefAccount.defaultChefs)
        .where((c) => c.isActive && !c.isAdmin && c.role == 'chef');
    final seenNames = <String>{};
    final chefs = <ChefAccount>[];
    for (final c in rawChefs) {
      final key = c.name.trim().toLowerCase();
      if (key.isNotEmpty && seenNames.add(key)) {
        chefs.add(c);
      }
    }

    final effectiveAssignee = _selectedAssignee ??
        (chefs.isNotEmpty ? chefs.first.name : 'Shared Household Pool');

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Task Title
                        const Text(
                          'Task Title',
                          style: TextStyle(
                            color: _bgNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _titleCtrl,
                          style: const TextStyle(color: _bgNavy, fontSize: 14),
                          decoration: _inputDecoration(
                            'e.g., Refill kitchen water dispenser',
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Instructions
                        const Text(
                          'Instructions',
                          style: TextStyle(
                            color: _bgNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _instructionsCtrl,
                          maxLines: 2,
                          style: const TextStyle(color: _bgNavy, fontSize: 13.5),
                          decoration: _inputDecoration(
                            'Add clear steps, room location, or special care notes for staff...',
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Assign To
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Assign To',
                              style: TextStyle(
                                color: _bgNavy,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Select Chef',
                              style: TextStyle(
                                color: _mutedText,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (final chef in chefs) ...[
                          _buildAssigneeTile(
                            initials: chef.initials,
                            name: chef.name,
                            selected: effectiveAssignee == chef.name,
                            onTap: () =>
                                setState(() => _selectedAssignee = chef.name),
                          ),
                          const SizedBox(height: 8),
                        ],
                        _buildAssigneeTile(
                          initials: 'ALL',
                          name: 'Any Available Chef',
                          subtitle: 'Shared chef pool (any chef can claim)',
                          selected: effectiveAssignee == 'Any Available Chef',
                          onTap: () => setState(
                              () => _selectedAssignee = 'Any Available Chef'),
                        ),
                        const SizedBox(height: 18),

                        // Schedule
                        const Text(
                          'Schedule',
                          style: TextStyle(
                            color: _bgNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildScheduleToggle(),
                        if (_isRecurring) ...[
                          const SizedBox(height: 12),
                          _buildFrequencyRow(),
                          if (_frequency == _RepeatFrequency.weekly) ...[
                            const SizedBox(height: 12),
                            _buildWeekdayPicker(),
                          ] else if (_frequency ==
                              _RepeatFrequency.monthly) ...[
                            const SizedBox(height: 12),
                            _buildMonthlyDatePicker(),
                          ],
                        ],
                        const SizedBox(height: 12),
                        _buildTimeCard(),
                        const SizedBox(height: 22),

                        // Assign Task button
                        SmoothTapScale(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _indigo,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _isSaving ? null : () => _submit(chefs),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    widget.existingTask != null
                                        ? 'Save Changes'
                                        : 'Assign Task',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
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
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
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
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SmoothTapScale(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _borderIndigo,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.existingTask != null
                            ? 'Edit Household Task'
                            : 'Assign Household Task',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Create a task and delegate it to household',
                        style: TextStyle(
                          color: _periwinkleMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _mutedText, fontSize: 13),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _cardBorder, width: 1.1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _indigo, width: 1.4),
      ),
    );
  }

  Widget _buildAssigneeTile({
    required String initials,
    required String name,
    String? subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _bgNavy : _cardBorder,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? _bgNavy : _subtleBg,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: TextStyle(
                  color: selected ? Colors.white : _bgNavy,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: _bgNavy,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _mutedText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? _bgNavy : _mutedText.withValues(alpha: 0.5),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleToggle() {
    Widget tab(String label, IconData icon, bool selected, VoidCallback onTap) {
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
                Icon(icon, size: 15, color: selected ? Colors.white : _bgNavy),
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
            'Recurring',
            Icons.repeat_rounded,
            _isRecurring,
            () => setState(() => _isRecurring = true),
          ),
          tab(
            'One-Time',
            Icons.calendar_today_outlined,
            !_isRecurring,
            () => setState(() => _isRecurring = false),
          ),
        ],
      ),
    );
  }

  Widget _buildFrequencyRow() {
    Widget pill(String label, _RepeatFrequency freq) {
      final selected = _frequency == freq;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _frequency = freq),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _bgNavy : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? _bgNavy : _cardBorder,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _bgNavy,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        pill('Daily', _RepeatFrequency.daily),
        const SizedBox(width: 8),
        pill('Weekly', _RepeatFrequency.weekly),
        const SizedBox(width: 8),
        pill('Monthly', _RepeatFrequency.monthly),
      ],
    );
  }

  Widget _buildWeekdayPicker() {
    const days = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Day of the Week',
                style: TextStyle(
                  color: _bgNavy,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Pick 1 or more',
                style: TextStyle(color: _mutedText, fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (i) {
              final selected = _selectedWeekdays.contains(i);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected && _selectedWeekdays.length > 1) {
                      _selectedWeekdays.remove(i);
                    } else {
                      _selectedWeekdays.add(i);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected ? _indigo : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? _indigo : _cardBorder,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    days[i],
                    style: TextStyle(
                      color: selected ? Colors.white : _bgNavy,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyDatePicker() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Select Calendar Dates',
                style: TextStyle(
                  color: _bgNavy,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${_selectedMonthDays.length} selected',
                style: const TextStyle(
                  color: _indigo,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 31,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (_, index) {
              final day = index + 1;
              final selected = _selectedMonthDays.contains(day);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected && _selectedMonthDays.length > 1) {
                      _selectedMonthDays.remove(day);
                    } else {
                      _selectedMonthDays.add(day);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    color: selected ? _indigo : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? _indigo : _cardBorder,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$day',
                    style: TextStyle(
                      color: selected ? Colors.white : _bgNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap 1 date or multiple dates each month.',
            style: TextStyle(color: _mutedText, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeCard() {
    final isInline = _isRecurring && _frequency != _RepeatFrequency.daily;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _pickTime,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _cardBorder),
        ),
        child: isInline
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Set Time',
                    style: TextStyle(
                      color: _bgNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Text(
                      _formatTime(_selectedTime),
                      style: const TextStyle(
                        color: _bgNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Set Time',
                    style: TextStyle(
                      color: _bgNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Text(
                      _formatTime(_selectedTime),
                      style: const TextStyle(
                        color: _bgNavy,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
