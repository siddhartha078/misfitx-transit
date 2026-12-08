import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Live palette. Starts as Bogie's dark theme (Material 3 Expressive, violet seed);
/// [C.apply] swaps it for AMOLED / Light, an accent preset or Material You.
class C {
  static Color bg = const Color(0xFF100C16);
  static Color c0 = const Color(0xFF1A1323);
  static Color c1 = const Color(0xFF1F182A);
  static Color c2 = const Color(0xFF271F34);
  static Color c3 = const Color(0xFF322A3F);
  static Color ton = const Color(0xFF4B435C);
  static Color pri = const Color(0xFFD0BCFF);
  static Color onPri = const Color(0xFF381E72);
  static Color onPri2 = const Color(0xFF4F378B);
  static Color ink = const Color(0xFFE6E0E9);
  static Color ink2 = const Color(0xFFCAC4D0);
  static Color dim = const Color(0xFF948FA0);
  static Color amber = const Color(0xFFF3C16B);
  static Color amberBg = const Color(0xFF3E3121);
  static Color salmon = const Color(0xFFFFB4AB);
  static Color green = const Color(0xFF9ED89A);
  static Color greenBg = const Color(0xFF23372B);
  static Color rail = const Color(0xFF474256);
  static Color dot = const Color(0xFF4A4556);
  static Color pf = const Color(0xFFB7A7DC);
  static Color outline = const Color(0xFF938F99);
  static Color onTon = const Color(0xFFE8DEF8);
  static bool light = false;
  static String mode = 'dark';

  static const accents = <String, (List<int>, List<int>, int)>{
    'lavender': ([0xFFD0BCFF, 0xFF381E72, 0xFF4F378B], [0xFF6750A4, 0xFFFFFFFF, 0xFFEADDFF], 0xFFD0BCFF),
    'teal': ([0xFF4FD8EB, 0xFF00363D, 0xFF004F58], [0xFF006874, 0xFFFFFFFF, 0xFF97F0FF], 0xFF4FD8EB),
    'amber': ([0xFFFFB95C, 0xFF462A00, 0xFF653E00], [0xFF855400, 0xFFFFFFFF, 0xFFFFDDB8], 0xFFFFB95C),
    'rose': ([0xFFFFB1C8, 0xFF5E1133, 0xFF7B2949], [0xFF984061, 0xFFFFFFFF, 0xFFFFD9E2], 0xFFFFB1C8),
    'blue': ([0xFFA8C7FA, 0xFF062E6F, 0xFF0842A0], [0xFF0B57D0, 0xFFFFFFFF, 0xFFD3E3FD], 0xFFA8C7FA),
    'green': ([0xFF8BD88F, 0xFF00390F, 0xFF0F5223], [0xFF1E6C2C, 0xFFFFFFFF, 0xFFA6F5A8], 0xFF8BD88F),
  };

  static Color _h(double h, double s, double l) => HSLColor.fromAHSL(1, h % 360, s / 100, l / 100).toColor();

  /// [you] = (primary, onPrimary, container) taken from the wallpaper, or null.
  /// The whole app takes a tonal palette from the accent's hue (Material You style): backgrounds,
  /// cards, chips, timeline rails and grey text, in Dark, AMOLED and Light.
  static void apply(String m, String accent, {(Color, Color, Color)? you}) {
    mode = m;
    light = m == 'light';
    final a = accents[accent] ?? accents['lavender']!;
    if (you != null) {
      pri = you.$1;
      onPri = you.$2;
      onPri2 = you.$3;
    } else {
      final v = light ? a.$2 : a.$1;
      pri = Color(v[0]);
      onPri = Color(v[1]);
      onPri2 = Color(v[2]);
    }
    final h = HSLColor.fromColor(you != null ? you.$1 : Color(a.$3)).hue;
    if (light) {
      bg = _h(h, 100, 98.5);
      c0 = _h(h, 40, 96);
      c1 = _h(h, 33, 94);
      c2 = _h(h, 24, 91);
      c3 = _h(h, 20, 88.5);
      ton = _h(h, 55, 92);
      onTon = _h(h, 40, 14);
      rail = _h(h, 12, 80);
      dot = _h(h, 10, 72);
      pf = _h(h, 40, 40);
      ink = _h(h, 8, 12);
      ink2 = _h(h, 7, 30);
      dim = _h(h, 5, 46);
      outline = _h(h, 5, 48);
      amber = const Color(0xFF8A5A00);
      amberBg = const Color(0xFFFFDDB3);
      salmon = const Color(0xFFB3261E);
      green = const Color(0xFF2E6B30);
      greenBg = const Color(0xFFC8EBC6);
    } else {
      final amo = m == 'amoled';
      bg = amo ? const Color(0xFF000000) : _h(h, 29, 7);
      c0 = amo ? _h(h, 22, 4) : _h(h, 30, 11);
      c1 = amo ? _h(h, 20, 6) : _h(h, 27, 13);
      c2 = amo ? _h(h, 18, 9) : _h(h, 25, 16);
      c3 = amo ? _h(h, 16, 13) : _h(h, 20, 21);
      ton = amo ? _h(h, 14, 24) : _h(h, 16, 31);
      rail = amo ? _h(h, 12, 24) : _h(h, 13, 30);
      dot = amo ? _h(h, 10, 26) : _h(h, 10, 30);
      onTon = _h(h, 60, 92);
      pf = _h(h, 45, 76);
      ink = _h(h, 15, 90);
      ink2 = _h(h, 10, 80);
      dim = _h(h, 8, 59);
      outline = _h(h, 6, 60);
      amber = const Color(0xFFF3C16B);
      amberBg = const Color(0xFF3E3121);
      salmon = const Color(0xFFFFB4AB);
      green = const Color(0xFF9ED89A);
      greenBg = const Color(0xFF23372B);
    }
    hue = h;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
      systemNavigationBarIconBrightness: light ? Brightness.dark : Brightness.light,
    ));
  }

  /// Hue of the current accent (the map style tints itself with it).
  static double hue = 270;
  static String hsl(double s, double l) => hex(_h(hue, s, l));

  static String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}

const kFont = 'GoogleSansFlex';

TextStyle ts(double size, {FontWeight w = FontWeight.w400, Color? c, double? h, double ls = 0, bool strike = false}) {
  final col = c ?? C.ink;
  return TextStyle(
    fontFamily: kFont,
    fontSize: size,
    fontWeight: w,
    color: col,
    height: h,
    letterSpacing: ls,
    decoration: strike ? TextDecoration.lineThrough : null,
    decorationColor: col,
    decorationThickness: 1.6,
  );
}

ThemeData appTheme() {
  final b = C.light ? Brightness.light : Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: C.pri, brightness: b).copyWith(
    surface: C.bg,
    primary: C.pri,
    onPrimary: C.onPri,
    surfaceContainer: C.c1,
    surfaceContainerHigh: C.c2,
    surfaceContainerHighest: C.c3,
    onSurface: C.ink,
    onSurfaceVariant: C.ink2,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    fontFamily: kFont,
    textSelectionTheme: TextSelectionThemeData(cursorColor: C.pri, selectionHandleColor: C.pri),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.light ? const Color(0xFF322F35) : C.ink,
      contentTextStyle: ts(15, c: C.light ? const Color(0xFFF5EFF7) : const Color(0xFF322F35)),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: C.c1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
  );
}
