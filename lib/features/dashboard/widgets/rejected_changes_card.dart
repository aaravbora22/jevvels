import 'package:flutter/material.dart';
import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/database/rejected_changes.dart';
import 'package:jevvels/core/ui/ui.dart';

/// Shown on the dashboard while the server has refused some changes.
class RejectedChangesCard extends StatefulWidget {
  const RejectedChangesCard({super.key});

  @override
  State<RejectedChangesCard> createState() => _RejectedChangesCardState();
}

class _RejectedChangesCardState extends State<RejectedChangesCard> {
  final _changes = RejectedChange.watchAll(db);

  Future<void> _review(List<RejectedChange> changes) async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Not saved online'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'These details are only on this phone. If trying again '
                "doesn't work, delete the entry and add it again.",
              ),
              for (final change in changes) ...[
                const SizedBox(height: 16),
                Text(change.title, style: context.jevText.bodyStrong),
                Text(change.reason, style: context.jevText.small),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
                foregroundColor: context.jevColors.danger),
            child: const Text('Remove'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Try again'),
          ),
        ],
      ),
    );

    if (retry == null) return; // Closed: keep them
    if (retry) {
      await RejectedChange.retry(db, changes);
    } else {
      await RejectedChange.remove(db, changes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RejectedChange>>(
      stream: _changes,
      builder: (context, snapshot) {
        final changes = snapshot.data ?? const [];
        if (changes.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: ListTile(
            onTap: () => _review(changes),
            tileColor: context.jevColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(JevRadius.card),
              side: BorderSide(color: context.jevColors.danger),
            ),
            leading:
                Icon(Icons.warning_amber, color: context.jevColors.danger),
            title: Text(
              changes.length == 1
                  ? "1 detail couldn't be saved online"
                  : "${changes.length} details couldn't be saved online",
              style: context.jevText.bodyStrong,
            ),
            subtitle: Text('Tap to review', style: context.jevText.small),
          ),
        );
      },
    );
  }
}
