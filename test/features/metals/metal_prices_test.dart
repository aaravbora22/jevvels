import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _noon = DateTime.utc(2026, 12, 28, 12);

/// A price from [seconds] after noon.
Map<String, dynamic> _row(String metal, num price, int seconds) => {
      'metal': metal,
      'price_per_gram': price,
      'at': _noon.add(Duration(seconds: seconds)).toIso8601String(),
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  List<double> chart(MetalPriceStore store, String metal) =>
      [for (final p in store.value!.history[metal]!) p.price];

  test('each update adds a point, and only asks for newer prices', () async {
    final asked = <DateTime?>[];
    var reply = [_row('gold', 101, 30), _row('gold', 100, 0)];
    final store = MetalPriceStore((after) async {
      asked.add(after?.toUtc());
      return reply;
    });
    await store.refresh();
    expect(chart(store, 'gold'), [100, 101]);

    reply = [_row('gold', 102, 60)];
    await store.refresh();
    expect(chart(store, 'gold'), [100, 101, 102]);
    expect(asked, [null, _noon.add(const Duration(seconds: 30))]);
  });

  test('keeps an hour, and shows the part that is asked for', () async {
    var reply = [
      for (var i = 0; i <= 150; i++) _row('gold', 100 + i, i * 30),
      _row('silver', 5, 0), // failing since noon
    ];
    final store = MetalPriceStore((_) async => reply);
    await store.refresh();
    expect(chart(store, 'gold'), [for (var i = 30; i <= 150; i++) 100 + i]);
    expect(chart(store, 'silver'), [5]); // still worth something

    List<double> recent(String metal, int minutes) => [
          for (final p in store.value!.recent(metal, Duration(minutes: minutes)))
            p.price,
        ];
    expect(recent('gold', 10), [for (var i = 130; i <= 150; i++) 100 + i]);
    expect(recent('gold', 30), [for (var i = 90; i <= 150; i++) 100 + i]);
    expect(recent('gold', 60), chart(store, 'gold'));
    expect(recent('silver', 10), [5]);
    expect(recent('zinc', 10), isEmpty);

    reply = [_row('gold', 200, 150 * 30 + 7200)]; // opened again much later
    await store.refresh();
    expect(chart(store, 'gold'), [200]);
  });

  test('rupee prices from older versions are not shown as dollars', () async {
    SharedPreferences.setMockInitialValues({
      'metal_prices': '{"history":{"gold":[10655.29]},"date":"2026-12-28"}',
    });
    final store = MetalPriceStore((_) async => []);
    await store.load();
    expect(store.value, isNull);
  });

  test('dollar amounts', () {
    expect(formatUsd(1234567.5), r'$1,234,567.50');
    expect(formatUsd(-999), r'-$999.00');
    expect(formatUsdPerGram(114.257), r'$114.26');
    expect(formatUsdPerGram(0.01194), r'$0.0119');
  });
}
