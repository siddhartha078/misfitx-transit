import 'package:material_ui/material_ui.dart';
import '../data/prefs.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'rows.dart';
import 'runcheck.dart';

/// Bumped whenever a train is saved or removed, so the Saved tab redraws.
final savedRev = ValueNotifier<int>(0);

/// Save [no] for [date] (with the From/To it was opened with). Returns false if it was already saved (and removes it).
bool toggleSaved(String no, String name, DateTime date, {String? from, String? to}) {
  final k = isoDate(date);
  final l = Prefs.savedT;
  final had = l.any((x) => x['no'] == no && x['date'] == k);
  l.removeWhere((x) => x['no'] == no && x['date'] == k);
  if (!had) l.add({'no': no, 'nm': name, 'date': k, 'from': from, 'to': to});
  Prefs.savedT = l;
  savedRev.value++;
  return !had;
}

bool isSaved(String no, DateTime? date) {
  final l = Prefs.savedT;
  if (date != null) return l.any((x) => x['no'] == no && x['date'] == isoDate(date));
  final t = isoDate(istToday());
  return l.any((x) => x['no'] == no && '${x['date']}'.compareTo(t) >= 0);
}

/// Saved tab: trains saved for a date. Upcoming (with a status chip) and Past.
class SavedPage extends StatelessWidget {
  const SavedPage({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: savedRev,
        builder: (c, _, _) => FutureBuilder(
          future: TT.trains(),
          builder: (c, s) {
            final tk = isoDate(istToday());
            final all = Prefs.savedT;
            final up = all.where((x) => '${x['date']}'.compareTo(tk) >= 0).toList()..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
            final past = all.where((x) => '${x['date']}'.compareTo(tk) < 0).toList()..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
            return ListView(padding: EdgeInsets.only(top: topPad(context), bottom: botPad(context)), children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Hello('Saved', 'Trains you saved for a date', note: "Save one with the bookmark on a train's page", size: 40)),
              if (up.isEmpty)
                const Empty('No upcoming trips saved', sub: 'Open a train from Plan trip and tap the bookmark to save it for that day.')
              else
                Sheet(children: [for (final x in up) _row(c, x, s.data, false)]),
              if (past.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 12, 10),
                  child: Row(children: [
                    Expanded(child: Text('Past', style: ts(24, w: FontWeight.w700))),
                    TextButton(
                      onPressed: () {
                        Prefs.savedT = up;
                        savedRev.value++;
                      },
                      child: Text('Clear past', style: ts(14.5, w: FontWeight.w600, c: C.pri)),
                    ),
                  ]),
                ),
                Sheet(children: [for (final x in past) _row(c, x, s.data, true)]),
              ],
            ]);
          },
        ),
      );

  Widget _row(BuildContext c, Map<String, dynamic> x, Map<String, List>? t, bool old) {
    final no = '${x['no']}', date = parseIso('${x['date']}')!;
    final from = x['from'] as String?, to = x['to'] as String?;
    Widget? chip;
    if (!old && t != null) {
      chip = FutureBuilder(
        future: TT.sched(no),
        builder: (_, s) {
          final rc = s.hasData ? runCheck('${t[no]?[4] ?? ''}', s.data!, date, from: from, to: to) : null;
          if (rc == null) return const SizedBox();
          return switch (rc.k) {
            RunKind.no => StatusChip('No run', fg: C.salmon, bg: C.c3),
            RunKind.future => StatusChip('Not departed', fg: C.amber, bg: C.c3),
            RunKind.run => StatusChip('Running', fg: C.green, bg: C.greenBg),
            RunKind.done => StatusChip('Finished', fg: C.ink2, bg: C.c3),
          };
        },
      );
    }
    final o = date.difference(istToday()).inDays;
    final lb = o == 0 ? 'Today · ${dayLabel(date)}' : o == 1 ? 'Tomorrow · ${dayLabel(date)}' : dayLabel(date);
    return Opacity(
      opacity: old ? 0.5 : 1,
      child: BRow(
        leading: Cookie('${date.day}', size: 54),
        title: '${x['nm'] ?? no}',
        sub: Text('$no  ·  $lb'),
        sub2: from != null && to != null ? '${titleCase(Store.sname(from))} → ${titleCase(Store.sname(to))}' : null,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          ?chip,
          IconButton(
            onPressed: () {
              final l = Prefs.savedT..removeWhere((y) => y['no'] == no && y['date'] == x['date']);
              Prefs.savedT = l;
              savedRev.value++;
              toast(c, 'Removed from Saved.');
            },
            icon: Icon(Icons.close_rounded, color: C.ink2),
            tooltip: 'Remove',
          ),
        ]),
        onTap: () => openTrain(c, no, name: '${x['nm'] ?? no}', runDate: date, from: from, to: to),
      ),
    );
  }
}
