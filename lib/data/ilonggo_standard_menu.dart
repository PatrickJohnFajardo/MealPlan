import '../models/dish.dart';
import '../models/plan_tier.dart';

/// Curated, everyday kitchen-servable **Ilonggo Standard** menu (Mains + Sides)
/// for the `PlanTier.standard` Spinner.
class IlonggoStandardMenu {
  IlonggoStandardMenu._();

  static const List<Dish> dishes = [
    // -------------------------------------------------------------------------
    // Saucy / Soup Ilonggo Standard Mains (side dish optional)
    // -------------------------------------------------------------------------
    Dish(
      id: 'std_ilonggo_tinuom',
      name: 'Tinuom (Ilonggo Chicken Soup)',
      family: 'Tinuom',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Chicken',
      cookingStyle: 'Soup',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_sinigang_batwan',
      name: 'Sinigang na Bangus sa Batwan',
      family: 'Sinigang',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Soup',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_paksiw_batwan',
      name: 'Paksiw na Isda sa Batwan',
      family: 'Paksiw',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Braised',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_ginataang_langka',
      name: 'Ginataang Langka with Uga',
      family: 'Ginataang Langka',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Stew',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_pork_humba',
      name: 'Ilonggo Pork Humba',
      family: 'Humba',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Pork',
      cookingStyle: 'Stew',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_pork_estofado',
      name: 'Ilonggo Pork Estofado',
      family: 'Estofado',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Pork',
      cookingStyle: 'Stew',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_monggo_uga',
      name: 'Ginisang Monggo with Uga',
      family: 'Monggo',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Stew',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_pinamalhan_galunggong',
      name: 'Pinamalhan nga Galunggong',
      family: 'Pinamalhan',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Braised',
      isSaucy: true,
    ),
    Dish(
      id: 'std_ilonggo_molo_soup',
      name: 'Ilonggo Molo Soup',
      family: 'Molo',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Pork',
      cookingStyle: 'Soup',
      isSaucy: true,
    ),

    // -------------------------------------------------------------------------
    // Dry / Fried / Grilled Ilonggo Standard Mains (paired with Side Dish)
    // -------------------------------------------------------------------------
    Dish(
      id: 'std_ilonggo_adobo_atsuete',
      name: 'Ilonggo Chicken Adobo (with Atsuete)',
      family: 'Adobo',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Chicken',
      cookingStyle: 'Braised',
      isSaucy: false,
    ),
    Dish(
      id: 'std_ilonggo_pritong_bangus',
      name: 'Marinated Pritong Bangus (Ilonggo)',
      family: 'Bangus',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'std_ilonggo_pritong_uga',
      name: 'Pritong Uga with Kamatis',
      family: 'Uga',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Fish',
      cookingStyle: 'Fried',
      isSaucy: false,
    ),
    Dish(
      id: 'std_ilonggo_inasal_manok',
      name: 'Inasal na Manok',
      family: 'Inasal',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Chicken',
      cookingStyle: 'Grilled',
      isSaucy: false,
    ),
    Dish(
      id: 'std_ilonggo_tortang_talong',
      name: 'Tortang Talong',
      family: 'Torta',
      category: 'Main',
      tiers: [PlanTier.standard],
      protein: 'Egg',
      cookingStyle: 'Pan-Fried',
      isSaucy: false,
    ),

    // -------------------------------------------------------------------------
    // Ilonggo Standard Side Dishes
    // -------------------------------------------------------------------------
    Dish(
      id: 'std_side_ilonggo_laswa',
      name: 'Laswa (Ilonggo Vegetable Soup)',
      family: 'Laswa',
      category: 'Side',
      tiers: [PlanTier.standard],
      cookingStyle: 'Soup',
    ),
    Dish(
      id: 'std_side_ilonggo_apan_apan',
      name: 'Apan-Apan (Ilonggo Kangkong)',
      family: 'Kangkong',
      category: 'Side',
      tiers: [PlanTier.standard],
      cookingStyle: 'Sauteed',
    ),
    Dish(
      id: 'std_side_ensaladang_kamatis',
      name: 'Ensaladang Kamatis at Sibuyas',
      family: 'Ensalada',
      category: 'Side',
      tiers: [PlanTier.standard],
      cookingStyle: 'Fresh',
    ),
    Dish(
      id: 'std_side_ginisang_sayote',
      name: 'Ginisang Sayote',
      family: 'Sayote',
      category: 'Side',
      tiers: [PlanTier.standard],
      cookingStyle: 'Sauteed',
    ),
    Dish(
      id: 'std_side_ginisang_upo',
      name: 'Ginisang Upo',
      family: 'Upo',
      category: 'Side',
      tiers: [PlanTier.standard],
      cookingStyle: 'Sauteed',
    ),
  ];
}
