import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';

/// Main Font is a variable font whose default weight is its thinnest, and
/// Flutter doesn't move that by itself: `fontWeight` alone leaves text thin.
/// So always start from a style made here, never from a bare TextStyle.
TextStyle jevTextStyle(double size, FontWeight weight, {Color? color}) {
  return TextStyle(
    fontFamily: 'Main Font',
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    color: color,
  );
}

/// The app's text styles, largest first. Change the colour with `copyWith`.
class JevText {
  final Color color;
  const JevText(this.color);

  /// Big money amounts.
  TextStyle get display => jevTextStyle(36, FontWeight.w700, color: color);
  TextStyle get pageTitle => jevTextStyle(30, FontWeight.w700, color: color);
  TextStyle get heading => jevTextStyle(24, FontWeight.w600, color: color);
  TextStyle get title => jevTextStyle(20, FontWeight.w600, color: color);
  TextStyle get subtitle => jevTextStyle(18, FontWeight.w600, color: color);

  /// Field labels, typed text and buttons.
  TextStyle get bodyStrong => jevTextStyle(16, FontWeight.w600, color: color);
  TextStyle get body => jevTextStyle(16, FontWeight.w500, color: color);
  TextStyle get small => jevTextStyle(14, FontWeight.w500, color: color);
  TextStyle get caption => jevTextStyle(12, FontWeight.w500, color: color);

  /// The same styles for Flutter's own widgets.
  TextTheme get textTheme => TextTheme(
        displayLarge: display,
        displayMedium: display,
        displaySmall: display,
        headlineLarge: pageTitle,
        headlineMedium: pageTitle,
        headlineSmall: heading,
        titleLarge: title,
        titleMedium: bodyStrong,
        titleSmall: small,
        bodyLarge: body,
        bodyMedium: small,
        bodySmall: caption,
        labelLarge: bodyStrong,
        labelMedium: caption,
        labelSmall: caption,
      );
}

extension JevTextContext on BuildContext {
  JevText get jevText => JevText(jevColors.text);
}
