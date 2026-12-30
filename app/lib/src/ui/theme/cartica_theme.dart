import 'package:material_ui/material_ui.dart';

/// Colores de la marca y de los estados (spec 018, seccion 6). Este es el
/// unico archivo de la interfaz que escribe colores a mano.
@immutable
class CarticaColors extends ThemeExtension<CarticaColors> {
  const CarticaColors({
    this.ink = const Color(0xFF1D1512),
    this.muted = const Color(0xFF665B56),
    this.line = const Color(0xFFE8E2DF),
    this.brand = const Color(0xFFD2381C),
    this.brandText = const Color(0xFFA2290F),
    this.brandTint = const Color(0xFFFDEEE9),
    this.surface = const Color(0xFFFFFFFF),
    this.sunken = const Color(0xFFF8F6F5),
    this.warnTint = const Color(0xFFFCE3A6),
    this.warnInk = const Color(0xFF5C3500),
    this.bill = const Color(0xFFF6C445),
    this.billInk = const Color(0xFF3D2300),
    this.ok = const Color(0xFF047857),
    this.okTint = const Color(0xFFE3F4EC),
    this.freeBorder = const Color(0xFFCFC6C1),
    this.disabled = const Color(0xFFE3DCD8),
    this.planElement = const Color(0xFFECE7E4),
  });

  final Color ink;
  final Color muted;
  final Color line;
  final Color brand;
  final Color brandText;
  final Color brandTint;
  final Color surface;
  final Color sunken;
  final Color warnTint;
  final Color warnInk;
  final Color bill;
  final Color billInk;
  final Color ok;
  final Color okTint;
  final Color freeBorder;
  final Color disabled;
  final Color planElement;

  static CarticaColors of(BuildContext context) =>
      Theme.of(context).extension<CarticaColors>() ?? const CarticaColors();

  // Hay un solo tema: no hay nada que copiar ni que mezclar.
  @override
  CarticaColors copyWith() => this;

  @override
  CarticaColors lerp(CarticaColors? other, double t) => other ?? this;
}

/// Desde este ancho la app usa la version ancha: navegacion al costado y
/// dos columnas (plan 018, seccion 1).
const wideBreakpoint = 700.0;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideBreakpoint;

/// Tema unico de la app, con la marca de Cartica (RF-018-01).
/// Donde salen los avisos cortos: nunca encima de los botones de cobrar y
/// enviar. En pantalla ancha abajo a la izquierda; en el celular, [lift]
/// puntos por encima de la barra de abajo.
ThemeData toastTheme(BuildContext context, {double lift = 0}) {
  final theme = Theme.of(context);
  final width = MediaQuery.sizeOf(context).width;
  final wide = isWide(context);
  return theme.copyWith(
    snackBarTheme: theme.snackBarTheme.copyWith(
      behavior: SnackBarBehavior.floating,
      insetPadding: wide
          ? EdgeInsets.fromLTRB(16, 0, width - 16 - (width / 2.4), 16)
          : EdgeInsets.fromLTRB(12, 0, 12, 12 + lift),
    ),
  );
}

ThemeData carticaTheme() {
  const c = CarticaColors();
  const scheme = ColorScheme.light(
    primary: Color(0xFFD2381C),
    primaryContainer: Color(0xFFFDEEE9),
    onPrimaryContainer: Color(0xFFA2290F),
    secondary: Color(0xFF1D1512),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFFDEEE9),
    onSecondaryContainer: Color(0xFFA2290F),
    error: Color(0xFFA2290F),
    errorContainer: Color(0xFFFDEEE9),
    onErrorContainer: Color(0xFFA2290F),
    onSurface: Color(0xFF1D1512),
    onSurfaceVariant: Color(0xFF665B56),
    outline: Color(0xFFCFC6C1),
    outlineVariant: Color(0xFFE8E2DF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFF8F6F5),
    surfaceContainerHigh: Color(0xFFFFFFFF),
    surfaceContainerHighest: Color(0xFFECE7E4),
    inverseSurface: Color(0xFF1D1512),
    surfaceTint: Color(0x00000000),
  );
  const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Instrument Sans',
    scaffoldBackgroundColor: c.sunken,
    extensions: const [c],
  );
  final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);
  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: text.displaySmall!.copyWith(fontWeight: FontWeight.w700),
      headlineMedium: text.headlineMedium!.copyWith(
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: text.headlineSmall!.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
      titleSmall: text.titleSmall!.copyWith(fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
        textStyle: strong.copyWith(fontFamily: 'Instrument Sans'),
        disabledBackgroundColor: c.disabled,
        disabledForegroundColor: c.muted,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: shape,
        foregroundColor: c.ink,
        backgroundColor: c.surface,
        side: BorderSide(color: c.line),
        textStyle: strong.copyWith(fontFamily: 'Instrument Sans'),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        foregroundColor: c.brandText,
        textStyle: strong.copyWith(fontFamily: 'Instrument Sans', fontSize: 15),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        selectedBackgroundColor: c.ink,
        selectedForegroundColor: c.surface,
        side: BorderSide(color: c.line),
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: border(c.line),
      enabledBorder: border(c.line),
      focusedBorder: border(c.brand, 2),
      errorBorder: border(c.brandText),
      focusedErrorBorder: border(c.brandText, 2),
      labelStyle: TextStyle(color: c.muted),
      floatingLabelStyle: TextStyle(color: c.muted),
      helperStyle: TextStyle(color: c.muted),
      errorMaxLines: 3,
      helperMaxLines: 3,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: c.ink,
      contentTextStyle: strong.copyWith(
        fontFamily: 'Instrument Sans',
        color: c.surface,
      ),
      actionTextColor: c.bill,
      shape: shape,
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(c.surface),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.ok : c.muted,
      ),
      trackOutlineColor: WidgetStatePropertyAll(scheme.surfaceTint),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: strong.copyWith(
        fontFamily: 'Instrument Sans',
        color: c.ink,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Instrument Sans',
        fontSize: 14,
        color: c.muted,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.surface,
      foregroundColor: c.ink,
      centerTitle: false,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: c.line)),
    ),
    bannerTheme: MaterialBannerThemeData(
      backgroundColor: c.surface,
      contentTextStyle: TextStyle(
        fontFamily: 'Instrument Sans',
        fontSize: 15,
        color: c.ink,
      ),
    ),
  );
}
