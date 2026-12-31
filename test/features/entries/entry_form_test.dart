import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/pages/new_entry_page.dart';
import 'package:jevvels/features/entries/widgets/validators.dart';
import 'package:jevvels/core/ui/ui.dart';

void main() {
  test('weights must be numbers above zero', () {
    for (final (text, value) in [('12.5', 12.5), ('12,5', 12.5), (' 3 ', 3)]) {
      expect(validateWeight(text), isNull, reason: text);
      expect(parseWeight(text), value);
    }
    for (final bad in [null, '', ' ', 'abc', '1.2.3', '1,2,3', '.', '0', '-2',
        'Infinity', '9' * 400]) {
      expect(validateWeight(bad), isNotNull, reason: '$bad');
    }
  });

  test('prices may be empty, but not nonsense', () {
    for (final (text, value) in [
      (null, null),
      ('', null),
      ('  ', null),
      ('0', 0),
      ('4500', 4500),
      ('4500.50', 4500.5),
      ('4500,5', 4500.5),
      ('45,000', 45000),
      ('1,50,000', 150000),
      ('1,50,000.75', 150000.75),
      ('150,000', 150000),
      ('1,234,567', 1234567),
    ]) {
      expect(validateOptionalAmount(text), isNull, reason: '$text');
      expect(parseAmount(text), value, reason: '$text');
    }
    for (final bad in ['abc', '1.2.3', '1,2,3', '-5', '.', ',', 'NaN']) {
      expect(validateOptionalAmount(bad), isNotNull, reason: bad);
    }
  });

  testWidgets('only what is needed is required', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: JewelryFormPage()));
    final form = tester.state<FormState>(find.byType(Form));
    form.validate();
    await tester.pump();
    expect(find.text('Choose a metal'), findsOneWidget);
    expect(find.text('Required'), findsNWidgets(2)); // both weights
    expect(find.textContaining('Optional'), findsNWidgets(5));
  });

  testWidgets('"Other" needs a name, and letters are ignored in prices',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: JewelryFormPage()));
    Finder field(String label) => find.descendant(
        of: find.ancestor(
            of: find.textContaining(label),
            matching: find.byType(JevTextField)),
        matching: find.byType(TextFormField));

    await tester.tap(find.text('Necklace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();
    await tester.enterText(field('Custom Category'), '  ');
    await tester.enterText(field('Total Price'), '\u20B945,000 only');
    tester.state<FormState>(find.byType(Form)).validate();
    await tester.pump();

    expect(find.text('Required'), findsNWidgets(3));
    expect(find.text('45,000'), findsOneWidget);
  });

  testWidgets('saving without a metal scrolls back and marks it',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: JewelryFormPage()));
    final save = find.text('Save Item');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Choose a metal'), findsOneWidget);
    expect(find.text('Choose a metal').hitTestable(), findsOneWidget);
    expect(find.textContaining('Not saved yet'), findsOneWidget);
  });

  testWidgets('removing a metal keeps the other one\'s weight', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: JewelryFormPage()));
    final remove = find.byIcon(Icons.remove_circle_outline);
    expect(remove, findsNothing); // the only metal can't be removed

    await tester.ensureVisible(find.text('Add Metal'));
    await tester.tap(find.text('Add Metal'));
    await tester.pumpAndSettle();
    Finder weight(int i) => find.descendant(
        of: find
            .ancestor(
                of: find.text('Weight (g)').at(i),
                matching: find.byType(Column))
            .first,
        matching: find.byType(TextFormField));
    await tester.enterText(weight(0), '1');
    await tester.enterText(weight(1), '2');
    await tester.ensureVisible(remove.first);
    await tester.tap(remove.first);
    await tester.pumpAndSettle();

    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('editing starts with what was saved, also unusual values',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: JewelryFormPage(entry: (
        id: '1',
        category: 'Anklet',
        shop: 'Rathod',
        totalWeight: 12,
        notes: 'gift',
        metals: [
          (type: 'Gold', weight: 10.5, karat: 14, purity: null),
          (type: 'Palladium', weight: 1.5, karat: null, purity: 500),
        ],
        price: (total: 5000, makingCost: null, metalRate: 80.25),
        billPath: null,
        itemPath: null,
      )),
    ));
    for (final text in [
      'Edit Entry', 'Save Changes', 'Other', 'Anklet', 'Rathod', 'gift', //
      '12', '10.5', '14', 'Palladium', '1.5', '500', '5000', '80.25',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(tester.state<FormState>(find.byType(Form)).validate(), true);
  });
}
