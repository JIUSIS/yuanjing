import 'package:flutter/material.dart';

class AppPalette {
  static const primary = Color(0xFF1F7FC4);
  static const primaryStrong = Color(0xFF155F98);
  static const canvas = Color(0xFFF3F8FF);
  static const surface = Colors.white;
  static const surfaceSoft = Color(0xFFF8FBFF);
  static const primarySoft = Color(0xFFE8F4FF);
  static const border = Color(0xFFDCEBFA);
  static const borderStrong = Color(0xFFBBD9F3);
  static const text = Color(0xFF172033);
  static const textMuted = Color(0xFF66758A);
}

class AppRadii {
  static const card = BorderRadius.all(Radius.circular(8));
  static const chip = BorderRadius.all(Radius.circular(6));
}

ThemeData buildAppTheme() {
  const seed = AppPalette.primary;
  final colorScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppPalette.primary,
    primaryContainer: AppPalette.primarySoft,
    onPrimaryContainer: AppPalette.primaryStrong,
    surface: AppPalette.surface,
    surfaceContainerLowest: AppPalette.surface,
    surfaceContainerLow: AppPalette.surfaceSoft,
    surfaceContainerHighest: AppPalette.primarySoft,
    outline: AppPalette.border,
    outlineVariant: AppPalette.borderStrong,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppPalette.canvas,
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      backgroundColor: AppPalette.canvas,
      foregroundColor: AppPalette.text,
      titleTextStyle: TextStyle(
        color: AppPalette.text,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppPalette.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.card,
        side: BorderSide(color: AppPalette.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      backgroundColor: AppPalette.surface,
      elevation: 0,
      indicatorColor: AppPalette.primarySoft,
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: AppRadii.card,
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        return TextStyle(
          color: states.contains(WidgetState.selected)
              ? AppPalette.primaryStrong
              : AppPalette.textMuted,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
        );
      }),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.card),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        side: const BorderSide(color: AppPalette.borderStrong),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.card),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppPalette.primaryStrong,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.card),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.surface,
      border: OutlineInputBorder(
        borderRadius: AppRadii.card,
        borderSide: BorderSide(color: AppPalette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadii.card,
        borderSide: BorderSide(color: AppPalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.card,
        borderSide: BorderSide(color: AppPalette.primary, width: 1.4),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppPalette.surface,
      selectedColor: AppPalette.primarySoft,
      side: BorderSide(color: AppPalette.border),
      shape: RoundedRectangleBorder(borderRadius: AppRadii.chip),
      labelStyle: TextStyle(fontWeight: FontWeight.w700),
      showCheckmark: false,
    ),
    dividerTheme: const DividerThemeData(
      color: AppPalette.border,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      iconColor: AppPalette.primaryStrong,
      textColor: AppPalette.text,
    ),
  );
}
