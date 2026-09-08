import 'package:flutter/material.dart';

/// A reusable monochrome button with white border and white text on black.
/// Supports filled inversion (e.g. for active/locked state).
class VoteButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isFilled;
  final double height;

  const VoteButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isFilled = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;

    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: isFilled
              ? (isEnabled ? Colors.white : Colors.white24)
              : Colors.transparent,
          foregroundColor: isFilled
              ? Colors.black
              : (isEnabled ? Colors.white : Colors.white38),
          side: BorderSide(
            color: isEnabled ? Colors.white : Colors.white24,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: height < 50 ? 13 : 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.0,
            color: isFilled
                ? Colors.black
                : (isEnabled ? Colors.white : Colors.white38),
          ),
        ),
      ),
    );
  }
}
