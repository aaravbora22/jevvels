import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:jevvels/features/entries/data/live_entries.dart';
import 'package:jevvels/features/entries/widgets/entry_card.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key});

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bills')),
      body: LiveEntries(
        watch: watchBills,
        isEmpty: (bills) => bills.isEmpty,
        builder: (context, bills) => bills.isEmpty
            ? const JevEmptyState('No bills found.')
            : EntryList(
                count: bills.length,
                onRefresh: () => setState(() {}),
                card: (i) =>
                    BillCard(key: ValueKey(bills[i]['id']), bill: bills[i]),
              ),
      ),
    );
  }
}

/// Laid out like a receipt: what it was, then the amounts, then the total.
class BillCard extends StatelessWidget {
  final Map<String, dynamic> bill;
  const BillCard({super.key, required this.bill});

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final text = context.jevText;
    final weight = bill['total_weight'] as num?;
    final total = bill['total_price'] as num?;
    final making = bill['making_cost'] as num?;
    final rate = bill['precious_metals_rate'] as num?;
    final notes = '${bill['notes'] ?? ''}'.trim();
    final metals = (jsonDecode(bill['metals'] as String? ?? '[]') as List)
        .cast<Map<String, dynamic>>();

    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: text.small.copyWith(color: colors.textMuted)),
              ),
              Text(value, style: text.body),
            ],
          ),
        );

    return EntryCard(
      entry: bill,
      photoPath: bill['bill_image_path'] as String?,
      emptyIcon: Icons.receipt_long_outlined,
      summary: metals.isEmpty
          ? null
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final metal in metals)
                  JevBadge([
                    '${metal['type'] ?? ''}',
                    if (finenessOf(metal) case final fineness?) fineness,
                  ].join(' ')),
              ],
            ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notes.isNotEmpty) ...[
            Text(
              notes,
              style: text.small.copyWith(color: colors.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
          ],
          if (weight != null) line('Weight', '${weight.toStringAsFixed(2)} g'),
          if (rate != null) line('Metal rate', '${formatUsd(rate)} / g'),
          if (making != null) line('Making cost', '${formatUsd(making)} / g'),
          const SizedBox(height: 4),
          Divider(color: colors.accent.withValues(alpha: 0.3)),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('Total paid', style: text.bodyStrong),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  total == null ? 'Not added' : formatUsd(total),
                  textAlign: TextAlign.end,
                  style: total == null
                      ? text.small.copyWith(color: colors.textMuted)
                      : text.title.copyWith(color: colors.accentText),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
