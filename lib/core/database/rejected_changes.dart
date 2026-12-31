import 'dart:convert';

import 'package:powersync/powersync.dart';
import 'package:powersync/sqlite3_common.dart' as sqlite;

import 'package:jevvels/core/format.dart';

/// An added or edited row the server refused, kept so it isn't lost.
class RejectedChange {
  final String id;
  final String table;
  final String rowId;
  final UpdateType op;
  final Map<String, dynamic> data;
  final String? errorCode;

  RejectedChange.fromRow(sqlite.Row row)
      : id = row['id'] as String,
        table = row['table_name'] as String,
        rowId = row['row_id'] as String,
        op = UpdateType.fromJsonChecked(row['op'] as String)!,
        data = jsonDecode(row['data'] as String) as Map<String, dynamic>,
        errorCode = row['error_code'] as String?;

  static Stream<List<RejectedChange>> watchAll(PowerSyncDatabase db) => db
      .watch('SELECT * FROM rejected_changes ORDER BY position')
      .map((rows) => rows.map(RejectedChange.fromRow).toList());

  static Future<void> save(
      PowerSyncDatabase db, CrudEntry entry, String? errorCode) {
    // The same upload can be attempted twice, so the id must be repeatable.
    return db.execute(
      'INSERT OR REPLACE INTO rejected_changes '
      '(id, table_name, row_id, op, data, error_code, position) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        '${entry.clientId}/${entry.table}/${entry.id}',
        entry.table,
        entry.id,
        entry.op.toJson(),
        jsonEncode(entry.opData ?? const {}),
        errorCode,
        entry.clientId,
      ],
    );
  }

  /// Applies the changes locally again, which queues them for upload.
  static Future<void> retry(
      PowerSyncDatabase db, List<RejectedChange> changes) {
    return db.writeTransaction((tx) async {
      for (final change in changes) {
        final columns = change.data.keys.toList();
        final values = change.data.values.toList();

        if (change.op == UpdateType.put) {
          await tx.execute(
            'INSERT OR REPLACE INTO ${change.table} '
            '(${['id', ...columns].join(', ')}) '
            'VALUES (${List.filled(columns.length + 1, '?').join(', ')})',
            [change.rowId, ...values],
          );
        } else {
          await tx.execute(
            'UPDATE ${change.table} '
            'SET ${columns.map((c) => '$c = ?').join(', ')} WHERE id = ?',
            [...values, change.rowId],
          );
        }
        await tx
            .execute('DELETE FROM rejected_changes WHERE id = ?', [change.id]);
      }
    });
  }

  static Future<void> remove(
      PowerSyncDatabase db, List<RejectedChange> changes) {
    return db.writeTransaction((tx) async {
      for (final change in changes) {
        await tx
            .execute('DELETE FROM rejected_changes WHERE id = ?', [change.id]);
      }
    });
  }

  String get title => switch (table) {
        'metals' => [
            'Metal',
            if (data['type'] != null) '${data['type']}',
            if (data['weight'] != null) '${data['weight']} g',
          ].join(' \u2022 '),
        'pricing_details' => data['total_price'] == null
            ? 'Price details'
            : 'Price details \u2022 ${formatUsd(data['total_price'] as num)}',
        'jewelry_items' => 'Jewelry item',
        'bill_images' => 'Bill photo',
        'item_images' => 'Item photo',
        'shops' => 'Shop \u2022 ${data['name'] ?? ''}',
        'categories' => 'Category \u2022 ${data['name'] ?? ''}',
        _ => 'Entry detail',
      };

  String get reason => switch (errorCode) {
        '23502' => 'A required detail is missing.',
        '23503' => 'The entry it belongs to is missing.',
        '42501' => 'Your account is not allowed to make this change.',
        final code? when code.startsWith('22') => 'A value is not valid.',
        _ => 'The server did not accept it.',
      };
}
