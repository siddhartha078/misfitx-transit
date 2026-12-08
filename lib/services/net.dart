import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Is the phone online? A cheap DNS check every 20 s (and right away on demand).
class Net {
  static final online = ValueNotifier<bool>(true);
  static Timer? _t;

  static void start() {
    check();
    _t ??= Timer.periodic(const Duration(seconds: 20), (_) => check());
  }

  static Future<void> check() async {
    try {
      final r = await InternetAddress.lookup('enquiry.indianrail.gov.in').timeout(const Duration(seconds: 4));
      online.value = r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      online.value = false;
    }
  }
}
