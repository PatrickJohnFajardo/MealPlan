import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../widgets/smooth_motion.dart';

enum CalendarShift { none, fullTime, halfDay }

/// Stores per-date shift selection keyed by 'yyyy-MM-dd'.
final calendarShiftsProvider =
    StateProvider<Map<String, CalendarShift>>((ref) => {});

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static const _navy = Color(0xFF181A33);
  static const _fullTimeColor = Color(0xFF463FD6);
  static const _halfDayColor = Color(0xFF7C8BFF);
  static const _mutedGrey = Color(0xFF8E92A4);
  static const _adjacentBg = Color(0xFFF3F4F8);

  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  String _dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  void _cycleShift(DateTime date) {
    final key = _dateKey(date);
    final currentMap = ref.read(calendarShiftsProvider);
    final current = currentMap[key] ?? CalendarShift.none;
    final next = switch (current) {
      CalendarShift.none => CalendarShift.fullTime,
      CalendarShift.fullTime => CalendarShift.halfDay,
      CalendarShift.halfDay => CalendarShift.none,
    };

    final updated = Map<String, CalendarShift>.from(currentMap);
    if (next == CalendarShift.none) {
      updated.remove(key);
    } else {
      updated[key] = next;
    }
    ref.read(calendarShiftsProvider.notifier).state = updated;
  }

  List<DateTime> _buildCalendarDays(DateTime month) {
    final firstDay = DateTime(month.year, month.month, 1);
    // Monday = 1 .. Sunday = 7 -> leading days = weekday - 1
    final leading = firstDay.weekday - 1;
    final start = firstDay.subtract(Duration(days: leading));
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((leading + daysInMonth) <= 35) ? 35 : 42;
    return List.generate(
      totalCells,
      (i) => DateTime(start.year, start.month, start.day + i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shifts = ref.watch(calendarShiftsProvider);
    final monthLabel = DateFormat('MMMM yyyy').format(_focusedMonth);
    final days = _buildCalendarDays(_focusedMonth);
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          color: _navy.withValues(alpha: 0.82),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  MediaQuery.sizeOf(context).height * 0.16,
                  24,
                  112,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Instruction pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _navy.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _fullTimeColor,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.touch_app_outlined,
                            color: _halfDayColor,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Tap the date to change Full Time or Half Day',
                                style: GoogleFonts.robotoMono(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // White Calendar Card
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Month navigation header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _monthNavButton(
                                icon: Icons.chevron_left_rounded,
                                onTap: () => _changeMonth(-1),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeOutCubic,
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.14),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                ),
                                child: Text(
                                  monthLabel,
                                  key: ValueKey<String>(monthLabel),
                                  style: const TextStyle(
                                    color: _navy,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              _monthNavButton(
                                icon: Icons.chevron_right_rounded,
                                onTap: () => _changeMonth(1),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Weekday headers
                          Row(
                            children: [
                              for (final day in weekdays)
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      day,
                                      style: const TextStyle(
                                        color: _navy,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Calendar Grid
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: days.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 4,
                              childAspectRatio: 0.95,
                            ),
                            itemBuilder: (context, index) {
                              final date = days[index];
                              final isCurrentMonth =
                                  date.month == _focusedMonth.month;
                              final shift =
                                  shifts[_dateKey(date)] ?? CalendarShift.none;

                              if (!isCurrentMonth) {
                                return Center(
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: _adjacentBg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${date.day}',
                                      style: const TextStyle(
                                        color: _mutedGrey,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                );
                              }

                              final dotColor = switch (shift) {
                                CalendarShift.fullTime => _fullTimeColor,
                                CalendarShift.halfDay => _halfDayColor,
                                CalendarShift.none => null,
                              };

                              return SmoothTapScale(
                                pressedScale: 0.92,
                                child: Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => _cycleShift(date),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '${date.day}',
                                          style: const TextStyle(
                                            color: _navy,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        SizedBox(
                                          height: 6,
                                          child: AnimatedScale(
                                            scale: dotColor != null ? 1.0 : 0.0,
                                            duration: const Duration(
                                                milliseconds: 200),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 180),
                                              curve: Curves.easeOutCubic,
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: dotColor ??
                                                    Colors.transparent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 14),
                          Divider(
                            color: Colors.grey.withValues(alpha: 0.25),
                            height: 1,
                          ),
                          const SizedBox(height: 14),

                          // Legend row
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _LegendItem(
                                color: _fullTimeColor,
                                label: 'Full Time',
                              ),
                              _LegendItem(
                                color: _halfDayColor,
                                label: 'Half Day',
                              ),
                            ],
                          ),
                        ],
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

  Widget _monthNavButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SmoothTapScale(
      child: Material(
        color: _adjacentBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.grey.withValues(alpha: 0.28),
                width: 1,
              ),
            ),
            child: Icon(icon, color: _navy, size: 22),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF7A7F9A),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
