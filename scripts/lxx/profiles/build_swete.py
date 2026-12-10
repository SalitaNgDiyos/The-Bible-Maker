#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Builds include/lxx_swete_defs.inc, the Swete LXX versification profile.

usage: build_swete.py SWETE_VERSIFICATION_CSV SWETELXX_MODULE SWORD_CANONS_JSON [SWETE_WORDS_CSV]

  SWETE_VERSIFICATION_CSV  00-Swete_versification.csv of
                           https://github.com/eliranwong/LXX-Swete-1930
                           (word index, Book.chapter:verse): the verse list,
                           in Swete's order. Only the verse numbers are used.
  SWETELXX_MODULE          SweteLXX+ theWord module (SalitaNgDiyos/
                           LXX-Strongs-and-Morph-Codes): KJV-slotted Swete
                           text marking Swete's own numbers "<Q c:v <q>"
                           where they differ; gives each Swete verse its KJV
                           verse (Protestant OT books).
  SWETE_WORDS_CSV          optional 01-Swete_word_with_punctuations.csv of the
                           same repository (word index, text). Verses that
                           hold no word (523 padding entries such as Gen 31:51,
                           1Sa 17:12-31, Ode 10:1-51) are left out, so every
                           row of the layout has Swete text.
  SWORD_CANONS_JSON        SWORD versifications (PySword canons, MIT;
                           Timotheos app/lib/sword_canons.json): KJV Apocrypha
                           verse counts.

Greek additions take the KJV Apocrypha reference of the same Rahlfs verse
(include/lxx_rahlfs_defs.inc). A Deuterocanon book numbered like the KJV
Apocrypha keeps its own numbers; the others take the Rahlfs references.
Tobit (Sinaiticus), Daniel/Susanna/Bel (Old Greek) and 1 Enoch are left for
their own books.
"""
import collections, re, sys
import profile_common as pc

BOOKS = {'Gen': 1, 'Exo': 2, 'Lev': 3, 'Num': 4, 'Deu': 5, 'Jos': 6, 'Jdg': 7, 'Rut': 8,
         '1Sa': 9, '2Sa': 10, '1Ki': 11, '2Ki': 12, '1Ch': 13, '2Ch': 14, '1Es': 67,
         'Ezr': 15, 'Neh': 15, 'Psa': 19, 'Pro': 20, 'Ecc': 21, 'Sol': 22, 'Job': 18,
         'Wis': 76, 'Sip': 77, 'Sir': 77, 'Est': 17, 'Jdt': 70, 'Tob': 69,
         'Hos': 28, 'Amo': 30, 'Mic': 33, 'Joe': 29, 'Oba': 31, 'Jon': 32, 'Nah': 34,
         'Hab': 35, 'Zep': 36, 'Hag': 37, 'Zec': 38, 'Mal': 39, 'Isa': 23, 'Jer': 24,
         'Bar': 78, 'Lam': 25, 'Epj': 79, 'Eze': 26, 'Dat': 27, 'Sut': 81, 'Bet': 82,
         '1Ma': 71, '2Ma': 72, '3Ma': 73, '4Ma': 74, 'Pss': 85, 'Ode': 86}
LATER = {'Tbs', 'Dan', 'Sus', 'Bel', '1En'}


def profile_ref(abbr, c, v):
    b = BOOKS[abbr]
    if abbr == 'Neh':
        c += 10                    # 2 Esdras 11-23
    if abbr == 'Sip':
        c = 0                      # Sirach prologue
    return (b, c, str(v))


def empty_verses(csv_path, words_path):
    """Verses (as 'Abbr.c:v') whose words are all empty or punctuation."""
    words = {}
    for line in open(words_path, encoding='utf-8'):
        k, _, t = line.rstrip('\n').partition('\t')
        words[int(k)] = t
    rows = [l.rstrip('\n').split('\t') for l in open(csv_path, encoding='utf-8')]
    last = max(words) + 1
    empty = set()
    for i, (w, ref) in enumerate(rows):
        end = int(rows[i + 1][0]) if i + 1 < len(rows) else last
        if not re.search(r'\w', ''.join(words.get(k, '') for k in range(int(w), end))):
            empty.add(ref)
    return empty


def main(csv_path, module_path, canons, words_path=None):
    skip = empty_verses(csv_path, words_path) if words_path else set()
    inv = []
    for line in open(csv_path, encoding='utf-8'):
        w, ref = line.rstrip('\n').split('\t')
        abbr, cv = ref.split('.', 1)
        c, v = map(int, cv.split(':'))
        if abbr in LATER or ref in skip:
            continue
        inv.append(profile_ref(abbr, c, v))
    assert len(inv) == len(set(inv))

    kjv = pc.kjv_table()
    lines = open(module_path, encoding='utf-8-sig', newline='').read().split('\n')
    slots = [(kjv[i], lines[i].rstrip('\r')) for i in range(23145)]

    def remap(kb, c, lab):
        if kb == 16:               # Swete numbers Nehemiah as 2 Esdras 11-23
            return (15, c + 10, lab)
        return (kb, c, lab)
    found = pc.slot_map(slots, re.compile(r'<Q (\d+):(\d+[a-z]?) <q>'), remap)
    ot = [k for k in inv if k[0] <= 39]
    found = pc.fill_titles(ot, found)

    rahlfs = pc.load_rahlfs()
    kjva = pc.kjva_counts(canons)
    ident = {}
    for b in {k[0] for k in inv if k[0] > 39}:
        ident[b] = pc.numbered_like_kjva(b, [(c, l) for bb, c, l in inv if bb == b and c > 0], kjva)
    print('own numbering (KJV Apocrypha):', sorted(b for b in ident if ident[b]))
    out, stats = [], collections.Counter()
    for b, c, lab in inv:
        r = rahlfs.get((b, c, lab))
        if r and r[0] >= 67 and b <= 39:
            kb, kc, kv, part = r              # Greek additions: KJV Apocrypha
            stats['apocrypha-addition'] += 1
        elif b <= 39 and (b, c, lab) in found:
            (kb, kc, kv), part = found[(b, c, lab)]
            stats['module'] += 1
            if r and (r[0], r[1], r[2]) != (kb, kc, kv) and r[0] > 0:
                stats['differs-from-rahlfs'] += 1
        elif b <= 39:
            kb = kc = kv = part = 0
            stats['no-kjv'] += 1
            print('no KJV verse', b, c, lab)
        else:
            kb, kc, kv, part = pc.deutero_kjv(b, c, lab, rahlfs, ident[b] and c > 0)
            stats['deuterocanon-%s' % ('own' if ident[b] else 'rahlfs')] += 1
        out.append((b, c, lab, kb, kc, kv, part))
    pc.settle_mains(out, stats)
    print(stats)
    header = ('{ Generated by scripts/lxx/profiles/build_swete.py. Do not edit by hand.\n'
              '  Swete LXX (1909-1930): verse list of eliranwong/LXX-Swete-1930 in Swete\'s\n'
              '  order; KJV verses from the Swete numbers marked in the SweteLXX+ module.\n'
              '  Greek additions take the KJV Apocrypha references of Rahlfs; Deuterocanon\n'
              '  books numbered like the KJV Apocrypha keep their numbers, the others take\n'
              '  the Rahlfs references. }')
    print(pc.emit('swete', 'SWETE', out, header))


if __name__ == '__main__':
    main(*sys.argv[1:])
