// lib/src/pages/bills.dart

import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/ui/ui.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:jevvels/src/live_entries.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key});

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  Future<void> _deleteBill(Map<String, dynamic> bill) =>
      deleteEntry(db, bill['id'] as String);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bills')),
      body: LiveEntries(
        watch: watchBills,
        isEmpty: (bills) => bills.isEmpty,
        builder: (context, bills) => bills.isEmpty
          ? const JevEmptyState('No bills found.')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: bills.length,
              itemBuilder: (context, idx) {
                final bill = bills[idx];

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
                            key: ValueKey(bill['bill_image_path']),
                            photo: photoUploads.photoFile(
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
      ),
      floatingActionButton: FloatingActionButton(
        // Entries update by themselves; this retries missing photos
        onPressed: () => setState(() {}),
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
