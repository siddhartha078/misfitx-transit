import '../data/store.dart';
import '../util.dart';

enum RunKind { no, future, done, run }

class RunCheck {
  final RunKind k;
  final String title, msg;
  final DateTime start; // UTC midnight of the day this run leaves its origin
  RunCheck(this.k, this.title, this.msg, this.start);

  /// NTES wants the origin start date as "07-Dec-2026".
  String get ntesDate {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${pad2(start.day)}-${m[start.month - 1]}-${start.year}';
  }
}

/// Does this train run on [date] (the day at [from]; no From = the day it leaves its origin)?
/// [seq] = [[code, arr, dep, km], …] from the timetable; [days] = "Mon-Tue-…" at the origin.
RunCheck? runCheck(String days, List<List> seq, DateTime date, {String? from, String? to}) {
  if (seq.length < 2) return null;
  final last = seq.length - 1;
  var iF = from == null ? 0 : seq.indexWhere((x) => x[0] == from);
  if (iF < 0) iF = 0;
  var iT = to == null ? last : seq.indexWhere((x) => x[0] == to);
  if (iT <= iF) iT = last;
  final depMin = seq[iF][2] as int, arrMin = seq[iT][1] as int, off = depMin ~/ 1440;
  final sU = date.subtract(Duration(days: off));
  String n(int i) => titleCase(Store.sname('${seq[i][0]}'));
  final fN = n(iF), tN = n(iT), oN = n(0), day = dayLabel(date);
  if (days.isNotEmpty && !days.split('-').contains(dows[sU.weekday % 7])) {
    return RunCheck(RunKind.no, "Doesn't run on $day", 'It leaves $fN on ${daysTxt(shiftDays(days, off))}. Pick another date.', sU);
  }
  final base = sU.millisecondsSinceEpoch ~/ 1000 - 19800, now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final start = base + (seq[0][2] as int) * 60, arr = base + arrMin * 60;
  final aDay = dayLabel(sU.add(Duration(days: arrMin ~/ 1440)));
  if (now < start) {
    return RunCheck(RunKind.future, 'Not departed yet',
        'Leaves $fN $day, ${m2t(depMin)} and reaches $tN $aDay, ${m2t(arrMin)}. Live status starts once it leaves $oN${iF > 0 ? ' on ${dayLabel(sU)}' : ''}.', sU);
  }
  if (now > arr + 4 * 3600) return RunCheck(RunKind.done, 'This run has finished', 'It reached $tN on $aDay. Pick a later date for an upcoming run.', sU);
  return RunCheck(RunKind.run, '', '', sU);
}

String isoDate(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';
DateTime? parseIso(String? s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s ?? '');
  return m == null ? null : DateTime.utc(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}
