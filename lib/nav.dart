import 'package:flutter/foundation.dart';
import 'data/prefs.dart';
import 'data/store.dart';

/// App-wide navigation state: module (0 trains, 1 buses), tab per module, pinned station.
class AppNav {
  static final module = ValueNotifier<int>(Store.module);
  static final tabs = [ValueNotifier<int>(0), ValueNotifier<int>(0)];
  static final station = ValueNotifier<String>(Store.station);

  static void go(int m, int t) {
    Prefs.setModule(m); // each app has its own look
    module.value = m;
    Store.module = m;
    tabs[m].value = t;
  }

  static void setStation(String code) {
    Store.station = code;
    station.value = code;
  }
}
