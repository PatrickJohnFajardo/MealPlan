import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_voter/models/dish.dart';
import 'package:meal_voter/widgets/dish_card.dart';
import 'package:meal_voter/widgets/vote_button.dart';

void main() {
  testWidgets('DishCard renders spinning placeholder when dish is null', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DishCard(dish: null),
        ),
      ),
    );

    expect(find.text('Spinning up options…'), findsOneWidget);
  });

  testWidgets('DishCard displays dish name and no family label', (WidgetTester tester) async {
    const dish = Dish(
      name: 'Adobo Baboy',
      family: 'Adobo',
      category: 'Main',
      protein: 'Pork',
      cookingStyle: 'Stewed',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DishCard(dish: dish),
        ),
      ),
    );

    expect(find.text('Adobo Baboy'), findsOneWidget);
    expect(find.text('FAMILY: '), findsNothing);
  });

  testWidgets('VoteButton triggers onPressed callback', (WidgetTester tester) async {
    var pressed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoteButton(
            label: 'Submit Vote',
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    expect(find.text('Submit Vote'), findsOneWidget);
    await tester.tap(find.text('Submit Vote'));
    expect(pressed, isTrue);
  });
}
