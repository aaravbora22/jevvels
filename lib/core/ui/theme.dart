import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/typography.dart';

/// Corner radii.
abstract final class JevRadius {
  static const field = 10.0;
  static const card = 16.0;
}

SystemUiOverlayStyle jevStatusBar(Brightness brightness) =>
    brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

ThemeData jevTheme(Brightness brightness) {
  final colors = JevColors.of(brightness);
  final text = JevText(colors.text);

  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderSide: BorderSide(color: color, width: width),
        borderRadius: BorderRadius.circular(JevRadius.field),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    extensions: [colors],
    fontFamily: 'Main Font',
    textTheme: text.textTheme,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: brightness,
    ).copyWith(
      primary: colors.accent,
      onPrimary: colors.onAccent,
      secondaryContainer: colors.accent,
      onSecondaryContainer: colors.onAccent,
      surface: colors.background,
      onSurface: colors.text,
      onSurfaceVariant: colors.textMuted,
      outline: colors.accent,
      error: colors.danger,
      onError: Colors.white,
    ),
    iconTheme: IconThemeData(color: colors.accentText),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: colors.accentText),
    dividerTheme: DividerThemeData(color: colors.accent, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      titleTextStyle: text.pageTitle.copyWith(color: colors.accentText),
      iconTheme: IconThemeData(color: colors.accentText),
      actionsIconTheme: IconThemeData(color: colors.accentText),
      systemOverlayStyle: jevStatusBar(brightness),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(JevRadius.card),
      ),
      titleTextStyle: text.title.copyWith(color: colors.accentText),
      contentTextStyle: text.body,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.accentText,
        textStyle: text.bodyStrong,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.accent,
      foregroundColor: colors.onAccent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.chip,
      contentTextStyle: text.body,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      hintStyle: text.body.copyWith(color: colors.textMuted),
      errorStyle: text.small.copyWith(color: colors.danger),
      errorMaxLines: 2,
      enabledBorder: border(colors.accent),
      focusedBorder: border(colors.accent, 2),
      errorBorder: border(colors.danger),
      focusedErrorBorder: border(colors.danger, 2),
    ),
  );
}
