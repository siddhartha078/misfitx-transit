import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'more_content.dart';
import 'settings.dart';

Future<void> openUrl(BuildContext c, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && c.mounted) toast(c, "Couldn't open $url");
}

/// Helplines open the dial screen (ACTION_DIAL): nothing is called until you press call.
Future<void> dial(BuildContext c, String number) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: number)).catchError((_) => false);
  if (!ok && c.mounted) toast(c, 'Dial $number');
}

IconData linkIcon(String k) => switch (k) {
      'train' => Icons.train_rounded,
      'ticket' => Icons.confirmation_number_rounded,
      'cart' => Icons.shopping_cart_rounded,
      'bus' => Icons.directions_bus_rounded,
      _ => Icons.link_rounded,
    };

class MRow extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final Widget? trailing;
  final VoidCallback onTap;
  const MRow(this.icon, this.title, this.sub, this.onTap, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: C.c3, shape: BoxShape.circle), child: Icon(icon, size: 21, color: C.pri)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(16.5, w: FontWeight.w500)),
                if (sub.isNotEmpty) Text(sub, style: ts(13.5, c: C.ink2)),
              ]),
            ),
            trailing ?? Icon(Icons.chevron_right_rounded, size: 24, color: C.ink2),
          ]),
        ),
      );
}

/// The mode button's tap opens this. Trains and Buses each have their own.
class MorePage extends StatelessWidget {
  final int module;
  const MorePage({super.key, required this.module});

  @override
  Widget build(BuildContext context) {
    final isT = module == 0;
    final g = isT ? trainGuides : busGuides, links = isT ? trainLinks : busLinks, hl = isT ? trainHelplines : busHelplines;
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: ListView(padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, mq.padding.bottom + 30), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
          const SizedBox(width: 6),
          Text('More', style: ts(21, w: FontWeight.w500)),
        ]),
        const SHead('Travel guides'),
        SGroup([for (final x in g) MRow(Icons.menu_book_rounded, x.title, x.sub, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuidePage(guide: x))))]),
        const SHead('Official services'),
        SGroup([for (final l in links) MRow(linkIcon(l.icon), l.title, l.host, () => openUrl(context, l.url), trailing: Icon(Icons.open_in_new_rounded, size: 20, color: C.ink2))]),
        const SHead('Helplines'),
        SGroup([
          for (final h in hl) MRow(Icons.phone_rounded, h.number, h.desc, () => dial(context, h.dial), trailing: const SizedBox()),
          if (!isT) MRow(Icons.mail_rounded, busEmail, 'TGSRTC enquiry email', () => openUrl(context, 'mailto:$busEmail'), trailing: const SizedBox()),
        ]),
        const SHead('App'),
        SGroup([
          MRow(Icons.settings_rounded, 'Settings', isT ? 'Train alerts, offline timetable, appearance' : 'Bus alerts, offline maps, storage, appearance',
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(module: module)))),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
          child: Text("${isT ? 'Official links open Indian Railways or IRCTC websites.' : 'Official links open TGSRTC websites.'} misfitx's transit isn't affiliated with any of them. No ads.",
              style: ts(12.5, c: C.dim, h: 1.45)),
        ),
      ]),
    );
  }
}

class GuidePage extends StatelessWidget {
  final Guide guide;
  const GuidePage({super.key, required this.guide});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: ListView(padding: EdgeInsets.fromLTRB(18, mq.padding.top + 6, 18, mq.padding.bottom + 30), children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
          const SizedBox(width: 6),
          Expanded(child: Text(guide.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(21, w: FontWeight.w500))),
        ]),
        const SizedBox(height: 10),
        for (final b in guide.body) _block(b),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_rounded, size: 20, color: C.ink2),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Last checked $guideChecked. Rules change, so check the official page before you rely on this.', style: ts(13.5, c: C.ink2, h: 1.5)),
                const SizedBox(height: 6),
                GestureDetector(onTap: () => openUrl(context, guide.url), child: Text(guide.urlLabel, style: ts(14, c: C.pri, w: FontWeight.w600))),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _block(GB b) => switch (b) {
        GP(:final t) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text(t, style: ts(15.5, c: C.ink2, h: 1.55))),
        GH(:final t) => Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 10), child: Text(t, style: ts(18, w: FontWeight.w600))),
        GUL(:final items) => Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 4, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('•  ', style: ts(15.5, c: C.ink2, h: 1.55)),
                    Expanded(child: Text(i, style: ts(15.5, c: C.ink2, h: 1.55))),
                  ]),
                ),
            ]),
          ),
        GKT(:final rows) => Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: BoxDecoration(color: C.c1, borderRadius: BorderRadius.circular(24)),
            child: Column(children: [
              for (final (k, v) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 108, child: Text(k, style: ts(15, w: FontWeight.w600, h: 1.4))),
                    Expanded(child: Text(v, style: ts(15, c: C.ink2, h: 1.4))),
                  ]),
                ),
            ]),
          ),
      };
}
