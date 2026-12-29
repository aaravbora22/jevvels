import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:jevvels/src/live_entries.dart';
import 'package:powersync/powersync.dart';

import 'support/test_database.dart';

void main() {
  group('lists', _tests, skip: skipDatabaseTests);
}

void _tests() {
  late Directory root;
  late PowerSyncDatabase db;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('jevvels_live_test');
    db = await openTestDatabase(root);
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<String> save() => saveEntry(
        db,
        userId: 'aarav',
        category: 'Ring',
        shop: 'Rathod',
        totalWeight: 12,
        notes: 'gift',
        metals: [
          (type: 'Gold', weight: 10, karat: 22, purity: null),
          (type: 'Silver', weight: 2, karat: null, purity: 925),
        ],
        price: (total: 5000, makingCost: null, metalRate: null),
        billPhoto: (id: 'b', path: 'bills/b.jpg'),
        itemPhoto: (id: 'i', path: 'items/i.jpg'),
      );

  /// Reads until [done], like a page that stays open.
  Future<T> next<T>(StreamIterator<T> list, bool Function(T) done) async {
    while (await list.moveNext().timeout(const Duration(seconds: 5))) {
      if (done(list.current)) return list.current;
    }
    fail('the list ended');
  }

  test('an open Items page follows every change', () async {
    final page = StreamIterator(watchItems(db));
    await next(page, (l) => l.items.isEmpty);

    final id = await save();
    final list = await next(page, (l) => l.items.isNotEmpty);
    final item = list.items.single;
    expect([item['category'], item['shop'], item['item_image_path']],
        ['Ring', 'Rathod', 'items/i.jpg']);
    expect(list.metalsByItem[id], hasLength(2));

    // Each table can arrive or change on its own while syncing
    await db.execute("UPDATE shops SET name = 'New name'");
    await next(page, (l) => l.items.single['shop'] == 'New name');
    await db.execute("UPDATE item_images SET path = 'items/new.jpg'");
    await next(
        page, (l) => l.items.single['item_image_path'] == 'items/new.jpg');
    await db.execute("DELETE FROM metals WHERE type = 'Silver'");
    await next(page, (l) => l.metalsByItem[id]!.length == 1);

    await deleteEntry(db, id);
    await next(page, (l) => l.items.isEmpty);
    await page.cancel();
  });

  test('an open Bills page follows every change', () async {
    final page = StreamIterator(watchBills(db));
    await next(page, (l) => l.isEmpty);

    final id = await save();
    final bill = (await next(page, (l) => l.isNotEmpty)).single;
    expect(
      [bill['category'], bill['notes'], bill['bill_image_path']],
      ['Ring', 'gift', 'bills/b.jpg'],
    );
    expect([bill['total_price'], bill['making_cost']], [5000.0, null]);

    await db.execute('UPDATE pricing_details SET total_price = 6000');
    await next(page, (l) => l.single['total_price'] == 6000.0);

    await deleteEntry(db, id);
    await next(page, (l) => l.isEmpty);
    await page.cancel();
  });
}
