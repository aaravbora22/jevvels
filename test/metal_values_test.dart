import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/src/metal_values.dart';
import 'package:jevvels/src/pages/metals_page.dart';
import 'package:jevvels/ui/ui.dart';

void main() {
  double value(String type, {int? karat, int? purity}) => metalValue(
      type: type, weight: 10, rate: 100, karat: karat, purity: purity);

  test('gold is valued by its karat, against a 22K rate', () {
    expect(value('Gold', karat: 22), closeTo(1000, 0.01));
    expect(value('Gold', karat: 24), closeTo(1089.78, 0.01));
    expect(value('Gold', karat: 20), closeTo(908.69, 0.01));
    expect(value('Gold', karat: 18), closeTo(818.15, 0.01));
    expect(value('Gold', karat: 16), closeTo(726.52, 0.01));
    expect(value('Gold', purity: 750), closeTo(818.15, 0.01));
    expect(value('Gold'), closeTo(1000, 0.01));
  });

  test('other metals are valued by their purity', () {
    expect(value('Silver', purity: 999), closeTo(1000, 0.01));
    expect(value('Silver', purity: 925), closeTo(925.93, 0.01));
    expect(value('Platinum', purity: 950), closeTo(950.95, 0.01));
    expect(value('Silver'), closeTo(1000, 0.01));
    expect(value('Silver', karat: 18), closeTo(1000, 0.01));
  });

  test('adds up each metal, also without a rate', () {
    final totals = totalsByMetal([
      {'type': 'Gold', 'weight': 10, 'karat': 22, 'purity': null},
      {'type': 'gold', 'weight': 10, 'karat': 18, 'purity': null},
      {'type': 'Other', 'weight': 3, 'karat': null, 'purity': null},
    ], {'gold': 100});
    expect(totals['gold']!.weight, 20);
    expect(totals['gold']!.value, closeTo(1818.15, 0.01));
    expect(totals['other'], (weight: 3.0, value: 0.0));
  });

  for (final largest in [true, false]) {
    testWidgets('card without a price says so (largest: $largest)',
        (tester) async {
      Future<void> show(List<double> prices, double value) =>
          tester.pumpWidget(MaterialApp(
            theme: jevTheme(Brightness.light),
            home: Scaffold(
              body: MetalCard(
                metal: 'silver',
                prices: prices,
                total: (weight: 5, value: value),
                isLargest: largest,
              ),
            ),
          ));

      await show([], 0);
      expect(find.text('No price yet'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);

      await show([100, 110], 509.5);
      expect(find.text('₹509.50'), findsOneWidget);
      expect(find.textContaining('₹110.00/g'), findsOneWidget);
      expect(find.textContaining('+10.00%'), findsOneWidget);
    });
  }
}
