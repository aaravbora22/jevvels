import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/metals/data/metal_values.dart';
import 'package:jevvels/features/metals/pages/metals_page.dart';
import 'package:jevvels/core/ui/ui.dart';

void main() {
  double value(String type, {int? karat, int? purity}) => metalValue(
      type: type, weight: 10, rate: 100, karat: karat, purity: purity);

  test('gold is valued by its karat, against a pure gold rate', () {
    expect(value('Gold', karat: 24), closeTo(1000, 0.01));
    expect(value('Gold', karat: 22), closeTo(917.62, 0.01));
    expect(value('Gold', karat: 20), closeTo(833.83, 0.01));
    expect(value('Gold', karat: 18), closeTo(750.75, 0.01));
    expect(value('Gold', karat: 16), closeTo(666.67, 0.01));
    expect(value('Gold', purity: 750), closeTo(750.75, 0.01));
    expect(value('Gold'), closeTo(917.62, 0.01));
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
    expect(totals['gold']!.value, closeTo(1668.37, 0.01));
    expect(totals['other'], (weight: 3.0, value: 0.0));
  });

  test('ranks metals by value or by grams', () {
    List<String> ranked(MetalOrder order, Map<String, double> rates) => [
          for (final m in rankMetals(
              totalsByMetal([
                {'type': 'Silver', 'weight': 30},
                {'type': 'Gold', 'weight': 3},
                {'type': 'Other', 'weight': 5},
              ], rates),
              order))
            m.key,
        ];
    const rates = {'gold': 140.0, 'silver': 2.0};
    expect(ranked(MetalOrder.value, rates), ['gold', 'silver', 'other']);
    expect(ranked(MetalOrder.grams, rates), ['silver', 'other', 'gold']);
    expect(ranked(MetalOrder.value, {}), ['silver', 'other', 'gold']);
  });

  for (final highlight in [true, false]) {
    testWidgets('card without a price says so (highlight: $highlight)',
        (tester) async {
      Future<void> show(List<double> prices, double value) =>
          tester.pumpWidget(MaterialApp(
            theme: jevTheme(Brightness.light),
            home: Scaffold(
              body: MetalCard(
                metal: 'silver',
                prices: [
                  for (final (i, price) in prices.indexed)
                    (at: DateTime(2026, 12, 28, 12, i), price: price),
                ],
                range: PriceRange.tenMinutes,
                total: (weight: 5, value: value),
                isHighlight: highlight,
              ),
            ),
          ));

      await show([], 0);
      expect(find.text('No price yet'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      await show([100, 110], 509.5);
      expect(find.text(r'$509.50'), findsOneWidget);
      expect(find.textContaining(r'$110.00/g'), findsOneWidget);
      expect(find.textContaining('+10.00% in 10 min'), findsOneWidget);
    });
  }

  test('grams are split by karat, most first', () {
    final metals = [
      {'type': 'Gold', 'weight': 2.0, 'karat': 18},
      {'type': 'gold', 'weight': 3.0, 'karat': 22},
      {'type': 'Gold', 'weight': 4.0, 'karat': 22},
      {'type': 'Gold', 'weight': 1.0},
      {'type': 'Silver', 'weight': 9.0, 'purity': 925},
    ];
    expect(weightsByFineness(metals, 'gold'), [
      (fineness: '22K', weight: 7.0),
      (fineness: '18K', weight: 2.0),
      (fineness: null, weight: 1.0),
    ]);
    expect(weightsByFineness(metals, 'silver'),
        [(fineness: '925', weight: 9.0)]);
  });
}
