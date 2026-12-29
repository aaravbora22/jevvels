import 'package:flutter/material.dart';
import 'package:jevvels/src/holdings.dart';
import 'package:jevvels/src/metal_prices.dart';
import 'package:jevvels/ui/ui.dart';

class PortfolioCard extends StatelessWidget {
  const PortfolioCard({super.key});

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

    final groupedInt = '${groups.join(',')},$last3';
    final out = groupedInt + (decimals > 0 ? '.$fracPart' : '');
    return isNegative ? '-$out' : out;
  }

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
                : '₹${formatIndianNumber(value)}',
            text.display,
          ),
          const SizedBox(height: 20),
          Text('Bought.', style: text.body),
          fitted('₹${formatIndianNumber(holdings.bought)}', text.heading),
          const Spacer(),
          for (final MapEntry(key: metal, value: total) in totals.entries)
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
                          : ' ₹${formatIndianNumber(total.value)}',
                    ),
                    TextSpan(
                      text: ' (${formatIndianNumber(total.weight)}g)',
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
