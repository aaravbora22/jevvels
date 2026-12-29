typedef MetalTotal = ({double weight, double value});

/// What [weight] grams are worth, given today's [rate] for the metal.
/// Gold rates are taken as 22K, the others as 999.
double metalValue({
  required String type,
  required double weight,
  required double rate,
  int? karat,
  int? purity,
}) {
  final isGold = type.toLowerCase().contains('gold');
  final reference = isGold ? 0.9167 : 0.999;
  final fraction = switch (karat) {
    int k when isGold => switch (k) {
        22 => 0.9167,
        20 => 0.833,
        18 => 0.75,
        _ => k / 24 * 0.999,
      },
    _ => purity == null ? reference : purity / 1000,
  };
  return weight * rate * (fraction / reference);
}

/// Weight and value per metal, with lower-case names. A metal without a rate
/// is worth 0.
Map<String, MetalTotal> totalsByMetal(
  Iterable<Map<String, dynamic>> metals,
  Map<String, double> rates,
) {
  final totals = <String, MetalTotal>{};
  for (final metal in metals) {
    final type = metal['type'].toString().toLowerCase();
    final weight = (metal['weight'] as num?)?.toDouble() ?? 0;
    final value = metalValue(
      type: type,
      weight: weight,
      rate: rates[type] ?? 0,
      karat: (metal['karat'] as num?)?.toInt(),
      purity: (metal['purity'] as num?)?.toInt(),
    );
    final sum = totals[type] ?? (weight: 0.0, value: 0.0);
    totals[type] = (weight: sum.weight + weight, value: sum.value + value);
  }
  return totals;
}
