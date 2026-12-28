import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jevvels/ui/ui.dart';

class MetalsPage extends StatefulWidget {
  const MetalsPage({super.key});

  @override
  State<MetalsPage> createState() => _MetalsPageState();
}

class _MetalsPageState extends State<MetalsPage> {
  double makingCost = 0.0;
  Map<String, List<double>> metalHistory = {};
  Map<String, double> metalWeights = {};
  Map<String, double> metalTodayPrices = {};
  bool _loading = true;
  String? _largestMetal;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);

    final pricingDetails = await Supabase.instance.client
        .from('pricing_details')
        .select('id, jewelry_item_id, making_cost');

    final metals = await Supabase.instance.client
        .from('metals')
        .select('jewelry_item_id, type, weight');

    double totalMakingCost = 0.0;
    final weights = <String, double>{};

    for (final pd in pricingDetails) {
      if (pd['making_cost'] != null) {
        final itemId = pd['jewelry_item_id'];
        final itemMetals =
            (metals as List).where((m) => m['jewelry_item_id'] == itemId);
        double totalWeight = 0.0;
        for (final m in itemMetals) {
          if (m['weight'] != null) {
            final w = (m['weight'] as num).toDouble();
            totalWeight += w;
            final type = m['type'].toString().toLowerCase();
            weights[type] = (weights[type] ?? 0) + w;
          }
        }
        totalMakingCost += (pd['making_cost'] as num).toDouble() * totalWeight;
      }
    }

    String? largest;
    double maxWeight = 0.0;
    weights.forEach((k, v) {
      if (v > maxWeight) {
        maxWeight = v;
        largest = k;
      }
    });

    final today = DateTime.now();
    final tenDaysAgo = today.subtract(const Duration(days: 10));
    final metalsList = ['gold', 'silver', 'platinum', 'copper', 'zinc'];

    final history = <String, List<double>>{};
    final todayPrices = <String, double>{};

    for (final metal in metalsList) {
      final rows = await Supabase.instance.client
          .from('metals_cache')
          .select('price_in_inr, fetched_at')
          .eq('metal', metal)
          .gte('fetched_at', tenDaysAgo.toIso8601String().split('T')[0])
          .order('fetched_at', ascending: true);

      history[metal] = (rows as List)
          .map<double>((row) => (row['price_in_inr'] as num).toDouble())
          .toList();

      final todayRow = (rows as List).lastWhere(
        (row) => row['fetched_at']
            .toString()
            .startsWith(today.toIso8601String().split('T')[0]),
        orElse: () => <String, dynamic>{},
      );
      todayPrices[metal] = todayRow.isNotEmpty
          ? (todayRow['price_in_inr'] as num).toDouble()
          : 0.0;
    }

    setState(() {
      makingCost = totalMakingCost;
      metalHistory = history;
      metalWeights = weights;
      metalTodayPrices = todayPrices;
      _largestMetal = largest;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Metals'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => const Dashboard()),
            ),
            icon: const Icon(Icons.arrow_back),
            iconSize: 28,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: context.jevColors.accentText,
              backgroundColor: context.jevColors.surface,
              onRefresh: _fetchData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  ..._buildMetalCards(),
                  const SizedBox(height: 18),
                  _MakingCostHeader(total: makingCost),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildMetalCards() {
    final order = [
      if (_largestMetal != null) _largestMetal!,
      ...metalHistory.keys.where((k) => k != _largestMetal)
    ];

    return order.where((metal) {
      final key = metal.toLowerCase();
      final weight = metalWeights[key] ?? 0.0;
      return weight > 0;
    }).map((metal) {
      final key = metal.toLowerCase();
      final prices = metalHistory[key] ?? const [];
      final weight = metalWeights[key] ?? 0.0;
      final todayPrice = metalTodayPrices[key] ?? 0.0;
      final isLargest = key == _largestMetal;
      return _MetalCard(
        metal: key,
        prices: prices,
        weight: weight,
        todayPrice: todayPrice,
        isLargest: isLargest,
      );
    }).toList();
  }
}

// header for making cost
class _MakingCostHeader extends StatelessWidget {
  const _MakingCostHeader({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final text = context.jevText;
    return JevCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total Making Cost',
              style: text.bodyStrong.copyWith(color: colors.accentText)),
          const SizedBox(height: 6),
          Text('₹${total.toStringAsFixed(2)}', style: text.pageTitle),
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 8),
          Text('Includes all items',
              style: text.small.copyWith(color: colors.textMuted)),
        ],
      ),
    );
  }
}

//metal card
class _MetalCard extends StatelessWidget {
  const _MetalCard({
    required this.metal,
    required this.prices,
    required this.weight,
    required this.todayPrice,
    required this.isLargest,
  });

  final String metal;
  final List<double> prices;
  final double weight;
  final double todayPrice;
  final bool isLargest;

  String get name => metal[0].toUpperCase() + metal.substring(1);

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final text = context.jevText;
    final value = '₹${(todayPrice * weight).toStringAsFixed(2)}';
    final price = '₹${todayPrice.toStringAsFixed(2)}';

    final priceChange = prices.isNotEmpty ? todayPrice - prices.first : 0.0;
    final pctChange = prices.isNotEmpty && prices.first != 0
        ? (priceChange / prices.first) * 100
        : 0.0;
    final change =
        '${priceChange >= 0 ? '+' : ''}${pctChange.toStringAsFixed(2)}%';

    if (isLargest) {
      // Sits straight on the page, larger than the others
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(name,
                    style: text.heading.copyWith(color: colors.accentText)),
                const SizedBox(width: 12),
                JevChip(children: [
                  Text('${weight.toStringAsFixed(2)} g', style: text.title),
                ]),
              ],
            ),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: text.display),
            ),
            const SizedBox(height: 6),
            Text('$price  ($change)',
                style: text.small.copyWith(color: colors.textMuted)),
            const SizedBox(height: 16),
            SizedBox(height: 200, child: _PriceChart(prices, lineWidth: 4)),
          ],
        ),
      );
    }

    return JevCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(name,
                  style: text.subtitle.copyWith(color: colors.accentText)),
              const SizedBox(width: 8),
              Text('${weight.toStringAsFixed(2)} g', style: text.bodyStrong),
              const Spacer(),
              Text(change,
                  style: text.small.copyWith(color: colors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(child: Text(value, style: text.title)),
              const SizedBox(width: 10),
              Text(price,
                  style: text.small.copyWith(color: colors.accentText)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: _PriceChart(
              [for (final price in prices) price * weight],
              lineWidth: 3,
            ),
          ),
        ],
      ),
    );
  }
}

/// A gold line with a dot on the latest price.
class _PriceChart extends StatelessWidget {
  const _PriceChart(this.values, {required this.lineWidth});

  final List<double> values;
  final double lineWidth;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const Center(child: Text('No data'));

    final colors = context.jevColors;
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (int i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i])
            ],
            isCurved: true,
            color: colors.accent,
            barWidth: lineWidth,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  index == values.length - 1
                      ? FlDotCirclePainter(
                          radius: 4,
                          color: colors.background,
                          strokeWidth: 2,
                          strokeColor: colors.accent,
                        )
                      : FlDotCirclePainter(radius: 0),
            ),
          ),
        ],
      ),
    );
  }
}
