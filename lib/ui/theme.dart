import 'package:flutter/material.dart';

/// Brand colours (light + dark), kept as a theme extension so
/// every widget reads them the same way: `context.colors.out`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.ink,
    required this.mute,
    required this.card,
    required this.line,
    required this.inColor,
    required this.out,
    required this.off,
    required this.warn,
  });

  final Color bg;
  final Color ink;
  final Color mute;
  final Color card;
  final Color line;
  final Color inColor; // "punched in" / primary green
  final Color out; // "punch out" / destructive red
  final Color off; // day off grey-blue
  final Color warn;

  static const light = AppColors(
    bg: Color(0xFFEEF3F0),
    ink: Color(0xFF11231B),
    mute: Color(0xFF5D7066),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFD5E0D9),
    inColor: Color(0xFF1D6B47),
    out: Color(0xFFB3412F),
    off: Color(0xFF5A6B7D),
    warn: Color(0xFFB7791F),
  );

  static const dark = AppColors(
    bg: Color(0xFF0E1A14),
    ink: Color(0xFFE8F1EC),
    mute: Color(0xFF93A79B),
    card: Color(0xFF16261E),
    line: Color(0xFF26392F),
    inColor: Color(0xFF3A9A68),
    out: Color(0xFFD9604B),
    off: Color(0xFF7389A1),
    warn: Color(0xFFD9A441),
  );

  /// Primary colour at low opacity over the card (selected rows, highlights).
  Color tint(Color c, [double amount = .12]) =>
      Color.alphaBlend(c.withAlpha((amount * 255).round()), card);

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      t < .5 ? this : (other as AppColors? ?? this);
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.inColor,
        brightness: brightness,
      ).copyWith(
        primary: c.inColor,
        onPrimary: Colors.white,
        error: c.out,
        surface: c.card,
        onSurface: c.ink,
        outline: c.line,
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    dividerColor: c.line,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: shape,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: shape,
        side: BorderSide(color: c.line, width: 1.5),
        foregroundColor: c.ink,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.inColor),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.card,
      indicatorColor: c.tint(c.inColor, .16),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? c.inColor : c.mute,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? c.inColor : c.mute,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
      contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
    ),
    textTheme: Typography.material2021().black.apply(
      bodyColor: c.ink,
      displayColor: c.ink,
    ),
  );
}
