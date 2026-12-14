import 'package:material_ui/material_ui.dart';

/// Tankful's visual language: "Night Drive".
///
/// Material 3 Expressive foundations (bold color, big shapes, springy motion,
/// emphasized type) dressed as a car's instrument cluster: a deep midnight
/// canvas, one electric "volt" accent for anything good, ember for anything
/// that needs attention, and aqua for information.
abstract final class Palette {
  static const volt = Color(0xFFD7FF3C);
  static const voltDeep = Color(0xFF4C6500);
  static const ember = Color(0xFFFF7A45);
  static const emberDeep = Color(0xFFB3401A);
  static const aqua = Color(0xFF45D9FF);
  static const aquaDeep = Color(0xFF00708C);
  static const midnight = Color(0xFF0A0C10);
}

/// Extra semantic colors the stock ColorScheme has no slot for.
@immutable
class TankfulColors extends ThemeExtension<TankfulColors> {
  const TankfulColors({
    required this.good,
    required this.warn,
    required this.info,
    required this.gaugeTrack,
    required this.gaugeStart,
    required this.gaugeEnd,
    required this.heroTop,
    required this.heroBottom,
    required this.onAccent,
  });

  final Color good;
  final Color warn;
  final Color info;
  final Color gaugeTrack;
  final Color gaugeStart;
  final Color gaugeEnd;
  final Color heroTop;
  final Color heroBottom;

  /// Text/icon color on top of [good] (the volt accent).
  final Color onAccent;

  static TankfulColors of(BuildContext context) =>
      Theme.of(context).extension<TankfulColors>()!;

  @override
  TankfulColors copyWith() => this;

  @override
  TankfulColors lerp(TankfulColors? other, double t) {
    if (other == null) return this;
    return TankfulColors(
      good: Color.lerp(good, other.good, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      info: Color.lerp(info, other.info, t)!,
      gaugeTrack: Color.lerp(gaugeTrack, other.gaugeTrack, t)!,
      gaugeStart: Color.lerp(gaugeStart, other.gaugeStart, t)!,
      gaugeEnd: Color.lerp(gaugeEnd, other.gaugeEnd, t)!,
      heroTop: Color.lerp(heroTop, other.heroTop, t)!,
      heroBottom: Color.lerp(heroBottom, other.heroBottom, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

abstract final class TankfulTheme {
  static const display = 'SpaceGrotesk';
  static const body = 'Inter';

  /// Numbers that change in place (odometers, gauges) need equal-width digits.
  static const tabular = [FontFeature.tabularFigures()];

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Palette.volt,
      onPrimary: Color(0xFF141A00),
      primaryContainer: Color(0xFF2B3500),
      onPrimaryContainer: Color(0xFFE9FF9A),
      secondary: Palette.ember,
      onSecondary: Color(0xFF2A0E00),
      // M3 uses secondaryContainer for tonal and "selected" states; keep those
      // on-brand (lime) and reserve ember for warnings.
      secondaryContainer: Color(0xFF2B3500),
      onSecondaryContainer: Color(0xFFE9FF9A),
      tertiary: Palette.aqua,
      onTertiary: Color(0xFF00222B),
      tertiaryContainer: Color(0xFF0B3340),
      onTertiaryContainer: Color(0xFFB4EEFF),
      error: Color(0xFFFF5D73),
      onError: Color(0xFF2B0008),
      surface: Palette.midnight,
      onSurface: Color(0xFFF1F3F7),
      onSurfaceVariant: Color(0xFF98A1B3),
      surfaceContainerLowest: Color(0xFF07080B),
      surfaceContainerLow: Color(0xFF101319),
      surfaceContainer: Color(0xFF151921),
      surfaceContainerHigh: Color(0xFF1C212B),
      surfaceContainerHighest: Color(0xFF242A36),
      outline: Color(0xFF3A4252),
      outlineVariant: Color(0xFF262C38),
      inverseSurface: Color(0xFFF1F3F7),
      onInverseSurface: Color(0xFF151921),
      inversePrimary: Palette.voltDeep,
      shadow: Colors.black,
      scrim: Colors.black,
    );
    return _build(
      scheme,
      const TankfulColors(
        good: Palette.volt,
        warn: Palette.ember,
        info: Palette.aqua,
        gaugeTrack: Color(0xFF232935),
        gaugeStart: Palette.aqua,
        gaugeEnd: Palette.volt,
        heroTop: Color(0xFF1A2030),
        heroBottom: Color(0xFF0E1117),
        onAccent: Color(0xFF141A00),
      ),
    );
  }

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Palette.voltDeep,
      onPrimary: Colors.white,
      primaryContainer: Palette.volt,
      onPrimaryContainer: Color(0xFF141A00),
      secondary: Palette.emberDeep,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE6F5A8),
      onSecondaryContainer: Color(0xFF1B2400),
      tertiary: Palette.aquaDeep,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFC4F1FF),
      onTertiaryContainer: Color(0xFF00222B),
      error: Color(0xFFBA1A2E),
      onError: Colors.white,
      surface: Color(0xFFF5F6F1),
      onSurface: Color(0xFF13150F),
      onSurfaceVariant: Color(0xFF5B6155),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFFBFBF8),
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Color(0xFFECEEE6),
      surfaceContainerHighest: Color(0xFFE3E6DB),
      outline: Color(0xFFBFC5B5),
      outlineVariant: Color(0xFFDDE1D4),
      inverseSurface: Color(0xFF1C2026),
      onInverseSurface: Color(0xFFF1F3F7),
      inversePrimary: Palette.volt,
      shadow: Colors.black,
      scrim: Colors.black,
    );
    return _build(
      scheme,
      const TankfulColors(
        good: Color(0xFF5E8000),
        warn: Palette.emberDeep,
        info: Palette.aquaDeep,
        gaugeTrack: Color(0xFFE4E7DC),
        gaugeStart: Color(0xFF00A5CF),
        gaugeEnd: Color(0xFF8BC400),
        heroTop: Color(0xFF1A2030),
        heroBottom: Color(0xFF0E1117),
        onAccent: Color(0xFF141A00),
      ),
    );
  }

  static ThemeData _build(ColorScheme scheme, TankfulColors colors) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: body,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
    );
    final t = base.textTheme;
    TextStyle? d(TextStyle? s, FontWeight w, {double? spacing}) => s?.copyWith(
          fontFamily: display,
          fontWeight: w,
          letterSpacing: spacing,
        );
    final text = t.copyWith(
      displayLarge: d(t.displayLarge, FontWeight.w700, spacing: -2),
      displayMedium: d(t.displayMedium, FontWeight.w700, spacing: -1.5),
      displaySmall: d(t.displaySmall, FontWeight.w700, spacing: -1),
      headlineLarge: d(t.headlineLarge, FontWeight.w700, spacing: -0.8),
      headlineMedium: d(t.headlineMedium, FontWeight.w700, spacing: -0.5),
      headlineSmall: d(t.headlineSmall, FontWeight.w700, spacing: -0.3),
      titleLarge: d(t.titleLarge, FontWeight.w700, spacing: -0.2),
      titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    final fieldRadius = BorderRadius.circular(20);
    return base.copyWith(
      textTheme: text,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        clipBehavior: Clip.antiAlias,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.brightness == Brightness.dark
            ? scheme.primary
            : scheme.primaryContainer,
        foregroundColor: colors.onAccent,
        elevation: 0,
        highlightElevation: 0,
        extendedTextStyle: text.titleMedium?.copyWith(
          fontFamily: display,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 60),
          shape: const StadiumBorder(),
          backgroundColor: scheme.brightness == Brightness.dark
              ? scheme.primary
              : scheme.primaryContainer,
          foregroundColor: colors.onAccent,
          textStyle: text.titleMedium?.copyWith(
            fontFamily: display,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outline),
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.brightness == Brightness.dark
              ? scheme.primary
              : scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.brightness == Brightness.dark
            ? scheme.primary
            : scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        height: 76,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? colors.onAccent
                  : scheme.onSurfaceVariant,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) =>
            text.labelMedium?.copyWith(
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant,
            )),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide.none),
        enabledBorder:
            OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colors.good, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        floatingLabelStyle: TextStyle(color: scheme.onSurfaceVariant),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
              ? (scheme.brightness == Brightness.dark ? scheme.primary : scheme.primaryContainer)
              : Colors.transparent),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? colors.onAccent : scheme.onSurface),
          iconColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? colors.onAccent : scheme.onSurfaceVariant),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? colors.onAccent : scheme.outline),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
            ? (scheme.brightness == Brightness.dark ? scheme.primary : scheme.primaryContainer)
            : scheme.surfaceContainerHighest),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        actionTextColor: scheme.brightness == Brightness.dark ? Palette.voltDeep : Palette.volt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.brightness == Brightness.dark
            ? scheme.primary
            : scheme.primaryContainer,
        checkmarkColor: colors.onAccent,
        labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
