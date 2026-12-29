import 'package:powersync/powersync.dart';
import 'package:powersync/sqlite_async.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';
import 'package:uuid/uuid.dart';

/// A photo kept on this phone. [path] is its place in the bucket.
typedef EntryPhoto = ({String id, String path});

typedef EntryMetal = ({String type, double weight, int? karat, int? purity});

/// Null means not filled in, which is not the same as 0.
typedef EntryPrice = ({double? total, double? makingCost, double? metalRate});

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
  const uuid = Uuid();

  return db.writeTransaction((tx) async {
    // The server needs these before the item that points to them
    final categoryId = await _findOrAdd(tx, 'categories', category);
    final shopId = shop.isEmpty ? null : await _findOrAdd(tx, 'shops', shop);
    if (billPhoto != null) {
      await tx.execute('INSERT INTO bill_images (id, path) VALUES (?, ?)',
          [billPhoto.id, billPhoto.path]);
      await queuePhoto(tx, AttachmentState.queuedUpload, billPhoto);
    }
    if (itemPhoto != null) {
      await tx.execute('INSERT INTO item_images (id, path) VALUES (?, ?)',
          [itemPhoto.id, itemPhoto.path]);
      await queuePhoto(tx, AttachmentState.queuedUpload, itemPhoto);
    }

    final itemId = uuid.v4();
    await tx.execute(
      'INSERT INTO jewelry_items (id, user_id, category_id, shop_id, '
      'total_weight, bill_images_id, item_images_id, notes) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        itemId,
        userId,
        categoryId,
        shopId,
        totalWeight,
        billPhoto?.id,
        itemPhoto?.id,
        notes,
      ],
    );
    for (final metal in metals) {
      await tx.execute(
        'INSERT INTO metals '
        '(id, jewelry_item_id, type, weight, karat, purity, user_id) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          uuid.v4(),
          itemId,
          metal.type,
          metal.weight,
          metal.karat,
          metal.purity,
          userId,
        ],
      );
    }
    if (price != (total: null, makingCost: null, metalRate: null)) {
      await tx.execute(
        'INSERT INTO pricing_details '
        '(id, jewelry_item_id, total_price, making_cost, precious_metals_rate) '
        'VALUES (?, ?, ?, ?, ?)',
        [uuid.v4(), itemId, price.total, price.makingCost, price.metalRate],
      );
    }
    return itemId;
  });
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
    final item = await tx.getOptional(
      'SELECT ji.bill_images_id, ji.item_images_id, ji.shop_id, ji.category_id, '
      'b.path AS bill_path, i.path AS item_path '
      'FROM jewelry_items ji '
      'LEFT JOIN bill_images b ON b.id = ji.bill_images_id '
      'LEFT JOIN item_images i ON i.id = ji.item_images_id '
      'WHERE ji.id = ?',
      [itemId],
    );
    if (item == null) return;

    await tx.execute('DELETE FROM metals WHERE jewelry_item_id = ?', [itemId]);
    await tx.execute(
        'DELETE FROM pricing_details WHERE jewelry_item_id = ?', [itemId]);
    await tx.execute('DELETE FROM jewelry_items WHERE id = ?', [itemId]);

    for (final (table, id, path) in [
      ('bill_images', item['bill_images_id'], item['bill_path']),
      ('item_images', item['item_images_id'], item['item_path']),
    ]) {
      if (id == null) continue;
      await tx.execute('DELETE FROM attachments_queue WHERE id = ?', [id]);
      await tx.execute('DELETE FROM $table WHERE id = ?', [id]);
      if (path is String && path.isNotEmpty) {
        await queuePhoto(
            tx, AttachmentState.queuedDelete, (id: id as String, path: path));
      }
    }

    for (final (table, column, id) in [
      ('shops', 'shop_id', item['shop_id']),
      ('categories', 'category_id', item['category_id']),
    ]) {
      if (id == null) continue;
      final used = await tx.getOptional(
          'SELECT 1 FROM jewelry_items WHERE $column = ? LIMIT 1', [id]);
      if (used == null) {
        await tx.execute('DELETE FROM $table WHERE id = ?', [id]);
      }
    }
  });
}
