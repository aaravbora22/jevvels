import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/config/server.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';

import '../../support/test_database.dart';

const _tables = [
  'categories',
  'shops',
  'bill_images',
  'item_images',
  'jewelry_items',
  'metals',
  'pricing_details',
];

/// Loses the connection after [dropAfter] changes.
class _FakeServer extends MyBackendConnector {
  final saved = <String, String>{}; // row id -> table
  int? dropAfter;
  _FakeServer(PowerSyncDatabase db) : super(db, Server.prototype);

  @override
  Future<void> sendChange(CrudEntry op) async {
    if (dropAfter == 0) throw const SocketException('connection lost');
    if (dropAfter != null) dropAfter = dropAfter! - 1;
    saved[op.id] = op.table;
  }
}

void main() {
  group('entries', _tests, skip: skipDatabaseTests);
}

void _tests() {
  late Directory root;
  late PowerSyncDatabase db;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('jevvels_entries_test');
    db = await openTestDatabase(root);
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<String> save({String shop = 'Rathod', String photo = '1'}) =>
      saveEntry(
        db,
        userId: 'aarav',
        category: 'Ring',
        shop: shop,
        totalWeight: 12,
        notes: 'gift',
        metals: [
          (type: 'Gold', weight: 10, karat: 22, purity: null),
          (type: 'Silver', weight: 2, karat: null, purity: 925),
        ],
        price: (total: 5000, makingCost: 100, metalRate: 0),
        billPhoto: (id: 'bill$photo', path: 'bills/bill$photo.jpg'),
        itemPhoto: (id: 'item$photo', path: 'items/item$photo.jpg'),
      );

  Future<Map<String, int>> counts() async => {
        for (final table in [..._tables, 'ps_crud'])
          table: (await db.get('SELECT count(*) AS n FROM $table'))['n'] as int,
      };

  Future<Map<String, AttachmentState>> photoQueue() async => {
        for (final row in await db.getAll('SELECT * FROM attachments_queue'))
          row['filename'] as String:
              AttachmentState.values[row['state'] as int],
      };

  /// Makes the next insert or delete on [table] fail, like a crash there.
  Future<void> failOn(String event, String table) => db.execute(
        'CREATE TRIGGER stop BEFORE $event ON ps_data__$table '
        "BEGIN SELECT RAISE(ABORT, 'stopped here'); END",
      );
  Future<void> stopFailing() => db.execute('DROP TRIGGER stop');

  test('saves every part, and uploads them as one group', () async {
    final id = await save();

    expect(await counts(), {
      for (final table in _tables) table: table == 'metals' ? 2 : 1,
      'ps_crud': 8,
    });
    final item = await db.get('SELECT * FROM jewelry_items');
    expect(item['id'], id);
    expect(item['bill_images_id'], 'bill1');
    expect(item['item_images_id'], 'item1');
    final gold = await db.get("SELECT * FROM metals WHERE type = 'Gold'");
    expect([gold['jewelry_item_id'], gold['weight'], gold['karat']],
        [id, 10.0, 22]);
    final price = await db.get('SELECT * FROM pricing_details');
    expect([price['jewelry_item_id'], price['total_price']], [id, 5000.0]);

    final group = (await db.getNextCrudTransaction())!.crud;
    expect(group, hasLength(8));
    // What an item points to must reach the server before it, the rest after
    final order = group.map((op) => op.table).toList();
    expect(order.indexOf('jewelry_items'), 4);
    expect(order.sublist(5), everyElement(isIn(['metals', 'pricing_details'])));
  });

  test('a failure at any step saves nothing at all', () async {
    final nothing = await counts();
    for (final table in _tables) {
      await failOn('INSERT', table);
      await expectLater(save(), throwsA(anything), reason: table);
      expect(await counts(), nothing, reason: table);
      expect(await photoQueue(), isEmpty, reason: table);
      await stopFailing();
    }
    await save(); // and trying again works
    expect((await counts())['jewelry_items'], 1);
  });

  test('a connection lost mid-upload sends the whole entry later', () async {
    final server = _FakeServer(db)..dropAfter = 5;
    await save();
    await expectLater(server.uploadData(db), throwsA(isA<SocketException>()));
    expect((await counts())['ps_crud'], 8, reason: 'nothing marked as sent');

    server.dropAfter = null;
    await server.uploadData(db);
    expect((await counts())['ps_crud'], 0);
    expect(server.saved, hasLength(8), reason: 'no duplicates');
  });

  test('a second entry reuses the shop and category', () async {
    await save();
    await save(photo: '2');
    final n = await counts();
    expect([n['jewelry_items'], n['shops'], n['categories']], [2, 1, 1]);
  });

  test('deleting removes every part, but not what others use', () async {
    final first = await save();
    await save(shop: 'Other shop', photo: '2');
    await deleteEntry(db, first);

    expect(await photoQueue(), {
      'bills/bill1.jpg': AttachmentState.queuedDelete,
      'items/item1.jpg': AttachmentState.queuedDelete,
      'bills/bill2.jpg': AttachmentState.queuedUpload,
      'items/item2.jpg': AttachmentState.queuedUpload,
    });
    final n = await counts()..remove('ps_crud');
    expect(n, {for (final t in _tables) t: t == 'metals' ? 2 : 1});
    expect((await db.get('SELECT name FROM shops'))['name'], 'Other shop');
  });

  test('a failure while deleting keeps the whole entry', () async {
    final id = await save();
    final before = await counts();
    final photosBefore = await photoQueue();
    for (final table in _tables) {
      await failOn('DELETE', table);
      await expectLater(deleteEntry(db, id),
          throwsA(anything),
          reason: table);
      expect(await counts(), before, reason: table);
      expect(await photoQueue(), photosBefore, reason: table);
      await stopFailing();
    }
  });

  test('details left empty are not saved as 0 or as a nameless shop', () async {
    Future<String> bare(EntryPrice price) => saveEntry(db,
        userId: 'aarav',
        category: 'Ring',
        shop: '',
        totalWeight: 1,
        notes: '',
        metals: [(type: 'Gold', weight: 1, karat: null, purity: null)],
        price: price);

    final id = await bare((total: null, makingCost: null, metalRate: null));
    var n = await counts();
    expect([n['jewelry_items'], n['shops'], n['pricing_details']], [1, 0, 0]);
    expect((await db.get('SELECT shop_id FROM jewelry_items'))['shop_id'], null);

    await bare((total: 0, makingCost: null, metalRate: null));
    final price = await db.get('SELECT * FROM pricing_details');
    expect([price['total_price'], price['making_cost']], [0.0, null]);

    await deleteEntry(db, id);
    n = await counts();
    expect(n['jewelry_items'], 1);
  });

  Future<bool> edit(String id,
          {String category = 'Ring',
          String shop = 'Rathod',
          List<EntryMetal> metals = const [
            (type: 'Gold', weight: 10, karat: 22, purity: null),
            (type: 'Silver', weight: 2, karat: null, purity: 925),
          ],
          EntryPrice price = (total: 5000, makingCost: 100, metalRate: 0),
          EntryPhoto? itemPhoto}) =>
      updateEntry(db, id,
          userId: 'aarav',
          category: category,
          shop: shop,
          totalWeight: 12,
          notes: 'gift',
          metals: metals,
          price: price,
          itemPhoto: itemPhoto);

  /// The changes still to be sent, as "DELETE metals".
  Future<List<String>> pending() async => [
        for (final op in (await db.getCrudBatch())?.crud ?? <CrudEntry>[])
          '${op.op.toJson()} ${op.table}',
      ];

  test('an edit changes the entry and swaps the photo', () async {
    final id = await save();
    final added =
        (await db.get('SELECT created_at FROM jewelry_items'))['created_at'];
    await db.execute('DELETE FROM ps_crud');

    expect(
        await edit(id,
            category: 'Bracelet',
            shop: '',
            metals: [(type: 'Gold', weight: 11.5, karat: 18, purity: null)],
            price: (total: 6000, makingCost: null, metalRate: null),
            itemPhoto: (id: 'new', path: 'items/new.jpg')),
        true);

    final entry = (await loadEntry(db, id))!;
    expect([entry.category, entry.shop, entry.notes], ['Bracelet', '', 'gift']);
    expect(entry.metals,
        [(type: 'Gold', weight: 11.5, karat: 18, purity: null)]);
    expect(entry.price, (total: 6000, makingCost: null, metalRate: null));
    expect([entry.billPath, entry.itemPath],
        ['bills/bill1.jpg', 'items/new.jpg']);
    expect(await photoQueue(), {
      'bills/bill1.jpg': AttachmentState.queuedUpload,
      'items/item1.jpg': AttachmentState.queuedDelete,
      'items/new.jpg': AttachmentState.queuedUpload,
    });
    final n = await counts();
    expect([n['shops'], n['categories'], n['item_images'], n['metals']],
        [0, 1, 1, 1]);
    expect((await db.get('SELECT created_at FROM jewelry_items'))['created_at'],
        added);

    // The server silently skips changes to a metal, and refuses to delete
    // what the item still points to
    final sent = await pending();
    expect(sent, isNot(contains('PATCH metals')));
    final item = sent.indexOf('PATCH jewelry_items');
    expect(sent.indexOf('PUT categories'), lessThan(item));
    expect(sent.indexOf('PUT item_images'), lessThan(item));
    for (final gone in ['categories', 'shops', 'item_images']) {
      expect(sent.indexOf('DELETE $gone'), greaterThan(item), reason: gone);
    }
  });

  test('an edit that changes no metals or photos leaves them alone', () async {
    final id = await save();
    await db.execute('DELETE FROM ps_crud');
    await edit(id, price: (total: 1, makingCost: 100, metalRate: 0));
    final sent = await pending();
    expect(sent, contains('PATCH pricing_details'));
    for (final table in ['metals', 'bill_images', 'item_images', 'shops']) {
      expect(sent.where((op) => op.endsWith(' $table')), isEmpty,
          reason: table);
    }
  });

  test('a price can be cleared and added again', () async {
    final id = await save();
    const none = (total: null, makingCost: null, metalRate: null);
    await edit(id, price: none);
    expect((await counts())['pricing_details'], 0);
    await edit(id);
    expect((await loadEntry(db, id))!.price.total, 5000);
  });

  test('a failure at any step of an edit changes nothing', () async {
    final id = await save();
    final before = await counts();
    final photosBefore = await photoQueue();
    final entryBefore = (await loadEntry(db, id))!;
    for (final (event, table) in [
      ('INSERT', 'categories'),
      ('INSERT', 'item_images'),
      ('UPDATE', 'jewelry_items'),
      ('DELETE', 'metals'),
      ('INSERT', 'metals'),
      ('UPDATE', 'pricing_details'),
      ('DELETE', 'item_images'),
      ('DELETE', 'shops'),
      ('DELETE', 'categories'),
    ]) {
      await failOn(event, table);
      await expectLater(
          edit(id,
              category: 'Bracelet',
              shop: 'New shop',
              metals: [(type: 'Gold', weight: 1, karat: 18, purity: null)],
              price: (total: 1, makingCost: null, metalRate: null),
              itemPhoto: (id: 'new', path: 'items/new.jpg')),
          throwsA(anything),
          reason: '$event $table');
      await stopFailing();
      expect(await counts(), before, reason: '$event $table');
      expect(await photoQueue(), photosBefore, reason: '$event $table');
      final now = (await loadEntry(db, id))!;
      expect([now.category, now.shop, now.price, now.itemPath, ...now.metals], [
        entryBefore.category,
        entryBefore.shop,
        entryBefore.price,
        entryBefore.itemPath,
        ...entryBefore.metals,
      ], reason: '$event $table');
    }
  });

  test('an entry deleted meanwhile is not brought back', () async {
    final id = await save();
    await deleteEntry(db, id);
    final before = await counts();
    expect(await edit(id, shop: 'New shop'), false);
    expect(await loadEntry(db, id), null);
    expect(await counts(), before);
  });
}
