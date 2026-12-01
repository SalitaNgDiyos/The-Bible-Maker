# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
#!/usr/bin/env python3
"""Builds the Rahlfs LXX verse list and the Rahlfs -> KJV(A) verse map for
The Bible Maker.

Inputs
  catss_verses.csv  verse list of the CATSS LXX (Rahlfs 1935), from
                    eliranwong/LXX-Rahlfs-1935 08_versification (ref, word index)
  words.csv         CATSS words (index, ..., word) for verse lengths
  tvtms.txt         STEPBible TVTMS versification data (Tyndale House, CC BY 4.0)

Outputs
  rahlfs_verses.tsv  tbm_book  chapter  verse  label  catss_ref  tvtms_ref
  rahlfs_kjv.tsv     tbm_book chapter verse_key  ->  kjv_book chapter verse part action
"""
import re, sys, collections

# CATSS book -> (TBM book id, TVTMS book, LXX name)
BOOKS = [
    ('Gen', 1, 'Gen', 'Genesis'), ('Exod', 2, 'Exo', 'Exodus'), ('Lev', 3, 'Lev', 'Leviticus'),
    ('Num', 4, 'Num', 'Numbers'), ('Deut', 5, 'Deu', 'Deuteronomy'), ('JoshB', 6, 'Jos', 'Joshua'),
    ('JudgB', 7, 'Jdg', 'Judges'), ('Ruth', 8, 'Rut', 'Ruth'),
    ('1Sam', 9, '1Sa', '1 Kingdoms'), ('2Sam', 10, '2Sa', '2 Kingdoms'),
    ('1Kgs', 11, '1Ki', '3 Kingdoms'), ('2Kgs', 12, '2Ki', '4 Kingdoms'),
    ('1Chr', 13, '1Ch', '1 Paralipomenon'), ('2Chr', 14, '2Ch', '2 Paralipomenon'),
    ('1Esdr', 67, '1Es', '1 Esdras'), ('2Esdr', 15, 'Ezr', '2 Esdras'),
    ('Esth', 17, 'Est', 'Esther'), ('Jdt', 70, 'Jdt', 'Judith'), ('TobBA', 69, 'Tob', 'Tobit'),
    ('1Macc', 71, '1Ma', '1 Maccabees'), ('2Macc', 72, '2Ma', '2 Maccabees'),
    ('3Macc', 73, '3Ma', '3 Maccabees'), ('4Macc', 74, '4Ma', '4 Maccabees'),
    ('Ps', 19, 'Psa', 'Psalms'), ('Odes', 86, 'Oda', 'Odes'), ('Prov', 20, 'Pro', 'Proverbs'),
    ('Eccl', 21, 'Ecc', 'Ecclesiastes'), ('Song', 22, 'Sng', 'Song of Songs'), ('Job', 18, 'Job', 'Job'),
    ('Wis', 76, 'Wis', 'Wisdom of Solomon'), ('Sir', 77, 'Sir', 'Sirach'),
    ('PsSol', 85, 'Pss', 'Psalms of Solomon'),
    ('Hos', 28, 'Hos', 'Hosea'), ('Amos', 30, 'Amo', 'Amos'), ('Mic', 33, 'Mic', 'Micah'),
    ('Joel', 29, 'Jol', 'Joel'), ('Obad', 31, 'Oba', 'Obadiah'), ('Jonah', 32, 'Jon', 'Jonah'),
    ('Nah', 34, 'Nam', 'Nahum'), ('Hab', 35, 'Hab', 'Habakkuk'), ('Zeph', 36, 'Zep', 'Zephaniah'),
    ('Hag', 37, 'Hag', 'Haggai'), ('Zech', 38, 'Zec', 'Zechariah'), ('Mal', 39, 'Mal', 'Malachi'),
    ('Isa', 23, 'Isa', 'Isaiah'), ('Jer', 24, 'Jer', 'Jeremiah'), ('Bar', 78, 'Bar', 'Baruch'),
    ('Lam', 25, 'Lam', 'Lamentations'), ('EpJer', 79, 'Lje', 'Letter of Jeremiah'),
    ('Ezek', 26, 'Ezk', 'Ezekiel'), ('SusTh', 81, 'Sus', 'Susanna'), ('DanTh', 27, 'Dan', 'Daniel'),
    ('BelTh', 82, 'Bel', 'Bel and the Dragon'),
]
CATSS = {b[0]: b for b in BOOKS}
LETTERS = 'abcdefghiklmnopqrstuvwxyz'      # Rahlfs letters, no j


def load_inventory():
    rows = [l.rstrip('\n').split('\t') for l in open('catss_verses.csv', encoding='utf-8-sig') if l.strip()]
    starts = [int(r[1]) for r in rows]
    inv = []   # dicts in Rahlfs order (CATSS file order is per book; reorder by BOOKS)
    for i, (ref, start) in enumerate(rows):
        start = int(start)
        book = ref.split('.')[0]
        if book not in CATSS:
            continue
        rest = ref[len(book) + 1:]
        ch_s, vs = rest.split('.', 1)
        length = (starts[i + 1] if i + 1 < len(rows) else start + 20) - start
        if ch_s == 'Prolog':
            ch = 0
        else:
            ch = int(ch_s)
        m = re.fullmatch(r'(\d+)([a-z]?)', vs)
        if m:
            v, letter = int(m.group(1)), m.group(2)
        elif vs == '27/28':                   # Jer 7:27/28: verse 27 is absent in the LXX
            v, letter = 28, ''
        else:
            raise SystemExit('unknown ref ' + ref)
        sub = LETTERS.index(letter) + 1 if letter else 0
        if book == 'Esth' and ch == 1 and v == 1:   # CATSS calls Rahlfs 1:1 "1:1s"
            if letter == 's':
                sub = 0
        label = str(v) + letter
        if book == 'Esth' and ch == 1 and v == 1 and letter == 's':
            label = '1'
        inv.append(dict(catss=ref, book=book, ch=ch, v=v, sub=sub, label=label, length=length))
    order = {b[0]: n for n, b in enumerate(BOOKS)}
    inv.sort(key=lambda r: order[r['book']])     # stable: keeps CATSS order inside a book
    # Esther 1:1 must come after its additions 1:1a-r (CATSS already has it last)
    return inv


def tv_ref(r):
    """(tvtms book, chapter, verse, sub) of an inventory verse"""
    tb = CATSS[r['book']][2]
    ch = r['ch']
    if r['book'] == '2Esdr' and ch > 10:
        tb, ch = 'Neh', ch - 10
    return (tb, ch, r['v'], r['sub'])


REF = re.compile(r'^([1-4]?[A-Za-z]+)\.([0-9A-Za-z]+):(\d+|TextBeforeV1|Title)(?:[.!](\d+|[a-z]))?$')


def parse_ref(s):
    s = s.strip().rstrip('*')
    m = REF.match(s)
    if not m:
        return None
    b, ch, v, sub = m.groups()
    mb = re.match(r'([1-4]?)([A-Za-z]+)$', b)
    if mb:
        b = mb.group(1) + mb.group(2).capitalize()
    ch = int(ch) if ch.isdigit() else ch
    v = int(v) if v.isdigit() else v
    if sub is None:
        sub = 0
    elif sub.isdigit():
        sub = int(sub)
    else:
        sub = ord(sub) - ord('a') + 1      # TVTMS letters include j
    return (b, ch, v, sub)


class Bible:
    def __init__(self, inv):
        self.exist = set()
        self.length = collections.defaultdict(int)
        self.last = {}
        for r in inv:
            k = tv_ref(r)
            self.exist.add(k)
            self.length[k[:3]] += r['length']
            if k[3] == 0 and isinstance(k[2], int):
                self.last[k[:2]] = max(self.last.get(k[:2], 0), k[2])
            if k[3] > 0:
                self.exist.add(k[:3] + (0,))   # a verse with subverses exists

    def test(self, t):
        t = t.strip()
        if not t:
            return True
        m = re.fullmatch(r'(\S+?)=(Exist|NotExist|Last)', t)
        if m:
            ref = parse_ref(m.group(1))
            if ref is None:
                return None
            b, ch, v, sub = ref
            if b == 'Ps2':
                e = False                      # Psalm 151 is inside Psalms
            elif v in ('TextBeforeV1', 'Title'):
                e = False                      # Rahlfs keeps psalm titles inside verse 1
            else:
                e = (b, ch, v, sub) in self.exist
            if m.group(2) == 'Exist':
                return e
            if m.group(2) == 'NotExist':
                return not e
            return self.last.get((b, ch)) == v
        m = re.fullmatch(r'([^<>]+)([<>])([^<>]+)', t)
        if m:
            def side(expr):
                total = 0
                for term in expr.split('+'):
                    term = term.strip()
                    mult = 1
                    if term.endswith('*2'):
                        term, mult = term[:-2], 2
                    ref = parse_ref(term)
                    if ref is None:
                        return None
                    total += mult * self.length[ref[:3]]
                return total
            la, lb = side(m.group(1)), side(m.group(3))
            if la is None or lb is None:
                return None
            return la < lb if m.group(2) == '<' else la > lb
        return None


def load_tvtms():
    lines = open('tvtms.txt', encoding='utf-8-sig').read().split('\n')
    s = next(i for i, l in enumerate(lines) if l.startswith('#DataStart(Expanded)'))
    e = next(i for i, l in enumerate(lines) if l.startswith('#DataEnd(Expanded)'))
    out = []
    for l in lines[s + 1:e]:
        p = l.split('\t')
        if len(p) < 9 or not p[1].strip() or p[1].startswith('SourceRef'):
            continue
        out.append(dict(type=p[0].strip(), src=p[1].strip(), std=p[2].strip(), action=p[3].strip(),
                        note=p[5].strip(), tests=p[8].strip()))
    return out


def main():
    inv = load_inventory()
    bible = Bible(inv)
    rows = load_tvtms()
    unknown_tests = collections.Counter()
    applied = collections.defaultdict(list)
    for r in rows:
        ok = True
        for t in r['tests'].split('&'):
            res = bible.test(t)
            if res is None:
                unknown_tests[t.strip()] += 1
                ok = False
                break
            if not res:
                ok = False
                break
        if not ok:
            continue
        src = parse_ref(r['src'])
        if src is None:
            unknown_tests['SRC ' + r['src']] += 1
            continue
        applied[src].append(r)

    print('inventory', len(inv), 'rows applied', sum(map(len, applied.values())),
          'sources', len(applied), file=sys.stderr)
    print('unknown tests', unknown_tests.most_common(15), file=sys.stderr)

    with open('rahlfs_verses.tsv', 'w', encoding='utf-8') as f:
        for r in inv:
            b = CATSS[r['book']]
            f.write('\t'.join(map(str, [b[1], r['ch'], r['v'], r['sub'], r['label'], r['catss']])) + '\n')

    multi = 0
    with open('rahlfs_kjv.tsv', 'w', encoding='utf-8') as f:
        for r in inv:
            k = tv_ref(r)
            hits = applied.get(k, [])
            # a base verse with subverses: TVTMS writes it as "!0"
            if r['sub'] == 0 and not hits:
                hits = []
            if len(hits) > 1:
                acts = {(h['std'], h['action']) for h in hits}
                if len(acts) > 1:
                    multi += 1
                    print('MULTI', r['catss'], [(h['type'], h['std'], h['action']) for h in hits], file=sys.stderr)
            h = hits[0] if hits else None
            std = h['std'] if h else '%s.%s:%s' % (k[0], k[1], k[2])
            act = h['action'] if h else 'Keep verse (default)'
            b = CATSS[r['book']]
            f.write('\t'.join(map(str, [b[1], r['ch'], r['label'], r['catss'], '%s.%s:%s%s' % (k[0], k[1], k[2], '!%d' % k[3] if k[3] else ''), std, act])) + '\n')
    print('multi', multi, file=sys.stderr)


if __name__ == '__main__':
    main()
