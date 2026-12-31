import 'package:flutter/material.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/core/ui/ui.dart';

class GoldPriceCard extends StatefulWidget {
  const GoldPriceCard({super.key});

  @override
  State<GoldPriceCard> createState() => _GoldPriceCardState();
}

class _GoldPriceCardState extends State<GoldPriceCard> {
  @override
  void initState() {
    super.initState();
    MetalPriceStore.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MetalPriceStore.instance,
        builder: (context, _) => _card(context),
      );

  Widget _card(BuildContext context) {
    final prices = MetalPriceStore.instance.value;
    if (prices == null) {
      return MetalPriceStore.instance.failed
          ? const JevEmptyState('Connect to the internet to get metal prices')
          : const Center(child: CircularProgressIndicator());
    }
    final latest = prices.latest;
    final onGold = context.jevColors.onAccent;
    return JevGoldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Metal Prices (Per Gram)',
              style: context.jevText.heading.copyWith(color: onGold),
            ),
          ),
          const SizedBox(height: 10),
          _buildMetalRow('Gold', latest['gold']),
          _buildMetalRow('Silver', latest['silver']),
          _buildMetalRow('Platinum', latest['platinum']),
          _buildMetalRow('Copper', latest['copper']),
          const Spacer(),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(
              'Updated • ${_time(prices.updated)}',
              style: context.jevText.body.copyWith(color: onGold),
            ),
          ),
        ],
      ),
    );
  }

  /// Like "14:05:30", with the date in front unless it is today.
  static String _time(DateTime t) {
    final [date, time] = t.toIso8601String().split('T');
    final today = DateTime.now().toIso8601String().startsWith(date);
    return today ? time.substring(0, 8) : '$date ${time.substring(0, 5)}';
  }

  Widget _buildMetalRow(String label, double? value) {
    final colors = context.jevColors;
    final style = context.jevText.subtitle;
    return Row(
      children: [
        Text('$label: ', style: style.copyWith(color: colors.onAccentStrong)),
        Text(
          value != null ? formatUsdPerGram(value) : '--',
          style: style.copyWith(color: colors.onAccent),
        ),
      ],
    );
  }
}
