import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:jevvels/features/entries/pages/bills_page.dart';
import 'package:jevvels/features/entries/pages/items_page.dart';

const _entry = {
  'id': '1',
  'category': 'A necklace with quite a long name',
  'shop': 'Rathod Jewellers and Sons',
  'created_at': '2026-12-30T09:00:00.000Z',
  'total_weight': 1234.5,
};

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: jevTheme(Brightness.dark),
      home: Scaffold(body: JevSwipeGroup(child: ListView(children: [child]))),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('an item shows each metal\'s karat, also on a small phone',
      (tester) async {
    await show(
        tester,
        const ItemCard(item: _entry, metals: [
          {'type': 'Platinum', 'weight': 1000.0, 'purity': 950},
          {'type': 'Gold', 'weight': 200.0, 'karat': 22},
          {'type': 'Gold', 'weight': 34.5},
        ]));
    for (final text in ['950', '22K', 'No karat', '1000.00 g']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a bill shows karats and amounts', (tester) async {
    await show(
        tester,
        const BillCard(bill: {
          ..._entry,
          'notes': 'gift',
          'metals': '[{"type":"Gold","karat":22,"purity":null},'
              '{"type":"Copper","karat":null,"purity":null}]',
          'total_price': 1234567.5,
          'making_cost': 5,
          'precious_metals_rate': null,
        }));
    for (final text in [
      'Gold 22K', 'Copper', '\$1,234,567.50', '\$5.00 / g', //
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Metal rate'), findsNothing);
  });

  testWidgets('swiping or the button shows Edit and Delete', (tester) async {
    final done = <String>[];
    await show(
        tester,
        JevSwipeActions(
          onEdit: () => done.add('edit'),
          onDelete: () => done.add('delete'),
          child: const JevCard(
              child: Row(children: [Text('Ring'), Spacer(), JevSwipeButton()])),
        ));
    expect(find.text('Edit').hitTestable(), findsNothing);

    await tester.drag(find.text('Ring'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit').hitTestable(), findsNothing); // closed again

    await tester.tap(find.byType(JevSwipeButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(done, ['edit', 'delete']);
  });
}
