/// Phonetic key for Indian place names: secundrabad = secunderabad, vijaywada = vijayawada,
/// qazipet = kazipet. Same folding as tool/build_train_db.py and the data repo's common.py.
const _pairs = [
  ['ph', 'f'], ['bh', 'b'], ['dh', 'd'], ['th', 't'], ['kh', 'k'], ['gh', 'g'], ['jh', 'j'], //
  ['sh', 's'], ['ch', 'C'], ['ck', 'k'], ['c', 'k'], ['C', 'c'], ['q', 'k'], ['x', 'ks'], //
  ['w', 'v'], ['z', 'j'], ['y', 'i'],
];

String phon(String s) {
  var t = s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  for (final p in _pairs) {
    t = t.replaceAll(p[0], p[1]);
  }
  if (t.isEmpty) return '';
  final b = StringBuffer(t[0]);
  var last = t[0];
  for (var i = 1; i < t.length; i++) {
    final ch = t[i];
    if ('aeiouh'.contains(ch)) continue;
    if (ch != last) {
      b.write(ch);
      last = ch;
    }
  }
  return b.toString();
}

/// Phonetic key of every word, for FTS queries against the search packs' `ph` column.
List<String> phonWords(String s) => s.split(RegExp(r'[^A-Za-z]+')).map(phon).where((p) => p.length >= 2).toList();

/// Upper-case A–Z0–9 only (aliases, codes).
String normKey(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
