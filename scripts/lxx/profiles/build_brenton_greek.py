#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Builds include/lxx_brenton_defs.inc, the LXX (Brenton) verse layout, from
Brenton's GREEK text, and the word map the project builder needs.

usage: build_brenton_greek.py GRCBRENT_USFM_DIR TAGGED_BRENTON_OT KJV_OT_CANON_JSON TAGGED_DEUTERO_DIR OUT_MAP_JSON

  GRCBRENT_USFM_DIR  eBible.org's public-domain Brenton Greek in USFM
                     (grcbrent_usfm.zip): Brenton's own books, chapters and
                     verses, lettered verses included. This is the master:
                     every verse of the layout is a verse of this text, so a
                     project laid out by it has no empty Greek verse.
  TAGGED_BRENTON_OT  the tagged Brenton Greek theWord module in KJV verses
                     (LXX-Strongs-and-Morph-Codes modules/LXX_Brenton_*.ot).
                     Each master verse is found in it word by word; the KJV
                     verse where it starts is its (hidden) KJV reference.
  KJV_OT_CANON_JSON  [[book, [verses per chapter]], ...] for the KJV OT.
  TAGGED_DEUTERO_DIR the tagged Brenton Greek deuterocanon in USFM
                     (ot-deuterocanon-apocrypha USFM/Brenton-Greek); its S3Y
                     file also gives Daniel 3:24-90 (the Song of the Three).
  OUT_MAP_JSON       for each master verse: book, chapter, label, KJV start
                     verse, and the module word range it covers.

Ezra and Nehemiah are separate books as Brenton printed them (eBible's
2 Esdras 1-10 and 11-23). The deuterocanon books keep the KJV Apocrypha
references the previous Brenton table gave the same verse label.
Replaces the 2.0.0.039 table, which took its verse breaks from Brenton's
English (eBible) and so did not match the Greek (Gen 8:3-5).
"""
import collections, difflib, json, os, re, sys, unicodedata
import profile_common as pc

CODES = {'GEN': 1, 'EXO': 2, 'LEV': 3, 'NUM': 4, 'DEU': 5, 'JOS': 6, 'JDG': 7, 'RUT': 8,
         '1SA': 9, '2SA': 10, '1KI': 11, '2KI': 12, '1CH': 13, '2CH': 14, 'EZR': 15,
         'NEH': 16, 'ESG': 17, 'JOB': 18, 'PSA': 19, 'PRO': 20, 'ECC': 21, 'SNG': 22,
         'ISA': 23, 'JER': 24, 'LAM': 25, 'EZK': 26, 'DAG': 27, 'HOS': 28, 'JOL': 29,
         'AMO': 30, 'OBA': 31, 'JON': 32, 'MIC': 33, 'NAM': 34, 'HAB': 35, 'ZEP': 36,
         'HAG': 37, 'ZEC': 38, 'MAL': 39, '1ES': 67, 'TOB': 69, 'JDT': 70, 'WIS': 76,
         'SIR': 77, 'BAR': 78, 'LJE': 79, 'SUS': 81, 'BEL': 82, '1MA': 71, '2MA': 72,
         '3MA': 73, '4MA': 74, 'MAN': 75}
ORDER = list(range(1, 40)) + [67, 69, 70, 76, 77, 78, 79, 81, 82, 71, 72, 73, 74, 75]
N = 5


def norm(w):
    """compare form: no accents or breathings, no elision mark, no movable
    nu, no assimilated mu (ἐλήμφθης = ἐλήφθης)"""
    w = unicodedata.normalize('NFD', w.lower())
    w = ''.join(c for c in w if not unicodedata.combining(c))
    w = w.replace('ς', 'σ').replace('\u02bc', '').replace('\u2019', '').replace('\u1fbd', '').replace('\u1fbf', '')
    w = w.replace('μφ', 'φ').replace('μψ', 'ψ')
    if len(w) > 3 and w.endswith('ν') and w[-2] in 'ει':
        w = w[:-1]
    return w


WORD = re.compile(r"[\w\u0370-\u03ff\u1f00-\u1fff\u02bc\u2019\u1fbd\u1fbf]+")


def words(t):
    return [norm(w) for w in WORD.findall(t)]


def read_master(usfm_dir):
    out = {}
    for f in sorted(os.listdir(usfm_dir)):
        m = re.match(r'\d+-([0-9A-Z]{3})grcbrent\.usfm$', f)
        if not m or m.group(1) not in CODES:
            continue
        b = CODES[m.group(1)]
        s = open(os.path.join(usfm_dir, f), encoding='utf-8-sig').read()
        s = re.sub(r'\\f .*?\\f\*', ' ', s, flags=re.S)
        s = re.sub(r'\\x .*?\\x\*', ' ', s, flags=re.S)
        vs, ch = [], None
        for part in re.split(r'(\\c \S+|\\v \S+)', s):
            mm = re.match(r'\\c (\S+)', part)
            if mm:
                ch = int(mm.group(1))
                continue
            mm = re.match(r'\\v (\S+)', part)
            if mm:
                vs.append([ch, mm.group(1).lower(), ''])
                continue
            if vs:
                vs[-1][2] += re.sub(r'\\[a-z0-9]+\*?', ' ', part)
        vs = [(c, v, ' '.join(t.split())) for c, v, t in vs]
        if b == 15:                                   # 2 Esdras = Ezra 1-10 + Nehemiah 11-23
            out[15] = [x for x in vs if x[0] <= 10]
            out[16] = [(c - 10, v, t) for c, v, t in vs if c > 10]
        else:
            out[b] = vs
    return out


def module_units(line):
    """the tagged text cut into units: each word with its tags and the
    punctuation and spaces after it; text before the first word is unit 0's
    prefix"""
    parts = re.split(r'(<[^>]*>)', line)
    units, prefix, cur = [], '', None
    for p in parts:
        if not p:
            continue
        if p.startswith('<'):
            if cur is None:
                prefix += p
            else:
                cur[1] += p
            continue
        pos = 0
        for m in WORD.finditer(p):
            pre = p[pos:m.start()]
            if cur is None:
                prefix += pre
            else:
                cur[1] += pre
            cur = [norm(m.group()), m.group()]
            units.append(cur)
            pos = m.end()
        tail = p[pos:]
        if cur is None:
            prefix += tail
        else:
            cur[1] += tail
    return prefix, units


DC_FILES = {'TOB': [69], 'JDT': [70], 'WIS': [76], 'SIR': [77], 'BAR': [78], '1MA': [71],
            '2MA': [72], '1ES': [67], 'MAN': [75], '3MA': [73], '4MA': [74],
            'S3Y': [27], 'SUS': [81], 'BEL': [82], 'LJE': [79]}


def usfm_to_theword(t):
    """\\w word|strong="G1" x-morph="Robinson:X" lemma="L"\\w* -> word<WG1><WTX l="L">"""
    def one(m):
        word, attrs = m.group(1), m.group(2)
        g = re.search(r'strong="([^"]*)"', attrs)
        mo = re.search(r'x-morph="(?:Robinson:)?([^"]*)"', attrs)
        le = re.search(r'lemma="([^"]*)"', attrs)
        out = word
        nums = g.group(1).split() if g else []
        morphs = mo.group(1).split() if mo else []
        lemma = le.group(1) if le else ''
        # one morph code: the lemma is the whole attribute (εἴκοσι ἑπτά);
        # several: one lemma each, in order
        lemmas = [lemma] if len(morphs) <= 1 else lemma.split()
        out += ''.join('<W%s>' % n for n in nums)
        for i, mm in enumerate(morphs):
            out += '<WT%s l="%s">' % (mm, lemmas[i] if i < len(lemmas) else (lemmas[-1] if lemmas else ''))
        return out
    t = re.sub(r'\\w ([^|\\]*)\|([^\\]*)\\w\*', one, t)
    t = re.sub(r'\\[a-z0-9]+\*?', ' ', t)
    return ' '.join(t.split())


def load_deutero(dc_dir):
    """{book: [((code, chapter, verse), theWord text)]} from the tagged USFM"""
    out = collections.defaultdict(list)
    for f in sorted(os.listdir(dc_dir)):
        m = re.match(r'\d+-([0-9A-Z]{3})_', f)
        if not m or m.group(1) not in DC_FILES:
            continue
        code = m.group(1)
        s = open(os.path.join(dc_dir, f), encoding='utf-8-sig').read()
        ch = None
        cur = None
        for part in re.split(r'(\\c \S+|\\v \S+)', s):
            mm = re.match(r'\\c (\S+)', part)
            if mm:
                ch = mm.group(1)
                continue
            mm = re.match(r'\\v (\S+)', part)
            if mm:
                cur = [(code, ch, mm.group(1)), '']
                for b in DC_FILES[code]:
                    out[b].append(cur)
                continue
            if cur is not None:
                cur[1] += part
    return {b: [(k, usfm_to_theword(t)) for k, t in v] for b, v in out.items()}


def load_module(path, canon_json):
    lines = open(path, encoding='utf-8-sig', newline='').read().split('\r\n')
    canon = json.load(open(canon_json))
    refs = [(b, c, v) for b, (n, chs) in enumerate(canon, 1)
            for c, k in enumerate(chs, 1) for v in range(1, k + 1)]
    return list(zip(refs, lines[:len(refs)])), set(refs)


def old_brenton_kjv(inc_path):
    """(book, chapter, label) -> (kb, kc, kv, part) from the table being replaced"""
    s = open(inc_path, encoding='utf-8').read()
    chapters = [tuple(map(int, m)) for m in
                re.findall(r'\(BookID: (\d+); Chapter: (\d+); VerseCount: (\d+)\)', s)]
    labels = {(int(b), int(c), int(i)): l for b, c, i, l in
              re.findall(r"\(BookID: (\d+); Chapter: (\d+); VerseIndex: (\d+); LabelText: '([^']*)'\)", s)}
    ov = {(int(r[0]), int(r[1]), int(r[2])): tuple(map(int, r[3:])) for r in
          re.findall(r'\(BookID: (\d+); Chapter: (\d+); VerseIndex: (\d+); KjvBook: (-?\d+); '
                     r'KjvChapter: (-?\d+); KjvVerse: (-?\d+); KjvPart: (\d+)\)', s)}
    out = {}
    for b, c, n in chapters:
        for i in range(1, n + 1):
            lab = labels.get((b, c, i), str(i)).lower()
            out[(b, c, lab)] = ov.get((b, c, i), (b, c, i, 0))
    return out


def main(usfm_dir, module_path, canon_json, dc_dir, out_map):
    master = read_master(usfm_dir)
    mod, kjv = load_module(module_path, canon_json)
    inc = os.path.join(pc.REPO, 'include', 'lxx_brenton_defs.inc')
    old = old_brenton_kjv(inc)

    # module word stream per book: (slot, unit index in slot)
    stream = collections.defaultdict(list)
    for ref, line in mod:
        prefix, units = module_units(line)
        for ui, u in enumerate(units):
            stream[ref[0]].append((ref, ui, u[0]))
    for b, verses in load_deutero(dc_dir).items():
        for ref, line in verses:
            prefix, units = module_units(line)
            for ui, u in enumerate(units):
                stream[b].append((ref, ui, u[0]))
    stats = collections.Counter()
    out, wmap = [], []
    for b in ORDER:
        vs = master[b]
        S = stream[b]
        W = [x[2] for x in S]
        gram = collections.defaultdict(list)
        for i in range(len(W) - N + 1):
            gram[tuple(W[i:i + N])].append(i)
        used = [False] * len(W)
        last = 0
        for c, lab, t in vs:
            ws = words(t)
            hit = None
            # candidate starts: where its word runs occur, and the place right
            # after the previous verse; the best word match wins, then the
            # nearest place after the previous verse
            cands = set()
            if last < len(W):
                cands.add(last)
            for off in range(0, max(1, min(12, len(ws) - N + 1))):
                for q in gram.get(tuple(ws[off:off + N]), ()):
                    if q - off >= 0:
                        cands.add(q - off)
            best = None
            for q in cands:
                sm = difflib.SequenceMatcher(None, ws, W[q:q + len(ws) + 3], autojunk=False)
                score = sum(m.size for m in sm.get_matching_blocks())
                if ws and W[q] == ws[0]:
                    score += 1
                if used[q]:
                    score -= 3
                dist = q - last
                key = (score - (0 if 0 <= dist <= 3 else 0.5) - min(abs(dist), 4000) / 8000.0)
                if best is None or key > best[0]:
                    best = (key, q, score)
            if best and best[2] >= max(2, 0.5 * len(ws)):
                hit = best[1]
            if hit is None and ws:                      # short verse: exact run of its words
                for rng in (range(max(0, last - 3), min(len(W), last + 300)), range(len(W))):
                    for i in rng:
                        if not used[i] and W[i:i + len(ws)] == ws:
                            hit = i
                            break
                    if hit is not None:
                        break
            entry = {'b': b, 'c': c, 'v': lab, 'words': len(ws)}
            if hit is None:
                stats['not-found'] += 1
                kb, kc, kv, part = old.get((b, c, lab), (0, 0, 0, 0)) if b > 39 else (0, 0, 0, 0)
                entry['start'] = None
            else:
                sm = difflib.SequenceMatcher(None, ws, W[hit:hit + len(ws) + 4], autojunk=False)
                blocks = [m for m in sm.get_matching_blocks() if m.size]
                # the verse ends where its last words are matched; without
                # them, after as many words as it has
                tail = [m for m in blocks if m.a + m.size >= len(ws) - 1]
                end = hit + (tail[-1].b + tail[-1].size if tail else len(ws))
                matched = sum(m.size for m in blocks)
                for i in range(hit, end):
                    used[i] = True
                ref, ui = S[hit][0], S[hit][1]
                if b > 39 or isinstance(ref[0], str):
                    # deuterocanon and Greek additions: KJV Apocrypha verse
                    # of the earlier table for the same label
                    kb, kc, kv, part = old.get((b, c, lab), (0, 0, 0, 0))
                else:
                    kb, kc, kv = ref
                    part = 0 if ui == 0 else 1
                entry.update(start=hit, end=end, kjv=list(ref), unit=ui,
                             end_kjv=list(S[end - 1][0]), end_unit=S[end - 1][1],
                             exact=(matched == len(ws) == end - hit))
                stats['found-exact' if entry['exact'] else 'found-variant'] += 1
                last = end
            k_old = old.get((b, c, lab))
            if k_old and k_old[0] >= 67:
                # a Greek addition (Daniel 3:24-90, Esther ...): its KJV
                # Apocrypha verse, as in the earlier table
                kb, kc, kv, part = k_old
            out.append((b, c, lab, kb, kc, kv, part))
            wmap.append(entry)
        # module words no master verse took
        orphan = sum(1 for u in used if not u)
        stats['module-words-left'] += orphan
    # verses not found: the KJV verse of the previous verse, as a part
    for i, o in enumerate(out):
        if o[0] <= 39 and not o[3] and not old.get(o[:3], (0,))[0] >= 67:
            prev = next((out[j] for j in range(i - 1, -1, -1) if out[j][3] and out[j][0] == o[0]), None)
            if prev:
                out[i] = o[:3] + prev[3:6] + (1,)
    pc.settle_mains(out, stats)
    print(dict(stats))
    header = ('{ Generated by scripts/lxx/profiles/build_brenton_greek.py. Do not edit by hand.\n'
              '  Brenton LXX (1851), from Brenton\'s GREEK text: the books, chapters and\n'
              '  verses (lettered verses included) of eBible.org\'s public-domain Brenton\n'
              '  Greek (grcbrent), in the order of Brenton\'s printed edition, so every\n'
              '  verse has Greek. KJV verses (hidden cross-references) found by locating\n'
              '  each Greek verse word by word in the tagged LXX Brenton+ module; the\n'
              '  deuterocanon keeps the KJV Apocrypha references of the earlier table. }')
    print(pc.emit('brenton', 'BRENTON', out, header, ORDER))
    json.dump(wmap, open(out_map, 'w'), ensure_ascii=False)
    return out


if __name__ == '__main__':
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    main(*sys.argv[1:])
