import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Tactile press-down scale micro-interaction (`1.0 -> 0.96`, `120ms`,
/// `Curves.easeOutCubic`) using [Listener] so it never competes in the gesture
/// arena with child [InkWell], [GestureDetector], or button widgets.
class SmoothTapScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final Duration duration;
  final bool enabled;

  const SmoothTapScale({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.duration = const Duration(milliseconds: 120),
    this.enabled = true,
  });

  @override
  State<SmoothTapScale> createState() => _SmoothTapScaleState();
}

class _SmoothTapScaleState extends State<SmoothTapScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Gentle entrance animation: fades in while sliding upward by [offsetY]
/// (`12px` by default) with `Curves.easeOutCubic` and an optional [delay].
class SmoothFadeSlide extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Duration delay;
  final double offsetY;

  const SmoothFadeSlide({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.delay = Duration.zero,
    this.offsetY = 12.0,
  });

  @override
  State<SmoothFadeSlide> createState() => _SmoothFadeSlideState();
}

class _SmoothFadeSlideState extends State<SmoothFadeSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _translateY = Tween<double>(begin: widget.offsetY, end: 0.0).animate(curved);

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _translateY.value),
            child: child,
          ),
        );
      },
    );
  }
}

/// Subtle continuous vertical float (`±4px`, `2.6s` smooth sine loop) for the
/// header flame mascot so it feels alive without being distracting.
class FloatingMascot extends StatefulWidget {
  final Widget child;
  final double amplitude;
  final Duration period;

  const FloatingMascot({
    super.key,
    required this.child,
    this.amplitude = 4.0,
    this.period = const Duration(milliseconds: 2600),
  });

  @override
  State<FloatingMascot> createState() => _FloatingMascotState();
}

class _FloatingMascotState extends State<FloatingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.period,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final dy = math.sin(_controller.value * 2 * math.pi) * widget.amplitude;
        return Transform.translate(
          offset: Offset(0, dy),
          child: child,
        );
      },
    );
  }
}
