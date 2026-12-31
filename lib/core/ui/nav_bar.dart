import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/typography.dart';

enum JevTab { home, addEntry, settings }

/// The bar at the bottom of the main pages.
class JevNavBar extends StatelessWidget {
  final JevTab current;

  /// Called for any tab except the current one.
  final ValueChanged<JevTab> onSelected;

  const JevNavBar({super.key, required this.current, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    Widget tab(JevTab tab, IconData icon, String label) {
      final colors = context.jevColors;
      final color = tab == current ? colors.accentText : colors.text;
      return Expanded(
        child: InkWell(
          onTap: tab == current ? null : () => onSelected(tab),
          borderRadius: BorderRadius.circular(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 2),
              Text(label, style: context.jevText.caption.copyWith(color: color)),
            ],
          ),
        ),
      );
    }

    return BottomAppBar(
      color: context.jevColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: SizedBox(
        height: 55,
        child: Row(
          children: [
            tab(JevTab.home, Icons.home_outlined, 'Home'),
            tab(JevTab.addEntry, Icons.add_outlined, 'Add Entry'),
            tab(JevTab.settings, Icons.settings_outlined, 'Settings'),
          ],
        ),
      ),
    );
  }
}
