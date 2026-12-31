import 'dart:math';

import 'package:flutter/material.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:jevvels/features/entries/data/live_entries.dart';
import 'package:jevvels/features/entries/widgets/entry_card.dart';

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Items')),
      body: LiveEntries(
        watch: watchItems,
        isEmpty: (list) => list.items.isEmpty,
        builder: (context, list) => list.items.isEmpty
            ? const JevEmptyState('No items found.')
            : EntryList(
                count: list.items.length,
                onRefresh: () => setState(() {}),
                card: (i) {
                  final item = list.items[i];
                  return ItemCard(
                    key: ValueKey(item['id']),
                    item: item,
                    metals: list.metalsByItem[item['id']] ?? const [],
                  );
                },
              ),
      ),
    );
  }
}

class ItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> metals;

  const ItemCard({super.key, required this.item, required this.metals});

  @override
  Widget build(BuildContext context) {
    final text = context.jevText;
    final total = (item['total_weight'] as num?)?.toDouble() ?? 0;
    return EntryCard(
      entry: item,
      photoPath: item['item_image_path'] as String?,
      emptyIcon: Icons.diamond_outlined,
      summary: Text(
        '${total.toStringAsFixed(2)} g',
        style: text.subtitle.copyWith(color: context.jevColors.accentText),
      ),
      details: metals.isEmpty
          ? null
          : Column(
              spacing: 10,
              children: [
                _MetalBar(metals, total: total),
                for (final metal in metals) _MetalLine(metal, total: total),
              ],
            ),
    );
  }
}

double _weight(Map<String, dynamic> metal) =>
    (metal['weight'] as num?)?.toDouble() ?? 0;

/// How the metals share the item, one colour each. What isn't metal, such as
/// stones, stays empty.
class _MetalBar extends StatelessWidget {
  final List<Map<String, dynamic>> metals;
  final double total;
  const _MetalBar(this.metals, {required this.total});

  @override
  Widget build(BuildContext context) {
    final sum = metals.fold(0.0, (sum, m) => sum + _weight(m));
    if (sum <= 0) return const SizedBox.shrink();
    final whole = max(sum, total);
    final rest = ((whole - sum) / whole * 1000).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Row(
          spacing: 2,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final metal in metals)
              Expanded(
                // At least a sliver, so that every metal can be seen
                flex: (_weight(metal) / whole * 1000).round().clamp(15, 1000),
                child: ColoredBox(color: jevMetalColor('${metal['type']}')),
              ),
            if (rest > 0)
              Expanded(
                flex: rest,
                child: ColoredBox(color: context.jevColors.chip),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetalLine extends StatelessWidget {
  final Map<String, dynamic> metal;
  final double total;
  const _MetalLine(this.metal, {required this.total});

  @override
  Widget build(BuildContext context) {
    final text = context.jevText;
    final type = '${metal['type'] ?? ''}';
    final weight = _weight(metal);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: jevMetalColor(type),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            spacing: 8,
            children: [
              Flexible(
                child: Text(type,
                    style: text.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              if (finenessOf(metal) case final fineness?)
                Flexible(child: JevBadge(fineness)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text('${weight.toStringAsFixed(2)} g', style: text.bodyStrong),
        SizedBox(
          width: 52,
          child: Text(
            total > 0 ? '${(weight / total * 100).toStringAsFixed(0)}%' : '',
            textAlign: TextAlign.end,
            style: text.small.copyWith(color: context.jevColors.textMuted),
          ),
        ),
      ],
    );
  }
}
