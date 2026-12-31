import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/buttons.dart';
import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/typography.dart';

/// Asks a yes/no question. Returns true only if the user confirms.
Future<bool> showJevConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  IconData? icon,
  bool danger = false,
  bool dismissible = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: dismissible,
    builder: (context) => Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 48, color: context.jevColors.accentText),
              const SizedBox(height: 16),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.jevText.heading
                  .copyWith(color: context.jevColors.accentText),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.jevText.body,
            ),
            const SizedBox(height: 24),
            JevButton(
              label: confirmLabel,
              kind: danger ? JevButtonKind.danger : JevButtonKind.primary,
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
            JevButton(
              label: cancelLabel,
              kind: JevButtonKind.outlined,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// Shows a short message at the bottom, replacing any earlier one.
void showJevMessage(BuildContext context, String message,
    {bool error = false}) {
  final style = context.jevText.body;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: error ? context.jevColors.dangerFill : null,
      content: Text(
        message,
        style: error ? style.copyWith(color: Colors.white) : style,
      ),
    ));
}
