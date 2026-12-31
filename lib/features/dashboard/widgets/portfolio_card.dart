import 'package:flutter/material.dart';
import 'package:jevvels/features/metals/data/holdings.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:jevvels/features/metals/data/metal_values.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/core/ui/ui.dart';

class PortfolioCard extends StatelessWidget {
  const PortfolioCard({super.key});

  @override
  Widget build(BuildContext context) => HoldingsBuilder(builder: _card);

  Widget _card(BuildContext context, Holdings holdings, MetalPrices? prices) {
    final totals = holdings.totals(prices);
    final weight = totals.values.fold(0.0, (sum, t) => sum + t.weight);
    final value = totals.values.fold(0.0, (sum, t) => sum + t.value);

    final colors = context.jevColors;
    final text = JevText(colors.onAccent);
    Widget fitted(String value, TextStyle style) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: style),
        );

    return JevGoldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Right Now.', style: text.heading),
          fitted(
            prices == null && totals.isNotEmpty
                ? 'No prices yet'
                : formatUsd(value),
            text.display,
          ),
          const SizedBox(height: 20),
          Text('Bought.', style: text.body),
          fitted(formatUsd(holdings.bought), text.heading),
          const Spacer(),
          for (final MapEntry(key: metal, value: total)
              in rankMetals(totals, MetalOrder.value))
            Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(TextSpan(
                  style: text.small,
                  children: [
                    TextSpan(
                        text: metal[0].toUpperCase() + metal.substring(1),
                        style: text.bodyStrong),
                    TextSpan(
                      text: ' ${(weight > 0 ? total.weight / weight * 100 : 0).toStringAsFixed(1)}%',
                      style: TextStyle(color: colors.onAccentStrong),
                    ),
                    TextSpan(
                      text: prices?.latest[metal] == null
                          ? ' --'
                          : ' ${formatUsd(total.value)}',
                    ),
                    TextSpan(
                      text: ' (${formatNumber(total.weight)}g)',
                    ),
                  ],
                )),
              ),
            ),
        ],
      ),
    );
  }
}
