import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/dish.dart';
import '../theme/app_theme.dart';

/// A slot-machine style card displaying and spinning meal course options.
///
/// Features:
/// - Smooth downward spin animation that gradually decelerates and settles with a mechanical reel clunk.
/// - Cylindrical vignette gradients at top and bottom to simulate a curved physical slot reel drum.
/// - Centered payline alignment markers.
/// - Locked status badge indicator.
class DishCard extends StatefulWidget {
  final Dish? dish;
  final VoidCallback? onTap;
  final bool isLocked;
  final double height;

  const DishCard({
    super.key,
    this.dish,
    this.onTap,
    this.isLocked = false,
    this.height = 110.0,
  });

  @override
  State<DishCard> createState() => DishCardState();
}

class DishCardState extends State<DishCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  List<String> _reelItems = [];
  bool _isSpinning = false;
  Dish? _displayedDish;

  @override
  void initState() {
    super.initState();
    _displayedDish = widget.dish;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _animation = const AlwaysStoppedAnimation(0.0);
  }

  @override
  void didUpdateWidget(DishCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSpinning && widget.dish != oldWidget.dish) {
      _displayedDish = widget.dish;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Triggers a slot-machine reel spin from current dish downwards to [targetDish].
  Future<void> spinTo({
    required Dish targetDish,
    required List<Dish> candidates,
    Duration duration = const Duration(milliseconds: 1400),
  }) async {
    if (!mounted) return;

    final random = math.Random();
    final candidateNames = candidates
        .map((d) => d.name)
        .where((name) => name != targetDish.name)
        .toList();

    // Construct the vertical strip:
    // Index 0: targetDish (where the reel stops at position 0)
    // Indices 1..N-2: random candidate names
    // Index N-1: currently displayed dish (starting point at position N-1)
    final initialName = _displayedDish?.name ?? widget.dish?.name ?? '';
    final reel = <String>[targetDish.name];

    const spinItemCount = 14;
    for (int i = 0; i < spinItemCount; i++) {
      if (candidateNames.isNotEmpty) {
        reel.add(candidateNames[random.nextInt(candidateNames.length)]);
      } else {
        reel.add(targetDish.name);
      }
    }
    reel.add(
      initialName.isNotEmpty
          ? initialName
          : (candidateNames.isNotEmpty ? candidateNames.first : targetDish.name),
    );

    setState(() {
      _reelItems = reel;
      _isSpinning = true;
    });

    _controller.duration = duration;
    _controller.reset();

    // Animate from index (N-1) down to index 0
    final totalDistance = (_reelItems.length - 1).toDouble();
    _animation = Tween<double>(begin: totalDistance, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Cubic(0.20, 0.95, 0.20, 1.02), // fast start -> slow deceleration -> subtle clunk
      ),
    );

    try {
      await _controller.forward().orCancel;
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isSpinning = false;
        _displayedDish = targetDish;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveDish = _displayedDish ?? widget.dish;
    final locked = widget.isLocked;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: widget.height,
        decoration: BoxDecoration(
          color: locked ? AppColors.successSoft : AppColors.surface,
          borderRadius: radius,
          border: Border.all(
            color: locked
                ? AppColors.success.withValues(alpha: 0.55)
                : AppColors.border,
            width: locked ? 1.5 : 1.0,
          ),
          boxShadow: locked
              ? AppShadows.glow(AppColors.success)
                  .map((s) => s.copyWith(
                      color: AppColors.success.withValues(alpha: 0.18)))
                  .toList()
              : AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              // Reel Viewport
              Positioned.fill(
                child: _isSpinning && _reelItems.isNotEmpty
                    ? AnimatedBuilder(
                        animation: _animation,
                        builder: (context, child) {
                          final currentPos = _animation.value;
                          return Transform.translate(
                            offset: Offset(0, -currentPos * widget.height),
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: double.infinity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: _reelItems.map((name) {
                                  return _buildReelItem(name);
                                }).toList(),
                              ),
                            ),
                          );
                        },
                      )
                    : Center(
                        child: effectiveDish == null
                            ? _buildEmpty()
                            : Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: _buildDishText(effectiveDish.name),
                              ),
                      ),
              ),

              // Top Vignette (gives 3D cylinder depth)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 30,
                child: IgnorePointer(child: _fade(Alignment.topCenter)),
              ),

              // Bottom Vignette (gives 3D cylinder depth)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 30,
                child: IgnorePointer(child: _fade(Alignment.bottomCenter)),
              ),

              // Left Payline Notch
              Positioned(
                left: 0,
                top: (widget.height / 2) - 8,
                child: _notch(left: true),
              ),

              // Right Payline Notch
              Positioned(
                right: 0,
                top: (widget.height / 2) - 8,
                child: _notch(left: false),
              ),

              // Locked Badge Indicator
              if (locked)
                const Positioned(
                  top: 10,
                  right: 12,
                  child: AppBadge(
                    label: 'Locked',
                    color: AppColors.success,
                    icon: Icons.lock_rounded,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fade(Alignment from) {
    final base = widget.isLocked ? AppColors.successSoft : AppColors.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: from,
          end: from == Alignment.topCenter
              ? Alignment.bottomCenter
              : Alignment.topCenter,
          colors: [base, base.withValues(alpha: 0)],
        ),
      ),
    );
  }

  Widget _notch({required bool left}) {
    final color = widget.isLocked ? AppColors.success : AppColors.primary;
    return Container(
      width: 4,
      height: 16,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.7),
        borderRadius: BorderRadius.horizontal(
          left: left ? Radius.zero : const Radius.circular(4),
          right: left ? const Radius.circular(4) : Radius.zero,
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.casino_rounded,
            size: 18, color: AppColors.textMuted.withValues(alpha: 0.8)),
        const SizedBox(width: 8),
        const Text(
          'Spinning up options…',
          style: TextStyle(color: AppColors.textMuted, fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildReelItem(String name) {
    return Container(
      height: widget.height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: name.isEmpty ? const SizedBox.shrink() : _buildDishText(name),
    );
  }

  Widget _buildDishText(String name) {
    return Text(
      _titleCase(name),
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: widget.isLocked
            ? const Color(0xFF065F46)
            : AppColors.textPrimary,
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.25,
      ),
    );
  }

  static String _titleCase(String s) {
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
