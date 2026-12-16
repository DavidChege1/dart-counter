import 'package:flutter/material.dart';

/// The colours of a dartboard: black and cream, with red and green rings.
///
/// Red (`primary`) marks what matters most: whose turn it is and the main
/// button. Green (`tertiary`) marks success: a checkout, a correct score, a
/// win. Everything else stays neutral, so those two stand out. The
/// `...Container` colours are for filling shapes, the plain ones for text.
abstract final class DartTheme {
  static const _red = Color(0xFFC62828);
  static const _green = Color(0xFF1B7A43);
  static const _cream = Color(0xFFF4EFE4);
  static const _ink = Color(0xFF1C1B19);

  static const _dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFFF8A80),
    onPrimary: _ink,
    primaryContainer: _red,
    onPrimaryContainer: Colors.white,
    secondary: Color(0xFFD6CFC0),
    onSecondary: _ink,
    secondaryContainer: Color(0xFF3B3833),
    onSecondaryContainer: _cream,
    tertiary: Color(0xFF6FD39A),
    onTertiary: _ink,
    tertiaryContainer: _green,
    onTertiaryContainer: Colors.white,
    error: Color(0xFFFFB4AB),
    onError: _ink,
    surface: Color(0xFF141413),
    onSurface: _cream,
    onSurfaceVariant: Color(0xFFC6C0B4),
    surfaceContainerLowest: Color(0xFF0E0E0D),
    surfaceContainerLow: Color(0xFF1E1D1C),
    surfaceContainer: Color(0xFF232220),
    surfaceContainerHigh: Color(0xFF2B2A27),
    surfaceContainerHighest: Color(0xFF35332F),
    outline: Color(0xFF99948A),
    outlineVariant: Color(0xFF4A4741),
    inverseSurface: _cream,
    onInverseSurface: _ink,
    inversePrimary: Color(0xFFB71C1C),
  );

  static const _light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFB71C1C),
    onPrimary: Colors.white,
    primaryContainer: _red,
    onPrimaryContainer: Colors.white,
    secondary: Color(0xFF5E584C),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE6DDCA),
    onSecondaryContainer: _ink,
    tertiary: Color(0xFF17683A),
    onTertiary: Colors.white,
    tertiaryContainer: _green,
    onTertiaryContainer: Colors.white,
    error: Color(0xFFA3170F),
    onError: Colors.white,
    surface: Color(0xFFFBF8F1),
    onSurface: _ink,
    onSurfaceVariant: Color(0xFF544F45),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF4EFE4),
    surfaceContainer: Color(0xFFF0EADD),
    surfaceContainerHigh: Color(0xFFEBE4D5),
    surfaceContainerHighest: Color(0xFFE6DECD),
    outline: Color(0xFF746E62),
    outlineVariant: Color(0xFFCFC7B6),
    inverseSurface: _ink,
    onInverseSurface: _cream,
    inversePrimary: Color(0xFFFF8A80),
  );

  static final ThemeData dark = _themeFor(_dark);
  static final ThemeData light = _themeFor(_light);

  static ThemeData _themeFor(ColorScheme colors) => ThemeData(
    colorScheme: colors,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
      ),
    ),
  );
}
