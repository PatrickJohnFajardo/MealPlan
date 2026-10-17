import 'package:http/http.dart' as http;
import 'package:csv/csv.dart';
import '../models/dish.dart';
import '../models/plan_tier.dart';

class SheetService {
  /// Base URL of your published Google Sheet.
  static const String basePublishedUrl =
      'https://docs.google.com/spreadsheets/d/e/2PACX-1vTkF2IxsE0HZp7xRRyh7vaL83sRovDPD04qs5at0E5uTdqqQWRWV1IJ8GPcDqqVADk5JytvVDoydmTu/pub';

  // --- STANDARD TIER GIDs ---
  static const String standardMainsGid = '0';
  static const String standardSidesGid = '380087756';

  // --- FASTFOOD TIER GIDs (Update these when creating the FastFood tabs in your Sheet) ---
  static const String fastFoodMainsGid = '300';
  static const String fastFoodSidesGid = '301';

  // --- JEN TIER GIDs (Update these when creating the Jen tabs in your Sheet) ---
  static const String jenMainsGid = '100';
  static const String jenSidesGid = '101';

  // --- PREMIUM TIER GIDs (Update these when creating the Premium tabs in your Sheet) ---
  static const String premiumMainsGid = '200';
  static const String premiumSidesGid = '201';

  // Optional direct URL overrides per tier (if using different published URLs)
  static const String? directFastFoodMainsUrl = null;
  static const String? directFastFoodSidesUrl = null;
  static const String? directStandardMainsUrl = null;
  static const String? directStandardSidesUrl = null;
  static const String? directJenMainsUrl = null;
  static const String? directJenSidesUrl = null;
  static const String? directPremiumMainsUrl = null;
  static const String? directPremiumSidesUrl = null;

  String _buildCsvUrl(String gid) {
    final base = basePublishedUrl.split('?').first;
    return '$base?gid=$gid&single=true&output=csv';
  }

  /// Fetches menu items for a specific [PlanTier].
  Future<List<Dish>> fetchMenuForTier(PlanTier tier) async {
    String mainsUrl;
    String sidesUrl;

    switch (tier) {
      case PlanTier.fastFood:
        mainsUrl = directFastFoodMainsUrl ?? _buildCsvUrl(fastFoodMainsGid);
        sidesUrl = directFastFoodSidesUrl ?? _buildCsvUrl(fastFoodSidesGid);
        break;
      case PlanTier.jen:
        mainsUrl = directJenMainsUrl ?? _buildCsvUrl(jenMainsGid);
        sidesUrl = directJenSidesUrl ?? _buildCsvUrl(jenSidesGid);
        break;
      case PlanTier.premium:
        mainsUrl = directPremiumMainsUrl ?? _buildCsvUrl(premiumMainsGid);
        sidesUrl = directPremiumSidesUrl ?? _buildCsvUrl(premiumSidesGid);
        break;
      case PlanTier.standard:
        mainsUrl = directStandardMainsUrl ?? _buildCsvUrl(standardMainsGid);
        sidesUrl = directStandardSidesUrl ?? _buildCsvUrl(standardSidesGid);
        break;
    }

    final results = await Future.wait([
      _fetchSheetDishes(mainsUrl, category: 'Main'),
      _fetchSheetDishes(sidesUrl, category: 'Side'),
    ]);

    final tierDishes = <Dish>[...results[0], ...results[1]];

    // If Jen or Premium tabs are not yet created in the Google Sheet,
    // fallback gracefully to standard menu items filtered by tier tag,
    // or provide fallback mock dishes so the tier is immediately testable.
    if (tierDishes.isEmpty && tier != PlanTier.standard) {
      return _getFallbackDishesForTier(tier);
    }

    return tierDishes;
  }

  /// Default menu fetch (Standard tier).
  Future<List<Dish>> fetchMenu() async {
    return fetchMenuForTier(PlanTier.standard);
  }

  Future<List<Dish>> _fetchSheetDishes(
    String urlStr, {
    required String category,
  }) async {
    try {
      final response = await http.get(Uri.parse(urlStr));
      if (response.statusCode != 200) {
        return [];
      }

      final csvString = response.body;
      final rows = const CsvToListConverter().convert(csvString);
      return Dish.fromHorizontalGridRows(rows, category: category);
    } catch (_) {
      return [];
    }
  }

  /// Provides fallback dishes for Jen and Premium if Google Sheet tabs
  /// have not been set up with real GIDs yet.
  List<Dish> _getFallbackDishesForTier(PlanTier tier) {
    if (tier == PlanTier.fastFood) {
      return const [
        Dish(name: 'Classic Cheeseburger', family: 'Burger', category: 'Main'),
        Dish(name: 'Crispy Chicken Sandwich', family: 'Chicken', category: 'Main'),
        Dish(name: 'Pepperoni Pizza Slice', family: 'Pizza', category: 'Main'),
        Dish(name: 'Hot Dog with Mustard', family: 'HotDog', category: 'Main'),
        Dish(name: 'French Fries', family: 'Fries', category: 'Side'),
        Dish(name: 'Onion Rings', family: 'OnionRings', category: 'Side'),
        Dish(name: 'Mozzarella Sticks', family: 'MozzSticks', category: 'Side'),
        Dish(name: 'Coleslaw', family: 'Coleslaw', category: 'Side'),
      ];
    } else if (tier == PlanTier.jen) {
      return const [
        Dish(name: 'Grilled Salmon with Lemon', family: 'Salmon', category: 'Main'),
        Dish(name: 'Herb Crusted Chicken Breast', family: 'Chicken', category: 'Main'),
        Dish(name: 'Beef Tenderloin Medallions', family: 'Beef', category: 'Main'),
        Dish(name: 'Quinoa Veggie Bowl', family: 'Quinoa', category: 'Main'),
        Dish(name: 'Steamed Asparagus', family: 'Asparagus', category: 'Side'),
        Dish(name: 'Roasted Sweet Potatoes', family: 'Potato', category: 'Side'),
        Dish(name: 'Mixed Green Salad', family: 'Salad', category: 'Side'),
        Dish(name: 'Garlic Broccoli', family: 'Broccoli', category: 'Side'),
      ];
    } else if (tier == PlanTier.premium) {
      return const [
        Dish(name: 'Wagyu Ribeye Steak', family: 'Wagyu', category: 'Main'),
        Dish(name: 'Pan-Seared Chilean Seabass', family: 'Seabass', category: 'Main'),
        Dish(name: 'Roasted Duck Breast with Cherry Glaze', family: 'Duck', category: 'Main'),
        Dish(name: 'Braised Lamb Shank in Red Wine', family: 'Lamb', category: 'Main'),
        Dish(name: 'Truffle Mashed Potatoes', family: 'Potato', category: 'Side'),
        Dish(name: 'Grilled Portobello with Balsamic', family: 'Mushroom', category: 'Side'),
        Dish(name: 'Charred Broccolini with Almonds', family: 'Broccolini', category: 'Side'),
        Dish(name: 'Saffron Risotto', family: 'Risotto', category: 'Side'),
      ];
    }
    return [];
  }
}
