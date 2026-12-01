#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Builds include/lxx_brenton_defs.inc, the Brenton LXX versification profile.

usage: build_brenton.py BRENTON_USFM_DIR KJV_SLOTTED_BRENTON_BIB SWORD_CANONS_JSON

  BRENTON_USFM_DIR  eBible.org's public-domain Brenton English Septuagint in
                    USFM (eng-Brenton_usfm.zip): Brenton's own book, chapter
                    and verse numbers, lettered verses included.
  KJV_SLOTTED_BRENTON_BIB
                    a TBM project holding Brenton's English in KJV verses
                    (pare_texto_destino); each Brenton verse gets the KJV
                    verse its wording starts in.
  SWORD_CANONS_JSON the SWORD versifications as JSON (PySword canons, MIT;
                    Timotheos app/lib/sword_canons.json): KJV Apocrypha
                    verse counts, to tell which Deuterocanon books Brenton
                    numbers like the KJV Apocrypha.

Book order follows Brenton's printed edition (Bagster): the English order of
the Old Testament, then the Apocrypha. Ezra and Nehemiah are separate books
as printed (eBible's 2 Esdras 1-10 and its Nehemiah). Greek additions
(Esther, Daniel 3, Psalm 151) take the KJV Apocrypha reference of the same
Rahlfs verse. A Deuterocanon book numbered like the KJV Apocrypha keeps its
own numbers; the others take the Rahlfs references. Where the wording is not
found (the KJV-slotted English is missing or differs), the next KJV verse
after the previous one, the Rahlfs verse's, or its own number is used.
"""
import collections, difflib, os, re, sqlite3, sys, unicodedata
import profile_common as pc

FILES = {'GEN': 1, 'EXO': 2, 'LEV': 3, 'NUM': 4, 'DEU': 5, 'JOS': 6, 'JDG': 7, 'RUT': 8,
         '1SA': 9, '2SA': 10, '1KI': 11, '2KI': 12, '1CH': 13, '2CH': 14, 'EZR': 15,
         'NEH': 16, 'ESG': 17, 'JOB': 18, 'PSA': 19, 'PRO': 20, 'ECC': 21, 'SNG': 22,
         'ISA': 23, 'JER': 24, 'LAM': 25, 'EZK': 26, 'DAG': 27, 'HOS': 28, 'JOL': 29,
         'AMO': 30, 'OBA': 31, 'JON': 32, 'MIC': 33, 'NAM': 34, 'HAB': 35, 'ZEP': 36,
         'HAG': 37, 'ZEC': 38, 'MAL': 39, '1ES': 67, 'TOB': 69, 'JDT': 70, 'WIS': 76,
         'SIR': 77, 'BAR': 78, 'LJE': 79, 'SUS': 81, 'BEL': 82, '1MA': 71, '2MA': 72,
         '3MA': 73, '4MA': 74, 'MAN': 75}
ORDER = list(range(1, 40)) + [67, 69, 70, 76, 77, 78, 79, 81, 82, 71, 72, 73, 74, 75]


def clean_usfm(t):
    t = re.sub(r'\\f .*?\\f\*', ' ', t, flags=re.S)
    t = re.sub(r'\\x .*?\\x\*', ' ', t, flags=re.S)
    t = re.sub(r'\\[a-z0-9]+\*?', ' ', t)
    return t


def words(t):
    t = unicodedata.normalize('NFKD', t.lower().replace('\u00e6', 'ae').replace('\u0153', 'oe'))
    t = ''.join(ch for ch in t if not unicodedata.combining(ch))
    return re.findall(r"[a-z0-9]+", t)


def read_usfm(path):
    s = open(path, encoding='utf-8-sig').read()
    verses, ch = [], None
    for part in re.split(r'(\\c \S+|\\v \S+)', s):
        m = re.match(r'\\c (\S+)', part)
        if m:
            ch = int(m.group(1))
            continue
        m = re.match(r'\\v (\S+)', part)
        if m:
            verses.append([ch, m.group(1).lower(), ''])
            continue
        if verses and ch is not None:
            verses[-1][2] += part
    return [(c, v, words(clean_usfm(t))) for c, v, t in verses]


def main(usfm_dir, bib, canons):
    files = {}
    for f in os.listdir(usfm_dir):
        m = re.match(r'\d+-([0-9A-Z]{3})', f)
        if m and m.group(1) in FILES:
            files[FILES[m.group(1)]] = os.path.join(usfm_dir, f)
    books = {}
    for b, path in files.items():
        vs = read_usfm(path)
        if b == 15:
            vs = [v for v in vs if v[0] <= 10]          # Ezra; Nehemiah has its own file
        books[b] = vs

    con = sqlite3.connect('file:%s?mode=ro' % bib, uri=True)
    slots = collections.defaultdict(list)
    for pid, text in con.execute('SELECT pare_id, pare_texto_destino FROM pares ORDER BY rowid'):
        b, c, v = map(int, pid.split(','))
        if b > 39:
            continue
        t = text or ''
        t = re.sub(r'<RF[^>]*>.*?<Rf>', ' ', t, flags=re.S)
        t = re.sub(r'<[^>]*>', ' ', t)
        t = t.replace('(OMITTED TEXT)', ' ')
        t = re.sub(r'\(\d+:\d+[A-Za-z]?\)', ' ', t)
        slots[b].append(((b, c, v), words(t)))

    global KJV
    KJV = set(pc.kjv_table())
    rahlfs = pc.load_rahlfs()
    kjva = pc.kjva_counts(canons)
    ident = {b: pc.numbered_like_kjva(b, [(c, l) for c, l, w in books[b]], kjva)
             for b in books if b > 39}
    print('own numbering (KJV Apocrypha):', sorted(b for b in ident if ident[b]))
    out, stats = [], collections.Counter()
    unmatched = []
    for b in ORDER:
        vs = books[b]
        toks, owner, starts = [], [], set()
        for si, (ref, ws) in enumerate(slots.get(b, [])):
            starts.add(len(toks))
            toks.extend(ws)
            owner.extend([si] * len(ws))
        N = 6
        gram = collections.defaultdict(list)
        for i in range(len(toks) - N + 1):
            gram[tuple(toks[i:i + N])].append(i)
        last = 0
        for c, lab, ws in vs:
            key = (b, c, lab)
            r = rahlfs.get(key)
            hit = None
            if b <= 39 and len(ws) >= 1:
                span = min(len(ws), 30)

                def same(q):
                    # words in common, allowing a word or two added or missing
                    sm = difflib.SequenceMatcher(None, ws[:span], toks[q:q + span + 3],
                                                 autojunk=False)
                    first = sm.get_matching_blocks()[0]
                    lead = 2 if (first.a == 0 and first.b == 0) else 0
                    near = 1 if abs(slots[b][owner[min(q, len(owner) - 1)]][0][1] - c) <= 1 else 0
                    return (sum(m.size for m in sm.get_matching_blocks()) + lead
                            + (1 if q in starts else 0) + near)
                starts_at = set()
                for off in range(0, max(1, min(12, len(ws) - N + 1))):
                    g = tuple(ws[off:off + N])
                    if len(g) < N:
                        break
                    for q in gram.get(g, ()):
                        q = max(q - off, 0)
                        starts_at.add(q)
                        for d in (-2, -1, 1, 2):          # a slot start nearby
                            if q + d in starts:
                                starts_at.add(q + d)
                if starts_at:
                    scored = [(same(q), q) for q in starts_at]
                    best = max(x for x, q in scored)
                    good = [q for x, q in scored if x >= best]
                    ahead = [q for q in good if q >= last]
                    hit = min(ahead) if ahead else min(good, key=lambda q: abs(q - last))
                    sm = difflib.SequenceMatcher(None, ws[:span], toks[hit:hit + span + 1],
                                                 autojunk=False)
                    if sum(m.size for m in sm.get_matching_blocks()) < (0.9 if span <= 12 else 0.75) * span:
                        hit = None                     # a weak match is no match
                if hit is None and 0 < len(ws) < N:       # very short verse
                    for i in range(last, len(toks) - len(ws) + 1):
                        if toks[i:i + len(ws)] == ws:
                            hit = i
                            break
            if r and r[0] >= 67 and b <= 39:
                kb, kc, kv, part = r
                stats['apocrypha-addition'] += 1
            elif hit is not None:
                si = owner[min(hit, len(owner) - 1)]
                kb, kc, kv = slots[b][si][0]
                part = 0 if hit in starts else 1
                last = hit + 1
                stats['matched'] += 1
            elif b <= 39:
                kb = kc = kv = part = 0
                unmatched.append(key)
                stats['unmatched'] += 1
            else:
                kb, kc, kv, part = pc.deutero_kjv(b, c, lab, rahlfs, ident[b])
                stats['deuterocanon-%s' % ('own' if ident[b] else 'rahlfs')] += 1
            out.append((b, c, lab, kb, kc, kv, part))
    # unmatched verses (name lists spelled differently, text the KJV-slotted
    # project marks as omitted): the KJV verse that follows the previous
    # verse's, when nothing else took it
    taken = {(o[3], o[4], o[5]) for o in out if o[3] and not o[6]}
    for i, o in enumerate(out):
        b, c, lab, kb, kc, kv, part = o
        if b > 39 or kb or not lab.isdigit():
            continue
        prev = next((out[j] for j in range(i - 1, -1, -1) if out[j][3] and out[j][0] == b), None)
        if not prev or prev[1] != c or not prev[2].isdigit():
            gap = None
        else:
            gap = int(lab) - int(prev[2])
        if gap and prev[3] == b:
            cand = (b, prev[4], prev[5] + gap)
            if cand not in taken and cand in KJV:
                out[i] = (b, c, lab) + cand + (0,)
                taken.add(cand)
                stats['interpolated'] += 1
                unmatched.remove((b, c, lab))
    # the rest: the same Rahlfs verse's KJV verse, else its own number when
    # that KJV verse is free, else part of the previous verse's KJV verse
    for i, o in enumerate(out):
        b, c, lab, kb, kc, kv, part = o
        if b > 39 or kb:
            continue
        r = rahlfs.get((b, c, lab))
        own = (b, c, int(re.match(r'\d+', lab).group()))
        if r and 0 < r[0] < 67:
            out[i] = (b, c, lab) + r[:3] + (r[3],)
            stats['fallback-rahlfs'] += 1
        elif lab.isdigit() and own in KJV and own not in taken:
            out[i] = (b, c, lab) + own + (0,)
            taken.add(own)
            stats['fallback-own'] += 1
        else:
            prev = next(out[j] for j in range(i - 1, -1, -1) if out[j][3])
            out[i] = (b, c, lab) + prev[3:6] + (1,)
            stats['fallback-previous'] += 1
    pc.settle_mains(out, stats)
    print(stats)
    header = ('{ Generated by scripts/lxx/profiles/build_brenton.py. Do not edit by hand.\n'
              '  Brenton LXX (1851): verse list of eBible.org\'s public-domain Brenton\n'
              '  English Septuagint, in the order of Brenton\'s printed edition; KJV verses\n'
              '  found by matching Brenton\'s English with a KJV-slotted Brenton project.\n'
              '  Greek additions take the KJV Apocrypha references of Rahlfs; Deuterocanon\n'
              '  books numbered like the KJV Apocrypha keep their numbers, the others take\n'
              '  the Rahlfs references. }')
    print(pc.emit('brenton', 'BRENTON', out, header, ORDER))
    return out


if __name__ == '__main__':
    main(*sys.argv[1:])
