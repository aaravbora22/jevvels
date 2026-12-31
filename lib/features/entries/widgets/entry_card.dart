import 'package:flutter/material.dart';
import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/format.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:jevvels/features/entries/data/photo_uploads.dart';
import 'package:jevvels/features/entries/pages/new_entry_page.dart';

/// The list of entries on the Items and Bills pages.
class EntryList extends StatelessWidget {
  final int count;
  final Widget Function(int index) card;

  /// Entries update by themselves; pulling down retries missing photos.
  final VoidCallback onRefresh;

  const EntryList({
    super.key,
    required this.count,
    required this.card,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return RefreshIndicator(
      color: colors.accentText,
      backgroundColor: colors.surface,
      onRefresh: () async => onRefresh(),
      child: JevSwipeGroup(
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          itemCount: count + 1,
          itemBuilder: (context, i) => i > 0
              ? card(i - 1)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    spacing: 6,
                    children: [
                      Icon(Icons.swipe_left_outlined,
                          size: 16, color: colors.textMuted),
                      Flexible(
                        child: Text(
                          'Swipe a card left to edit or delete it',
                          style: context.jevText.small
                              .copyWith(color: colors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// One entry, with its photo and name on top. Slides left to edit or delete.
class EntryCard extends StatelessWidget {
  /// The entry's row, with its `category`, `shop` and `created_at`.
  final Map<String, dynamic> entry;
  final String? photoPath;
  final IconData emptyIcon;

  /// On the right of the photo, under the name.
  final Widget? summary;

  /// Under the photo.
  final Widget? details;

  const EntryCard({
    super.key,
    required this.entry,
    required this.photoPath,
    required this.emptyIcon,
    this.summary,
    this.details,
  });

  String get _id => entry['id'] as String;

  Future<void> _edit(BuildContext context) async {
    final navigator = Navigator.of(context);
    final saved = await loadEntry(db, _id);
    if (saved == null || !navigator.mounted) return;
    navigator.push(
        MaterialPageRoute<void>(builder: (_) => JewelryFormPage(entry: saved)));
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showJevConfirm(
      context,
      title: 'Delete Entry',
      message: 'Are you sure you want to delete this entry, with its item, '
          'bill and photos? This cannot be undone.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (confirmed) await deleteEntry(db, _id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final text = context.jevText;
    final shop = entry['shop'] as String? ?? '';
    final about = [
      if (shop.isNotEmpty) shop,
      if (formatDate(entry['created_at'] as String?) case final added?) added,
    ].join('  \u2022  ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: JevSwipeActions(
        onEdit: () => _edit(context),
        onDelete: () => _delete(context),
        child: JevCard(
          quiet: true,
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  JevPhotoThumb(
                    key: ValueKey(photoPath),
                    photo: photoPath == null
                        ? null
                        : photoUploads.photoFile(photoPath),
                    emptyIcon: emptyIcon,
                    size: 80,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry['category'] as String? ?? 'Unknown Category',
                          style: text.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (about.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            about,
                            style: text.small.copyWith(color: colors.textMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (summary != null) ...[
                          const SizedBox(height: 8),
                          summary!,
                        ],
                      ],
                    ),
                  ),
                  const JevSwipeButton(),
                ],
              ),
              if (details != null) ...[
                const SizedBox(height: 14),
                details!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What a metal's badge says. Gold without a karat says so, because its value
/// is then only a guess.
String? finenessOf(Map<String, dynamic> metal) =>
    formatFineness(
        karat: metal['karat'] as num?, purity: metal['purity'] as num?) ??
    ('${metal['type']}'.toLowerCase() == 'gold' ? 'No karat' : null);
