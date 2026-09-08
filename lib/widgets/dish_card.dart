import 'package:flutter/material.dart';
import '../models/dish.dart';

/// A minimalist black-and-white card displaying a dish name.
///
/// When [dish] is null, renders an empty container awaiting generation.
class DishCard extends StatelessWidget {
  final Dish? dish;
  final VoidCallback? onTap;

  const DishCard({super.key, this.dish, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 110),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(color: Colors.white, width: 1),
        ),
        child: Center(
          child: dish == null
              ? const SizedBox(height: 40)
              : Text(
                  dish!.name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    height: 1.3,
                  ),
                ),
        ),
      ),
    );
  }
}
