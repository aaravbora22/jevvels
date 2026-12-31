import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:jevvels/features/metals/data/holdings.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_database.dart';

Map<String, dynamic> _row(String metal, num price, String time) => {
      'metal': metal,
      'price_per_gram': price,
      'at': '2026-12-28T${time}Z',
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('metal prices', () {
    final rows = [
      _row('gold', 110, '12:00:30'),
      _row('silver', 5, '12:00:30'),
      _row('gold', 100, '12:00:00'),
    ];

    test('are remembered after a restart without internet', () async {
      await MetalPriceStore((_) async => rows).refresh();

      final offline = MetalPriceStore(
          (_) async => throw const SocketException('offline'));
      await offline.load();
      await offline.refresh();
      expect(offline.value!.latest, {'gold': 110.0, 'silver': 5.0});
      expect(offline.value!.history['gold']!.map((p) => p.price), [100, 110]);
      expect(offline.value!.updated, DateTime.utc(2026, 12, 28, 12, 0, 30).toLocal());
    });

    test('are kept while the server has no new ones', () async {
      var reply = rows;
      final store = MetalPriceStore((_) async => reply);
      await store.refresh();
      reply = [];
      await store.refresh();
      expect(store.value!.latest['gold'], 110);
      expect(store.failed, false);
    });

    test('never loaded: says it failed', () async {
      final store = MetalPriceStore(
          (_) async => throw const SocketException('offline'));
      var told = 0;
      store.addListener(() => told++);
      await store.load();
      await store.refresh();
      expect([store.value, store.failed, told], [null, true, 1]);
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
        [_row('gold', 100, '12:00:00'), _row('silver', 5, '12:00:00')]);
    final totals = holdings.totals(prices);
    expect(totals['gold']!.value, closeTo(917.62, 0.01));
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
