import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../util.dart';

/// Top padding for screens drawn edge-to-edge.
double topPad(BuildContext c) => MediaQuery.of(c).padding.top + 22;
double botPad(BuildContext c) => MediaQuery.of(c).padding.bottom + 120;

class Hello extends StatelessWidget {
  final String title;
  final String sub;
  final String? note;
  final double size;
  const Hello(this.title, this.sub, {super.key, this.note, this.size = 42});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ts(size, w: FontWeight.w700, h: 1.05, ls: -0.9)),
        const SizedBox(height: 8),
        Text(sub, style: ts(19, c: C.ink2)),
        SizedBox(height: note == null ? 22 : 4),
        if (note != null) Padding(padding: const EdgeInsets.only(bottom: 22), child: Text(note!, style: ts(13, c: C.dim))),
      ]);
}

/// Board-section container (the lighter rounded sheet Bogie puts rows on).
class Sheet extends StatelessWidget {
  final List<Widget> children;
  final Widget? header;
  final bool topOnly;
  const Sheet({super.key, required this.children, this.header, this.topOnly = false});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 0),
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        decoration: BoxDecoration(
          color: C.c0,
          borderRadius: topOnly ? const BorderRadius.vertical(top: Radius.circular(36)) : BorderRadius.circular(36),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (header != null) header!, ...children]),
      );
}

class SheetHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  const SheetHeader(this.title, {super.key, this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 16),
          child: Row(children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(29, w: FontWeight.w700, ls: -0.4))),
            trailing ?? (onTap != null ? Icon(Icons.chevron_right_rounded, size: 30, color: C.ink) : const SizedBox()),
          ]),
        ),
      );
}

/// One row on a board: leading badge, three text lines, trailing column.
class BRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final Widget? sub;
  final String? sub2;
  final Widget? trailing;
  final VoidCallback? onTap;
  const BRow({super.key, required this.leading, required this.title, this.sub, this.sub2, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: C.bg,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                leading,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, w: FontWeight.w600)),
                    if (sub != null) Padding(padding: const EdgeInsets.only(top: 3), child: DefaultTextStyle(style: ts(14.5, c: C.ink2), maxLines: 1, overflow: TextOverflow.ellipsis, child: sub!)),
                    if (sub2 != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub2!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, c: C.dim))),
                  ]),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ]),
            ),
          ),
        ),
      );
}

/// ARR/DEP line used on the right of board rows: label, struck booked time, expected time.
class TimeLine extends StatelessWidget {
  final String label, sched, exp;
  final bool late;
  const TimeLine(this.label, this.sched, this.exp, {super.key, this.late = false});
  @override
  Widget build(BuildContext context) {
    if (sched.isEmpty) return const SizedBox();
    final changed = exp.isNotEmpty && exp != sched;
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
      Text(label, style: ts(12, c: C.ink2, ls: 0.7)),
      const SizedBox(width: 6),
      if (changed) ...[Text(sched, style: ts(15, c: C.dim, strike: true)), const SizedBox(width: 6)],
      Text(changed ? exp : sched, style: ts(19, w: FontWeight.w600, c: changed && late ? C.salmon : C.ink)),
    ]);
  }
}

class PillSearch extends StatelessWidget {
  final IconData icon;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool caps;
  const PillSearch({super.key, required this.icon, required this.hint, required this.controller, required this.onChanged, this.caps = false});
  @override
  Widget build(BuildContext context) => Container(
        height: 56,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
        child: Row(children: [
          Icon(icon, color: C.ink, size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.none,
              style: ts(17),
              cursorColor: C.pri,
              decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: hint, hintStyle: ts(17, c: C.ink2)),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                controller.clear();
                onChanged('');
              },
              child: Icon(Icons.close_rounded, color: C.ink2),
            ),
        ]),
      );
}

class Chip2 extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final bool muted;
  const Chip2(this.label, {super.key, this.on = false, this.onTap, this.muted = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 9),
        child: Material(
          color: on ? C.ton : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? C.ton : (muted ? C.ton : C.outline))),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 17),
              alignment: Alignment.center,
              child: Text(label, style: ts(15, w: FontWeight.w500, c: muted ? C.ink2 : C.ink)),
            ),
          ),
        ),
      );
}

class ChipRow extends StatelessWidget {
  final List<Widget> children;
  const ChipRow(this.children, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: EdgeInsets.zero, clipBehavior: Clip.none, children: children),
      );
}

class StatusChip extends StatelessWidget {
  final String text;
  final Color? fg, bg;
  const StatusChip(this.text, {super.key, this.fg, this.bg});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: bg ?? C.ton, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: ts(14, w: FontWeight.w500, c: fg ?? C.ink)),
      );
}

class Empty extends StatelessWidget {
  final String title;
  final String? sub;
  final VoidCallback? onRetry;
  const Empty(this.title, {super.key, this.sub, this.onRetry});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(children: [
          Text(title, textAlign: TextAlign.center, style: ts(18, w: FontWeight.w600)),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(sub!, textAlign: TextAlign.center, style: ts(15, c: C.ink2))),
          if (onRetry != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FilledButton.tonal(
                onPressed: onRetry,
                style: FilledButton.styleFrom(backgroundColor: C.ton, foregroundColor: C.ink),
                child: Text('Try again', style: ts(15, w: FontWeight.w500)),
              ),
            ),
        ]),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator(color: C.pri, strokeCap: StrokeCap.round)),
      );
}

/// One stop on a vertical timeline: times on the left, rail in the middle, station on the right.
class TLRow extends StatelessWidget {
  final List<(String, String, String, bool)> times; // label, booked, expected, late
  final String name;
  final List<Widget> meta;
  final int state; // 0 upcoming, 1 passed, 2 current
  final bool first, last;
  const TLRow({super.key, required this.times, required this.name, this.meta = const [], required this.state, required this.first, required this.last});

  @override
  Widget build(BuildContext context) {
    final passed = state == 1, cur = state == 2;
    Color railTop = first ? Colors.transparent : (passed || cur ? C.pri : C.rail);
    Color railBot = last ? Colors.transparent : (passed ? C.pri : C.rail);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 108,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final t in times) ..._time(t),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Column(children: [
            Container(width: 4, height: cur ? 2 : 6, decoration: BoxDecoration(color: railTop, borderRadius: BorderRadius.circular(2))),
            Container(
              width: cur ? 28 : 18,
              height: cur ? 28 : 18,
              decoration: BoxDecoration(shape: BoxShape.circle, color: cur ? C.salmon : (passed ? C.pri : C.dot)),
            ),
            Expanded(child: Container(width: 4, decoration: BoxDecoration(color: railBot, borderRadius: BorderRadius.circular(2)))),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: ts(19, w: FontWeight.w600, h: 1.25, c: passed ? C.ink2 : C.ink)),
              if (meta.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Wrap(spacing: 12, children: meta)),
            ]),
          ),
        ),
      ]),
    );
  }

  List<Widget> _time((String, String, String, bool) t) {
    final (label, sched, exp, late) = t;
    if (sched.isEmpty) return const [];
    final changed = exp.isNotEmpty && exp != sched;
    if (changed) {
      return [
        Row(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(label, style: ts(12.5, c: C.ink2, ls: 0.7)),
          const SizedBox(width: 7),
          Text(sched, style: ts(17, c: C.ink2, strike: true)),
        ]),
        Text(exp, style: ts(21, w: FontWeight.w600, h: 1.25, c: late ? C.salmon : C.ink)),
      ];
    }
    return [
      Row(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(label, style: ts(12.5, c: C.ink2, ls: 0.7)),
        const SizedBox(width: 7),
        Text(sched, style: ts(21, w: FontWeight.w600, h: 1.25)),
      ]),
    ];
  }
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), margin: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).padding.bottom + 96)));
}

// ======================================================================= round 2 widgets

/// Key–value line used inside dialogs.
class KV extends StatelessWidget {
  final String k, v;
  final bool last;
  const KV(this.k, this.v, {super.key, this.last = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: C.ton.withValues(alpha: 0.6)))),
        child: Row(children: [
          Text(k, style: ts(15, c: C.ink2)),
          const SizedBox(width: 12),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: ts(15, w: FontWeight.w600))),
        ]),
      );
}

/// M3 dialog with a title, free content and text buttons. Returns the tapped label's value.
Future<T?> dlg<T>(BuildContext context, String title, List<Widget> body, List<(String, T?)> actions) => showDialog<T>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.c1,
        title: Text(title, style: ts(22, w: FontWeight.w600)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: body)),
        actions: [
          for (final (l, v) in actions)
            TextButton(onPressed: () => Navigator.pop(c, v), child: Text(l, style: ts(15, w: FontWeight.w600, c: C.pri))),
        ],
      ),
    );

Widget pText(String s, {double size = 15, Color? c}) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s, style: ts(size, c: c ?? C.ink2, h: 1.45)));

/// Pop-up calendar (Bogie style) with an "Any day" option. Returns (picked, date) — date null = any day.
Future<(bool, DateTime?)> pickDate(BuildContext context, DateTime? sel, {String title = 'Select date', bool allowAny = true}) async {
  final today = istToday();
  var cur = sel ?? today;
  var month = DateTime.utc(cur.year, cur.month);
  DateTime? pick = sel;
  const mons = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final r = await showDialog<(bool, DateTime?)>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final first = DateTime.utc(month.year, month.month, 1);
      final days = DateTime.utc(month.year, month.month + 1, 0).day;
      final lead = first.weekday % 7; // Sunday first
      final max = today.add(const Duration(days: 180));
      final canPrev = month.isAfter(DateTime.utc(today.year, today.month));
      return Dialog(
        backgroundColor: C.c1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ts(14, c: C.ink2)),
            const SizedBox(height: 6),
            Text(pick == null ? (allowAny ? 'Any day' : 'Pick a day') : dayLabel(pick!), style: ts(30, w: FontWeight.w600)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${mons[month.month - 1]} ${month.year}', style: ts(16, w: FontWeight.w600))),
              IconButton(onPressed: canPrev ? () => set(() => month = DateTime.utc(month.year, month.month - 1)) : null, icon: Icon(Icons.chevron_left_rounded, color: canPrev ? C.ink : C.dim)),
              IconButton(onPressed: () => set(() => month = DateTime.utc(month.year, month.month + 1)), icon: Icon(Icons.chevron_right_rounded, color: C.ink)),
            ]),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S']) Center(child: Text(d, style: ts(13, c: C.ink2))),
                for (var i = 0; i < lead; i++) const SizedBox(),
                for (var d = 1; d <= days; d++)
                  Builder(builder: (_) {
                    final dt = DateTime.utc(month.year, month.month, d);
                    final off = dt.isBefore(today) || dt.isAfter(max);
                    final isSel = pick != null && dt == pick;
                    final isToday = dt == today;
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: Material(
                        color: isSel ? C.pri : Colors.transparent,
                        shape: CircleBorder(side: isToday && !isSel ? BorderSide(color: C.pri) : BorderSide.none),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: off ? null : () => set(() => pick = dt),
                          child: Center(child: Text('$d', style: ts(15, c: off ? C.dim.withValues(alpha: 0.5) : isSel ? C.onPri : isToday ? C.pri : C.ink))),
                        ),
                      ),
                    );
                  }),
              ],
            ),
            Row(children: [
              if (allowAny) TextButton(onPressed: () => Navigator.pop(c, (true, null)), child: Text('Any day', style: ts(15, w: FontWeight.w600, c: C.pri))),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: ts(15, w: FontWeight.w600, c: C.pri))),
              TextButton(onPressed: () => Navigator.pop(c, (true, pick)), child: Text('OK', style: ts(15, w: FontWeight.w600, c: C.pri))),
            ]),
          ]),
        ),
      );
    }),
  );
  return r ?? (false, sel);
}

/// Square-ish tonal icon button used in section headers (download / bookmark / schedule).
class IB2 extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;
  final String tip;
  const IB2(this.icon, this.onTap, {super.key, this.tip = ''});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Material(
          color: C.c2,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: SizedBox(width: 48, height: 48, child: Center(child: icon))),
        ),
      );
}

/// Segmented control (Bogie pill).
class Seg<T> extends StatelessWidget {
  final List<(T, String, IconData?)> items;
  final T value;
  final ValueChanged<T> onChanged;
  const Seg(this.items, this.value, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(color: C.c2, borderRadius: BorderRadius.circular(999)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (v, l, ic) in items)
            Expanded(
              child: Material(
                color: v == value ? C.pri : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(v),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (ic != null) ...[Icon(ic, size: 18, color: v == value ? C.onPri : C.ink), const SizedBox(width: 6)],
                    Flexible(child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w600, c: v == value ? C.onPri : C.ink))),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// Settings row with a switch.
class SwRow extends StatelessWidget {
  final String title, sub;
  final bool on;
  final ValueChanged<bool> onChanged;
  const SwRow(this.title, this.sub, this.on, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!on),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(16, w: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(sub, style: ts(13.5, c: C.ink2, h: 1.35)),
              ]),
            ),
            Switch(value: on, onChanged: onChanged, activeThumbColor: C.onPri, activeTrackColor: C.pri),
          ]),
        ),
      );
}

/// Grouped settings card.
class SGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets pad;
  const SGroup(this.children, {super.key, this.pad = EdgeInsets.zero});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: pad,
        decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class SHead extends StatelessWidget {
  final String t;
  const SHead(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(8, 22, 8, 10), child: Text(t, style: ts(20, w: FontWeight.w700)));
}

/// Multi-select chip with a check mark and a count.
class CheckChip extends StatelessWidget {
  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;
  const CheckChip(this.label, this.on, this.onTap, {super.key, this.count});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 8),
        child: Material(
          color: on ? C.ton : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? C.ton : C.outline)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (on) ...[Icon(Icons.check_rounded, size: 17, color: C.ink), const SizedBox(width: 6)],
                Text(label, style: ts(14.5, w: FontWeight.w500)),
                if (count != null) ...[const SizedBox(width: 6), Text('$count', style: ts(12.5, c: C.ink2))],
              ]),
            ),
          ),
        ),
      );
}

/// Full-width primary button.
class BigBtn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? bg, fg;
  const BigBtn(this.label, this.onTap, {super.key, this.icon, this.bg, this.fg});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        width: double.infinity,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(backgroundColor: bg ?? C.pri, foregroundColor: fg ?? C.onPri, shape: const StadiumBorder()),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 10)],
            Text(label, style: ts(17, w: FontWeight.w600, c: fg ?? C.onPri)),
          ]),
        ),
      );
}

/// Small tonal pill button ("In train", "Track").
class PillBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  const PillBtn(this.label, this.icon, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Material(
        color: onTap == null ? C.c2 : C.ton,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 19, color: onTap == null ? C.dim : C.onTon),
              const SizedBox(width: 7),
              Text(label, style: ts(15, w: FontWeight.w600, c: onTap == null ? C.dim : C.onTon)),
            ]),
          ),
        ),
      );
}


/// The "not official" info card that always stays (bottom of Trains Home and of the Buses Trip screen).
class OffNote extends StatelessWidget {
  final String text;
  const OffNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 18),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_rounded, size: 20, color: C.ink2),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: ts(13.5, c: C.ink2, h: 1.5))),
        ]),
      );
}

/// A tonal note card with an optional action (e.g. a download in progress, or a retry).
class NoteCard extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? fg;
  final double? progress;
  final (String, VoidCallback)? action;
  const NoteCard(this.text, {super.key, this.icon = Icons.info_rounded, this.fg, this.progress, this.action});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: fg ?? C.ink2),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: ts(14, c: fg ?? C.ink2, h: 1.4))),
            if (action != null) TextButton(onPressed: action!.$2, child: Text(action!.$1, style: ts(14, w: FontWeight.w600, c: C.pri))),
          ]),
          if (progress != null)
            Padding(padding: const EdgeInsets.only(top: 10), child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: progress, minHeight: 5, color: C.pri, backgroundColor: C.ton))),
        ]),
      );
}
