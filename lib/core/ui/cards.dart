import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/theme.dart';
import 'package:jevvels/core/ui/typography.dart';

/// A card on the page background. [outlined] adds the gold edge, which
/// [quiet] makes faint, for long lists of cards.
class JevCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool outlined;
  final bool quiet;

  const JevCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: 16),
    this.outlined = true,
    this.quiet = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return Card(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: Colors.black26,
      margin: margin,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(JevRadius.card),
        side: outlined
            ? BorderSide(
                color: colors.accent.withValues(alpha: quiet ? 0.3 : 1))
            : BorderSide.none,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The solid gold card on the dashboard. Text on it uses `onAccent`.
class JevGoldCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const JevGoldCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: padding,
      decoration: BoxDecoration(
        color: context.jevColors.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }
}

/// A settings card with an icon, a short explanation and an on/off switch.
class JevSwitchCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const JevSwitchCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return JevCard(
      outlined: false,
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: MergeSemantics(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.chip,
                borderRadius: BorderRadius.circular(JevRadius.field),
              ),
              child: Icon(icon, color: colors.accentText),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.jevText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.jevText.small
                        .copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch.adaptive(
              value: value,
              activeTrackColor: colors.accent,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// A small outlined box for one or more facts.
class JevChip extends StatelessWidget {
  final IconData? icon;
  final List<Widget> children;

  const JevChip({super.key, this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: colors.chip,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (icon != null) Icon(icon, color: colors.accentText, size: 18),
          ...children,
        ],
      ),
    );
  }
}

/// A small filled label, such as a metal's karat.
class JevBadge extends StatelessWidget {
  final String label;
  const JevBadge(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.chip,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.jevText.caption.copyWith(color: colors.accentText),
      ),
    );
  }
}

/// Centred text for a page with nothing to show.
class JevEmptyState extends StatelessWidget {
  final String message;
  const JevEmptyState(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: context.jevText.subtitle
              .copyWith(color: context.jevColors.textMuted),
        ),
      ),
    );
  }
}
