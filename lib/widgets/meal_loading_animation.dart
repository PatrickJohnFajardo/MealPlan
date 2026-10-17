import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../theme/app_theme.dart';

class MealLoadingAnimation extends StatelessWidget {
  final String? message;
  final double width;
  final double height;

  const MealLoadingAnimation({
    super.key,
    this.message,
    this.width = 180,
    this.height = 120,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: width,
            height: height,
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                AppColors.primary,
                BlendMode.srcIn,
              ),
              child: Lottie.asset(
              'assets/animations/loading.json',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 2.5,
                    ),
                  ),
                );
              },
              ),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 16),
            Text(
              _prettify(message!),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _prettify(String s) {
    if (s.isEmpty || s != s.toUpperCase()) return s;
    final lower = s.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}…';
  }
}
