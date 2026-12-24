import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/attendance_record.dart';
import '../providers/providers.dart';
import '../services/time_in_service.dart';
import '../widgets/flame_mascot.dart';
import '../widgets/smooth_motion.dart';
import 'calendar_screen.dart';

/// Tracks whether the user has completed or skipped the post-login Clock-in screen
/// during the current session.
final clockInCompletedProvider = StateProvider<bool>((ref) => false);

class ClockInScreen extends ConsumerStatefulWidget {
  const ClockInScreen({super.key});

  @override
  ConsumerState<ClockInScreen> createState() => _ClockInScreenState();
}

class _ClockInScreenState extends ConsumerState<ClockInScreen>
    with SingleTickerProviderStateMixin {
  static const _navy = Color(0xFF181A33);
  static const _navyBorder = Color(0xFF4A5399);
  static const _indigo = Color(0xFF463FD6);
  static const _periwinkle = Color(0xFF889BFF);

  bool _submitting = false;
  String? _activeChoice;
  late final AnimationController _emberController;

  static const _particles = [
    _ClockEmber(x: 96, baseY: 42, rise: 34, sway: 6, size: 18, phase: 0.0, isFlame: true, maxOpacity: 1.0),
    _ClockEmber(x: 214, baseY: 62, rise: 30, sway: 5, size: 12, phase: 0.3, isFlame: true, maxOpacity: 0.65),
    _ClockEmber(x: 78, baseY: 96, rise: 28, sway: 5, size: 11, phase: 0.55, isFlame: true, maxOpacity: 0.6),
    _ClockEmber(x: 168, baseY: 88, rise: 26, sway: 5, size: 6, phase: 0.2, isFlame: false, maxOpacity: 0.95),
    _ClockEmber(x: 48, baseY: 120, rise: 24, sway: 4, size: 5, phase: 0.72, isFlame: false, maxOpacity: 0.85),
    _ClockEmber(x: 226, baseY: 122, rise: 26, sway: 5, size: 10, phase: 0.85, isFlame: true, maxOpacity: 0.55),
  ];

  @override
  void initState() {
    super.initState();
    _emberController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _emberController.dispose();
    super.dispose();
  }

  Future<void> _handleClockIn({
    required String label,
    required CalendarShift shift,
  }) async {
    if (_submitting) return;
    final chef = ref.read(activeChefProvider);
    setState(() {
      _submitting = true;
      _activeChoice = label;
    });

    // Update today's shift on the Calendar tab immediately
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final currentMap = Map<String, CalendarShift>.from(
      ref.read(calendarShiftsProvider),
    );
    currentMap[todayKey] = shift;
    ref.read(calendarShiftsProvider.notifier).state = currentMap;

    // Submit Time In to Google Sheets webhook if configured & notify Chomp User
    String? feedbackMessage;
    bool feedbackSuccess = true;
    if (chef != null) {
      await ref.read(firestoreServiceProvider).addKitchenUpdate(
            title: 'Chef Clocked In',
            body: '${chef.name} clocked in for a $label shift.',
            type: 'chef_clock_in',
          );
      final result = await TimeInService.submitTimeIn(
        chefId: chef.id,
        chefName: chef.name,
        shiftType: shift == CalendarShift.halfDay
            ? ShiftType.halfDay
            : ShiftType.fullDay,
      );
      feedbackSuccess = result.success;
      feedbackMessage = result.success
          ? 'Clocked in ($label) at ${result.timeInFormatted}'
          : 'Clocked in ($label) locally';
    }

    if (!mounted) return;
    _goToHome(
      snackMessage: feedbackMessage,
      success: feedbackSuccess,
    );
  }

  void _goToHome({String? snackMessage, bool success = true}) {
    if (snackMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackMessage),
          backgroundColor: success ? const Color(0xFF10B981) : _indigo,
          duration: const Duration(seconds: 2),
        ),
      );
    }
    ref.read(clockInCompletedProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final todayFormatted = DateFormat('EEEE, MMM d, y').format(DateTime.now());

    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 46,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top centered date pill
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: _navy,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _navyBorder,
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 14,
                                    color: _periwinkle,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    todayFormatted,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const Spacer(),

                          // Mascot with animated rising embers
                          Center(
                            child: SizedBox(
                              width: 270,
                              height: 270,
                              child: AnimatedBuilder(
                                animation: _emberController,
                                builder: (context, child) {
                                  final t = _emberController.value;
                                  return Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      for (final p in _particles)
                                        _buildParticle(p, t),
                                      child!,
                                    ],
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 30),
                                  child: FlameMascot(
                                    assetPath: 'assets/images/mascot_clockin.png',
                                    size: 195,
                                    showGlow: false,
                                    floating: true,
                                    state: _submitting
                                        ? MascotState.loading
                                        : MascotState.idle,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Headline
                          const Text(
                            'Clock-in for Today',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),

                          const Spacer(),
                          const SizedBox(height: 24),

                          // Full Day button
                          SmoothTapScale(
                            enabled: !_submitting,
                            child: Material(
                              color: _indigo,
                              borderRadius: BorderRadius.circular(18),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _submitting
                                    ? null
                                    : () => _handleClockIn(
                                          label: 'Full Day',
                                          shift: CalendarShift.fullTime,
                                        ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 18,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.wb_sunny_outlined,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 14),
                                      const Expanded(
                                        child: Text(
                                          'Full Day',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (_submitting &&
                                          _activeChoice == 'Full Day')
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Half Day button
                          SmoothTapScale(
                            enabled: !_submitting,
                            child: Material(
                              color: _periwinkle,
                              borderRadius: BorderRadius.circular(18),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _submitting
                                    ? null
                                    : () => _handleClockIn(
                                          label: 'Half Day',
                                          shift: CalendarShift.halfDay,
                                        ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 18,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.access_time_rounded,
                                        color: _navy,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 14),
                                      const Expanded(
                                        child: Text(
                                          'Half Day',
                                          style: TextStyle(
                                            color: _navy,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (_submitting &&
                                          _activeChoice == 'Half Day')
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _navy,
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          color: _navy,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Skip link
                          Center(
                            child: SmoothTapScale(
                              enabled: !_submitting,
                              child: TextButton(
                                onPressed:
                                    _submitting ? null : () => _goToHome(),
                                child: const Text(
                                  'No, but Continue',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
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
          ),
        ),
      ),
    );
  }

  Widget _buildParticle(_ClockEmber p, double t) {
    final progress = (t + p.phase) % 1.0;
    final opacity =
        (math.sin(progress * math.pi) * p.maxOpacity).clamp(0.0, 1.0);
    final dy = p.baseY - (progress * p.rise);
    final dx = p.x + math.sin(progress * 2 * math.pi) * p.sway;
    final scale = 0.8 + 0.3 * math.sin(progress * math.pi);

    return Positioned(
      left: dx,
      top: dy,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: p.isFlame
              ? Icon(
                  Icons.local_fire_department_rounded,
                  color: Colors.white,
                  size: p.size,
                )
              : Container(
                  width: p.size,
                  height: p.size,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}

class _ClockEmber {
  final double x;
  final double baseY;
  final double rise;
  final double sway;
  final double size;
  final double phase;
  final bool isFlame;
  final double maxOpacity;

  const _ClockEmber({
    required this.x,
    required this.baseY,
    required this.rise,
    required this.sway,
    required this.size,
    required this.phase,
    required this.isFlame,
    required this.maxOpacity,
  });
}
