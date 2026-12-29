import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

abstract final class ClicksoneColors {
  static const background = Color(0xFF100D20);
  static const purple = Color(0xFF6732FF);
  static const purpleDark = Color(0xFF261264);
  static const purpleSoft = Color(0xFFF5F1FF);
  static const text = Color(0xFF151126);
  static const mutedText = Color(0xFF8D879D);
  static const border = Color(0xFFE6DEFF);
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0B0918),
      Color(0xFF17102F),
      Color(0xFF2A1855),
      Color(0xFF0B0918),
    ],
    stops: [0, 0.38, 0.7, 1],
  );

  /// Dark header of the app pages (Messages, Profile, chat, Settings):
  /// a purple glow in the middle fading to near black, as in Figma.
  static const pageHeaderGradient = RadialGradient(
    center: Alignment(0, -0.4),
    radius: 1.15,
    colors: [Color(0xFF2E1A78), Color(0xFF1B1245), Color(0xFF100D20)],
    stops: [0, 0.6, 1],
  );

  /// Dark auth header. Straight bottom edge, as in Figma; the white card
  /// below brings its own rounded top.
  static const headerDecoration = BoxDecoration(gradient: headerGradient);
}

/// The profile header, progress and selected navigation share the brand blend.
const brandGradient = LinearGradient(
  colors: [Color(0xFF6C19FF), Color(0xFFA217EB), Color(0xFFFF0094)],
);

abstract final class ClicksoneTheme {
  static final light = _theme(AppColors.light);
  static final dark = _theme(AppColors.dark);

  static ThemeData _theme(AppColors colors) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: colors.primary,
          brightness: colors.brightness,
        ).copyWith(
          primary: colors.accentText,
          onPrimary: colors.isDark ? colors.background : colors.onPrimary,
          primaryContainer: colors.primarySoft,
          onPrimaryContainer: colors.text,
          surface: colors.surface,
          surfaceContainer: colors.surfaceMuted,
          surfaceContainerLow: colors.surface,
          surfaceContainerHigh: colors.surfaceMuted,
          onSurface: colors.text,
          onSurfaceVariant: colors.mutedText,
          outline: colors.border,
          outlineVariant: colors.border,
          error: colors.danger,
          surfaceTint: Colors.transparent,
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.background,
      fontFamily: 'Arial',
      visualDensity: VisualDensity.standard,
      extensions: [colors],
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: colors.text,
        displayColor: colors.text,
      ),
      dividerColor: colors.border,
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
      ),
      iconTheme: IconThemeData(color: colors.accentText),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.isDark
              ? const Color(0xFF7537DC)
              : colors.primary,
          foregroundColor: Colors.white,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.field,
        prefixIconColor: colors.accentText,
        suffixIconColor: colors.accentText,
        hintStyle: TextStyle(color: colors.mutedText),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
