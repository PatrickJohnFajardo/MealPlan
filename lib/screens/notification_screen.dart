import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/plan_tier.dart';
import '../providers/notification_provider.dart';
import '../theme/app_theme.dart';

/// Full-screen notification view that slides in from the right.
class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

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
        return const Color(0xFFFF7A00);
      case PlanTier.jen:
        return const Color(0xFFEC4899);
      case PlanTier.standard:
        return const Color(0xFF3B82F6);
      case PlanTier.premium:
        return const Color(0xFFA855F7);
    }
  }

  IconData _tierIcon(PlanTier tier) {
    switch (tier) {
      case PlanTier.fastFood:
        return Icons.lunch_dining_rounded;
      case PlanTier.jen:
        return Icons.favorite_rounded;
      case PlanTier.standard:
        return Icons.restaurant_rounded;
      case PlanTier.premium:
        return Icons.military_tech_rounded;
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
      backgroundColor: const Color(0xFF070607),
      body: Stack(
        children: [
          // Ambient warm top glow gradient
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 240,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFFE65100).withValues(alpha: 0.28),
                      const Color(0xFFBF360C).withValues(alpha: 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18.0, vertical: 12.0),
                  child: Row(
                    children: [
                      // Custom left turn arrow back button
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(14),
                        splashColor:
                            const Color(0xFFFF7A00).withValues(alpha: 0.25),
                        highlightColor:
                            const Color(0xFFFF9100).withValues(alpha: 0.15),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF161519),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: CustomPaint(
                              size: const Size(22, 22),
                              painter: const _LeftCurvedArrowPainter(
                                color: Colors.white,
                                strokeWidth: 2.3,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Centered Title
                      const Expanded(
                        child: Center(
                          child: Text(
                            'Notifications',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                      ),

                      // Balancer so the title is dead-center relative to the back button
                      const SizedBox(width: 44),
                    ],
                  ),
                ),

                const Divider(color: Color(0x18FFFFFF), height: 1),

                // Main Content List
                Expanded(
                  child: notifications.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.05),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.notifications_none_rounded,
                                    size: 34,
                                    color: Colors.white.withValues(alpha: 0.35),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'No recent notifications',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Only notifications from the past 24 hours are shown here. Older locked meals are archived in the History tab.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.50),
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18.0, vertical: 16.0),
                          itemCount: notifications.length + 1,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index == notifications.length) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10.0),
                                child: Center(
                                  child: Text(
                                    'Older meal plans beyond 24 hours are archived in History',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.38),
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
                                  color: notif.isRead
                                      ? const Color(0xFF141317)
                                      : const Color(0xFF1E1C23),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: notif.isRead
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : tierColor.withValues(alpha: 0.40),
                                    width: notif.isRead ? 1.0 : 1.5,
                                  ),
                                  boxShadow: notif.isRead
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: tierColor
                                                .withValues(alpha: 0.14),
                                            blurRadius: 14,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Tier icon avatar
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: tierColor.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: tierColor.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Icon(
                                        _tierIcon(notif.tier),
                                        color: tierColor,
                                        size: 24,
                                      ),
                                    ),

                                    const SizedBox(width: 14),

                                    // Content details
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Header chip, title, relative time & unread pip
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets
                                                    .symmetric(
                                                    horizontal: 8, vertical: 2.5),
                                                decoration: BoxDecoration(
                                                  color: tierColor.withValues(
                                                      alpha: 0.18),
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
                                              const Text(
                                                'Meal Locked',
                                                style: TextStyle(
                                                  color: AppColors.textPrimary,
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                relativeTime,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.45),
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              if (!notif.isRead) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: const BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Color(0xFFEF4444),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Color(0x88EF4444),
                                                        blurRadius: 4,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),

                                          const SizedBox(height: 9),

                                          // Dish description
                                          Text(
                                            '${notif.mainDish} • ${notif.sideDish}',
                                            style: const TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),

                                          const SizedBox(height: 4),

                                          // Chef attribution
                                          Text(
                                            'Configured & locked by ${notif.chefName}',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.55),
                                              fontSize: 12.5,
                                            ),
                                          ),

                                          const SizedBox(height: 12),

                                          // Time & Date pill badge
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 11, vertical: 7),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.40),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.08),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.access_time_rounded,
                                                  size: 14,
                                                  color: Color(0xFFFF9100),
                                                ),
                                                const SizedBox(width: 7),
                                                Text(
                                                  '$dateStr at $timeStr',
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.90),
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }
}

/// Custom painter for a left-turn arrow:
/// A line starting at the bottom that smoothly curves to the left into an arrowhead.
class _LeftCurvedArrowPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _LeftCurvedArrowPainter({
    required this.color,
    this.strokeWidth = 2.4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Curved stem starting at bottom right, moving up and curving left
    final stemPath = Path();
    stemPath.moveTo(w * 0.72, h * 0.82);
    stemPath.lineTo(w * 0.72, h * 0.50);
    stemPath.quadraticBezierTo(
      w * 0.72, h * 0.22, // control point
      w * 0.42, h * 0.22, // curve target
    );
    stemPath.lineTo(w * 0.20, h * 0.22);
    canvas.drawPath(stemPath, paint);

    // Leftward pointing arrowhead
    final arrowHead = Path();
    arrowHead.moveTo(w * 0.40, h * 0.06);
    arrowHead.lineTo(w * 0.18, h * 0.22);
    arrowHead.lineTo(w * 0.40, h * 0.38);
    canvas.drawPath(arrowHead, paint);
  }

  @override
  bool shouldRepaint(covariant _LeftCurvedArrowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
