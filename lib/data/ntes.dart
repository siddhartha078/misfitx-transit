import 'dart:async';
import 'package:ntes_adapter/ntes_adapter.dart' as adapter;

typedef J = Map<String, dynamic>;

class NtesAlert implements Exception {
  final String message;
  NtesAlert(this.message);
  @override
  String toString() => message;
}

List<J> jlist(dynamic v) => v is List ? v.whereType<Map>().map((e) => J.from(e)).toList() : <J>[];

/// Live Indian Railways data from the official NTES app endpoint.
class Ntes {
  static final Ntes I = Ntes._();
  Ntes._();

  /// False in public/F-Droid builds: the NTES adapter is private (see packages/ntes_adapter).
  static bool get available => adapter.ntesAvailable;
  final Map<String, (DateTime, J)> _cache = {};

  Future<J> _call(String op, Map<String, String> args, {String? key, Duration ttl = const Duration(seconds: 45), bool fresh = false}) async {
    final ck = '$op ${args.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    final hit = _cache[ck];
    if (!fresh && hit != null && DateTime.now().difference(hit.$1) < ttl) return hit.$2;
    if (!available) throw Exception('Live status is not part of this build');
    Object? last;
    for (var i = 0; i < 2; i++) {
      try {
        final m = await adapter.ntesRequest(op, args);
        if (key != null) {
          final v = m[key];
          if (v == null || (v is List && v.isEmpty)) {
            final msg = '${m['AlertMsg'] ?? m['alertMsg'] ?? ''}'.trim();
            if (msg.isNotEmpty) throw NtesAlert(msg);
          }
        }
        _cache[ck] = (DateTime.now(), m);
        return m;
      } on NtesAlert {
        rethrow;
      } catch (e) {
        last = e;
      }
    }
    throw Exception('Could not reach NTES: $last');
  }

  Future<List<J>> find(String q) async => jlist((await _call('find', {'q': q}, key: 'Trains', ttl: const Duration(hours: 6)))['Trains']);

  /// vInstanceList: startDate, trainStatus (0 yet to start, 1 running, 2 arrived), trainPosition
  Future<J> instances(String no, {bool fresh = false}) => _call('instances', {'no': no}, key: 'vInstanceList', fresh: fresh);

  Future<J> live(String no, String date, {bool fresh = false}) => _call('live', {'no': no, 'date': date}, key: 'STNS', fresh: fresh);

  /// Schedules of trains opened while online are kept for 6 h (and the full timetable is on the phone anyway).
  Future<J> schedule(String no) => _call('schedule', {'no': no}, key: 'stations', ttl: const Duration(hours: 6));

  Future<J> board(String code, int hours, {bool fresh = false}) => _call('board', {'code': code, 'hours': '$hours'}, key: 'TrainsAtStation', fresh: fresh);

  Future<J> between(String from, String to) => _call('between', {'from': from, 'to': to}, key: 'Trains', ttl: const Duration(hours: 1));

  /// Prefer the run that is moving, then the latest finished, then the next to start.
  static J? pickInstance(List<J> list) {
    for (final s in [1, 2, 0]) {
      for (final i in list) {
        if ('${i['trainStatus']}' == '$s') return i;
      }
    }
    return list.isEmpty ? null : list.first;
  }
}
