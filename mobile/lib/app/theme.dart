import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Two worlds: a dark stage where the flowers are lit like an old still life, and light paper for
/// everything that has to be read, compared and paid.
abstract final class Palette {
  static const stage = Color(0xFF101713);
  static const stageLit = Color(0xFF26352D);
  static const stageRaised = Color(0xFF1C2721);
  static const onStage = Color(0xFFF1F3EC);
  static const onStageDim = Color(0xFFAEBAB1);
  static const stageLine = Color(0xFF33423A);

  static const paper = Color(0xFFF2F5F0);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF15211A);
  static const inkDim = Color(0xFF536158);
  static const line = Color(0xFFD9E1D8);

  static const berry = Color(0xFFC2224F);
  static const berryLight = Color(0xFFFF8FAB);
  static const leaf = Color(0xFF1E7043);
  static const leafLight = Color(0xFF7FD19B);
  static const honey = Color(0xFF875500);
  static const honeyLight = Color(0xFFF3C260);
  static const iris = Color(0xFF5B45B8);
  static const irisLight = Color(0xFFB9A8FF);
}

abstract final class Type {
  /// Onest is a variable font; its weight is an axis, not a file.
  static TextStyle ui(double size, {double weight = 450, double? height, Color? color, bool digits = false}) =>
      TextStyle(
        fontFamily: 'Onest',
        fontSize: size,
        height: height ?? 1.35,
        color: color,
        fontVariations: [FontVariation('wght', weight)],
        fontFeatures: digits ? const [FontFeature.tabularFigures()] : null,
        letterSpacing: size >= 20 ? -.2 : 0,
      );

  static TextStyle display(double size, {Color? color}) =>
      TextStyle(fontFamily: 'Yeseva', fontSize: size, height: 1.12, color: color);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final ink = dark ? Palette.onStage : Palette.ink;
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.berry,
    brightness: brightness,
    primary: dark ? Palette.berryLight : Palette.berry,
    onPrimary: dark ? Palette.stage : Colors.white,
    surface: dark ? Palette.stage : Palette.paper,
    onSurface: ink,
    outline: dark ? Palette.stageLine : Palette.line,
    error: Palette.berry,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Onest',
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      headlineMedium: Type.display(27, color: ink),
      titleLarge: Type.ui(19, weight: 620, color: ink),
      titleMedium: Type.ui(16, weight: 600, color: ink),
      bodyLarge: Type.ui(16, color: ink),
      bodyMedium: Type.ui(15, color: ink),
      bodySmall: Type.ui(13.5, color: dark ? Palette.onStageDim : Palette.inkDim),
      labelLarge: Type.ui(16, weight: 600, color: ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: shape,
        textStyle: Type.ui(16.5, weight: 620, digits: true),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        foregroundColor: ink,
        side: BorderSide(color: dark ? Palette.stageLine : Palette.line, width: 1.5),
        shape: shape,
        textStyle: Type.ui(15.5, weight: 600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: ink,
        textStyle: Type.ui(15, weight: 600),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: dark ? Palette.stageRaised : Palette.card,
      hintStyle: Type.ui(15.5, color: dark ? Palette.onStageDim : Palette.inkDim),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outline, space: 1, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      contentTextStyle: Type.ui(15, color: Palette.onStage),
      shape: shape,
    ),
  );
}

/// Dark surroundings inside the light app: everything below reads as "on stage".
class OnStage extends StatelessWidget {
  const OnStage({super.key, required this.child});
  final Widget child;

  static final _theme = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => Theme(
    data: _theme,
    child: DefaultTextStyle.merge(style: _theme.textTheme.bodyMedium, child: child),
  );
}

/// The light on the stage: warm, from the upper left.
const stageLight = RadialGradient(
  center: Alignment(-.25, -.35),
  radius: 1.1,
  colors: [Palette.stageLit, Palette.stage, Color(0xFF0A0F0C)],
  stops: [0, .62, 1],
);

/// Clock and battery in a colour that can be read on the page below them.
class StatusBar extends StatelessWidget {
  const StatusBar.onStage({super.key, required this.child}) : _style = SystemUiOverlayStyle.light;
  const StatusBar.onPaper({super.key, required this.child}) : _style = SystemUiOverlayStyle.dark;
  final SystemUiOverlayStyle _style;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: _style.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
    child: child,
  );
}
