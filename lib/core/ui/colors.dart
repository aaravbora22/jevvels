import 'package:flutter/material.dart';

/// Every colour in the app, in a dark and a light version.
@immutable
class JevColors extends ThemeExtension<JevColors> {
  /// Page background.
  final Color background;

  /// Cards and fields, sitting on [background].
  final Color surface;

  /// Chips and empty photo boxes, sitting on [surface].
  final Color chip;

  final Color text;
  final Color textMuted;

  /// Brand gold, for filled areas and outlines.
  final Color accent;

  /// Gold for text and icons. Darker in light mode, to stay readable.
  final Color accentText;

  /// Text and icons on [accent].
  final Color onAccent;

  /// Plum, for emphasis on [accent].
  final Color onAccentStrong;

  /// Errors and destructive actions, as text, icons or outlines.
  final Color danger;

  /// Filled destructive areas, always with white text.
  final Color dangerFill;

  const JevColors({
    required this.background,
    required this.surface,
    required this.chip,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.onAccentStrong,
    required this.danger,
    required this.dangerFill,
  });

  static const dark = JevColors(
    background: Color(0xFF272424),
    surface: Color(0xFF2C2B2B),
    chip: Color(0xFF3A2F2F),
    text: Colors.white,
    textMuted: Color(0xFFB8B8B8),
    accent: Color(0xFFB99750),
    accentText: Color(0xFFB99750),
    onAccent: Colors.white,
    onAccentStrong: Color(0xFF47143D),
    danger: Color(0xFFFF7070),
    dangerFill: Color(0xFFC62828),
  );

  static const light = JevColors(
    background: Color(0xFFFAF7F2),
    surface: Colors.white,
    chip: Color(0xFFF3EADA),
    text: Color(0xFF272424),
    textMuted: Color(0xFF6B6262),
    accent: Color(0xFFB99750),
    accentText: Color(0xFF80632A),
    onAccent: Colors.white,
    onAccentStrong: Color(0xFF47143D),
    danger: Color(0xFFC62828),
    dangerFill: Color(0xFFC62828),
  );

  static JevColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  JevColors copyWith() => this;

  @override
  JevColors lerp(JevColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return JevColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      chip: mix(chip, other.chip),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      accent: mix(accent, other.accent),
      accentText: mix(accentText, other.accentText),
      onAccent: mix(onAccent, other.onAccent),
      onAccentStrong: mix(onAccentStrong, other.onAccentStrong),
      danger: mix(danger, other.danger),
      dangerFill: mix(dangerFill, other.dangerFill),
    );
  }
}

/// The colour that stands for a metal in bars and dots, never in text.
Color jevMetalColor(String metal) => switch (metal.toLowerCase()) {
      'gold' => const Color(0xFFD4A93A),
      'silver' => const Color(0xFFA9B0B8),
      'platinum' => const Color(0xFF7C93A8),
      'copper' => const Color(0xFFB8693D),
      'zinc' => const Color(0xFF7D8471),
      _ => const Color(0xFF9A7AA0),
    };

extension JevColorsContext on BuildContext {
  JevColors get jevColors {
    final theme = Theme.of(this);
    return theme.extension<JevColors>() ?? JevColors.of(theme.brightness);
  }
}
