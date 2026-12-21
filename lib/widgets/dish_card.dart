import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/dish.dart';

/// A slot-machine style dish name that spins between meal course options.
class DishCard extends StatefulWidget {
  final Dish? dish;
  final VoidCallback? onTap;
  final double height;

  const DishCard({
    super.key,
    this.dish,
    this.onTap,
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

    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: ClipRect(
          child: _isSpinning && _reelItems.isNotEmpty
              ? AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, -_animation.value * widget.height),
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final name in _reelItems)
                              _buildReelItem(_titleCase(name)),
                          ],
                        ),
                      ),
                    );
                  },
                )
              : _buildReelItem(effectiveDish == null
                  ? 'Spinning up options…'
                  : _titleCase(effectiveDish.name)),
        ),
      ),
    );
  }

  Widget _buildReelItem(String name) {
    return Container(
      height: widget.height,
      width: double.infinity,
      alignment: Alignment.centerLeft,
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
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
