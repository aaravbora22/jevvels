import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart';

import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/ui/ui.dart';

/// Builds from data on this phone, and again whenever it changes.
class LiveEntries<T> extends StatefulWidget {
  final Stream<T> Function(PowerSyncDatabase db) watch;
  final bool Function(T data) isEmpty;
  final Widget Function(BuildContext context, T data) builder;

  const LiveEntries({
    super.key,
    required this.watch,
    required this.isEmpty,
    required this.builder,
  });

  @override
  State<LiveEntries<T>> createState() => _LiveEntriesState<T>();
}

class _LiveEntriesState<T> extends State<LiveEntries<T>> {
  late final _data = widget.watch(db);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const JevEmptyState('Could not load your entries');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data as T;
        return StreamBuilder<SyncStatus>(
          stream: db.statusStream,
          initialData: db.currentStatus,
          builder: (context, status) {
            // Just logged in: nothing here yet doesn't mean there is nothing
            if (widget.isEmpty(data) && status.data?.hasSynced != true) {
              return const JevEmptyState('Getting your entries…');
            }
            return widget.builder(context, data);
          },
        );
      },
    );
  }
}

/// Entries from before dates were saved come last. Compared as times, because
/// the server and the phone write them differently.
const _newestFirst = 'julianday(ji.created_at) DESC, ji.id DESC';

typedef ItemList = ({
  List<Map<String, dynamic>> items,
  Map<String, List<Map<String, dynamic>>> metalsByItem,
});

/// What the Items page shows.
Stream<ItemList> watchItems(PowerSyncDatabase db) => db.onChange(const [
      'jewelry_items',
      'metals',
      'item_images',
      'categories',
      'shops',
    ]).asyncMap((_) async {
      final items = await db.getAll('''
        SELECT ji.id, ji.total_weight, ji.created_at,
               ii.path AS item_image_path,
               c.name AS category,
               s.name AS shop
        FROM jewelry_items ji
        LEFT JOIN item_images ii ON ji.item_images_id = ii.id
        LEFT JOIN categories c ON ji.category_id = c.id
        LEFT JOIN shops s ON ji.shop_id = s.id
        ORDER BY $_newestFirst
      ''');
      final metalsByItem = <String, List<Map<String, dynamic>>>{};
      for (final metal in await db
          .getAll('SELECT jewelry_item_id, type, weight, karat, purity '
              'FROM metals ORDER BY weight DESC, id')) {
        metalsByItem
            .putIfAbsent('${metal['jewelry_item_id']}', () => [])
            .add(metal);
      }
      return (items: items, metalsByItem: metalsByItem);
    });

/// What the Bills page shows. `metals` is a JSON list, heaviest first.
Stream<List<Map<String, dynamic>>> watchBills(PowerSyncDatabase db) =>
    db.watch('''
      SELECT ji.id, ji.notes, ji.total_weight, ji.created_at,
             bi.path AS bill_image_path,
             c.name AS category,
             s.name AS shop,
             (SELECT json_group_array(json_object(
                       'type', type, 'karat', karat, 'purity', purity))
              FROM (SELECT * FROM metals WHERE jewelry_item_id = ji.id
                    ORDER BY weight DESC, id)) AS metals,
             pd.total_price, pd.making_cost, pd.precious_metals_rate
      FROM jewelry_items ji
      LEFT JOIN bill_images bi ON ji.bill_images_id = bi.id
      LEFT JOIN categories c ON ji.category_id = c.id
      LEFT JOIN shops s ON ji.shop_id = s.id
      LEFT JOIN pricing_details pd ON pd.jewelry_item_id = ji.id
      ORDER BY $_newestFirst
    ''', triggerOnTables: const [
      'jewelry_items',
      'bill_images',
      'categories',
      'shops',
      'metals',
      'pricing_details',
    ]);
