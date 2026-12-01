# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
# Rewrites the KJV table and the book order in include/lxx_rahlfs_defs.inc
import pickle, re, sys
out = pickle.load(open('final2.pkl', 'rb'))
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
rows = []
for tb, ch, idx, lab, cat, fin, part, sref in out:
    if 40 <= tb <= 66:
        continue
    ident = '%d,%d,%d' % (tb, ch, idx)
    if fin == ident and not part:
        continue
    if fin:
        kb, kc, kv = map(int, fin.split(','))
    else:
        kb = kc = kv = 0
    rows.append((tb, ch, idx, kb, kc, kv, part))
rows.sort(key=lambda r: r[:3])
body = ',\n'.join('    (BookID: %d; Chapter: %d; VerseIndex: %d; KjvBook: %d; KjvChapter: %d; KjvVerse: %d; KjvPart: %d)' % r for r in rows)
start = s.index('  RahlfsKjvOverrides: array[')
end = s.index('  );', start) + 4
s = s[:start] + '  RahlfsKjvOverrides: array[0..%d] of TRahlfsKjvOverrideDef = (\n%s\n  );' % (len(rows) - 1, body) + s[end:]
s = re.sub(r'RAHLFS_KJV_OVERRIDE_COUNT = \d+;', 'RAHLFS_KJV_OVERRIDE_COUNT = %d;' % len(rows), s)
s = s.replace('    KjvVerse: SmallInt;\n  end;', '    KjvVerse: SmallInt;\n    KjvPart: SmallInt;   // 1: a title, an added or repeated text, or part of the KJV verse\n  end;', 1)
order_old = '1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 67, 15, 17, 70, 69, 71, 72, 73, 74, 19, 86, 20, 21, 22, 18, 76, 77, 85, 28, 33, 30, 29, 32, 31, 34, 35, 36, 37, 38, 39, 23, 24, 78, 25, 79, 26, 82, 27, 81'
order_new = '1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 67, 15, 17, 70, 69, 71, 72, 73, 74, 19, 86, 20, 21, 22, 18, 76, 77, 85, 28, 30, 33, 29, 31, 32, 34, 35, 36, 37, 38, 39, 23, 24, 78, 25, 79, 26, 81, 27, 82'
assert order_old in s
s = s.replace(order_old, order_new)
s = s.replace('{ Generated from Eliran Wong LXX-Rahlfs-1935 (CATSS) and STEPBible TVTMS / LXX_Rahlfs }',
 '{ Generated from Eliran Wong LXX-Rahlfs-1935 (CATSS) and STEPBible TVTMS / LXX_Rahlfs.\n  KJV table revised in 2.0.0.034 by scripts/lxx/merge2.py and emit_defs.py:\n  TVTMS rules that apply to the Rahlfs text win; otherwise the Greek of each\n  verse decides. Deuterocanon and additions carry KJV Apocrypha references. }')
open(p, 'w', encoding='utf-8').write(s)
print('entries', len(rows))
