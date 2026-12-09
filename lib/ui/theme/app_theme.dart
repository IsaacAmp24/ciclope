import 'package:material_ui/material_ui.dart';

/// Los temas de color que se pueden elegir en Perfil. La clave se guarda en la
/// base de datos; si un día se quita un tema, [AppThemeKey.of] cae en Bosque.
enum AppThemeKey {
  bosque('Bosque'),
  oceano('Océano'),
  lavanda('Lavanda'),
  mostaza('Mostaza'),
  terracota('Terracota');

  const AppThemeKey(this.label);
  final String label;

  static AppThemeKey of(String? name) => AppThemeKey.values.firstWhere(
    (k) => k.name == name,
    orElse: () => AppThemeKey.bosque,
  );

  Palette palette(Brightness b) =>
      b == Brightness.dark ? _palettes[this]!.dark : _palettes[this]!.light;
}

/// Los colores de un tema en un modo. Todo lo demás (el ColorScheme de
/// Material y los componentes) se arma a partir de esto.
class Palette {
  const Palette({
    required this.brightness,
    required this.bg,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.hero,
    required this.heroTile,
    required this.onHero,
    required this.onHeroMuted,
    required this.accent,
    required this.onAccent,
    required this.action,
    required this.onAction,
    required this.soft,
    required this.onSoft,
  });

  final Brightness brightness;

  /// Fondo de las pantallas.
  final Color bg;

  /// Tarjetas y barras.
  final Color card;
  final Color ink;
  final Color muted;
  final Color line;

  /// Cabecera de color de Hoy y tarjetas destacadas.
  final Color hero;
  final Color heroTile;
  final Color onHero;
  final Color onHeroMuted;

  /// El color que resalta: barras de avance, rachas, el día de hoy.
  final Color accent;
  final Color onAccent;

  /// Botones principales.
  final Color action;
  final Color onAction;

  /// Fondos suaves: selección en la barra de abajo, chips elegidos.
  final Color soft;
  final Color onSoft;
}

/// Arma el modo oscuro a partir del claro: fondos casi negros teñidos con el
/// color del tema, la cabecera más apagada y los botones con el acento.
Palette _darkOf(
  Palette l, {
  required Color action,
  required Color onAction,
  Color? hero,
}) {
  final h = hero ?? l.hero;
  return Palette(
    brightness: Brightness.dark,
    bg: Color.lerp(const Color(0xFF0F0F10), h, 0.10)!,
    card: Color.lerp(const Color(0xFF18181A), h, 0.14)!,
    ink: const Color(0xFFECEDEA),
    muted: const Color(0xFFA2A5A0),
    line: Color.lerp(const Color(0xFF2A2A2C), h, 0.16)!,
    hero: Color.lerp(const Color(0xFF141415), h, 0.55)!,
    heroTile: Color.lerp(const Color(0xFF222224), h, 0.50)!,
    onHero: const Color(0xFFF3F4F0),
    onHeroMuted: const Color(0xFFBFC3BB),
    accent: action,
    onAccent: onAction,
    action: action,
    onAction: onAction,
    soft: Color.lerp(const Color(0xFF1E1E20), h, 0.40)!,
    onSoft: const Color(0xFFF0F1EC),
  );
}

const _bosque = Palette(
  brightness: Brightness.light,
  bg: Color(0xFFF3F4EE),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF17201A),
  muted: Color(0xFF667062),
  line: Color(0xFFDDE1D6),
  hero: Color(0xFF2E4532),
  heroTile: Color(0xFF3B5540),
  onHero: Color(0xFFF1F4EA),
  onHeroMuted: Color(0xFFAFC0A6),
  accent: Color(0xFFC6DE6E),
  onAccent: Color(0xFF1F2A12),
  action: Color(0xFF2E4532),
  onAction: Color(0xFFF1F4EA),
  soft: Color(0xFFDDE8CF),
  onSoft: Color(0xFF1E3322),
);

const _oceano = Palette(
  brightness: Brightness.light,
  bg: Color(0xFFF2F5F9),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF111A26),
  muted: Color(0xFF5E6B7C),
  line: Color(0xFFDCE2EA),
  hero: Color(0xFF1F3A5F),
  heroTile: Color(0xFF2B4A73),
  onHero: Color(0xFFEEF3FA),
  onHeroMuted: Color(0xFFA9BBD3),
  accent: Color(0xFF7CC4F0),
  onAccent: Color(0xFF0B2740),
  action: Color(0xFF1F3A5F),
  onAction: Color(0xFFEEF3FA),
  soft: Color(0xFFDCE7F5),
  onSoft: Color(0xFF13294A),
);

const _lavanda = Palette(
  brightness: Brightness.light,
  bg: Color(0xFFF6F4FA),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF1A1726),
  muted: Color(0xFF6B6680),
  line: Color(0xFFE2DEEC),
  hero: Color(0xFF3F2E73),
  heroTile: Color(0xFF503D8A),
  onHero: Color(0xFFF3F0FB),
  onHeroMuted: Color(0xFFBDB2E0),
  accent: Color(0xFFF0B6D0),
  onAccent: Color(0xFF4A1530),
  action: Color(0xFF3F2E73),
  onAction: Color(0xFFF3F0FB),
  soft: Color(0xFFE6E0F5),
  onSoft: Color(0xFF2A1E52),
);

const _mostaza = Palette(
  brightness: Brightness.light,
  bg: Color(0xFFF6EFE3),
  card: Color(0xFFFFFCF6),
  ink: Color(0xFF1F1B16),
  muted: Color(0xFF8C8273),
  line: Color(0xFFE8DFCF),
  hero: Color(0xFFF2B83B),
  heroTile: Color(0xFFF6CB6A),
  onHero: Color(0xFF1F1B16),
  onHeroMuted: Color(0xFF6B5420),
  accent: Color(0xFF1F1B16),
  onAccent: Color(0xFFF6EFE3),
  action: Color(0xFF1F1B16),
  onAction: Color(0xFFF6EFE3),
  soft: Color(0xFFF8E3B0),
  onSoft: Color(0xFF3D2E08),
);

const _terracota = Palette(
  brightness: Brightness.light,
  bg: Color(0xFFFAF7F4),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF1C1512),
  muted: Color(0xFF7D6E68),
  line: Color(0xFFEAE2DC),
  hero: Color(0xFFA1452F),
  heroTile: Color(0xFFB4573F),
  onHero: Color(0xFFFBF1EC),
  onHeroMuted: Color(0xFFEBC0B0),
  accent: Color(0xFFF4C9A8),
  onAccent: Color(0xFF4A1A0E),
  action: Color(0xFFA1452F),
  onAction: Color(0xFFFBF1EC),
  soft: Color(0xFFF6DDD3),
  onSoft: Color(0xFF4A1A0E),
);

final _palettes = <AppThemeKey, ({Palette light, Palette dark})>{
  AppThemeKey.bosque: (
    light: _bosque,
    dark: _darkOf(
      _bosque,
      action: const Color(0xFFC6DE6E),
      onAction: const Color(0xFF1F2A12),
    ),
  ),
  AppThemeKey.oceano: (
    light: _oceano,
    dark: _darkOf(
      _oceano,
      action: const Color(0xFF8DCDF3),
      onAction: const Color(0xFF0B2740),
    ),
  ),
  AppThemeKey.lavanda: (
    light: _lavanda,
    dark: _darkOf(
      _lavanda,
      action: const Color(0xFFCDBDF6),
      onAction: const Color(0xFF2A1E52),
    ),
  ),
  AppThemeKey.mostaza: (
    light: _mostaza,
    dark: _darkOf(
      _mostaza,
      action: const Color(0xFFF2B83B),
      onAction: const Color(0xFF1F1B16),
      hero: const Color(0xFF7A5A14),
    ),
  ),
  AppThemeKey.terracota: (
    light: _terracota,
    dark: _darkOf(
      _terracota,
      action: const Color(0xFFF0A27F),
      onAction: const Color(0xFF4A1A0E),
    ),
  ),
};

/// Los colores del tema que Material no tiene: la cabecera y el acento.
/// Se leen con `Brand.of(context)`.
class Brand extends ThemeExtension<Brand> {
  const Brand(this.p);
  final Palette p;

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Brand>()!.p;

  @override
  Brand copyWith({Palette? p}) => Brand(p ?? this.p);

  @override
  Brand lerp(Brand? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Los colores del widget de la pantalla de inicio, en ARGB, para que se vea
/// con el mismo tema que la app. Va dentro del JSON que lee el widget.
Map<String, Object?> widgetColors(AppThemeKey key) {
  Map<String, int> of(Brightness b) {
    final p = key.palette(b);
    final dark = b == Brightness.dark;
    return {
      'bg': p.card.toARGB32(),
      'text': p.ink.toARGB32(),
      'secondary': p.muted.toARGB32(),
      'accent': p.action.toARGB32(),
      'alert': (dark ? const Color(0xFFFF8A80) : const Color(0xFFC2362B))
          .toARGB32(),
      'line': p.line.toARGB32(),
    };
  }

  return {'light': of(Brightness.light), 'dark': of(Brightness.dark)};
}

const fontFamily = 'PlusJakartaSans';

/// Peso de la letra. La fuente es variable: además de [FontWeight] se fija el
/// eje `wght` para que el peso se vea igual en iPhone y Android.
TextStyle w(TextStyle? s, int weight) => (s ?? const TextStyle()).copyWith(
  fontWeight: FontWeight.values[(weight ~/ 100) - 1],
  fontVariations: [FontVariation.weight(weight.toDouble())],
);

TextTheme _text(TextTheme t, Color ink) {
  TextStyle s(TextStyle? x, int weight, {double spacing = 0}) =>
      w(x, weight).copyWith(letterSpacing: spacing, color: ink);
  return t.copyWith(
    displayLarge: s(t.displayLarge, 700, spacing: -1.5),
    displayMedium: s(t.displayMedium, 700, spacing: -1.2),
    displaySmall: s(t.displaySmall, 700, spacing: -1),
    headlineLarge: s(t.headlineLarge, 700, spacing: -0.8),
    headlineMedium: s(t.headlineMedium, 700, spacing: -0.6),
    headlineSmall: s(t.headlineSmall, 700, spacing: -0.4),
    titleLarge: s(t.titleLarge, 700, spacing: -0.3),
    titleMedium: s(t.titleMedium, 600, spacing: -0.1),
    titleSmall: s(t.titleSmall, 600),
    bodyLarge: s(t.bodyLarge, 400),
    bodyMedium: s(t.bodyMedium, 400),
    bodySmall: s(t.bodySmall, 400),
    labelLarge: s(t.labelLarge, 600),
    labelMedium: s(t.labelMedium, 600),
    labelSmall: s(t.labelSmall, 600),
  );
}

ThemeData buildTheme(AppThemeKey key, Brightness brightness) {
  final p = key.palette(brightness);
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.action,
    onPrimary: p.onAction,
    primaryContainer: p.soft,
    onPrimaryContainer: p.onSoft,
    secondary: p.hero,
    onSecondary: p.onHero,
    secondaryContainer: p.soft,
    onSecondaryContainer: p.onSoft,
    tertiary: dark ? p.accent : p.hero,
    onTertiary: dark ? p.onAccent : p.onHero,
    tertiaryContainer: dark ? p.heroTile : p.soft,
    onTertiaryContainer: dark ? p.onHero : p.onSoft,
    error: dark ? const Color(0xFFFF8A80) : const Color(0xFFC2362B),
    onError: dark ? const Color(0xFF3B0906) : Colors.white,
    errorContainer: dark ? const Color(0xFF4A1C18) : const Color(0xFFFBE3DF),
    onErrorContainer: dark ? const Color(0xFFFFDAD5) : const Color(0xFF6E140D),
    surface: p.bg,
    onSurface: p.ink,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.card,
    surfaceContainerLow: p.card,
    surfaceContainer: Color.lerp(p.card, p.bg, 0.5),
    surfaceContainerHigh: Color.lerp(p.bg, p.line, 0.4),
    surfaceContainerHighest: Color.lerp(p.bg, p.line, 0.7),
    outline: Color.lerp(p.line, p.muted, 0.5),
    outlineVariant: p.line,
    inverseSurface: p.ink,
    onInverseSurface: p.bg,
    inversePrimary: p.accent,
    surfaceTint: Colors.transparent,
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: fontFamily,
  );
  // ThemeData.textTheme trae solo colores; los tamaños vienen de
  // typography.englishLike. Se juntan para que los estilos de los
  // componentes (título de la barra, pestañas, chips) tengan tamaño.
  final text = _text(base.typography.englishLike.merge(base.textTheme), p.ink);
  const pill = StadiumBorder();
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    textTheme: text,
    primaryTextTheme: _text(
      base.typography.englishLike.merge(base.primaryTextTheme),
      p.onAction,
    ),
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    extensions: [Brand(p)],
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: p.bg,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      titleTextStyle: text.headlineSmall,
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.soft,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => w(
          text.labelSmall,
          s.contains(WidgetState.selected) ? 700 : 500,
        ).copyWith(color: s.contains(WidgetState.selected) ? p.ink : p.muted),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.onSoft : p.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 48),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 48),
        foregroundColor: p.ink,
        side: BorderSide(color: p.line, width: 1.5),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? p.action : p.ink,
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.action,
      foregroundColor: p.onAction,
      elevation: 2,
      highlightElevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      extendedTextStyle: text.labelLarge,
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide(color: p.line),
      backgroundColor: p.card,
      selectedColor: p.action,
      checkmarkColor: p.onAction,
      // El relleno ya marca la opción; el ✓ tapaba el ícono del curso.
      showCheckmark: false,
      // FilterChip no usa secondaryLabelStyle al marcarse: el color por
      // estado deja el texto claro sobre el relleno en ambos tipos de chip.
      labelStyle: text.labelLarge?.copyWith(
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onAction : p.ink,
        ),
      ),
      secondaryLabelStyle: text.labelLarge?.copyWith(color: p.onAction),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: p.action,
        selectedForegroundColor: p.onAction,
        backgroundColor: p.card,
        side: BorderSide(color: p.line),
        textStyle: text.labelLarge,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.ink,
      unselectedLabelColor: p.muted,
      indicatorColor: p.action,
      dividerColor: p.line,
      labelStyle: text.titleSmall,
      unselectedLabelStyle: text.titleSmall,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.action, width: 1.5),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.action,
      linearTrackColor: p.line,
      circularTrackColor: Colors.transparent,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      titleTextStyle: w(
        text.bodyLarge,
        600,
      ).copyWith(fontSize: 15, color: p.ink),
      subtitleTextStyle: text.bodySmall?.copyWith(color: p.muted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.line,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      shape: round,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: p.bg),
      shape: round,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: BorderSide(color: Color.lerp(p.line, p.muted, 0.6)!, width: 1.6),
    ),
  );
}
