import 'package:flutter/material.dart';

/// RocksCart colour tokens. Brand: #104631 deep green, #63A747 leaf, #FFB30B sun, #FAFAF2 cream.
@immutable
class RcColors extends ThemeExtension<RcColors> {
  const RcColors({
    required this.background,
    required this.foreground,
    required this.card,
    required this.primary,
    required this.onPrimary,
    required this.primaryDeep,
    required this.secondary,
    required this.muted,
    required this.mutedForeground,
    required this.destructive,
    required this.border,
    required this.input,
    required this.leaf,
    required this.onLeaf,
    required this.leafSoft,
    required this.sun,
    required this.onSun,
    required this.sunSoft,
    required this.brandGradient,
    required this.headerGradient,
    required this.shadow,
  });

  final Color background, foreground, card, primary, onPrimary, primaryDeep, secondary, muted, mutedForeground;
  final Color destructive, border, input, leaf, onLeaf, leafSoft, sun, onSun, sunSoft, shadow;
  final List<Color> brandGradient, headerGradient;

  /// Text colour on promotional banners; these stay the same in both themes.
  static const bannerOnBrand = Color(0xFFFCFCF8);
  static const bannerOnLight = Color(0xFF104631);
  static const sunGradient = [Color(0xFFFFC73A), Color(0xFFFFB30C)];

  Color get surface => card;
  Color get cream => background;

  /// A button that cannot be used now, such as + when the stock is used up.
  Color get greyed => border;

  static const light = RcColors(
    background: Color(0xFFFAFAF2),
    foreground: Color(0xFF202820),
    card: Color(0xFFFFFFFF),
    primary: Color(0xFF104631),
    onPrimary: Color(0xFFFCFCF8),
    primaryDeep: Color(0xFF0B3324),
    secondary: Color(0xFFE8F3E2),
    muted: Color(0xFFF1F1E8),
    mutedForeground: Color(0xFF777777),
    destructive: Color(0xFFE5484D),
    border: Color(0xFFE7E7DD),
    input: Color(0xFFE0E0D6),
    leaf: Color(0xFF63A747),
    onLeaf: Color(0xFFFCFCF8),
    leafSoft: Color(0xFFE8F3E2),
    sun: Color(0xFFFFB30B),
    onSun: Color(0xFF202820),
    sunSoft: Color(0xFFFFF4D6),
    brandGradient: [Color(0xFF1A5C40), Color(0xFF104631), Color(0xFF0B3324)],
    headerGradient: [Color(0xFFE8F3E2), Color(0xFFFAFAF2)],
    shadow: Color(0x24104631),
  );

  static const dark = RcColors(
    background: Color(0xFF111511),
    foreground: Color(0xFFECECE3),
    card: Color(0xFF1B211B),
    primary: Color(0xFF89D081),
    onPrimary: Color(0xFF0B170B),
    primaryDeep: Color(0xFF73B96B),
    secondary: Color(0xFF222F22),
    muted: Color(0xFF252B25),
    mutedForeground: Color(0xFFA8A8A0),
    destructive: Color(0xFFFF7D7A),
    border: Color(0xFF353D35),
    input: Color(0xFF475046),
    leaf: Color(0xFF8ACC71),
    onLeaf: Color(0xFF0B170B),
    leafSoft: Color(0xFF222F22),
    sun: Color(0xFFFFB30B),
    onSun: Color(0xFF202820),
    sunSoft: Color(0xFF352D19),
    brandGradient: [Color(0xFF9ADB92), Color(0xFF73B96B)],
    headerGradient: [Color(0xFF222F22), Color(0xFF111511)],
    shadow: Color(0x40000000),
  );

  List<BoxShadow> get cardShadow => [BoxShadow(color: shadow, blurRadius: 18, spreadRadius: -8, offset: const Offset(0, 6))];
  List<BoxShadow> get floatShadow => [BoxShadow(color: primaryDeep.withValues(alpha: 0.28), blurRadius: 16, spreadRadius: -4, offset: const Offset(0, 8))];

  @override
  RcColors copyWith() => this;

  @override
  RcColors lerp(ThemeExtension<RcColors>? other, double t) => other is RcColors && t >= 0.5 ? other : this;
}

extension RcContext on BuildContext {
  RcColors get rc => Theme.of(this).extension<RcColors>()!;
}

const kSans = 'NunitoSans';
const kDisplay = 'Montserrat';

/// Body text (Nunito Sans).
TextStyle sans(double size, {FontWeight weight = FontWeight.w400, Color? color, double? height, double? spacing, TextDecoration? decoration}) =>
    TextStyle(fontFamily: kSans, fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing, decoration: decoration);

/// Headings and prices (Montserrat).
TextStyle display(double size, {FontWeight weight = FontWeight.w800, Color? color, double? height, double? spacing}) =>
    TextStyle(fontFamily: kDisplay, fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing ?? -0.1);

ThemeData buildTheme(RcColors c, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: c.primary, brightness: brightness).copyWith(
    primary: c.primary,
    onPrimary: c.onPrimary,
    secondary: c.leaf,
    onSecondary: c.onLeaf,
    surface: c.card,
    onSurface: c.foreground,
    error: c.destructive,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: kSans,
    extensions: [c],
    splashFactory: InkRipple.splashFactory,
    dividerColor: c.border,
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.leaf, selectionHandleColor: c.leaf, selectionColor: c.leaf.withValues(alpha: 0.3)),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.light ? const Color(0xFF104631) : const Color(0xFFECECE3),
      contentTextStyle: sans(14, weight: FontWeight.w700, color: brightness == Brightness.light ? Colors.white : const Color(0xFF111511)),
      actionTextColor: c.sun,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : c.mutedForeground),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.leaf : c.muted),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.leaf : c.input),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.leaf : Colors.transparent),
      checkColor: WidgetStatePropertyAll(c.onLeaf),
      side: BorderSide(color: c.leaf, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
  );
}
