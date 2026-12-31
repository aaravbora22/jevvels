import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/theme.dart';
import 'package:jevvels/core/ui/typography.dart';

enum JevButtonKind { primary, outlined, danger, dangerOutlined }

/// The app's main button. While [loading] it shows a spinner and can't be
/// pressed.
class JevButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final JevButtonKind kind;
  final IconData? icon;
  final bool loading;

  const JevButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = JevButtonKind.primary,
    this.icon,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final (Color fill, Color ink, Color? outline) = switch (kind) {
      JevButtonKind.primary => (colors.accent, colors.onAccent, null),
      JevButtonKind.outlined => (
          Colors.transparent,
          colors.accentText,
          colors.accent
        ),
      JevButtonKind.danger => (colors.dangerFill, Colors.white, null),
      JevButtonKind.dangerOutlined => (
          Colors.transparent,
          colors.danger,
          colors.danger
        ),
    };

    return ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: ink,
        disabledBackgroundColor: fill.withValues(alpha: fill.a * 0.6),
        disabledForegroundColor: ink,
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: context.jevText.bodyStrong,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: outline == null ? null : BorderSide(color: outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(JevRadius.field),
        ),
      ),
      child: loading
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(color: ink, strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: ink),
                  const SizedBox(width: 8),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
    );
  }
}

/// A square picture button with a label under it.
class JevIconTile extends StatelessWidget {
  final String iconPath;
  final String label;
  final VoidCallback? onPressed;

  const JevIconTile({
    super.key,
    required this.iconPath,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return GestureDetector(
      onTap: onPressed,
      child: Column(
        children: [
          Container(
            height: 90,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(JevRadius.field),
              border: Border.all(color: colors.accent, width: 2),
            ),
            child: Center(
              child: Image.asset(iconPath, color: colors.accentText),
            ),
          ),
          const SizedBox(height: 5),
          Text(label, style: context.jevText.subtitle),
        ],
      ),
    );
  }
}
