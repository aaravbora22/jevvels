import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/pages/new_entry_page.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final brightness in Brightness.values) {
    test('${brightness.name} text is readable', () {
      final c = JevColors.of(brightness);
      for (final back in [c.background, c.surface, c.chip]) {
        for (final ink in [c.text, c.textMuted, c.accentText, c.danger]) {
          expect(_contrast(ink, back), greaterThanOrEqualTo(4.5),
              reason: '$ink on $back');
        }
      }
      expect(_contrast(Colors.white, c.dangerFill), greaterThanOrEqualTo(4.5));
    });

    testWidgets('the form fits a small phone in ${brightness.name} mode',
        (tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          theme: jevTheme(brightness), home: const JewelryFormPage()));
      final page = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(page.backgroundColor, isNull); // comes from the theme
      expect(tester.takeException(), isNull);
    });
  }

  test('no text style falls back to the thin weight of the font', () {
    final t = const JevText(Colors.black);
    for (final style in [
      t.display, t.pageTitle, t.heading, t.title, t.subtitle, //
      t.bodyStrong, t.body, t.small, t.caption,
    ]) {
      final weight =
          style.fontVariations!.singleWhere((v) => v.axis == 'wght').value;
      expect(weight, greaterThanOrEqualTo(500));
    }
  });

  testWidgets('the mode picker switches and remembers the choice',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final mode = JevThemeMode.instance;
    await mode.load();
    expect(mode.value, ThemeMode.system);

    await tester.pumpWidget(ValueListenableBuilder(
      valueListenable: mode,
      builder: (_, value, __) => MaterialApp(
        theme: jevTheme(Brightness.light),
        darkTheme: jevTheme(Brightness.dark),
        themeMode: value,
        home: const Scaffold(body: JevThemeModePicker()),
      ),
    ));
    Brightness shown() =>
        Theme.of(tester.element(find.byType(JevThemeModePicker))).brightness;
    expect(shown(), Brightness.light); // the test phone's system setting

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);

    mode.value = ThemeMode.light;
    await mode.load(); // as after a restart
    expect(mode.value, ThemeMode.dark);
  });

  testWidgets('the sliding switch and pills choose, also on a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var order = 1, range = 1;
    await tester.pumpWidget(MaterialApp(
      theme: jevTheme(Brightness.dark),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => Column(children: [
            JevSlidingSwitch(
              options: const [
                (value: 1, label: 'Most value', icon: Icons.paid_outlined),
                (value: 2, label: 'Most grams', icon: Icons.scale_outlined),
              ],
              selected: order,
              onSelected: (v) => setState(() => order = v),
            ),
            JevPills(
              options: const {1: '10 min', 2: '30 min', 3: '1 hour'},
              selected: range,
              onSelected: (v) => setState(() => range = v),
            ),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('Most grams'));
    await tester.tap(find.text('1 hour'));
    await tester.pumpAndSettle();
    expect([order, range], [2, 3]);
    expect(tester.takeException(), isNull);
  });
}
