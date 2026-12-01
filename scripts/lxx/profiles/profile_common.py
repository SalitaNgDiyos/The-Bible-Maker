# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Shared helpers for the versification profile builders.

An inventory is the list of a profile's verses in the edition's order:
  (book, chapter, label, kjv_book, kjv_chapter, kjv_verse, part)
kjv_book 0 means the verse has no KJV (or KJV Apocrypha) verse; part 1 means
it is a title, an added or repeated text, or only part of that KJV verse.
emit() writes include/lxx_<name>_defs.inc in the format of
include/lxx_rahlfs_defs.inc (record types: include/versification_types.inc).
"""
import collections, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, '..', '..', '..'))


def load_rahlfs():
    """(book, chapter, label) -> (kb, kc, kv, part) for every Rahlfs verse"""
    s = open(os.path.join(REPO, 'include', 'lxx_rahlfs_defs.inc'), encoding='utf-8').read()
    chapters = [tuple(map(int, m)) for m in re.findall(
        r'\(BookID: (\d+); Chapter: (\d+); VerseCount: (\d+)\)', s)]
    labels = {(int(b), int(c), int(v)): l for b, c, v, l in re.findall(
        r"\(BookID: (\d+); Chapter: (\d+); VerseIndex: (\d+); LabelText: '([^']*)'\)", s)}
    over = {}
    for m in re.findall(r'\(BookID: (\d+); Chapter: (\d+); VerseIndex: (\d+); KjvBook: (-?\d+); '
                        r'KjvChapter: (-?\d+); KjvVerse: (-?\d+); KjvPart: (\d+)\)', s):
        b, c, v, kb, kc, kv, p = map(int, m)
        over[(b, c, v)] = (kb, kc, kv, p)
    out = {}
    for b, c, n in chapters:
        for i in range(1, n + 1):
            lab = labels.get((b, c, i), str(i))
            out[(b, c, lab)] = over.get((b, c, i), (b, c, i, 0))
    return out


def emit(name, const_prefix, inventory, header, book_order=None):
    """Writes include/lxx_<name>_defs.inc; returns the counts"""
    chapters = collections.OrderedDict()
    order = []
    labels, overrides = [], []
    seen = set()
    for book, ch, lab, kb, kc, kv, part in inventory:
        if book not in order:
            order.append(book)
        key = (book, ch)
        chapters[key] = chapters.get(key, 0) + 1
        idx = chapters[key]
        assert (book, ch, lab) not in seen, (book, ch, lab)
        seen.add((book, ch, lab))
        if lab != str(idx):
            assert len(lab) <= 8, lab
            labels.append((book, ch, idx, lab))
        if (kb, kc, kv) != (book, ch, idx) or part:
            overrides.append((book, ch, idx, kb, kc, kv, 1 if part else 0))
    if book_order:
        assert sorted(book_order) == sorted(order), (book_order, order)
        order = book_order
    # every chapter of a book must be listed together, in the book's order
    books_seen = []
    for b, c in chapters:
        if not books_seen or books_seen[-1] != b:
            assert b not in books_seen, ('book split', b)
            books_seen.append(b)
    labels.sort()
    overrides.sort()
    P = name.capitalize()
    lines = [header.rstrip() + '\n', 'const']
    lines.append('  %s_OT_BOOK_COUNT = %d;' % (const_prefix, len(order)))
    lines.append('  %s_OT_CHAPTER_COUNT = %d;' % (const_prefix, len(chapters)))
    lines.append('  %s_OT_VERSE_COUNT = %d;' % (const_prefix, len(inventory)))
    lines.append('  %s_SPECIAL_LABEL_COUNT = %d;' % (const_prefix, len(labels)))
    lines.append('  %s_KJV_OVERRIDE_COUNT = %d;' % (const_prefix, len(overrides)))
    lines.append('')
    lines.append('  %sOTBookOrder: array[0..%d] of SmallInt = (' % (P, len(order) - 1))
    lines.append('    ' + ', '.join(map(str, order)))
    lines.append('  );')
    lines.append('')
    lines.append('  %sChapters: array[0..%d] of TRahlfsChapterDef = (' % (P, len(chapters) - 1))
    lines.append(',\n'.join('    (BookID: %d; Chapter: %d; VerseCount: %d)' % (b, c, n)
                            for (b, c), n in chapters.items()))
    lines.append('  );')
    lines.append('')
    if not labels:
        labels = [(0, 0, 0, '')]
    lines.append('  %sSpecialLabels: array[0..%d] of TRahlfsVerseLabelDef = (' % (P, len(labels) - 1))
    lines.append(',\n'.join("    (BookID: %d; Chapter: %d; VerseIndex: %d; LabelText: '%s')" % r
                            for r in labels))
    lines.append('  );')
    lines.append('')
    if not overrides:
        overrides = [(0, 0, 0, 0, 0, 0, 0)]
    lines.append('  %sKjvOverrides: array[0..%d] of TRahlfsKjvOverrideDef = (' % (P, len(overrides) - 1))
    lines.append(',\n'.join('    (BookID: %d; Chapter: %d; VerseIndex: %d; KjvBook: %d; KjvChapter: %d; '
                            'KjvVerse: %d; KjvPart: %d)' % r for r in overrides))
    lines.append('  );')
    path = os.path.join(REPO, 'include', 'lxx_%s_defs.inc' % name)
    open(path, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    return dict(books=len(order), chapters=len(chapters), verses=len(inventory),
                labels=len(labels), overrides=len(overrides))


def kjv_table():
    """[(book, chapter, verse)] of the KJV, from include/bookdefs.inc"""
    s = open(os.path.join(REPO, 'include', 'bookdefs.inc'), encoding='utf-8').read()

    def arr(name):
        body = s[s.index(name):]
        body = body[body.index('(') + 1:body.index(')')]
        return [int(x) for x in re.findall(r'-?\d+', body)]
    chs = arr('QCapitulosONT: array')
    verses = arr('QVersiculosONT: array')
    out, k = [], 0
    for b in range(1, 67):
        for c in range(1, chs[b - 1] + 1):
            for v in range(1, verses[k] + 1):
                out.append((b, c, v))
            k += 1
    return out


def slot_map(slots, marker_re, remap=None):
    """Reads a KJV-slotted text whose lines mark the edition's own verse
    numbers. slots: [((kb, kc, kv), text)] for KJV verses; marker_re finds
    (chapter, label) markers; a slot with text but no marker at its start
    begins with the edition verse of the same number. remap(kb, c, label)
    -> (book, chapter, label) in profile numbering.
    Returns {(book, chapter, label): ((kb, kc, kv), part)}: the KJV verse
    where the edition verse begins, part=1 when it begins inside it."""
    found = {}
    for (kb, kc, kv), text in slots:
        if not text.strip():
            continue
        marks = [(m.start(), m.group(1), m.group(2).lower()) for m in marker_re.finditer(text)]
        head = text[:marks[0][0]] if marks else text
        head = re.sub(r'<TS\d?>.*?<Ts>', '', head, flags=re.S)   # headings (psalm titles)
        lead = re.sub(r'<[^>]*>', '', head).strip()
        refs = []
        if lead:
            refs.append((kc, str(kv), False))
        for i, (pos, c, lab) in enumerate(marks):
            at_start = (i == 0 and not lead)
            refs.append((int(c), lab, not at_start))
        for c, lab, mid in refs:
            key = remap(kb, c, lab) if remap else (kb, c, lab)
            if key not in found:
                found[key] = ((kb, kc, kv), 1 if mid else 0)
    return found


def fill_titles(inventory_keys, found):
    """Edition verses the slotted text gave no KJV verse (psalm titles kept
    as headings ...) begin the KJV verse of the next verse: part=1."""
    out = dict(found)
    keys = list(inventory_keys)
    for i, k in enumerate(keys):
        if k in out:
            continue
        nxt = next((keys[j] for j in range(i + 1, len(keys))
                    if keys[j] in found and keys[j][:2] == k[:2]), None)
        if nxt is not None:
            out[k] = (found[nxt][0], 1)
    return out


SWORD_TO_TBM = {'1Esd': 67, 'Tob': 69, 'Jdt': 70, 'Wis': 76, 'Sir': 77, 'Bar': 78,
                'PrAzar': 80, 'Sus': 81, 'Bel': 82, '1Macc': 71, '2Macc': 72, 'AddEsth': 83}


def kjva_counts(canons_json):
    """{tbm_book: [verses per chapter]} of the KJV Apocrypha (SWORD KJVA
    versification, as shipped by PySword, MIT)"""
    import json
    d = json.load(open(canons_json, encoding='utf-8'))
    return {SWORD_TO_TBM[n]: c for n, c in d['kjva']['ot'] if n in SWORD_TO_TBM}


def deutero_kjv(book, ch, lab, rahlfs, use_identity):
    """KJV Apocrypha verse of a Deuterocanon verse: its own number when the
    edition numbers the book like the KJV Apocrypha, else the Rahlfs one."""
    num = int(re.match(r'\d+', lab).group())
    part = 0 if lab.isdigit() else 1
    if book == 79:                              # Letter of Jeremiah = KJV Baruch 6
        if use_identity:
            return (78, 6, num, part)
    elif use_identity:
        return (book, ch, num, part)
    r = rahlfs.get((book, ch, lab))
    if r:
        return r
    return (book, ch, num, part)


def numbered_like_kjva(book, verses, kjva):
    """True when a book's chapters have the KJV Apocrypha's verse counts
    (within one verse in nine chapters of ten)."""
    want = kjva.get(78 if book == 79 else book)
    if not want:
        return book != 77
    counts = collections.Counter(c for c, lab in verses if lab.isdigit())
    if book == 79:
        want = [want[5]]
        counts = {1: counts.get(1, 0)}
    chs = sorted(counts)
    if len(chs) != len(want):
        return False
    good = sum(1 for i, c in enumerate(chs) if abs(counts[c] - want[i]) <= 1)
    return good >= 0.9 * len(want)


def settle_mains(out, stats=None):
    """Two verses beginning in the same KJV verse: the one numbered like it
    (else the first numbered one) is its main verse; the others (lettered
    plus passages, repeated texts ...) become parts."""
    mains = collections.defaultdict(list)
    for i, o in enumerate(out):
        if o[3] and not o[6]:
            mains[o[3:6]].append(i)
    for k, idxs in mains.items():
        if len(idxs) < 2:
            continue
        keep = next((i for i in idxs if out[i][2] == str(k[2]) and out[i][1] == k[1]),
                    next((i for i in idxs if out[i][2].isdigit()), idxs[0]))
        for i in idxs:
            if i != keep:
                out[i] = out[i][:6] + (1,)
                if stats is not None:
                    stats['made-part'] += 1
    return out
