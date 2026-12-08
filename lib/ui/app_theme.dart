import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.paper,
    required this.paperDeep,
    required this.sheet,
    required this.ink,
    required this.mutedInk,
    required this.faintInk,
    required this.rule,
    required this.accent,
    required this.accentSoft,
    required this.sage,
    required this.shadow,
  });

  final Color paper;
  final Color paperDeep;
  final Color sheet;
  final Color ink;
  final Color mutedInk;
  final Color faintInk;
  final Color rule;
  final Color accent;
  final Color accentSoft;
  final Color sage;
  final Color shadow;

  static const light = AppPalette(
    paper: Color(0xFFF5F0E4),
    paperDeep: Color(0xFFEDE6D6),
    sheet: Color(0xFFFBF7EB),
    ink: Color(0xFF252720),
    mutedInk: Color(0xFF67675B),
    faintInk: Color(0xFF69695E),
    rule: Color(0xFFD8D2C1),
    accent: Color(0xFFAE4730),
    accentSoft: Color(0xFFF0D8CE),
    sage: Color(0xFF76816C),
    shadow: Color(0x1A252720),
  );

  static const dark = AppPalette(
    paper: Color(0xFF1D1F1B),
    paperDeep: Color(0xFF171915),
    sheet: Color(0xFF292B25),
    ink: Color(0xFFF3EFE3),
    mutedInk: Color(0xFFBCBAAD),
    faintInk: Color(0xFF929286),
    rule: Color(0xFF44463D),
    accent: Color(0xFFF19A80),
    accentSoft: Color(0xFF4B2E26),
    sage: Color(0xFFA5B19A),
    shadow: Color(0x52000000),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? light;

  @override
  AppPalette copyWith({
    Color? paper,
    Color? paperDeep,
    Color? sheet,
    Color? ink,
    Color? mutedInk,
    Color? faintInk,
    Color? rule,
    Color? accent,
    Color? accentSoft,
    Color? sage,
    Color? shadow,
  }) => AppPalette(
    paper: paper ?? this.paper,
    paperDeep: paperDeep ?? this.paperDeep,
    sheet: sheet ?? this.sheet,
    ink: ink ?? this.ink,
    mutedInk: mutedInk ?? this.mutedInk,
    faintInk: faintInk ?? this.faintInk,
    rule: rule ?? this.rule,
    accent: accent ?? this.accent,
    accentSoft: accentSoft ?? this.accentSoft,
    sage: sage ?? this.sage,
    shadow: shadow ?? this.shadow,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) {
      return this;
    }
    return AppPalette(
      paper: Color.lerp(paper, other.paper, t)!,
      paperDeep: Color.lerp(paperDeep, other.paperDeep, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t)!,
      faintInk: Color.lerp(faintInk, other.faintInk, t)!,
      rule: Color.lerp(rule, other.rule, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light, AppPalette.light);

  static ThemeData dark() => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final base = ThemeData(
      brightness: brightness,
      fontFamily: kIsWeb ? 'Noto Sans SC' : null,
      useMaterial3: true,
      scaffoldBackgroundColor: palette.paper,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.ink,
        onPrimary: palette.paper,
        secondary: palette.accent,
        onSecondary: palette.sheet,
        error: palette.accent,
        onError: palette.sheet,
        surface: palette.sheet,
        onSurface: palette.ink,
        outline: palette.rule,
        shadow: palette.shadow,
      ),
      extensions: [palette],
    );
    final textTheme = base.textTheme
        .apply(
          bodyColor: palette.ink,
          displayColor: palette.ink,
          fontFamilyFallback: const [
            if (kIsWeb) 'Noto Sans SC',
            'PingFang SC',
            'Hiragino Sans GB',
            'Microsoft YaHei',
            'Noto Sans CJK SC',
          ],
        )
        .copyWith(
          displayLarge: base.textTheme.displayLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -1.8,
            height: 1.05,
          ),
          headlineLarge: base.textTheme.headlineLarge?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.18,
          ),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.35,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 16,
            height: 1.55,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            height: 1.5,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        );
    return base.copyWith(
      textTheme: textTheme,
      dividerColor: palette.rule,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.sheet,
        hintStyle: TextStyle(color: palette.faintInk),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.rule),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.rule),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.accent, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.ink,
          foregroundColor: palette.paper,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: palette.rule),
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(44, 44),
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: palette.ink,
          minimumSize: const Size(44, 44),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.ink,
        contentTextStyle: TextStyle(color: palette.paper, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.sheet,
        headerBackgroundColor: palette.ink,
        headerForegroundColor: palette.paper,
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.ink;
          }
          return null;
        }),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.paper;
          }
          return palette.ink;
        }),
        todayBorder: BorderSide(color: palette.accent),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

TextStyle numeralStyle(
  BuildContext context, {
  required double size,
  Color? color,
  FontWeight weight = FontWeight.w600,
  double letterSpacing = -2,
}) {
  final palette = AppPalette.of(context);
  return TextStyle(
    fontFamily: 'Fraunces',
    fontFamilyFallback: const ['Georgia', 'Times New Roman'],
    fontSize: size,
    height: 0.98,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    color: color ?? palette.ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

Color modalSurface(BuildContext context) {
  final palette = AppPalette.of(context);
  return Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF15171C)
      : palette.paper;
}
