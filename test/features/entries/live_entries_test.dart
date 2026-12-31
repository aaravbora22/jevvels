import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:jevvels/features/entries/data/live_entries.dart';
import 'package:powersync/powersync.dart';

import '../../support/test_database.dart';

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

  Future<String> save([String photo = '']) => saveEntry(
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
        billPhoto: (id: 'b$photo', path: 'bills/b$photo.jpg'),
        itemPhoto: (id: 'i$photo', path: 'items/i$photo.jpg'),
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

    expect(bill['shop'], 'Rathod');
    expect(jsonDecode(bill['metals'] as String), [
      {'type': 'Gold', 'karat': 22, 'purity': null},
      {'type': 'Silver', 'karat': null, 'purity': 925},
    ]);

    await db.execute('UPDATE pricing_details SET total_price = 6000');
    await next(page, (l) => l.single['total_price'] == 6000.0);

    await deleteEntry(db, id);
    await next(page, (l) => l.isEmpty);
    await page.cancel();
  });

  test('newest entries come first, undated ones last', () async {
    // As written by the phone, and as sent back by the server
    final dates = {
      await save('1'): '2026-12-30T09:00:00.000Z',
      await save('2'): null,
      await save('3'): '2026-12-30 10:00:00.123456Z',
      await save('4'): '2026-12-29T23:00:00.000Z',
    };
    for (final MapEntry(key: id, value: date) in dates.entries) {
      await db.execute(
          'UPDATE jewelry_items SET created_at = ? WHERE id = ?', [date, id]);
    }
    final [morning, undated, latest, dayBefore] = dates.keys.toList();
    final expected = [latest, morning, dayBefore, undated];
    expect((await watchItems(db).first).items.map((i) => i['id']), expected);
    expect((await watchBills(db).first).map((b) => b['id']), expected);
  });

  test('a new entry gets the time it was made', () async {
    await save();
    final item = (await watchItems(db).first).items.single;
    final added = DateTime.parse(item['created_at'] as String);
    expect(added.isUtc, true);
    expect(DateTime.now().difference(added).inSeconds, lessThan(5));
  });
}
