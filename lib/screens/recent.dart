import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import '../data/tt.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/shapes.dart';
import '../widgets/ui.dart';
import 'rows.dart';

class RecentScreen extends StatelessWidget {
  const RecentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final r = Store.recent;
    return Scaffold(
      body: FutureBuilder(
        future: TT.trains(),
        builder: (c, s) => ListView(padding: EdgeInsets.fromLTRB(16, mq.padding.top + 6, 16, mq.padding.bottom + 30), children: [
          Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink), iconSize: 26),
            const SizedBox(width: 6),
            Text('Recent trains', style: ts(21, w: FontWeight.w500)),
          ]),
          const SizedBox(height: 10),
          if (r.isEmpty)
            const Empty('No recent trains yet', sub: 'Trains you open show up here.')
          else
            Sheet(children: [
              for (final no in r)
                (() {
                  final m = s.data?[no];
                  return BRow(
                    leading: Cookie(ini(m != null ? titleCase(Store.sname('${m[3]}')) : no)),
                    title: m != null ? titleCase(m[1]) : no,
                    sub: Text(m != null ? '$no  ·  ${titleCase(Store.sname('${m[2]}'))} → ${titleCase(Store.sname('${m[3]}'))}' : no),
                    trailing: Icon(Icons.chevron_right_rounded, color: C.ink2),
                    onTap: () => openTrain(c, no, name: m != null ? titleCase(m[1]) : null),
                  );
                })(),
            ]),
        ]),
      ),
    );
  }
}
