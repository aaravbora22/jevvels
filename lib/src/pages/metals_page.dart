import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:jevvels/src/holdings.dart';
import 'package:jevvels/src/metal_prices.dart';
import 'package:jevvels/src/metal_values.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:jevvels/ui/ui.dart';

class MetalsPage extends StatelessWidget {
  const MetalsPage({super.key});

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
      body: HoldingsBuilder(
        builder: (context, holdings, prices) => RefreshIndicator(
          color: context.jevColors.accentText,
          backgroundColor: context.jevColors.surface,
          onRefresh: MetalPriceStore.instance.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              ..._buildMetalCards(holdings, prices),
              const SizedBox(height: 18),
              _MakingCostHeader(total: holdings.makingCost),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMetalCards(Holdings holdings, MetalPrices? prices) {
    final metals = holdings
        .totals(prices)
        .entries
        .where((m) => m.value.weight > 0)
        .toList()
      ..sort((a, b) => b.value.weight.compareTo(a.value.weight));
    return [
      for (final (i, MapEntry(key: metal, value: total)) in metals.indexed)
        MetalCard(
          metal: metal,
          prices: prices?.history[metal] ?? const [],
          total: total,
          isLargest: i == 0,
        ),
    ];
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
class MetalCard extends StatelessWidget {
  const MetalCard({
    super.key,
    required this.metal,
    required this.prices,
    required this.total,
    required this.isLargest,
  });

  final String metal;
  final List<double> prices;
  final MetalTotal total;
  final bool isLargest;

  String get name => metal[0].toUpperCase() + metal.substring(1);

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final text = context.jevText;
    final weight = '${total.weight.toStringAsFixed(2)} g';
    final String value, price, change;
    if (prices.isEmpty) {
      (value, price, change) = ('No price yet', '', '');
    } else {
      final latest = prices.last;
      final pct =
          prices.first == 0 ? 0.0 : (latest / prices.first - 1) * 100;
      value = '₹${total.value.toStringAsFixed(2)}';
      price = '₹${latest.toStringAsFixed(2)}/g';
      change = '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2)}%';
    }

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
                  Text(weight, style: text.title),
                ]),
              ],
            ),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: text.display),
            ),
            const SizedBox(height: 6),
            if (prices.isNotEmpty)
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
              Text(weight, style: text.bodyStrong),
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
            child: _PriceChart(prices, lineWidth: 3),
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
