// lib/src/pages/items.dart
import 'package:flutter/material.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:jevvels/src/live_entries.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/ui/ui.dart';

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  Future<void> _deleteItem(Map<String, dynamic> item) =>
      deleteEntry(db, item['id'] as String);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Items')),
      body: LiveEntries(
        watch: watchItems,
        isEmpty: (list) => list.items.isEmpty,
        builder: (context, list) => list.items.isEmpty
          ? const JevEmptyState('No items found.')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.items.length,
              itemBuilder: (context, idx) {
                final item = list.items[idx];

                final metals = list.metalsByItem[item['id']] ?? [];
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
                            key: ValueKey(item['item_image_path']),
                            photo: photoUploads.photoFile(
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
                                        item['shop'] ?? '',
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
      ),
      floatingActionButton: FloatingActionButton(
        // Entries update by themselves; this retries missing photos
        onPressed: () => setState(() {}),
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
