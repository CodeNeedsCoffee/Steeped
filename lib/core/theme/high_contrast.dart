import 'package:flutter/material.dart';

/// The same theme with plain black or white behind, full-strength text and
/// visible outlines.
ThemeData highContrast(ThemeData theme) {
  final dark = theme.colorScheme.brightness == Brightness.dark;
  final back = dark ? Colors.black : Colors.white;
  final ink = dark ? Colors.white : Colors.black;
  final accent = dark ? const Color(0xFFFFE08A) : const Color(0xFF00337A);
  final scheme = theme.colorScheme.copyWith(
    surface: back,
    onSurface: ink,
    onSurfaceVariant: ink,
    primary: accent,
    onPrimary: back,
    secondaryContainer: accent,
    onSecondaryContainer: back,
    surfaceContainerLow: back,
    surfaceContainer: back,
    surfaceContainerHigh: back,
    surfaceContainerHighest: back,
    outline: ink,
    outlineVariant: ink,
    error: dark ? const Color(0xFFFF9A92) : const Color(0xFF9B0000),
  );
  return theme.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: back,
    textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
    dividerTheme: DividerThemeData(color: ink, thickness: 1.5),
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor: back,
      foregroundColor: ink,
    ),
    cardTheme: theme.cardTheme.copyWith(
      color: back,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: ink),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}
