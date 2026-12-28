import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PortfolioCard extends StatefulWidget {
  const PortfolioCard({super.key});

  @override
  State<PortfolioCard> createState() => _PortfolioCardState();
}

class _PortfolioCardState extends State<PortfolioCard> {
  double currentValue = 0.0;
  double boughtValue = 0.0;
  Map<String, double> metalPercentages = {};
  Map<String, double> metalValues = {};
  Map<String, double> metalTotals = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _calculatePortfolio();
  }

  Future<void> _calculatePortfolio() async {
    try {

final metalsCache = await Supabase.instance.client
    .from('metals_cache')
    .select('metal, price_in_inr')
    .order('fetched_at', ascending: false);

final metalRates = <String, double>{};

for (final row in metalsCache) {
  final metal = row['metal'].toString().toLowerCase();
  if (!metalRates.containsKey(metal)) {
    metalRates[metal] = (row['price_in_inr'] as num).toDouble();
  }
}


      final items = await Supabase.instance.client
          .from('jewelry_items')
          .select('id')
          .order('id', ascending: true);

      double totalCurrentValue = 0.0;
      double totalBoughtValue = 0.0;
      metalTotals = {};
      Map<String, double> metalCurrentValues = {};

      // fetch all pricing_details for bought value
      final pricingDetails = await Supabase.instance.client
          .from('pricing_details')
          .select('total_price');

      // sum all total_price values for boughtValue
      for (final pd in pricingDetails) {
        if (pd['total_price'] != null) {
          totalBoughtValue += (pd['total_price'] as num).toDouble();
        }
      }

      final itemIds = {for (final item in items) item['id']};

      // Fetch metals in pages, since Supabase caps the rows per request.
      const pageSize = 1000;
      final allMetals = <Map<String, dynamic>>[];
      while (true) {
        final page = await Supabase.instance.client
            .from('metals')
            .select('jewelry_item_id, type, weight, karat, purity')
            .order('id', ascending: true)
            .range(allMetals.length, allMetals.length + pageSize - 1);
        allMetals.addAll(page);
        if (page.length < pageSize) break;
      }

      for (final m in allMetals) {
        if (!itemIds.contains(m['jewelry_item_id'])) continue;

  final type = m['type'].toString().toLowerCase();
  final weight = (m['weight'] as num).toDouble();

  // Be defensive with types from Supabase
  final karatNum = m['karat'] as num?;
  final purityNum = m['purity'] as num?;

  final karat = karatNum?.toInt();
  final purity = purityNum?.toInt();

  // Base rate from metals_cache
  double baseRate = metalRates[type] ?? 0.0;

  // Optional: debug to see if we’re missing rates
  // debugPrint('Metal=$type weight=$weight baseRate=$baseRate karat=$karat purity=$purity');

  final purityFraction = _computePurityFraction(
    type: type,
    karat: karat,
    purity: purity,
  );

  final double refPurity =
      type.contains('gold') ? 0.9167 /* 22k */ : 0.999 /* 999 */;

  final adjustedRate = refPurity > 0
      ? baseRate * (purityFraction / refPurity)
      : baseRate;

  final value = weight * adjustedRate;

  totalCurrentValue += value;
  metalTotals[type] = (metalTotals[type] ?? 0) + weight;
  metalCurrentValues[type] = (metalCurrentValues[type] ?? 0) + value;
      }

      final totalWeight = metalTotals.values.fold(0.0, (a, b) => a + b);
      final metalPercentagesCalc = <String, double>{};
      metalTotals.forEach((type, weight) {
        metalPercentagesCalc[type[0].toUpperCase() + type.substring(1)] =
            totalWeight > 0 ? (weight / totalWeight) * 100 : 0.0;
      });

      final metalValuesCalc = <String, double>{};
      metalCurrentValues.forEach((type, value) {
        metalValuesCalc[type[0].toUpperCase() + type.substring(1)] = value;
      });

      // capitalize keys for display in metalTotals
      final metalTotalsDisplay = <String, double>{};
      metalTotals.forEach((type, weight) {
        metalTotalsDisplay[type[0].toUpperCase() + type.substring(1)] = weight;
      });
      metalTotals = metalTotalsDisplay;

      setState(() {
        currentValue = totalCurrentValue;
        boughtValue = totalBoughtValue;
        metalPercentages = metalPercentagesCalc;
        metalValues = metalValuesCalc;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = "Failed to load portfolio";
        _loading = false;
      });
    }
  }

  double _computePurityFraction({
  required String type,
  int? karat,
  int? purity,
}) {
  final metal = type.toLowerCase();

  // ---- GOLD ----
  if (metal.contains('gold')) {
    if (karat != null) {
      switch (karat) {
        case 24:
          return 0.999; // 99.9%
        case 22:
          return 0.9167; // 91.67%
        case 20:
          return 0.833; // 83.3%
        case 18:
          return 0.75; // 75%
        default:
          // fallback: scale vs 24k
          return (karat / 24.0) * 0.999;
      }
    }

    // No karat, but maybe purity like 916, 999
    if (purity != null) {
      return purity / 1000.0;
    }

    // No info → assume 22k
    return 0.9167;
  }

  // ---- OTHER METALS (silver, platinum, etc.) ----
  if (purity != null) {
    return purity / 1000.0; // e.g. 999, 925, etc.
  }

  // No purity set → assume 999
  return 0.999;
}

// add Indian number formatting helper
  String formatIndianNumber(num value, {int decimals = 2}) {
    // handle negative values
    final isNegative = value < 0;
    final absValue = value.abs();
    // prepare fixed decimal string
    final fixed = absValue.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    String intPart = parts[0];
    final fracPart = parts.length > 1 ? parts[1] : '';

    // If integer part length <= 3, no special grouping
    if (intPart.length <= 3) {
      final result = intPart + (decimals > 0 ? '.$fracPart' : '');
      return isNegative ? '-$result' : result;
    }

    // split last 3 digits, then group remaining by 2
    final last3 = intPart.substring(intPart.length - 3);
    String rem = intPart.substring(0, intPart.length - 3);

    final List<String> groups = [];
    while (rem.length > 2) {
      groups.insert(0, rem.substring(rem.length - 2));
      rem = rem.substring(0, rem.length - 2);
    }
    if (rem.isNotEmpty) groups.insert(0, rem);

    final groupedInt = groups.join(',') + ',' + last3;
    final out = groupedInt + (decimals > 0 ? '.$fracPart' : '');
    return isNegative ? '-$out' : out;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
          child: Text('Failed to load portfolio',
              style: TextStyle(color: Colors.white)));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Container(
        width: 300,
        height: 200,
        padding: const EdgeInsets.all(20.0),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          color: Color(0xFFB99750),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Right Now.',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Main Font'),
                  ),
                  Text(
                    // formatted with Indian commas and rupee symbol
                    '₹${formatIndianNumber(currentValue, decimals: 2)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontFamily: 'Main Font',
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  const Text(
                    'Bought.',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Main Font'),
                  ),
                  Text(
                    // formatted with Indian commas and rupee symbol
                    '₹${formatIndianNumber(boughtValue, decimals: 2)}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontFamily: 'Main Font',
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Align(
              alignment: Alignment.bottomRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: metalPercentages.entries.map((entry) {
                  final metalKey = entry.key;
                  final weight = metalTotals[metalKey] ?? 0.0;
                  final metalVal = metalValues[metalKey];
                  final metalValText =
                      metalVal != null ? ' ₹${formatIndianNumber(metalVal, decimals: 2)}' : ' --';
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        metalKey,
                        style: const TextStyle(
                            fontFamily: 'Main Font',
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                      ),
                      Text(
                        ' ${entry.value.toStringAsFixed(1)}%',
                        style: const TextStyle(
                            color: Color(0xFF47143D),
                            fontFamily: 'Main Font',
                            fontWeight: FontWeight.bold),
                      ),
                      Text(
                        // use formatted currency
                        metalValText,
                        style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'Main Font',
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                      Text(
                        // formatted weight (commas applied if large)
                        ' (${formatIndianNumber(weight, decimals: 2)}g)',
                        style: const TextStyle(
                            color: Colors.white70,
                            fontFamily: 'Main Font',
                            fontWeight: FontWeight.bold,
                            fontSize: 13),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}