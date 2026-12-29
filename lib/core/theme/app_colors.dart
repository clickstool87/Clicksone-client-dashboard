import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The app's colours for light and dark mode.
///
/// Screens read them with `context.colors`, for example
/// `color: context.colors.text`, instead of a fixed colour such as
/// `ClicksoneColors.text` or `Colors.white`. The value then follows the
/// mode the user picked.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.field,
    required this.border,
    required this.text,
    required this.mutedText,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.header,
    required this.onHeader,
    required this.success,
    required this.warning,
    required this.danger,
    required this.shadow,
  });

  final Brightness brightness;

  /// Page background, e.g. under the list on Messages.
  final Color background;

  /// Cards, sheets and the bottom navigation bar.
  final Color surface;

  /// Slightly tinted surface, e.g. the delivery box or a selected row.
  final Color surfaceMuted;

  /// Text field fill.
  final Color field;
  final Color border;
  final Color text;
  final Color mutedText;

  /// Brand purple: buttons, selected tab, links.
  final Color primary;

  /// Light purple background behind purple text or icons.
  final Color primarySoft;

  /// Text and icons on [primary].
  final Color onPrimary;

  /// The dark headers with the purple glow. They stay dark in both modes.
  final Color header;
  final Color onHeader;

  final Color success;
  final Color warning;
  final Color danger;
  final Color shadow;

  bool get isDark => brightness == Brightness.dark;

  Color readableStatus(Color color) =>
      isDark ? Color.lerp(color, Colors.white, 0.42)! : color;

  Color get chat => isDark ? const Color(0xFF110B23) : const Color(0xFFF7F2FD);
  Color get receivedBubble => isDark ? const Color(0xFF302046) : surface;
  Color get quote => isDark ? const Color(0xFF432B5E) : const Color(0xFFF3ECFC);

  LinearGradient get sentGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark
        ? const [Color(0xFF6928DD), Color(0xFF5011BB)]
        : const [Color(0xFF800BEB), Color(0xFF6414D6)],
  );

  /// Purple for text, links and small icons. In dark mode it is lighter so
  /// it can be read on dark cards; in light mode it is the brand purple.
  Color get accentText => isDark ? const Color(0xFFD0B0FF) : primary;

  /// A faint outline for cards in dark mode, where shadows can't be seen.
  /// Nothing in light mode (its cards use shadows, as in Figma).
  Color get edge => isDark ? const Color(0x1AFFFFFF) : const Color(0x00FFFFFF);

  /// [edge] as a side for `RoundedRectangleBorder` / `Border`.
  BorderSide get edgeSide => isDark ? BorderSide(color: edge) : BorderSide.none;

  /// [edge] as a box border; null in light mode, so layouts don't move.
  Border? get edgeBorder => isDark ? Border.all(color: edge) : null;

  /// Status bar icons that stay readable on [background].
  SystemUiOverlayStyle get statusBar =>
      isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;

  /// Colours from the Figma file (light mode).
  static const light = AppColors(
    brightness: Brightness.light,
    background: Color(0xFFF0EAFB),
    surface: Colors.white,
    surfaceMuted: Color(0xFFF4EEFC),
    field: Color(0xFFF4EEFC),
    border: Color(0xFFE7DEF5),
    text: Color(0xFF22143D),
    mutedText: Color(0xFF5E5273),
    primary: Color(0xFF6732FF),
    primarySoft: Color(0xFFF4EEFC),
    onPrimary: Colors.white,
    header: Color(0xFF100D20),
    onHeader: Colors.white,
    success: Color(0xFF008353),
    warning: Color(0xFFFFA62B),
    danger: Color(0xFFE5484D),
    shadow: Color(0x1A261264),
  );

  /// Dark mode: a deep, near-black navy with cards that stand out from
  /// it, brighter text and a slightly brighter brand purple.
  static const dark = AppColors(
    brightness: Brightness.dark,
    background: Color(0xFF100A20),
    surface: Color(0xFF1B142E),
    surfaceMuted: Color(0xFF29203C),
    field: Color(0xFF302443),
    border: Color(0xFF3C2C54),
    text: Color(0xFFFBF7FF),
    mutedText: Color(0xFFC6B6DE),
    primary: Color(0xFFA77AFF),
    primarySoft: Color(0xFF38244F),
    onPrimary: Colors.white,
    header: Color(0xFF100D20),
    onHeader: Colors.white,
    success: Color(0xFF4CD39A),
    warning: Color(0xFFFFB648),
    danger: Color(0xFFFF6B6F),
    shadow: Color(0x99000000),
  );

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? field,
    Color? border,
    Color? text,
    Color? mutedText,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? header,
    Color? onHeader,
    Color? success,
    Color? warning,
    Color? danger,
    Color? shadow,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      field: field ?? this.field,
      border: border ?? this.border,
      text: text ?? this.text,
      mutedText: mutedText ?? this.mutedText,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      header: header ?? this.header,
      onHeader: onHeader ?? this.onHeader,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      field: mix(field, other.field),
      border: mix(border, other.border),
      text: mix(text, other.text),
      mutedText: mix(mutedText, other.mutedText),
      primary: mix(primary, other.primary),
      primarySoft: mix(primarySoft, other.primarySoft),
      onPrimary: mix(onPrimary, other.onPrimary),
      header: mix(header, other.header),
      onHeader: mix(onHeader, other.onHeader),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// The colours for the current mode. Falls back to light mode when the
  /// app's theme was not built with [AppThemes].
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}
