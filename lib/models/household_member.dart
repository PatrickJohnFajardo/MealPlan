class HouseholdMember {
  final String uid;
  final String displayName;
  final List<String> allergens;
  final bool eatingLunch;
  final bool eatingDinner;

  const HouseholdMember({
    required this.uid,
    required this.displayName,
    this.allergens = const [],
    this.eatingLunch = true,
    this.eatingDinner = true,
  });

  factory HouseholdMember.fromFirestore(
    Map<String, dynamic> data, {
    required String uid,
  }) {
    final rawAllergens = data['allergens'];
    final allergens = rawAllergens is List
        ? rawAllergens
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    return HouseholdMember(
      uid: uid,
      displayName:
          ((data['displayName'] ?? data['name']) as String?)?.trim() ??
              'Member',
      allergens: allergens,
      eatingLunch: data['eatingLunch'] as bool? ?? true,
      eatingDinner: data['eatingDinner'] as bool? ?? true,
    );
  }
}
