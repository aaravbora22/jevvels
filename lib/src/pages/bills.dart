// lib/src/pages/bills.dart

import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/utils/signed_url.dart';
import 'package:jevvels/ui/ui.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({Key? key}) : super(key: key);

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  List<Map<String, dynamic>> _bills = [];
  String? _offlineError;

  @override
  void initState() {
    super.initState();
    _fetchBills();
  }

  Future<String?> _getBillImageUrl(String? storagePath) {
    return SignedUrlHelper.getSignedUrl(storagePath);
  }

  Future<void> _fetchBills() async {
    try {
      final result = await db.execute('''
      SELECT ji.id,
             ji.notes,
             ji.total_weight,
             ji.bill_images_id,
             ji.category_id,
             bi.path AS bill_image_path,
             c.name AS category,
             pd.total_price,
             pd.making_cost,
             pd.precious_metals_rate
      FROM jewelry_items ji
      LEFT JOIN bill_images bi ON ji.bill_images_id = bi.id
      LEFT JOIN categories c ON ji.category_id = c.id
      LEFT JOIN pricing_details pd ON pd.jewelry_item_id = ji.id
      ORDER BY ji.id DESC
    ''');

      final bills = result.map<Map<String, dynamic>>((row) {
        final mapped = {
          'id': row['id'] as String,
          'notes': row['notes'],
          'total_weight': (row['total_weight'] as num?)?.toDouble(),
          'bill_images_id': row['bill_images_id'] as String?,
          'category_id': row['category_id'] as String?,
          'bill_image_path':
              row['bill_image_path'] as String?, // 👈 direct from DB
          'category': row['category'] as String?,
          'total_price': row['total_price'] as num?,
          'making_cost': row['making_cost'] as num?,
          'precious_metals_rate': row['precious_metals_rate'] as num?,
        };

        print('🧾 bill id: ${mapped['id']}');
        print('🖼  bill_image_path (DB): ${mapped['bill_image_path']}');
        final url = _getBillImageUrl(mapped['bill_image_path'] as String?);
        print('🌐 imageUrl: $url');

        return mapped;
      }).toList();

      setState(() {
        _bills = bills;
        _offlineError = null; // you can even remove _offlineError entirely now
      });
    } catch (e, st) {
      print('❌ Error in _fetchBills (PowerSync): $e');
      print(st);
      setState(() {
        _bills = [];
        _offlineError =
            "Sorry, you can't view your information without a network connection.";
      });
    }
  }

  Future<void> _deleteBill(Map<String, dynamic> bill) async {
  // Always treat id as String
  final jewelryItemId = bill['id'].toString();

  // Get image + shop/category ids from jewelry_items
  final jiRows = await db.execute(
    'SELECT bill_images_id, item_images_id, shop_id, category_id '
    'FROM jewelry_items WHERE id = ?',
    [jewelryItemId],
  );

  if (jiRows.isEmpty) {
    print('⚠️ No jewelry_item found for id $jewelryItemId');
    return;
  }

  final ji = jiRows.first;

  String? billImageId = ji['bill_images_id']?.toString();
  String? itemImageId = ji['item_images_id']?.toString();
  final shopId = ji['shop_id'];
  final catId = ji['category_id'];

  // --- 1️⃣ Delete metals first ---
  final metalsBefore = await db.execute(
    'SELECT COUNT(*) as cnt FROM metals WHERE jewelry_item_id = ?',
    [jewelryItemId],
  );
  print('🧪 Metals before delete: ${metalsBefore.first['cnt']}');

  await db.execute(
    'DELETE FROM metals WHERE jewelry_item_id = ?',
    [jewelryItemId],
  );

  final metalsAfter = await db.execute(
    'SELECT COUNT(*) as cnt FROM metals WHERE jewelry_item_id = ?',
    [jewelryItemId],
  );
  print('🧪 Metals after delete: ${metalsAfter.first['cnt']}');

  // --- 2️⃣ Delete pricing_details ---
  await db.execute(
    'DELETE FROM pricing_details WHERE jewelry_item_id = ?',
    [jewelryItemId],
  );

  // --- 3️⃣ Resolve image paths from bill_images / item_images ---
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

  // --- 4️⃣ Delete from Supabase Storage (images bucket) ---
  final storage = Supabase.instance.client.storage.from('images');

  if (billImagePath != null && billImagePath.isNotEmpty) {
    try {
      await storage.remove([billImagePath]); // e.g. 'bills/<id>.jpg'
    } catch (e) {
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

  // --- 5️⃣ Delete attachments_queue (if used) ---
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

  // --- 6️⃣ Delete from jewelry_items ---
  await db.execute(
    'DELETE FROM jewelry_items WHERE id = ?',
    [jewelryItemId],
  );

  // --- 7️⃣ Delete shop if unused ---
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

  // --- 8️⃣ Delete category if unused ---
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

  // --- 9️⃣ Reload list ---
  await _fetchBills();
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bills')),
      body: _bills.isEmpty
          ? JevEmptyState(_offlineError ?? 'No bills found.')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _bills.length,
              itemBuilder: (context, idx) {
                final bill = _bills[idx];

                // Safely cast numeric fields for chips
                final weight = bill['total_weight'] as num?;
                final totalPrice = bill['total_price'] as num?;
                final makingCost = bill['making_cost'] as num?;
                final preciousRate = bill['precious_metals_rate'] as num?;

                return GestureDetector(
                  onLongPress: () async {
                    final confirm = await showJevConfirm(
                      context,
                      title: 'Delete Entry',
                      message:
                          'Are you sure you want to delete this entry and all its details? This cannot be undone.',
                      confirmLabel: 'Delete',
                      danger: true,
                    );
                    if (confirm) {
                      await _deleteBill(bill);
                    }
                  },
                  child: JevCard(
                    margin: const EdgeInsets.only(bottom: 20),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 🧾 Bill Image from Supabase
                              JevPhotoThumb(
                            url: _getBillImageUrl(
                                    bill['bill_image_path'] as String?),
                            emptyIcon: Icons.receipt_long,
                          ),
                          const SizedBox(width: 18),
                              // Info
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                bill['category'] ??
                                                    'Unknown Category',
                                                style: context.jevText.title.copyWith(
                                              color: context.jevColors.accentText),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '#${bill['id'].toString().substring(0, 6)}',
                                              style: context.jevText.caption.copyWith(
                                              color: context.jevColors.textMuted),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        if (bill['notes'] != null &&
                                            bill['notes'].toString().isNotEmpty)
                                          Text(
                                            bill['notes'],
                                            style: context.jevText.body,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            _InfoChip(
                                              icon: Icons.scale,
                                              label:
                                                  'Wt: ${weight != null ? weight.toStringAsFixed(2) : '--'}g',
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  if (totalPrice != null)
                                    _InfoChip(
                                      icon: Icons.attach_money,
                                      label:
                                          '₹${totalPrice.toStringAsFixed(2)}',
                                    ),
                                  if (makingCost != null)
                                    _InfoChip(
                                      icon: Icons.build,
                                      label:
                                          'Making: ₹${makingCost.toStringAsFixed(2)}',
                                    ),
                                  if (preciousRate != null)
                                    _InfoChip(
                                      icon: Icons.star,
                                      label:
                                          'Rate: ₹${preciousRate.toStringAsFixed(2)}',
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _fetchBills,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return JevChip(
      icon: icon,
      children: [
        Text(
          label,
          style: context.jevText.bodyStrong
              .copyWith(color: context.jevColors.accentText),
        ),
      ],
    );
  }
}
