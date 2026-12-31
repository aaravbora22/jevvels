import 'package:jevvels/core/format.dart';

typedef MetalTotal = ({double weight, double value});

/// What [weight] grams are worth, given the [rate] for a gram of pure metal.
/// Gold without a karat or purity is taken as 22K, the others as 999.
double metalValue({
  required String type,
  required double weight,
  required double rate,
  int? karat,
  int? purity,
}) {
  final isGold = type.toLowerCase().contains('gold');
  const pure = 0.999;
  final fraction = switch (karat) {
    int k when isGold => switch (k) {
        22 => 0.9167,
        20 => 0.833,
        18 => 0.75,
        _ => k / 24 * pure,
      },
    _ => purity == null ? (isGold ? 0.9167 : pure) : purity / 1000,
  };
  return weight * rate * (fraction / pure);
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

/// How many grams of [metal] there are of each karat or purity, most first.
/// Null stands for those without one.
List<({String? fineness, double weight})> weightsByFineness(
    Iterable<Map<String, dynamic>> metals, String metal) {
  final weights = <String?, double>{};
  for (final m in metals) {
    if (m['type'].toString().toLowerCase() != metal) continue;
    final weight = (m['weight'] as num?)?.toDouble() ?? 0;
    if (weight <= 0) continue;
    final fineness = formatFineness(
        karat: m['karat'] as num?, purity: m['purity'] as num?);
    weights[fineness] = (weights[fineness] ?? 0) + weight;
  }
  return [
    for (final MapEntry(:key, :value) in weights.entries)
      (fineness: key, weight: value),
  ]..sort((a, b) => b.weight.compareTo(a.weight));
}

/// What puts a metal at the top of the list.
enum MetalOrder {
  value('Most value'),
  grams('Most grams');

  const MetalOrder(this.label);

  final String label;
}

/// The metals in [totals], highest first. Those worth the same, such as when
/// there are no prices, go by weight.
List<MapEntry<String, MetalTotal>> rankMetals(
  Map<String, MetalTotal> totals,
  MetalOrder order,
) =>
    totals.entries.toList()
      ..sort((a, b) {
        final byValue = b.value.value.compareTo(a.value.value);
        return order == MetalOrder.value && byValue != 0
            ? byValue
            : b.value.weight.compareTo(a.value.weight);
      });
