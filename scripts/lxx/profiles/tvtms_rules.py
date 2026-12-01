# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Evaluates the STEPBible TVTMS versification rules (Tyndale House,
CC BY 4.0, https://github.com/STEPBible/STEPBible-Data) for one Bible's verse
list, as scripts/lxx/build_map.py does for Rahlfs, and turns the standard
reference of each verse into a TBM KJV / KJV Apocrypha reference.

A verse list is [(tvtms_book, chapter, verse, sub, words)] in the Bible's
order; sub is 0, or 1, 2 ... for lettered verses; words is its length.
"""
import collections, re

TV2TBM = {'Gen': 1, 'Exo': 2, 'Lev': 3, 'Num': 4, 'Deu': 5, 'Jos': 6, 'Jdg': 7, 'Rut': 8,
          '1Sa': 9, '2Sa': 10, '1Ki': 11, '2Ki': 12, '1Ch': 13, '2Ch': 14, 'Ezr': 15,
          'Neh': 16, 'Est': 17, 'Job': 18, 'Psa': 19, 'Pro': 20, 'Ecc': 21, 'Sng': 22,
          'Isa': 23, 'Jer': 24, 'Lam': 25, 'Ezk': 26, 'Dan': 27, 'Hos': 28, 'Jol': 29,
          'Amo': 30, 'Oba': 31, 'Jon': 32, 'Mic': 33, 'Nam': 34, 'Hab': 35, 'Zep': 36,
          'Hag': 37, 'Zec': 38, 'Mal': 39, '1Es': 67, '2Es': 68, '4Es': 68, 'Tob': 69,
          'Jdt': 70, '1Ma': 71, '2Ma': 72, '3Ma': 73, '4Ma': 74, 'Man': 75, 'Wis': 76,
          'Sir': 77, 'Bar': 78, 'Lje': 79, 'S3y': 80, 'S3Y': 80, 'Sus': 81, 'Bel': 82, 'Ade': 83,
          'Esg': 17, 'Oda': 86, 'Pss': 85}

REF = re.compile(r'^([1-4]?[A-Za-z]+)\.([0-9A-Za-z]+):(\d+|TextBeforeV1|Title)(?:[.!](\d+|[a-z]))?$')


def norm_book(b):
    m = re.match(r'([1-4]?)([A-Za-z]+)$', b)
    return m.group(1) + m.group(2).capitalize() if m else b


def parse_ref(s):
    s = s.strip().rstrip('*')
    m = REF.match(s)
    if not m:
        return None
    b, ch, v, sub = m.groups()
    b = norm_book(b)
    ch = int(ch) if ch.isdigit() else ch
    v = int(v) if v.isdigit() else v
    if sub is None:
        sub = 0
    elif sub.isdigit():
        sub = int(sub)
    else:
        sub = ord(sub) - ord('a') + 1
    return (b, ch, v, sub)


def load(path):
    lines = open(path, encoding='utf-8-sig').read().split('\n')
    s = next(i for i, l in enumerate(lines) if l.startswith('#DataStart(Expanded)'))
    e = next(i for i, l in enumerate(lines) if l.startswith('#DataEnd(Expanded)'))
    out = []
    for l in lines[s + 1:e]:
        p = l.split('\t')
        if len(p) < 9 or not p[1].strip() or p[1].startswith('SourceRef'):
            continue
        out.append(dict(type=p[0].strip(), src=p[1].strip(), std=p[2].strip(),
                        action=p[3].strip(), tests=p[8].strip()))
    return out


class Bible:
    def __init__(self, verses, titles_separate=False):
        """titles_separate: True, False, or None when a test on a title
        before verse 1 should pass either way"""
        self.exist, self.length, self.last = set(), collections.defaultdict(int), {}
        self.titles_separate = titles_separate
        for b, c, v, sub, n in verses:
            k = (b, c, v, sub)
            self.exist.add(k)
            if sub:
                self.exist.add((b, c, v, 0))
            self.length[(b, c, v)] += n
            if not sub:
                self.last[(b, c)] = max(self.last.get((b, c), 0), v)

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
            if v in ('TextBeforeV1', 'Title'):
                if self.titles_separate is None:
                    return True
                e = self.titles_separate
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
            a, b = side(m.group(1)), side(m.group(3))
            if a is None or b is None:
                return None
            return a < b if m.group(2) == '<' else a > b
        return None


def applied_rules(rules, bible, fallback=None):
    """{(book, chapter, verse, sub): [rule]} of the rules whose tests pass;
    a verse no rule fits takes the rules that fit the fallback Bible (the
    same verses, with any title test passing)"""
    if fallback is not None:
        out = applied_rules(rules, bible)
        for k, v in applied_rules(rules, fallback).items():
            if k not in out:
                out[k] = v
        return out
    out = collections.defaultdict(list)
    for r in rules:
        ok = True
        for t in r['tests'].split('&'):
            res = bible.test(t)
            if not res:
                ok = False
                break
        if not ok:
            continue
        src = parse_ref(r['src'])
        if src is not None:
            out[src].append(r)
    return out


def standard_to_kjv(std):
    """TBM (book, chapter, verse, part) of a TVTMS standard reference"""
    s = std.strip()
    m = re.match(r'([1-4]?[A-Za-z0-9]+)\.(\d+):(\d+|Title)(!?[a-z0-9]*)', s)
    if not m:
        return None
    b, ch, v, sub = norm_book(m.group(1)), int(m.group(2)), m.group(3), m.group(4)
    part = bool(sub) or (';' in s) or ('-' in s and s.index('-') > s.index(':'))
    if b == 'Psa' and ch == 151:
        return (84, 1, 1 if v == 'Title' else int(v), part)
    if b not in TV2TBM:
        return None
    book = TV2TBM[b]
    if v == 'Title':
        return (book, ch, 1, True)
    v = int(v)
    if book == 17 and (ch > 10 or (ch == 10 and v > 3)):
        book = 83                       # Rest of Esther (KJV Apocrypha 10:4-16:24)
    if book == 79:
        book, ch = 78, 6                # Letter of Jeremiah = KJV Baruch 6
    return (book, ch, v, part)
