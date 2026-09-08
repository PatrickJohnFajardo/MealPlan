/// Data model representing a single dish from the master menu catalog.
///
/// Parsed from the Google Sheets CSV export. In the horizontal grid structure,
/// each row defines a Dish Family (Column 0) and its variations (Columns 1..N).
class Dish {
  /// The specific variation name shown to users (e.g. "Adobo Baboy").
  final String name;

  /// The dish group/family name used for 8-day lockout (e.g. "Adobo").
  final String family;

  /// Either "Main" or "Side".
  final String category;

  final String protein;
  final String cookingStyle;

  const Dish({
    required this.name,
    required this.family,
    required this.category,
    this.protein = '',
    this.cookingStyle = '',
  });

  /// Parses rows where Column 0 is the Family Name, and Columns 1..N are variations.
  ///
  /// Handles both multi-column cells and single-cell comma-separated pastes.
  /// Example: `['Adobo', 'Adobo Baboy', 'Adobo Manok']` or `['Adobo,Adobo Baboy,Adobo Manok']`
  static List<Dish> fromHorizontalGridRows(
    List<List<dynamic>> rows, {
    required String category,
  }) {
    if (rows.isEmpty) return [];

    final dishes = <Dish>[];
    // Skip the header row if there are multiple rows
    final dataRows = rows.length > 1 ? rows.skip(1) : rows;

    for (final rawRow in dataRows) {
      if (rawRow.isEmpty) continue;

      // Normalize row: if user pasted all CSV values into Column A as a single text cell,
      // split it by commas automatically.
      final row = <dynamic>[];
      if (rawRow.length == 1 && rawRow[0].toString().contains(',')) {
        row.addAll(rawRow[0].toString().split(','));
      } else {
        row.addAll(rawRow);
      }

      final family = row[0].toString().trim();
      if (family.isEmpty) continue;

      final variations = <String>[];
      for (int i = 1; i < row.length; i++) {
        final val = row[i].toString().trim();
        if (val.isNotEmpty) {
          variations.add(val);
        }
      }

      if (variations.isEmpty) {
        // If no variations specified, use family name as the dish name
        dishes.add(Dish(
          name: family,
          family: family,
          category: category,
        ));
      } else {
        for (final variation in variations) {
          dishes.add(Dish(
            name: variation,
            family: family,
            category: category,
          ));
        }
      }
    }
    return dishes;
  }

  bool get isMain => category.toLowerCase() == 'main';
  bool get isSide => category.toLowerCase() == 'side';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Dish &&
          runtimeType == other.runtimeType &&
          name.toLowerCase() == other.name.toLowerCase() &&
          category.toLowerCase() == other.category.toLowerCase();

  @override
  int get hashCode => name.toLowerCase().hashCode ^ category.toLowerCase().hashCode;

  @override
  String toString() => 'Dish(name: $name, family: $family, category: $category)';
}