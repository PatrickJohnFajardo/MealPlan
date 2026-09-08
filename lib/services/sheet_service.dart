import 'package:http/http.dart' as http;
import 'package:csv/csv.dart';
import '../models/dish.dart';

class SheetService {
  /// Base URL of your published Google Sheet.
  static const String basePublishedUrl =
      'https://docs.google.com/spreadsheets/d/e/2PACX-1vTkF2IxsE0HZp7xRRyh7vaL83sRovDPD04qs5at0E5uTdqqQWRWV1IJ8GPcDqqVADk5JytvVDoydmTu/pub';

  /// GID for the Mains tab (first tab is typically '0').
  static const String mainsGid = '0';

  /// GID for the Sides tab.
  /// To find your sides GID: click the Sides tab in your Google Sheet browser,
  /// and copy the number after `gid=` in your browser address bar.
  static const String sidesGid = '380087756';

  /// Optional direct URL overrides. If non-null, these take precedence.
  static const String? directMainsUrl = null;
  static const String? directSidesUrl = null;

  String _buildCsvUrl(String gid) {
    final base = basePublishedUrl.split('?').first;
    return '$base?gid=$gid&single=true&output=csv';
  }

  /// Fetches both Mains and Sides sheets concurrently and combines them.
  Future<List<Dish>> fetchMenu() async {
    final mainsUrl = directMainsUrl ?? _buildCsvUrl(mainsGid);
    final sidesUrl = directSidesUrl ?? _buildCsvUrl(sidesGid);

    final results = await Future.wait([
      _fetchSheetDishes(mainsUrl, category: 'Main'),
      _fetchSheetDishes(sidesUrl, category: 'Side'),
    ]);

    final allDishes = <Dish>[...results[0], ...results[1]];
    return allDishes;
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
}