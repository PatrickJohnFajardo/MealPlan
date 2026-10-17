enum PlanTier {
  fastFood,
  jen,
  standard,
  premium;

  String get displayName {
    switch (this) {
      case PlanTier.fastFood:
        return 'FASTFOOD';
      case PlanTier.jen:
        return 'JEN';
      case PlanTier.standard:
        return 'STANDARD';
      case PlanTier.premium:
        return 'PREMIUM';
    }
  }

  static PlanTier fromString(String val) {
    return PlanTier.values.firstWhere(
      (t) =>
          t.name.toLowerCase() == val.toLowerCase() ||
          t.displayName.toLowerCase() == val.toLowerCase(),
      orElse: () => PlanTier.standard,
    );
  }
}
