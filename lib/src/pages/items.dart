// lib/src/pages/items.dart
import 'package:flutter/material.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jevvels/new_entry/utils/signed_url.dart';
import 'package:jevvels/ui/ui.dart';

class ItemsPage extends StatefulWidget {
  const ItemsPage({Key? key}) : super(key: key);

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  List<Map<String, dynamic>> _items = [];
  Map<String, List<Map<String, dynamic>>> _metalsByItem = {};

  @override
  void initState() {
    super.initState();
    _fetchItems();
  }

  /// 🔗 Build a Supabase Storage URL for an item image
  /// item_image_path should be something like: 'items/<uuid>.jpg'
  // String? _getItemImageUrl(String? storagePath) {
  //   if (storagePath == null || storagePath.isEmpty) return null;

  //   final supabase = Supabase.instance.client;

  //   // bucket name = 'images'
  //   return supabase.storage.from('images').getPublicUrl(storagePath);
  // }
  Future<String?> _getItemImageUrl(String? storagePath) {
    return SignedUrlHelper.getSignedUrl(storagePath);
  }

  Future<void> _fetchItems() async {
    // Everything from local PowerSync DB (online or offline)
    final items = await db.execute('''
      SELECT ji.id, ji.total_weight, ji.item_images_id, ji.category_id, ji.shop_id,
             ii.path as item_image_path,
             c.name as category,
             s.name as shop
      FROM jewelry_items ji
      LEFT JOIN item_images ii ON ji.item_images_id = ii.id
      LEFT JOIN categories c ON ji.category_id = c.id
      LEFT JOIN shops s ON ji.shop_id = s.id
      ORDER BY ji.id DESC
    ''');

    // Get all metals for all items
    final metals = await db.execute('''
      SELECT m.id, m.jewelry_item_id, m.type, m.weight, m.karat
      FROM metals m
    ''');

    // Group metals by jewelry_item_id
    final Map<String, List<Map<String, dynamic>>> metalsByItem = {};
    for (final metal in metals) {
      final itemId = metal['jewelry_item_id'].toString();
      metalsByItem.putIfAbsent(itemId, () => []).add(metal);
    }

    setState(() {
      _items = items;
      _metalsByItem = metalsByItem;
    });

    // Optional debug
    for (final it in items) {
      print('💍 item id: ${it['id']}');
      print('🖼  item_image_path (DB): ${it['item_image_path']}');
      final url = _getItemImageUrl(it['item_image_path'] as String?);
      print('🌐 imageUrl: $url');
    }
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final itemId = item['id'];

    // Get image ids from jewelry_items
    final jewelry = await db.execute(
      'SELECT bill_images_id, item_images_id FROM jewelry_items WHERE id = ?',
      [itemId],
    );

    String? billImageId =
        jewelry.isNotEmpty ? jewelry.first['bill_images_id']?.toString() : null;
    String? itemImageId =
        jewelry.isNotEmpty ? jewelry.first['item_images_id']?.toString() : null;

    // Get stored *paths* from bill_images / item_images
    String? billImagePath;
    String? itemImagePath;

    if (billImageId != null) {
      final billImg = await db.execute(
        'SELECT path FROM bill_images WHERE id = ?',
        [billImageId],
      );
      billImagePath =
          billImg.isNotEmpty ? billImg.first['path'] as String? : null;
    }

    if (itemImageId != null) {
      final itemImg = await db.execute(
        'SELECT path FROM item_images WHERE id = ?',
        [itemImageId],
      );
      itemImagePath =
          itemImg.isNotEmpty ? itemImg.first['path'] as String? : null;
    }

    // 🔥 Delete from Supabase Storage (images bucket)
    final storage = Supabase.instance.client.storage.from('images');

    if (billImagePath != null && billImagePath.isNotEmpty) {
      try {
        await storage.remove([billImagePath]); // e.g. 'bills/<id>.jpg'
      } catch (e) {
        // log if you want
        print('⚠️ Error deleting bill image from storage: $e');
      }
    }

    if (itemImagePath != null && itemImagePath.isNotEmpty) {
      try {
        await storage.remove([itemImagePath]); // e.g. 'items/<id>.jpg'
      } catch (e) {
        print('⚠️ Error deleting item image from storage: $e');
      }
    }

    // Delete metals
    await db.execute('DELETE FROM metals WHERE jewelry_item_id = ?', [itemId]);

    // Delete pricing_details
    await db.execute(
      'DELETE FROM pricing_details WHERE jewelry_item_id = ?',
      [itemId],
    );

    // Delete from attachments_queue (if used)
    if (billImageId != null) {
      await db.execute(
        'DELETE FROM attachments_queue WHERE id = ?',
        [billImageId],
      );
    }
    if (itemImageId != null) {
      await db.execute(
        'DELETE FROM attachments_queue WHERE id = ?',
        [itemImageId],
      );
    }

    // Delete jewelry_items
    await db.execute('DELETE FROM jewelry_items WHERE id = ?', [itemId]);

    // Delete bill_images and item_images
    if (billImageId != null) {
      await db.execute('DELETE FROM bill_images WHERE id = ?', [billImageId]);
    }
    if (itemImageId != null) {
      await db.execute('DELETE FROM item_images WHERE id = ?', [itemImageId]);
    }

    // Delete shop if unused
    final shopId = item['shop_id'];
    if (shopId != null) {
      final shopCount = await db.execute(
        'SELECT COUNT(*) as cnt FROM jewelry_items WHERE shop_id = ?',
        [shopId],
      );
      if (shopCount.isNotEmpty &&
          (shopCount.first['cnt'] == 0 || shopCount.first['cnt'] == 0.0)) {
        await db.execute('DELETE FROM shops WHERE id = ?', [shopId]);
      }
    }

    // Delete category if unused
    final catId = item['category_id'];
    if (catId != null) {
      final catCount = await db.execute(
        'SELECT COUNT(*) as cnt FROM jewelry_items WHERE category_id = ?',
        [catId],
      );
      if (catCount.isNotEmpty &&
          (catCount.first['cnt'] == 0 || catCount.first['cnt'] == 0.0)) {
        await db.execute('DELETE FROM categories WHERE id = ?', [catId]);
      }
    }

    await _fetchItems();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Items')),
      body: _items.isEmpty
          ? const JevEmptyState('No items found.')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (context, idx) {
                final item = _items[idx];

                final metals = _metalsByItem[item['id']] ?? [];
                final totalWeight =
                    (item['total_weight'] as num?)?.toDouble() ?? 0.0;

                // calculate percentages for each metal
                final List<_MetalInfo> metalInfos = metals.map((m) {
                  final weight = (m['weight'] as num?)?.toDouble() ?? 0.0;
                  final percent =
                      (totalWeight > 0) ? (weight / totalWeight * 100) : 0.0;
                  return _MetalInfo(
                    type: m['type']?.toString() ?? '',
                    weight: weight,
                    karat: m['karat'] != null ? m['karat'].toString() : '',
                    percent: percent,
                  );
                }).toList();

                return GestureDetector(
                  onLongPress: () async {
                    final confirm = await showJevConfirm(
                      context,
                      title: 'Delete Item',
                      message:
                          'Are you sure you want to delete this item and all its details? This cannot be undone.',
                      confirmLabel: 'Delete',
                      danger: true,
                    );
                    if (confirm) {
                      await _deleteItem(item);
                    }
                  },
                  child: JevCard(
                    margin: const EdgeInsets.only(bottom: 20),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 🧺 Item image from Supabase
                          JevPhotoThumb(
                            url: _getItemImageUrl(
                                item['item_image_path'] as String?),
                            emptyIcon: Icons.image,
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item['category'] ?? 'Unknown Category',
                                        style: context.jevText.title.copyWith(
                                              color: context.jevColors.accentText),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 110),
                                      child: Text(
                                        item['shop'] ?? 'Unknown Shop',
                                        style: context.jevText.small.copyWith(
                                            color:
                                                context.jevColors.textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      'Total: ${totalWeight.toStringAsFixed(2)}g',
                                      style: context.jevText.bodyStrong,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: metalInfos
                                          .map((metal) =>
                                              _MetalChip(metal: metal))
                                          .toList(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _fetchItems,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}

class _MetalInfo {
  final String type;
  final double weight;
  final String karat;
  final double percent;
  _MetalInfo({
    required this.type,
    required this.weight,
    required this.karat,
    required this.percent,
  });
}

class _MetalChip extends StatelessWidget {
  final _MetalInfo metal;
  const _MetalChip({required this.metal});

  @override
  Widget build(BuildContext context) {
    final text = context.jevText;
    return JevChip(
      children: [
        Text(
          metal.type.toUpperCase(),
          style:
              text.bodyStrong.copyWith(color: context.jevColors.accentText),
        ),
        Text('${metal.percent.toStringAsFixed(1)}%', style: text.bodyStrong),
        Text('${metal.weight.toStringAsFixed(2)}g', style: text.bodyStrong),
        if (metal.karat.isNotEmpty)
          Text('${metal.karat}K', style: text.bodyStrong),
      ],
    );
  }
}
