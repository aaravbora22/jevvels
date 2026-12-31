import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/theme.dart';
import 'package:jevvels/core/ui/typography.dart';

/// Slides left to show Edit and Delete. Put a [JevSwipeButton] in [child], so
/// people who don't know the swipe find them too. Inside a [JevSwipeGroup]
/// only one is open at a time.
class JevSwipeActions extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Widget child;

  const JevSwipeActions({
    super.key,
    required this.onEdit,
    required this.onDelete,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return Slidable(
      groupTag: JevSwipeGroup,
      endActionPane: ActionPane(
        motion: const BehindMotion(),
        extentRatio: 0.48,
        children: [
          _action(context, 'Edit', Icons.edit_outlined, colors.accent,
              colors.onAccent, onEdit),
          _action(context, 'Delete', Icons.delete_outline, colors.dangerFill,
              Colors.white, onDelete),
        ],
      ),
      child: child,
    );
  }

  Widget _action(BuildContext context, String label, IconData icon, Color fill,
      Color ink, VoidCallback onPressed) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(JevRadius.card),
          clipBehavior: Clip.antiAlias,
          child: Builder(
            builder: (context) => Semantics(
              button: true,
              child: InkWell(
                onTap: () {
                  Slidable.of(context)?.close();
                  onPressed();
                },
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(icon, color: ink),
                      Text(label,
                          style: context.jevText.small.copyWith(color: ink)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens and closes the [JevSwipeActions] around it.
class JevSwipeButton extends StatelessWidget {
  const JevSwipeButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Edit or delete',
        alignment: Alignment.topRight,
        padding: EdgeInsets.zero,
        icon: Icon(Icons.more_horiz, color: context.jevColors.textMuted),
        onPressed: () {
          final slider = Slidable.of(context);
          if (slider == null) return;
          slider.ratio == 0 ? slider.openEndActionPane() : slider.close();
        },
      );
}

/// Closes an open [JevSwipeActions] when another one opens.
class JevSwipeGroup extends StatelessWidget {
  final Widget child;
  const JevSwipeGroup({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SlidableAutoCloseBehavior(child: child);
}
