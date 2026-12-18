import '../models/dish.dart';
import '../models/plan_tier.dart';

/// Curated **Filipino Fast Food & Quick-Serve** menu (Mains + Sides) for the
/// `PlanTier.fastFood` Spinner.
class FastFoodMenu {
  FastFoodMenu._();

  static const List<Dish> dishes = [
    // -------------------------------------------------------------------------
    // Fast Food Mains (Dry / Fried / Grilled — paired with Side)
    // -------------------------------------------------------------------------
    Dish(
      id: 'ff_jollibee_chickenjoy',
      name: 'Jollibee Chickenjoy',
      family: 'Fried Chicken',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Chicken',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_mcdo_chicken',
      name: 'Chicken McDo',
      family: 'Fried Chicken',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Chicken',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_mang_inasal_pm1',
      name: 'Mang Inasal Pecho / Paa',
      family: 'Inasal',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Chicken',
      cookingStyle: 'Grilled',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_chowking_chaofan_siomai',
      name: 'Chowking Pork Chao Fan with Siomai',
      family: 'Chao Fan',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Pork',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_kfc_original_chicken',
      name: 'KFC Original Recipe Chicken',
      family: 'Fried Chicken',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Chicken',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_tapsilog',
      name: 'Tapsilog',
      family: 'Silog',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Beef',
      cookingStyle: 'Pan-Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_sisigsilog',
      name: 'Sisigsilog',
      family: 'Silog',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Pork',
      cookingStyle: 'Sizzling',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_bangsilog',
      name: 'Bangsilog',
      family: 'Silog',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Fish',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'ff_yumburger_meal',
      name: 'Aloha / Cheeseburger Meal',
      family: 'Burger',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Beef',
      cookingStyle: 'Grilled',
      isSaucy: false,
    ),

    // -------------------------------------------------------------------------
    // Saucy / Noodle Fast Food Mains (side optional)
    // -------------------------------------------------------------------------
    Dish(
      id: 'ff_burger_steak',
      name: 'Burger Steak with Mushroom Gravy',
      family: 'Burger Steak',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Beef',
      cookingStyle: 'Pan-Fried',
      isSaucy: true,
    ),
    Dish(
      id: 'ff_jolly_spaghetti',
      name: 'Filipino Sweet-Style Spaghetti',
      family: 'Pasta',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Pork',
      cookingStyle: 'Sauce',
      isSaucy: true,
    ),
    Dish(
      id: 'ff_greenwich_lasagna',
      name: 'Greenwich Lasagna Supreme',
      family: 'Pasta',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Beef',
      cookingStyle: 'Baked',
      isSaucy: true,
    ),
    Dish(
      id: 'ff_palabok',
      name: 'Palabok Fiesta',
      family: 'Palabok',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Seafood',
      cookingStyle: 'Sauce',
      isSaucy: true,
    ),
    Dish(
      id: 'ff_chowking_lauriat',
      name: 'Chowking Sweet & Sour Pork Lauriat',
      family: 'Lauriat',
      category: 'Main',
      tiers: [PlanTier.fastFood],
      protein: 'Pork',
      cookingStyle: 'Fried',
      isSaucy: true,
    ),

    // -------------------------------------------------------------------------
    // Fast Food Sides
    // -------------------------------------------------------------------------
    Dish(
      id: 'ff_side_french_fries',
      name: 'French Fries',
      family: 'Fries',
      category: 'Side',
      tiers: [PlanTier.fastFood],
      cookingStyle: 'Fried',
    ),
    Dish(
      id: 'ff_side_peach_mango_pie',
      name: 'Peach Mango Pie',
      family: 'Pie',
      category: 'Side',
      tiers: [PlanTier.fastFood],
      cookingStyle: 'Fried',
    ),
    Dish(
      id: 'ff_side_halo_halo',
      name: 'Halo-Halo',
      family: 'Dessert',
      category: 'Side',
      tiers: [PlanTier.fastFood],
      cookingStyle: 'Cold',
    ),
    Dish(
      id: 'ff_side_mashed_potato',
      name: 'Mashed Potato with Gravy',
      family: 'Potato',
      category: 'Side',
      tiers: [PlanTier.fastFood],
      cookingStyle: 'Mashed',
    ),
    Dish(
      id: 'ff_side_buttered_corn',
      name: 'Buttered Corn & Carrots',
      family: 'Corn',
      category: 'Side',
      tiers: [PlanTier.fastFood],
      cookingStyle: 'Steamed',
    ),
  ];
}
