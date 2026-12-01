# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""CATSS numbers Rahlfs Proverbs 25-29 as chapters 32-36. Rahlfs prints them as
25-29 (after 31:1-9), so rename them in include/lxx_rahlfs_defs.inc and keep
the label and KJV tables sorted by (book, chapter, verse) for binary search."""
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
def fix(m):
    ch = int(m.group(2))
    return m.group(1) + str(ch - 7 if 32 <= ch <= 36 else ch)
s = re.sub(r'(BookID: 20; Chapter: )(\d+)', fix, s)
for name in ('RahlfsSpecialLabels', 'RahlfsKjvOverrides'):
    start = s.index('  %s: array[' % name)
    body_start = s.index('(\n', start) + 2
    end = s.index('\n  );', body_start)
    rows = s[body_start:end].split(',\n')
    key = lambda r: tuple(int(x) for x in re.findall(r'(?:BookID|Chapter|VerseIndex): (\d+)', r)[:3])
    rows.sort(key=key)
    s = s[:body_start] + ',\n'.join(rows) + s[end:]
open(p, 'w', encoding='utf-8').write(s)
