#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Builds include/lxx_orthodox_defs.inc, the Orthodox (Apostoliki Diakonia)
versification profile.

usage: build_orthodox.py APOSTOLIKI_DIAKONIA_ODT RAHLFS_WORK_DIR

  APOSTOLIKI_DIAKONIA_ODT  the Greek Old Testament of the Apostoliki
                           Diakonia of the Church of Greece (edition of 1904,
                           as an .odt in which every verse number has the
                           character style "verse-number" and every chapter
                           is a "Heading 3"). Only the layout is read: the
                           books in the edition's order, the chapters and the
                           verse numbers. No text is stored in the profile.
  RAHLFS_WORK_DIR          the folder of scripts/lxx/build_map.py's inputs and
                           outputs (catss_verses.csv, words.csv and
                           rahlfs_verses.tsv: the CATSS Rahlfs text and its
                           verse list). The Greek of each verse of the
                           edition is compared with the Greek of the Rahlfs
                           verses to find the KJV (or KJV Apocrypha) verse it
                           belongs to, taken from include/lxx_rahlfs_defs.inc.

The edition counts Ezra and Nehemiah as two books, puts Susanna in front of
Daniel and Bel after it (as the Rahlfs profile does), numbers the Prayer of
Azariah inside Daniel 3, and has no Psalm 151 gap. A verse the edition
numbers differently from Rahlfs is found by its Greek: it takes the KJV verse
of the Rahlfs verse whose Greek it shares most, near the last verse found.
"""
import collections, re, sys, unicodedata, zipfile
from xml.etree import ElementTree as ET
import profile_common as pc

NS_TEXT = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0'
NS_OFFICE = 'urn:oasis:names:tc:opendocument:xmlns:office:1.0'
T = '{%s}' % NS_TEXT
O = '{%s}' % NS_OFFICE

# The 50 Old Testament books of the edition, in its order -> TBM book numbers.
# (Daniel holds Susanna first and Bel and the Dragon last: see read_edition.)
EDITION_BOOKS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 67, 15, 16, 69, 70, 17,
                 71, 72, 73, 19, 18, 20, 21, 22, 76, 77, 28, 30, 33, 29, 31, 32, 34, 35,
                 36, 37, 38, 39, 23, 24, 78, 25, 79, 26, 27, 74]
BOOK_ORDER = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 67, 15, 16, 69, 70, 17,
              71, 72, 73, 19, 18, 20, 21, 22, 76, 77, 28, 30, 33, 29, 31, 32, 34, 35,
              36, 37, 38, 39, 23, 24, 78, 25, 79, 26, 81, 27, 80, 82, 74]
SUSANNA, BEL, AZARIAH = 81, 82, 80
SIRACH = 77


# ---------------------------------------------------------------- the edition
def paragraphs(path):
    """[(kind, style, [('v', label) | ('t', text)])] of the document's body"""
    root = ET.fromstring(zipfile.ZipFile(path).read('content.xml'))
    body = root.find('{%s}body' % NS_OFFICE).find(O + 'text')
    out = []

    def is_verse(el):
        return el.tag == T + 'span' and el.get(T + 'style-name') == '_5f_verse-number'

    def walk(el, items):
        if el.text:
            items.append(('t', el.text))
        for c in el:
            if c.tag in (O + 'annotation',):
                pass                                   # reviewer's comment: skip
            elif is_verse(c):
                items.append(('v', ''.join(c.itertext()).strip()))
            elif c.tag == T + 's':
                items.append(('t', ' '))
            elif c.tag == T + 'span':
                walk(c, items)
            elif c.tag != O + 'annotation-end':
                walk(c, items)
            if c.tail:
                items.append(('t', c.tail))

    def top(el):
        for c in el:
            if c.tag in (T + 'p', T + 'h'):
                yield c
            elif c.tag in (T + 'list', T + 'list-item', T + 'section'):
                yield from top(c)
    for p in top(body):
        items = []
        walk(p, items)
        out.append((p.tag.split('}')[1], p.get(T + 'style-name') or '', items))
    return out


def read_edition(path):
    """{(book, chapter): [(label, text)]} in the edition's order"""
    books = []                  # (edition book index, name)
    layout = collections.OrderedDict()
    ib = -1
    ch = None
    book = None
    verse = None
    seen = collections.Counter()
    skipping = False
    for kind, style, items in paragraphs(path):
        text = ''.join(x for k, x in items if k == 't').strip()
        if style == 'Heading_20_2':
            ib += 1
            if ib >= len(EDITION_BOOKS):
                break
            book = EDITION_BOOKS[ib]
            ch, verse, skipping = None, None, False
            books.append((ib, text))
            continue
        if book is None:
            continue
        if style == 'Heading_20_3':
            if text.isdigit():
                nch = int(text)
            elif text == '':
                nch = (ch or 0) + 1            # an empty chapter heading: the next chapter
            else:
                continue                       # a footnote, set as a heading
            if book in (27, SUSANNA):                    # Susanna (chapter 0) first, then Daniel
                target = (SUSANNA, 1) if nch == 0 else (27, nch)
            else:
                target = (book, nch)
            skipping = target in layout
            if skipping:
                print('second copy of chapter skipped:', target)
                continue
            book, ch = target
            verse = None
            continue
        if style == 'Heading_20_4':
            if book in (27, SUSANNA) and 'ΒΗΛ' in text:
                book, ch, verse = BEL, 1, None
            elif book == 27 and ch == 3 and 'ΑΖΑΡΙΟΥ' in text:
                book, ch, verse = AZARIAH, 1, None   # the Prayer and the Song: numbered 1-67
            continue
        if re.match(r'ΚΕΦΑΛΑΙΟΝ\s', text):      # Nehemiah 13 has no heading
            ch = (ch or 0) + 1
            verse = None
            continue
        if skipping:
            continue
        pending = ''                                # the text since the last verse number
        for n, (k, x) in enumerate(items):
            if k == 'v':
                after = items[n + 1][1].lstrip() if n + 1 < len(items) and items[n + 1][0] == 't' else ''
                if re.search(r'\([^)]*$', pending) or after.startswith(')'):
                    k, x = 't', '[' + x + ']'        # a cross reference "(Κεφ. ΛΗ´ 9)", not a verse
            if k == 'v':
                if ch is None:
                    ch = 0 if book == SIRACH else 1
                if book == AZARIAH and x == '24' and verse == '67':
                    book, ch = 27, 3                       # back to Daniel 3:24-33
                key = (book, ch)
                used = {lab for lab, _ in layout.get(key, [])}
                if book == 19 and ch == 150 and x in used:
                    ch, key = 151, (19, 151)               # Psalm 151 follows Psalm 150 unmarked
                    layout.setdefault(key, []).append(('1', ''))
                    used = {'1'}
                if x in used:                              # a number printed again: 22 22 -> 22 22a
                    for letter in 'abcdefghijklmnopqrstuvwxyz':
                        if x + letter not in used:
                            seen[(book, ch, x)] += 1
                            x = x + letter
                            break
                verse = x
                layout.setdefault(key, []).append((x, ''))
                pending = ''
            elif x.strip():
                pending += x
                if ch is None:
                    ch = 0 if book == SIRACH else 1
                key = (book, ch)
                if verse is None or not layout.get(key):
                    verse = '1'
                    layout.setdefault(key, []).append(('1', ''))
                lab, old = layout[key][-1]
                layout[key][-1] = (lab, old + ' ' + x.strip())
    assert len(books) == len(EDITION_BOOKS), len(books)
    fix_misprints(layout)
    # the text of the verses is kept in the layout only for the comparison
    return layout


def fix_misprints(layout):
    """A lettered number that stands in a gap of the numbering is a misprint
    for the missing number: 8 6a 10 -> 8 9 10 (1 Maccabees 3:9), and
    50 52 52a 53 -> 50 51 52 53 (1 Maccabees 3:51)."""
    for key, verses in layout.items():
        labels = [lab for lab, _ in verses]
        have = set(labels)
        for i, lab in enumerate(labels):
            m = re.fullmatch(r'(\d+)a', lab)
            if not m:
                continue
            prev = labels[i - 1] if i else ''
            nxt = labels[i + 1] if i + 1 < len(labels) else ''
            if prev.isdigit() and nxt.isdigit() and int(nxt) - int(prev) == 2 \
                    and str(int(prev) + 1) not in have:
                labels[i] = str(int(prev) + 1)
                print('misprint corrected:', key, lab, '->', labels[i])
            elif prev == m.group(1) and i >= 2 and labels[i - 2].isdigit() \
                    and int(prev) - int(labels[i - 2]) == 2 and str(int(prev) - 1) not in have:
                print('misprint corrected:', key, prev, lab, '->', str(int(prev) - 1), prev)
                labels[i - 1], labels[i] = str(int(prev) - 1), prev
            have = set(labels)
        layout[key] = [(lab, txt) for lab, (_, txt) in zip(labels, verses)]


# ------------------------------------------------------------ the Rahlfs text
def norm_words(text):
    s = unicodedata.normalize('NFD', text.lower())
    s = ''.join(c for c in s if unicodedata.category(c)[0] == 'L' or c == ' ')
    return s.replace('ς', 'σ').split()


def stems(text):
    return collections.Counter(w[:5] for w in norm_words(text) if len(w) > 1)


def load_rahlfs_text(workdir):
    """[(book, chapter, label)] in Rahlfs order -> Counter of word stems"""
    words = {}
    for line in open(workdir + '/words.csv', encoding='utf-8-sig'):
        a = line.rstrip('\n').split('\t')
        words[int(a[0])] = a[-1]
    rows = [l.rstrip('\n').split('\t') for l in open(workdir + '/catss_verses.csv', encoding='utf-8-sig') if l.strip()]
    start = {r[0]: int(r[1]) for r in rows}
    starts = sorted(set(start.values()))
    nxt = {s: (starts[i + 1] if i + 1 < len(starts) else s + 30) for i, s in enumerate(starts)}
    out = collections.OrderedDict()
    for line in open(workdir + '/rahlfs_verses.tsv', encoding='utf-8'):
        b, c, v, sub, label, ref = line.rstrip('\n').split('\t')[:6]
        s = start[ref]
        text = ' '.join(words.get(i, '') for i in range(s, nxt[s]))
        b, c = int(b), int(c)
        if b == 20 and 32 <= c <= 36:                 # Proverbs 25-29 are 32-36 in CATSS
            c -= 7
        label = {(24, 7, '28'): '27/28', (17, 1, '1'): '1s'}.get((b, c, label), label)
        out[(b, c, label)] = stems(text)
    return out


def rahlfs_key(book, ch, label):
    """the Rahlfs verse of the same number (Ezra and Nehemiah are 2 Esdras)"""
    if book == 15:
        return (15, ch, label)
    if book == 16:
        return (15, ch + 10, label)
    if book == AZARIAH and label.isdigit():       # Daniel 3:24-90 of the Greek
        return (27, 3, str(int(label) + 23))
    return (book, ch, label)


def in_song(k):
    return k[0] == 27 and k[1] == 3 and k[2].isdigit() and 24 <= int(k[2]) <= 90


def similarity(a, b):
    na, nb = sum(a.values()), sum(b.values())
    if not na or not nb:
        return 0.0
    inter = sum((a & b).values())
    dice = 2.0 * inter / (na + nb)
    cont = max(inter / na, inter / nb)
    s = max(dice, 0.85 * cont)
    return s * min(1.0, min(na, nb) / 4.0 + 0.25)


def map_book(book, verses, rtext, rahlfs, stats, weak):
    """verses: [(ch, label, text)] of one edition book -> inventory rows"""
    if book == AZARIAH:
        rkeys = [k for k in rtext if in_song(k)]
    else:
        rkeys = [k for k in rtext if (k[0] == (15 if book in (15, 16) else book))
                 and (book != 15 or k[1] <= 10) and (book != 16 or k[1] > 10)
                 and not (book == 27 and in_song(k))]
    pos = {k: i for i, k in enumerate(rkeys)}
    index = collections.defaultdict(set)
    for i, k in enumerate(rkeys):
        for w in rtext[k]:
            index[w].add(i)
    rows, last = [], -1
    for ch, label, text in verses:
        a = stems(text)
        want = rahlfs_key(book, ch, label)
        ident = pos.get(want)
        s_id = similarity(a, rtext[rkeys[ident]]) if ident is not None else 0.0
        choice, how, score = None, '', 0.0
        if ident is not None and s_id >= 0.5:
            choice, how, score = ident, 'same-number', s_id
        else:
            hits = collections.Counter()
            for w, n in a.items():
                ids = index.get(w)
                if ids and len(ids) <= 40:
                    for i in ids:
                        hits[i] += 1
            best, bs = None, 0.0
            for i, _ in hits.most_common(30):
                s = similarity(a, rtext[rkeys[i]])
                if abs(i - (last + 1)) <= 4:
                    s += 0.12                      # near the verse after the last one found
                if s > bs:
                    best, bs = i, s
            if best is not None and bs >= 0.5 and bs > s_id + 0.1:
                choice, how, score = best, 'by-greek', bs
            elif ident is not None and s_id >= 0.3:
                choice, how, score = ident, 'same-number-weak', s_id
            elif best is not None and bs >= 0.45:
                choice, how, score = best, 'by-greek-weak', bs
        if choice is None:
            rows.append([ch, label, None, 'none'])
            stats['unmatched'] += 1
            weak.append((book, ch, label, 'none', round(s_id, 2)))
            continue
        last = choice
        stats[how] += 1
        if how.endswith('weak'):
            weak.append((book, ch, label, how, round(score, 2)))
        rows.append([ch, label, rkeys[choice], how])
    return rows


LETTERS = 'abcdefghiklmnopqrstuvwxyz'       # Rahlfs' letters: no j


def esther_additions_first(rows):
    """The edition prints the Greek additions that open Esther 1 before the
    verse that is 1:1 in Hebrew, all under the number 1 (1 1a 1b ... 1q).
    The Rahlfs layout calls them 1a-1r and keeps 1 for the Hebrew verse."""
    n = 0
    while n < len(rows) and rows[n][0] == 1 and re.fullmatch(r'1[a-z]?', rows[n][1]):
        n += 1
    if n < 3 or rows[n - 1][2] != (17, 1, '1s'):
        return
    for i in range(n - 1):
        rows[i][1] = '1' + LETTERS[i]
    rows[n - 1][1] = '1'


def main(odt, workdir):
    layout = read_edition(odt)
    rtext = load_rahlfs_text(workdir)
    rahlfs = pc.load_rahlfs()
    kjv = set(pc.kjv_table())
    stats = collections.Counter()
    weak = []
    inv = []
    for book in BOOK_ORDER:
        verses = [(c, lab, t) for (b, c), vs in layout.items() if b == book for lab, t in vs]
        rows = map_book(book, verses, rtext, rahlfs, stats, weak)
        if book == 17:
            esther_additions_first(rows)
        prev = None
        done = []
        taken = {tuple(rahlfs[rk][:3]) for _, _, rk, _ in rows if rk is not None and rk in rahlfs}
        for ch, label, rk, how in rows:
            if rk is not None and rk in rahlfs:
                kb, kc, kv, part = rahlfs[rk]
            elif rk is not None:
                kb = kc = kv = part = 0
            elif rahlfs_key(book, ch, label) in rahlfs and rahlfs[rahlfs_key(book, ch, label)][0] \
                    and rahlfs_key(book, ch, label) not in {r[2] for r in rows if r[2]}:
                kb, kc, kv, part = rahlfs[rahlfs_key(book, ch, label)]   # its Rahlfs number
                stats['rahlfs-number'] += 1
            elif (book <= 39 and label.isdigit() and (book, ch, int(label)) in kjv
                  and (book, ch, int(label)) not in taken):
                kb, kc, kv, part = book, ch, int(label), 0   # text Rahlfs lacks: the KJV verse of its number
                taken.add((kb, kc, kv))
                stats['kjv-number'] += 1
            elif prev is not None:                  # no Greek match: with the verse before
                kb, kc, kv, _ = prev
                part = 1
            else:
                kb = kc = kv = part = 0
            if kb:
                prev = (kb, kc, kv, part)
            done.append([book, ch, label, kb, kc, kv, part])
        # verses before the first match take the first match's KJV verse
        first = next((d for d in done if d[3]), None)
        for d in done:
            if d[3]:
                break
            if first:
                d[3:7] = [first[3], first[4], first[5], 1]
        inv.extend(tuple(d) for d in done)
    inv = pc.settle_mains(inv, stats)
    # the verses of a chapter in number order, as the edition prints them
    print(dict(stats))
    for w in weak[:80]:
        print('weak', w)
    print('weak or unmatched:', len(weak))
    header = ('{ Generated by scripts/lxx/profiles/build_orthodox.py. Do not edit by hand.\n'
              '  Orthodox Old Testament as in the Septuagint of the Apostoliki Diakonia of\n'
              '  the Church of Greece (1904): the edition\'s books, chapters and verse\n'
              '  numbers; KJV / KJV Apocrypha verses found by comparing its Greek with the\n'
              '  Rahlfs verses (include/lxx_rahlfs_defs.inc). }')
    print(pc.emit('orthodox', 'ORTHODOX', inv, header, BOOK_ORDER))
    return inv


if __name__ == '__main__':
    main(*sys.argv[1:])
