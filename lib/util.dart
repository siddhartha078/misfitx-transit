/// Parsing + formatting helpers. All instants are UTC DateTimes; display is IST.
const _ist = Duration(hours: 5, minutes: 30);

String pad2(int n) => n.toString().padLeft(2, '0');

/// 12-hour clock everywhere: 19:09 -> 7:09 pm
String t12(int h, int m) => '${((h % 24) + 11) % 12 + 1}:${pad2(m)} ${(h % 24) < 12 ? 'am' : 'pm'}';

/// Minutes from midnight (may exceed 1440) -> "7:09 pm"
String m2t(num m) {
  final x = m.round();
  return t12((x ~/ 60) % 24, x % 60);
}

/// "09:29 06-Dec" -> "09:29" (24 h, for parsing)
String hm24(dynamic s) {
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch('${s ?? ''}');
  return m == null ? '' : '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
}

/// "19:29 06-Dec" -> "7:29 pm" (display)
String hhmm(dynamic s) {
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch('${s ?? ''}');
  return m == null ? '' : t12(int.parse(m.group(1)!), int.parse(m.group(2)!));
}

/// NTES delays arrive as "00:46", "RT" (right time), "" or a number.
int? delayMin(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  final s = '$v'.trim();
  if (s.isEmpty) return null;
  if (s.toUpperCase() == 'RT') return 0;
  final m = RegExp(r'(\d+):(\d+)').firstMatch(s);
  if (m != null) return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  return int.tryParse(s);
}

const _keep = {'jn', 'rd', 'st', 'nr', 'dr', 'mr', 'ln'};

/// Title Case that keeps vowel-less acronyms (MGBS, JBS, SF, SC) upper-case.
String titleCase(dynamic s) => '${s ?? ''}'.splitMapJoin(RegExp(r'[A-Za-z]+'), onMatch: (m) {
      final w = m.group(0)!;
      if (RegExp(r'^[IVXivx]{2,4}$').hasMatch(w)) return w.toUpperCase();
      if (w.length >= 2 && w.length <= 5 && !RegExp(r'[AEIOUaeiouYy]').hasMatch(w) && !_keep.contains(w.toLowerCase())) {
        return w.toUpperCase();
      }
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    }, onNonMatch: (n) => n);

/// Bogie-style initials: two words -> first letters, one word -> first two letters.
String ini(dynamic name) {
  final w = '${name ?? ''}'.replaceAll(RegExp(r'[^A-Za-z ]'), ' ').trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (w.isEmpty) return '•';
  final s = w.length > 1 ? '${w[0][0]}${w[1][0]}' : w[0].substring(0, w[0].length < 2 ? w[0].length : 2);
  return s.toUpperCase();
}

String dur(num minutes) {
  final m = minutes.round();
  if (m < 60) return '$m min';
  return '${m ~/ 60}h ${m % 60}m';
}

String lateTxt(int d) => d >= 60 ? '${d ~/ 60}h ${d % 60}m late' : (d == 1 ? '1 min late' : '$d mins late');

const _mon = {'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6, 'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12};

DateTime nowUtc() => DateTime.now().toUtc();

/// IST wall-clock fields packed in a UTC DateTime.
DateTime istWall([DateTime? utc]) => (utc ?? nowUtc()).add(_ist);

/// "18:23 06-Dec" -> instant (year guessed around now).
DateTime? ntesTime(dynamic s) {
  final m = RegExp(r'(\d{1,2}):(\d{2})\s+(\d{1,2})-(\w{3})').firstMatch('${s ?? ''}');
  if (m == null) return null;
  final now = istWall();
  var y = now.year;
  final mo = _mon[m.group(4)] ?? now.month;
  if (mo == 1 && now.month == 12) y += 1;
  if (mo == 12 && now.month == 1) y -= 1;
  return DateTime.utc(y, mo, int.parse(m.group(3)!), int.parse(m.group(1)!), int.parse(m.group(2)!)).subtract(_ist);
}

/// Expected "HH:MM" paired with a scheduled "HH:MM dd-Mon" -> instant.
DateTime? expTime(dynamic sched, dynamic exp) {
  final b = ntesTime(sched);
  final e = hm24(exp);
  if (b == null || e.isEmpty) return b;
  final bw = b.add(_ist);
  final p = e.split(':');
  var x = DateTime.utc(bw.year, bw.month, bw.day, int.parse(p[0]), int.parse(p[1])).subtract(_ist);
  if (x.isBefore(b.subtract(const Duration(hours: 12)))) x = x.add(const Duration(days: 1));
  if (x.isAfter(b.add(const Duration(hours: 12)))) x = x.subtract(const Duration(days: 1));
  return x;
}

/// "06-Dec-2026" -> UTC midnight of that date.
DateTime? startDate(String s) {
  final m = RegExp(r'(\d{1,2})-(\w{3})-(\d{4})').firstMatch(s);
  if (m == null) return null;
  return DateTime.utc(int.parse(m.group(3)!), _mon[m.group(2)] ?? 1, int.parse(m.group(1)!));
}

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String istHm(DateTime utc) {
  final w = istWall(utc);
  return t12(w.hour, w.minute);
}

/// Minutes since IST midnight, now.
int nowIstMin() {
  final w = istWall();
  return w.hour * 60 + w.minute;
}

/// Today's IST date as a UTC-midnight DateTime.
DateTime istToday() {
  final w = istWall();
  return DateTime.utc(w.year, w.month, w.day);
}

const dows = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/// Run days as seen at a station the train reaches n days after leaving its origin.
String shiftDays(String d, int n) {
  if (d.isEmpty || n == 0) return d;
  final l = d.split('-').map((x) => dows[(dows.indexOf(x) + n) % 7]).toList()..sort((a, b) => dows.indexOf(a).compareTo(dows.indexOf(b)));
  return l.join('-');
}

String fmtDist(double km) => km < 1 ? '${((km * 1000 / 10).round() * 10).clamp(10, 990)} m' : '${km.toStringAsFixed(1)} km';

String dayLabel(DateTime d) => '${_wd[d.weekday - 1]} ${d.day} ${_mn[d.month - 1]}';

/// Days between an instance start date and today (IST).
int daysAgo(DateTime start) {
  final n = istWall();
  return DateTime.utc(n.year, n.month, n.day).difference(start).inDays;
}

String greet() {
  final h = istWall().hour;
  return h < 5 ? 'Good night' : h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
}

String coachClass(String c) {
  final m = RegExp(r'^([A-Z]+)\d+$').firstMatch(c);
  if (m == null) return '';
  return const {'S': 'SL', 'B': '3A', 'M': '3E', 'A': '2A', 'H': '1A', 'HA': '1A', 'C': 'CC', 'E': 'EC', 'D': '2S', 'G': '3A', 'J': '3A'}[m.group(1)] ?? '';
}

String daysTxt(dynamic d) {
  final s = '${d ?? ''}';
  if (s.isEmpty) return '';
  if (s.toLowerCase() == 'daily' || s.split(RegExp(r'[-, ]+')).length == 7) return 'Daily';
  return s.replaceAll('-', ' ');
}
