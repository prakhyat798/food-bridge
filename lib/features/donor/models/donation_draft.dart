class DonationDraft {
  final String foodName;
  final String category;
  final String quantity;
  final String unit;
  final int servings;
  final String condition;
  final double consumptionWindowHours;
  final String pickupPreference;

  const DonationDraft({
    required this.foodName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.servings,
    required this.condition,
    required this.consumptionWindowHours,
    required this.pickupPreference,
  });

  bool get isUrgent => consumptionWindowHours <= 6;
}
