import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'data/db.dart';
import 'data/packs.dart';
import 'data/tt.dart';
import 'data/prefs.dart';
import 'data/store.dart';
import 'screens/settings.dart';
import 'services/geo.dart';
import 'shell.dart';
import 'theme.dart';

CorePalette? _wall;

void applyTheme() {
  (Color, Color, Color)? you;
  final w = _wall;
  if (Prefs.you && w != null) {
    you = C.light
        ? (Color(w.primary.get(40)), Color(w.primary.get(100)), Color(w.primary.get(90)))
        : (Color(w.primary.get(80)), Color(w.primary.get(20)), Color(w.primary.get(30)));
  }
  C.apply(Prefs.mode, Prefs.accent, you: you);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars (20:9 OLED, gesture nav).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // MIUI/HyperOS often pins apps to 60 Hz — ask for the panel's highest rate (120 Hz on the Redmi Note 12 Pro).
  try {
    await FlutterDisplayMode.setHighRefreshRate();
  } catch (_) {}
  // First launch builds the train timetable database from the APK (a second or two).
  await Dbs.init();
  await Store.init();
  Prefs.init();
  TT.busChanged();
  try {
    _wall = await DynamicColorPlugin.getCorePalette();
  } catch (_) {}
  youAvailable = _wall != null;
  applyTheme();
  Alerts.init();
  Packs.init();
  runApp(const TransitApp());
}

class TransitApp extends StatefulWidget {
  const TransitApp({super.key});
  @override
  State<TransitApp> createState() => _TransitAppState();
}

class _TransitAppState extends State<TransitApp> {
  @override
  void initState() {
    super.initState();
    Prefs.themeRev.addListener(_retheme);
  }

  void _retheme() {
    applyTheme();
    setState(() {});
    // Colours are read at build time everywhere, so rebuild every element.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      final root = WidgetsBinding.instance.rootElement;
      if (root != null) mark(root);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: "misfitx's transit",
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        builder: (c, child) {
          final mq = MediaQuery.of(c);
          return MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * Prefs.textScale)), child: child!);
        },
        home: const Shell(),
      );
}
