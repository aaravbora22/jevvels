import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:jevvels/src/holdings.dart';
import 'package:jevvels/src/metal_prices.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_database.dart';

Map<String, dynamic> _row(String metal, num price, String day) =>
    {'metal': metal, 'price_in_inr': price, 'fetched_at': day};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('prices', () {
    final rows = [
      _row('gold', 110, '2026-12-28'),
      _row('silver', 5, '2026-12-28'),
      _row('gold', 100, '2026-12-27'),
    ];

    test('are remembered after a restart without internet', () async {
      await MetalPriceStore(() async => rows).refresh();

      final offline =
          MetalPriceStore(() async => throw const SocketException('offline'));
      await offline.load();
      await offline.refresh();
      expect(offline.value!.latest, {'gold': 110.0, 'silver': 5.0});
      expect(offline.value!.history['gold'], [100.0, 110.0]);
      expect(offline.value!.date, '2026-12-28');
    });

    test('are kept while the nightly update leaves none', () async {
      var reply = rows;
      final store = MetalPriceStore(() async => reply);
      await store.refresh();
      reply = [];
      await store.refresh();
      expect(store.value!.latest['gold'], 110);
    });

    test('never loaded: says it failed', () async {
      final store =
          MetalPriceStore(() async => throw const SocketException('offline'));
      var told = 0;
      store.addListener(() => told++);
      await store.load();
      await store.refresh();
      expect([store.value, store.failed, told], [null, true, 1]);
    });

    test('only the last 10 days are kept', () {
      final prices = MetalPrices.fromRows([
        for (var i = 30; i > 0; i--) _row('gold', i, '2026-12-$i'),
      ])!;
      expect(prices.history['gold'], [for (var i = 21; i <= 30; i++) i]);
    });
  });

  test('entries on this phone add up, and update by themselves', () async {
    final root = await Directory.systemTemp.createTemp('jevvels_offline_test');
    final db = await openTestDatabase(root);
    Future<String> save() => saveEntry(db,
        userId: 'aarav',
        category: 'Ring',
        shop: 'Shop',
        totalWeight: 12,
        notes: '',
        metals: [
          (type: 'Gold', weight: 10, karat: 22, purity: null),
          (type: 'Silver', weight: 2, karat: null, purity: 999),
        ],
        price: (total: 5000, makingCost: 100, metalRate: 0));

    final updates = StreamIterator(Holdings.watch(db));
    await updates.moveNext();
    expect(updates.current.metals, isEmpty);

    final id = await save();
    await updates.moveNext();
    final holdings = updates.current;
    expect([holdings.bought, holdings.makingCost], [5000, 1200]);
    final prices = MetalPrices.fromRows(
        [_row('gold', 100, '2026-12-28'), _row('silver', 5, '2026-12-28')]);
    final totals = holdings.totals(prices);
    expect(totals['gold']!.value, closeTo(1000, 0.01));
    expect(totals['silver']!.value, closeTo(10, 0.01));
    expect(holdings.totals(null)['gold']!.weight, 10);

    // A metal whose item is gone doesn't count
    await db.execute('DELETE FROM jewelry_items WHERE id = ?', [id]);
    await updates.moveNext();
    expect(updates.current.metals, isEmpty);
    expect(updates.current.bought, 0);

    await updates.cancel();
    await db.close();
    await root.delete(recursive: true);
  }, skip: skipDatabaseTests);
}
