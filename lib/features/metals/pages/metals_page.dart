import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:jevvels/features/metals/data/holdings.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:jevvels/features/metals/data/metal_values.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/core/ui/ui.dart';

/// How far back the graphs go.
enum PriceRange {
  tenMinutes('10 min', Duration(minutes: 10)),
  halfHour('30 min', Duration(minutes: 30)),
  hour('1 hour', Duration(hours: 1));

  const PriceRange(this.label, this.duration);

  final String label;
  final Duration duration;
}

class MetalsPage extends StatefulWidget {
  const MetalsPage({super.key});

  @override
  State<MetalsPage> createState() => _MetalsPageState();
}

class _MetalsPageState extends State<MetalsPage> {
  var _range = PriceRange.tenMinutes;
  var _order = MetalOrder.value;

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
    final metals = rankMetals(holdings.totals(prices), _order)
        .where((m) => m.value.weight > 0);
    return [
      if (metals.length > 1)
        JevSlidingSwitch(
          options: [
            for (final order in MetalOrder.values)
              (
                value: order,
                label: order.label,
                icon: switch (order) {
                  MetalOrder.value => Icons.paid_outlined,
                  MetalOrder.grams => Icons.scale_outlined,
                },
              ),
          ],
          selected: _order,
          onSelected: (order) => setState(() => _order = order),
        ),
      const SizedBox(height: 8),
      for (final (i, MapEntry(key: metal, value: total)) in metals.indexed)
        MetalCard(
          key: ValueKey(metal),
          metal: metal,
          prices: prices?.recent(metal, _range.duration) ?? const [],
          range: _range,
          total: total,
          fineness: weightsByFineness(holdings.metals, metal),
          isHighlight: i == 0,
          rangePicker: JevPills(
            options: {for (final r in PriceRange.values) r: r.label},
            selected: _range,
            onSelected: (range) => setState(() => _range = range),
          ),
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
          Text(formatUsd(total), style: text.pageTitle),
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
    required this.range,
    required this.total,
    this.fineness = const [],
    required this.isHighlight,
    this.rangePicker,
  });

  final String metal;
  /// From the last [range], oldest first.
  final List<PricePoint> prices;
  final PriceRange range;
  final MetalTotal total;

  /// The grams of each karat or purity.
  final List<({String? fineness, double weight})> fineness;
  final bool isHighlight;

  /// Shown under the highlight's chart. It sets the range of every chart.
  final Widget? rangePicker;

  bool get _showFineness =>
      metal == 'gold' && fineness.isNotEmpty ||
      fineness.any((f) => f.fineness != null);

  Widget _finenessBadges() => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (:fineness, :weight) in fineness)
            JevBadge('${fineness ?? (metal == 'gold' ? 'No karat' : 'No purity')}'
                '  ${weight.toStringAsFixed(2)} g'),
        ],
      );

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
      final latest = prices.last.price;
      final first = prices.first.price;
      final pct = (latest / first - 1) * 100;
      value = formatUsd(total.value);
      price = '${formatUsdPerGram(latest)}/g';
      change = '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2)}% in ${range.label}';
    }

    if (isHighlight) {
      // Sits straight on the page, larger than the others
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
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
            if (_showFineness) ...[
              const SizedBox(height: 10),
              _finenessBadges(),
            ],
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
            if (rangePicker != null) ...[
              const SizedBox(height: 12),
              rangePicker!,
            ],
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
          if (_showFineness) ...[
            const SizedBox(height: 8),
            _finenessBadges(),
          ],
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

/// A gold line with a ring on the latest price, and a dot on every other one
/// while there is room.
class _PriceChart extends StatelessWidget {
  const _PriceChart(this.points, {required this.lineWidth});

  final List<PricePoint> points;
  final double lineWidth;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const Center(child: Text('No data'));

    final colors = context.jevColors;
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final p in points)
                FlSpot(
                  p.at.difference(points.first.at).inMilliseconds / 1000,
                  p.price,
                )
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            color: colors.accent,
            barWidth: lineWidth,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  index == points.length - 1
                      ? FlDotCirclePainter(
                          radius: 4,
                          color: colors.background,
                          strokeWidth: 2,
                          strokeColor: colors.accent,
                        )
                      : FlDotCirclePainter(
                          radius: points.length <= 25 ? lineWidth * 0.8 : 0,
                          color: colors.accent,
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
