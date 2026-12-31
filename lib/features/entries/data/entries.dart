import 'package:flutter/foundation.dart' show listEquals;
import 'package:powersync/powersync.dart';
import 'package:powersync/sqlite_async.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';
import 'package:uuid/uuid.dart';

/// A photo kept on this phone. [path] is its place in the bucket.
typedef EntryPhoto = ({String id, String path});

typedef EntryMetal = ({String type, double weight, int? karat, int? purity});

/// Null means not filled in, which is not the same as 0.
typedef EntryPrice = ({double? total, double? makingCost, double? metalRate});

const EntryPrice _noPrice = (total: null, makingCost: null, metalRate: null);

/// An entry as saved, for editing. The paths are its photos in the bucket.
typedef SavedEntry = ({
  String id,
  String category,
  String shop,
  double? totalWeight,
  String notes,
  List<EntryMetal> metals,
  EntryPrice price,
  String? billPath,
  String? itemPath,
});

/// Saves a whole entry, or nothing if any part fails or the app closes.
/// It also uploads as one group, retried until all of it is done. Its photos
/// are queued for upload at the same time.
Future<String> saveEntry(
  PowerSyncDatabase db, {
  required String userId,
  required String category,
  required String shop,
  required double totalWeight,
  required String notes,
  required List<EntryMetal> metals,
  required EntryPrice price,
  EntryPhoto? billPhoto,
  EntryPhoto? itemPhoto,
}) {
  return db.writeTransaction((tx) async {
    // The server needs these before the item that points to them
    final categoryId = await _findOrAdd(tx, 'categories', category);
    final shopId = shop.isEmpty ? null : await _findOrAdd(tx, 'shops', shop);
    await _addPhoto(tx, 'bill_images', billPhoto);
    await _addPhoto(tx, 'item_images', itemPhoto);

    final itemId = const Uuid().v4();
    await tx.execute(
      'INSERT INTO jewelry_items (id, user_id, category_id, shop_id, '
      'total_weight, bill_images_id, item_images_id, notes, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        itemId,
        userId,
        categoryId,
        shopId,
        totalWeight,
        billPhoto?.id,
        itemPhoto?.id,
        notes,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
    await _addMetals(tx, itemId, userId, metals);
    if (price != _noPrice) await _addPrice(tx, itemId, price);
    return itemId;
  });
}

/// The entry as it is now, or null when it no longer exists.
Future<SavedEntry?> loadEntry(SqliteReadContext db, String itemId) async {
  final item = await db.getOptional(
    'SELECT ji.total_weight, ji.notes, c.name AS category, s.name AS shop, '
    'b.path AS bill_path, i.path AS item_path, '
    'p.total_price, p.making_cost, p.precious_metals_rate '
    'FROM jewelry_items ji '
    'LEFT JOIN categories c ON c.id = ji.category_id '
    'LEFT JOIN shops s ON s.id = ji.shop_id '
    'LEFT JOIN bill_images b ON b.id = ji.bill_images_id '
    'LEFT JOIN item_images i ON i.id = ji.item_images_id '
    'LEFT JOIN pricing_details p ON p.jewelry_item_id = ji.id '
    'WHERE ji.id = ?',
    [itemId],
  );
  if (item == null) return null;

  double? number(String column) => (item[column] as num?)?.toDouble();
  return (
    id: itemId,
    category: item['category'] as String? ?? '',
    shop: item['shop'] as String? ?? '',
    totalWeight: number('total_weight'),
    notes: item['notes'] as String? ?? '',
    metals: await _metalsOf(db, itemId),
    price: (
      total: number('total_price'),
      makingCost: number('making_cost'),
      metalRate: number('precious_metals_rate'),
    ),
    billPath: item['bill_path'] as String?,
    itemPath: item['item_path'] as String?,
  );
}

/// Changes a whole entry, or nothing if any part fails or the app closes. A
/// photo left out stays as it is; a new one replaces the old one, which is
/// then deleted online too. False when the entry no longer exists.
Future<bool> updateEntry(
  PowerSyncDatabase db,
  String itemId, {
  required String userId,
  required String category,
  required String shop,
  required double totalWeight,
  required String notes,
  required List<EntryMetal> metals,
  required EntryPrice price,
  EntryPhoto? billPhoto,
  EntryPhoto? itemPhoto,
}) {
  return db.writeTransaction((tx) async {
    final before = await _itemRow(tx, itemId);
    if (before == null) return false;

    final categoryId = await _findOrAdd(tx, 'categories', category);
    final shopId = shop.isEmpty ? null : await _findOrAdd(tx, 'shops', shop);
    await _addPhoto(tx, 'bill_images', billPhoto);
    await _addPhoto(tx, 'item_images', itemPhoto);

    await tx.execute(
      'UPDATE jewelry_items SET category_id = ?, shop_id = ?, '
      'total_weight = ?, notes = ?, bill_images_id = ?, item_images_id = ? '
      'WHERE id = ?',
      [
        categoryId,
        shopId,
        totalWeight,
        notes,
        billPhoto?.id ?? before['bill_images_id'],
        itemPhoto?.id ?? before['item_images_id'],
        itemId,
      ],
    );

    // Replaced, not updated: the server has no rule that allows changing a
    // metal, and would skip it without an error
    if (!listEquals(await _metalsOf(tx, itemId), metals)) {
      await tx
          .execute('DELETE FROM metals WHERE jewelry_item_id = ?', [itemId]);
      await _addMetals(tx, itemId, userId, metals);
    }

    final oldPrice = await tx.getOptional(
        'SELECT id FROM pricing_details WHERE jewelry_item_id = ?', [itemId]);
    if (price == _noPrice) {
      await tx.execute(
          'DELETE FROM pricing_details WHERE jewelry_item_id = ?', [itemId]);
    } else if (oldPrice == null) {
      await _addPrice(tx, itemId, price);
    } else {
      await tx.execute(
        'UPDATE pricing_details SET total_price = ?, making_cost = ?, '
        'precious_metals_rate = ? WHERE id = ?',
        [price.total, price.makingCost, price.metalRate, oldPrice['id']],
      );
    }

    if (billPhoto != null) await _removePhoto(tx, 'bill_images', before);
    if (itemPhoto != null) await _removePhoto(tx, 'item_images', before);
    await _removeUnusedNames(tx, before);
    return true;
  });
}

Future<List<EntryMetal>> _metalsOf(SqliteReadContext db, String itemId) async =>
    [
      for (final row in await db.getAll(
        'SELECT type, weight, karat, purity FROM metals '
        'WHERE jewelry_item_id = ? ORDER BY weight DESC, id',
        [itemId],
      ))
        (
          type: row['type'] as String? ?? '',
          weight: (row['weight'] as num?)?.toDouble() ?? 0,
          karat: (row['karat'] as num?)?.toInt(),
          purity: (row['purity'] as num?)?.toInt(),
        ),
    ];

Future<void> _addMetals(SqliteWriteContext tx, String itemId, String userId,
    List<EntryMetal> metals) async {
  for (final metal in metals) {
    await tx.execute(
      'INSERT INTO metals '
      '(id, jewelry_item_id, type, weight, karat, purity, user_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        const Uuid().v4(),
        itemId,
        metal.type,
        metal.weight,
        metal.karat,
        metal.purity,
        userId,
      ],
    );
  }
}

Future<void> _addPrice(
        SqliteWriteContext tx, String itemId, EntryPrice price) =>
    tx.execute(
      'INSERT INTO pricing_details '
      '(id, jewelry_item_id, total_price, making_cost, precious_metals_rate) '
      'VALUES (?, ?, ?, ?, ?)',
      [
        const Uuid().v4(),
        itemId,
        price.total,
        price.makingCost,
        price.metalRate,
      ],
    );

Future<void> _addPhoto(
    SqliteWriteContext tx, String table, EntryPhoto? photo) async {
  if (photo == null) return;
  await tx.execute(
      'INSERT INTO $table (id, path) VALUES (?, ?)', [photo.id, photo.path]);
  await queuePhoto(tx, AttachmentState.queuedUpload, photo);
}

/// Has the photo queue upload or delete [photo], retried until it is done.
Future<void> queuePhoto(
    SqliteWriteContext tx, AttachmentState state, EntryPhoto photo) {
  return tx.execute(
    'INSERT OR REPLACE INTO attachments_queue '
    '(id, timestamp, filename, local_uri, media_type, state) '
    'VALUES (?, ?, ?, ?, ?, ?)',
    [
      // Its own id, or an upload finishing meanwhile would remove the deletion
      state == AttachmentState.queuedDelete ? 'delete/${photo.id}' : photo.id,
      DateTime.now().millisecondsSinceEpoch,
      photo.path,
      photo.path,
      'image/jpeg',
      state.index,
    ],
  );
}

Future<String> _findOrAdd(
    SqliteWriteContext tx, String table, String name) async {
  final found =
      await tx.getOptional('SELECT id FROM $table WHERE name = ?', [name]);
  if (found != null) return found['id'] as String;

  final id = const Uuid().v4();
  await tx.execute('INSERT INTO $table (id, name) VALUES (?, ?)', [id, name]);
  return id;
}

/// Deletes a whole entry, or nothing if any part fails or the app closes.
/// Its photos are deleted online too, as soon as there is internet.
Future<void> deleteEntry(PowerSyncDatabase db, String itemId) {
  return db.writeTransaction((tx) async {
    final item = await _itemRow(tx, itemId);
    if (item == null) return;

    await tx.execute('DELETE FROM metals WHERE jewelry_item_id = ?', [itemId]);
    await tx.execute(
        'DELETE FROM pricing_details WHERE jewelry_item_id = ?', [itemId]);
    await tx.execute('DELETE FROM jewelry_items WHERE id = ?', [itemId]);

    await _removePhoto(tx, 'bill_images', item);
    await _removePhoto(tx, 'item_images', item);
    await _removeUnusedNames(tx, item);
  });
}

/// What an entry points to, with the paths of its photos.
Future<Map<String, dynamic>?> _itemRow(SqliteReadContext tx, String itemId) =>
    tx.getOptional(
      'SELECT ji.bill_images_id, ji.item_images_id, ji.shop_id, '
      'ji.category_id, b.path AS bill_images_path, i.path AS item_images_path '
      'FROM jewelry_items ji '
      'LEFT JOIN bill_images b ON b.id = ji.bill_images_id '
      'LEFT JOIN item_images i ON i.id = ji.item_images_id '
      'WHERE ji.id = ?',
      [itemId],
    );

/// Removes the photo that [item], from [_itemRow], had in [table].
Future<void> _removePhoto(
    SqliteWriteContext tx, String table, Map<String, dynamic> item) async {
  final id = item['${table}_id'] as String?;
  if (id == null) return;
  await tx.execute('DELETE FROM attachments_queue WHERE id = ?', [id]);
  await tx.execute('DELETE FROM $table WHERE id = ?', [id]);
  final path = item['${table}_path'];
  if (path is String && path.isNotEmpty) {
    await queuePhoto(tx, AttachmentState.queuedDelete, (id: id, path: path));
  }
}

/// Removes the shop and category [item] had, unless an entry still uses them.
Future<void> _removeUnusedNames(
    SqliteWriteContext tx, Map<String, dynamic> item) async {
  for (final (table, column) in [
    ('shops', 'shop_id'),
    ('categories', 'category_id'),
  ]) {
    final id = item[column];
    if (id == null) continue;
    final used = await tx.getOptional(
        'SELECT 1 FROM jewelry_items WHERE $column = ? LIMIT 1', [id]);
    if (used == null) {
      await tx.execute('DELETE FROM $table WHERE id = ?', [id]);
    }
  }
}
