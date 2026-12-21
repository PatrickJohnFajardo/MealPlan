import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/plan_tier.dart';
import '../providers/notification_provider.dart';

/// Full-screen notification view that slides in from the right.
class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  static const _navy = Color(0xFF181A33);
  static const _cardNavy = Color(0xFF212445);
  static const _cardUnread = Color(0xFF272B52);
  static const _navyBorder = Color(0xFF4A5399);
  static const _indigoCircle = Color(0xFF463FD6);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);

  /// Opens the NotificationScreen with a smooth right-to-left slide animation.
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const NotificationScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;
          final tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
      ),
    );
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays}d ago';
  }

  Color _tierColor(PlanTier tier) {
    switch (tier) {
      case PlanTier.fastFood:
        return const Color(0xFF7C8BFF);
      case PlanTier.standard:
        return const Color(0xFF38BDF8);
      case PlanTier.premium:
        return const Color(0xFFA855F7);
    }
  }

  IconData _tierIcon(PlanTier tier) {
    switch (tier) {
      case PlanTier.fastFood:
        return Icons.fastfood_outlined;
      case PlanTier.standard:
        return Icons.restaurant_rounded;
      case PlanTier.premium:
        return Icons.workspace_premium_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final readNotifier = ref.read(readNotificationIdsProvider.notifier);

    // Automatically mark notifications as read when the screen is viewed
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (notifications.any((n) => !n.isRead)) {
        readNotifier.markAllAsRead(notifications.map((n) => n.id).toList());
      }
    });

    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 14.0,
                  ),
                  child: Row(
                    children: [
                      // Circular outlined back button
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _navy,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _indigoCircle,
                              width: 1.2,
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),

                      // Centered Title
                      const Expanded(
                        child: Center(
                          child: Text(
                            'Notifications',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ),

                      // Balancer so the title is dead-center
                      const SizedBox(width: 44),
                    ],
                  ),
                ),

                // Main Content
                Expanded(
                  child: notifications.isEmpty
                      ? _buildEmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20.0,
                            vertical: 16.0,
                          ),
                          itemCount: notifications.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index == notifications.length) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10.0),
                                child: Center(
                                  child: Text(
                                    'Older meal plans beyond 24 hours are archived in History',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _periwinkleMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              );
                            }
                            final notif = notifications[index];
                            final tierColor = _tierColor(notif.tier);
                            final dateStr = DateFormat('EEEE, MMM d, yyyy')
                                .format(notif.timestamp);
                            final timeStr =
                                DateFormat('h:mm a').format(notif.timestamp);
                            final relativeTime =
                                _formatRelativeTime(notif.timestamp);

                            return InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () {
                                readNotifier.markAsRead(notif.id);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.all(16.0),
                                decoration: BoxDecoration(
                                  color:
                                      notif.isRead ? _cardNavy : _cardUnread,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: notif.isRead
                                        ? _navyBorder.withValues(alpha: 0.4)
                                        : _periwinkle.withValues(alpha: 0.6),
                                    width: notif.isRead ? 1.0 : 1.4,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        _tierIcon(notif.tier),
                                        color: _navy,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                  horizontal: 8,
                                                  vertical: 2.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: tierColor.withValues(
                                                      alpha: 0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  notif.tier.displayName
                                                      .toUpperCase(),
                                                  style: TextStyle(
                                                    color: tierColor,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Expanded(
                                                child: Text(
                                                  'Meal Locked',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                relativeTime,
                                                style: const TextStyle(
                                                  color: _periwinkleMuted,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              if (!notif.isRead) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration:
                                                      const BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Color(0xFFEF4444),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 9),
                                          Text(
                                            '${notif.mainDish} • ${notif.sideDishDisplay}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Configured & locked by ${notif.chefName}',
                                            style: const TextStyle(
                                              color: _periwinkleMuted,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _navy.withValues(
                                                  alpha: 0.65),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              border: Border.all(
                                                color: _navyBorder.withValues(
                                                    alpha: 0.45),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.access_time_rounded,
                                                  size: 14,
                                                  color: _periwinkle,
                                                ),
                                                const SizedBox(width: 7),
                                                Flexible(
                                                  child: Text(
                                                    '$dateStr at $timeStr',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _AnimatedNotificationEmptyIllustration(),
            const SizedBox(height: 18),
            const Text(
              'No recent notifications',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Only notifications from the past 24 hours are shown here. Older locked meals are archived in the History tab.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _periwinkleMuted,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _AnimatedNotificationEmptyIllustration extends StatefulWidget {
  const _AnimatedNotificationEmptyIllustration();

  @override
  State<_AnimatedNotificationEmptyIllustration> createState() =>
      _AnimatedNotificationEmptyIllustrationState();
}

class _AnimatedNotificationEmptyIllustrationState
    extends State<_AnimatedNotificationEmptyIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _navyBorder = Color(0xFF4A5399);
  static const _indigoCircle = Color(0xFF463FD6);

  static const _particles = [
    _EmberSpec(x: 74, baseY: 56, rise: 46, sway: 7, size: 18, phase: 0.0, isFlame: true, maxOpacity: 1.0),
    _EmberSpec(x: 184, baseY: 74, rise: 42, sway: 6, size: 14, phase: 0.28, isFlame: true, maxOpacity: 0.65),
    _EmberSpec(x: 56, baseY: 104, rise: 36, sway: 5, size: 11, phase: 0.52, isFlame: true, maxOpacity: 0.65),
    _EmberSpec(x: 148, baseY: 96, rise: 34, sway: 6, size: 5, phase: 0.15, isFlame: false, maxOpacity: 1.0),
    _EmberSpec(x: 24, baseY: 122, rise: 30, sway: 4, size: 4, phase: 0.72, isFlame: false, maxOpacity: 0.9),
    _EmberSpec(x: 198, baseY: 124, rise: 32, sway: 5, size: 10, phase: 0.85, isFlame: true, maxOpacity: 0.55),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 185,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final ringPulse = 1.0 + 0.035 * math.sin(t * 2 * math.pi);

          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Animated rising flames & ember dots
              for (final p in _particles) _buildParticle(p, t),

              // Central ringed bell icon with subtle breathing pulse
              Positioned(
                bottom: 8,
                child: Transform.scale(
                  scale: ringPulse,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF23264D).withValues(alpha: 0.45),
                      border: Border.all(
                        color: _navyBorder,
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: _indigoCircle,
                      ),
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        size: 28,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildParticle(_EmberSpec p, double t) {
    final progress = (t + p.phase) % 1.0;
    // Smooth fade-in and fade-out envelope (0 -> 1 -> 0)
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

class _EmberSpec {
  final double x;
  final double baseY;
  final double rise;
  final double sway;
  final double size;
  final double phase;
  final bool isFlame;
  final double maxOpacity;

  const _EmberSpec({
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
