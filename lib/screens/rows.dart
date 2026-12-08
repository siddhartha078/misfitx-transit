import 'package:material_ui/material_ui.dart';
import '../data/ntes.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'train.dart';

/// [date] = NTES start date of a known run; [runDate] = a travel date picked in Plan trip / Saved (the day at [from]).
void openTrain(BuildContext c, String no, {String? name, String? date, String? type, DateTime? runDate, String? from, String? to, String? flag}) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => TrainScreen(no: no, name: name, date: date, type: type, runDate: runDate, from: from, to: to, flag: flag)));

/// Board status like Bogie: At platform / Departed / +20 min / Cancelled.
String rowStatus(J t, {bool compact = false}) {
  if ('${t['Cancel']}' == '1') return 'Cancelled';
  if ('${t['Diverted']}' == '1') return 'Diverted';
  final sta = hhmm(t['STA']), std = hhmm(t['STD']);
  final a = sta.isNotEmpty ? expTime(t['STA'], t['ETA']) : null;
  final d = std.isNotEmpty ? expTime(t['STD'], t['ETD']) : null;
  final now = nowUtc();
  if (a != null && !a.isAfter(now) && (d == null || d.isAfter(now))) return 'At platform';
  if (d != null && !d.isAfter(now)) return 'Departed';
  if (compact) {
    final late = delayMin(sta.isNotEmpty ? t['DelayArr'] : t['DelayDep']) ?? 0;
    return late > 0 ? 'Late' : 'Scheduled';
  }
  final nx = a ?? d;
  if (nx == null) return '';
  return '+${dur(nx.difference(now).inSeconds / 60)}';
}

/// Full station-board row (Board tab).
Widget boardRow(BuildContext c, J t) {
  final sta = hhmm(t['STA']), std = hhmm(t['STD']);
  final term = std.isEmpty, orig = sta.isEmpty;
  final other = term ? t['SourceName'] : t['DestinationName'];
  final route = orig
      ? 'to ${titleCase(t['DestinationName'])}'
      : term
          ? 'from ${titleCase(t['SourceName'])}'
          : '${titleCase(t['SourceName'])} → ${titleCase(t['DestinationName'])}';
  final st = rowStatus(t);
  final bad = st == 'Cancelled' || st == 'Diverted';
  final pf = '${t['Platform'] ?? ''}';
  return BRow(
    leading: Cookie(ini(titleCase(other))),
    title: titleCase(t['TrainName']),
    sub: Text('${t['TrainNumber']}${pf.isNotEmpty && pf != '0' ? '  ·  PF $pf' : ''}'),
    sub2: route,
    trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      TimeLine('ARR', sta, hhmm(t['ETA']), late: (delayMin(t['DelayArr']) ?? 0) > 0),
      TimeLine('DEP', std, hhmm(t['ETD']), late: (delayMin(t['DelayDep']) ?? 0) > 0),
      Padding(padding: const EdgeInsets.only(top: 4), child: Text(st, style: ts(14, c: bad ? C.salmon : C.ink2))),
    ]),
    onTap: () => openTrain(c, '${t['TrainNumber']}', name: titleCase(t['TrainName']), date: '${t['StartDate'] ?? ''}', type: titleCase(t['TrainTypeDesc']), flag: bad ? st : null),
  );
}

/// Compact row for the home board panel: one big time on the right.
Widget homeRow(BuildContext c, J t) {
  final sta = hhmm(t['STA']), std = hhmm(t['STD']);
  final s = sta.isNotEmpty ? sta : std;
  final e = sta.isNotEmpty ? hhmm(t['ETA']) : hhmm(t['ETD']);
  final late = (delayMin(sta.isNotEmpty ? t['DelayArr'] : t['DelayDep']) ?? 0) > 0;
  final other = std.isEmpty ? t['SourceName'] : t['DestinationName'];
  final pf = '${t['Platform'] ?? ''}';
  final changed = e.isNotEmpty && e != s;
  return BRow(
    leading: Cookie(ini(titleCase(other))),
    title: titleCase(t['TrainName']),
    sub: Text('${t['TrainNumber']}${pf.isNotEmpty && pf != '0' ? '  ·  PF $pf' : ''}  ·  ${rowStatus(t, compact: true)}'),
    trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(changed ? e : s, style: ts(19, w: FontWeight.w600, c: changed && late ? C.salmon : C.ink)),
      if (changed) Text(s, style: ts(14, c: C.dim, strike: true)),
    ]),
    onTap: () => openTrain(c, '${t['TrainNumber']}', name: titleCase(t['TrainName']), date: '${t['StartDate'] ?? ''}', type: titleCase(t['TrainTypeDesc'])),
  );
}

/// "Left Balharshah" / "At Kazipet Jn" / "Reached New Delhi" / "Yet to start".
String posText(J r) {
  final c = '${r['CPOS'] ?? ''}';
  var m = RegExp(r'Departed from ([^(]+)', caseSensitive: false).firstMatch(c);
  if (m != null) return 'Left ${titleCase(m.group(1)!.trim())}';
  m = RegExp(r'Arrived at ([^(]+)', caseSensitive: false).firstMatch(c);
  final arrived = r['isArrDSTN'] == true || '${r['isArrDSTN']}' == 'true';
  if (m != null) return '${arrived ? 'Reached' : 'At'} ${titleCase(m.group(1)!.trim())}';
  if (RegExp('yet to start', caseSensitive: false).hasMatch(c)) return 'Yet to start';
  final l = '${r['LSTNN'] ?? ''}';
  return l.isNotEmpty ? 'Left ${titleCase(l)}' : c;
}
