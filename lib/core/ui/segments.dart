import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/typography.dart';

/// A full-width switch between a few choices.
class JevSegments<T> extends StatelessWidget {
  const JevSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
  });

  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
        expandedInsets: EdgeInsets.zero,
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          textStyle: context.jevText.small,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        ),
        segments: segments,
        selected: {selected},
        onSelectionChanged: (choice) => onSelected(choice.single),
      );
}

typedef JevOption<T> = ({T value, String label, IconData icon});

/// A slim full-width switch, with a gold pill that slides to the choice.
class JevSlidingSwitch<T> extends StatelessWidget {
  const JevSlidingSwitch({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<JevOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  static const _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final index = options.indexWhere((o) => o.value == selected);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: colors.chip,
        shape: const StadiumBorder(),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: _duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment(
                options.length < 2 ? 0 : index / (options.length - 1) * 2 - 1,
                0),
            child: FractionallySizedBox(
              widthFactor: 1 / options.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.accent,
                  shape: const StadiumBorder(),
                  shadows: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in options)
                Expanded(child: _option(context, option)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, JevOption<T> option) {
    final colors = context.jevColors;
    final isSelected = option.value == selected;
    final ink = isSelected ? colors.onAccent : colors.textMuted;
    return _Choice(
      selected: isSelected,
      onTap: () => onSelected(option.value),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 8,
          children: [
            Icon(option.icon, size: 18, color: ink),
            AnimatedDefaultTextStyle(
              duration: _duration,
              style: context.jevText.bodyStrong.copyWith(color: ink),
              child: Text(option.label),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small quiet pills for a side setting, such as a chart's time range.
class JevPills<T> extends StatelessWidget {
  const JevPills({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  /// Each choice with its label.
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final MapEntry(key: value, value: label) in options.entries)
          Flexible(
            child: _Choice(
              selected: value == selected,
              onTap: () => onSelected(value),
              // The space around the pill can be tapped too
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: ShapeDecoration(
                    color: value == selected
                        ? colors.chip
                        : colors.chip.withValues(alpha: 0),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: context.jevText.small.copyWith(
                      color: value == selected
                          ? colors.accentText
                          : colors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One tappable choice out of several, also for screen readers.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          inMutuallyExclusiveGroup: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Center(widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      );
}
