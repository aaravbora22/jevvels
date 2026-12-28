import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/new_entry/new_entry.dart';
import 'package:jevvels/new_entry/utils/validators.dart';

void main() {
  test('weights must be numbers above zero', () {
    expect(validateWeight('12.5'), isNull);
    for (final bad in [null, '', ' ', 'abc', '1,5', '0', '-2', 'Infinity']) {
      expect(validateWeight(bad), isNotNull, reason: '$bad');
    }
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
}
