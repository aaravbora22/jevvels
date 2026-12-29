import 'package:flutter/material.dart';
import 'package:jevvels/src/metal_prices.dart';
import 'package:jevvels/ui/ui.dart';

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
          _buildMetalRow('Zinc', latest['zinc']),
          const Spacer(),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(
              'Updated • ${prices.date}',
              style: context.jevText.body.copyWith(color: onGold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetalRow(String label, double? value) {
    final colors = context.jevColors;
    final style = context.jevText.subtitle;
    return Row(
      children: [
        Text('$label: ', style: style.copyWith(color: colors.onAccentStrong)),
        Text(
          value != null ? value.toStringAsFixed(2) : '--',
          style: style.copyWith(color: colors.onAccent),
        ),
      ],
    );
  }
}
