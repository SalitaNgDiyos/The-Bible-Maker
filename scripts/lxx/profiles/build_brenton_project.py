#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Makes a new TBM project in the LXX (Brenton) layout from Brenton's Greek,
with no empty Greek verse, out of an existing LXX/KJV project.

usage: build_brenton_project.py GRCBRENT_USFM_DIR TAGGED_BRENTON_OT KJV_OT_CANON_JSON
                                TAGGED_DEUTERO_DIR WORDMAP_JSON OLD_PROJECT NEW_PROJECT REPORT_DIR

  WORDMAP_JSON  written by build_brenton_greek.py from the same inputs.
  OLD_PROJECT   the project to take the rest from (its rows are matched by the
                KJV verse each keeps in pare_ref). It is only read.

Every verse of the layout gets the tagged Greek words that build_brenton_greek
found for it (words and tags unchanged, only the verse breaks move). Tagged
words no verse took stay with the verse before them; long runs that are
notes and not Brenton's main text ("Passage supplied from the Alexandrine
text ...") go to that verse's comment. A verse whose words are not in the
tagged text gets Brenton's Greek untagged.

Where a verse is the same as an old row (same Greek text), the whole old row
is kept: destinations, links, statuses, comments and references. Elsewhere
the old destination texts move, without links, to the verse that holds most
of their KJV verse's words, and the references stay out (they are a different verse).
Writes CSV reports of everything that was not a plain copy.
"""
import collections, csv, json, os, re, shutil, sqlite3, sys
import build_brenton_greek as bg

DEST_COLS = ['pare_texto_destino', 'pare_texto_consulta1']     # Destination (active), Destination 1
NOTE_RE = re.compile(r'[A-Za-z]{3,}')


def plain(t):
    return ' '.join(re.sub(r'<[^>]*>', ' ', t or '').split())


def main(usfm_dir, module_path, canon_json, dc_dir, wordmap, old_db, new_db, report_dir):
    master = bg.read_master(usfm_dir)
    mod, _ = bg.load_module(module_path, canon_json)
    wm = json.load(open(wordmap))

    stream = collections.defaultdict(list)       # book -> [(slot, ui, raw)]
    prefix = {}
    slot_len = {}
    for ref, line in mod:
        pre, units = bg.module_units(line)
        prefix[ref] = pre
        slot_len[ref] = len(units)
        for ui, u in enumerate(units):
            stream[ref[0]].append((ref, ui, u[1]))
    for b, verses in bg.load_deutero(dc_dir).items():
        for ref, line in verses:
            pre, units = bg.module_units(line)
            prefix[ref] = pre
            slot_len[ref] = len(units)
            for ui, u in enumerate(units):
                stream[b].append((ref, ui, u[1]))

    # owner of every stream word
    owner = {b: [None] * len(S) for b, S in stream.items()}
    for vi, e in enumerate(wm):
        if e.get('start') is None:
            continue
        o = owner[e['b']]
        for p in range(e['start'], e['end']):
            if o[p] is None:
                o[p] = vi
    notes = collections.defaultdict(list)
    report_left = []
    for b, S in stream.items():
        o = owner[b]
        p = 0
        while p < len(S):
            if o[p] is not None:
                p += 1
                continue
            q = p
            while q < len(S) and o[q] is None:
                q += 1
            prev = next((o[k] for k in range(p - 1, -1, -1) if o[k] is not None), None)
            nxt = next((o[k] for k in range(q, len(S)) if o[k] is not None), None)
            raw = ''.join(S[k][2] for k in range(p, q))
            is_note = (q - p >= 8) or bool(NOTE_RE.search(plain(raw)))
            target = prev if prev is not None else nxt
            if is_note and target is not None:
                notes[target].append(plain(raw))
                for k in range(p, q):
                    o[k] = -1                      # taken as a note
            else:
                # a word or two of the tagged text that Brenton's Greek lacks:
                # inline, with the verse before (same KJV verse), else after
                same = prev is not None and S[p - 1][0] == S[p][0]
                t = prev if same or nxt is None else nxt
                for k in range(p, q):
                    o[k] = t
            report_left.append((b, S[p][0], q - p, 'note' if is_note else 'inline',
                                wm[target]['c'] if target is not None else '',
                                wm[target]['v'] if target is not None else '', plain(raw)[:300]))
            p = q

    # Greek text of every verse
    greek = [''] * len(wm)
    positions = collections.defaultdict(list)
    for b, S in stream.items():
        for p, vi in enumerate(owner[b]):
            if vi is not None and vi >= 0:
                positions[vi].append(p)
    # the verse holding most of an old verse's words: where its old text goes
    # when the verse break moved
    votes = collections.defaultdict(collections.Counter)
    for b, S in stream.items():
        for p, (ref, ui, raw) in enumerate(S):
            if owner[b][p] is not None and owner[b][p] >= 0:
                votes[ref][owner[b][p]] += 1
    slot_start_owner = {ref: c.most_common(1)[0][0] for ref, c in votes.items()}
    single_slot = {}
    for vi, e in enumerate(wm):
        ps = positions.get(vi)
        if not ps:
            continue
        S = stream[e['b']]
        parts = []
        for p in sorted(ps):
            ref, ui, raw = S[p]
            if ui == 0 and prefix.get(ref):
                parts.append(prefix[ref])
            parts.append(raw)
        greek[vi] = ''.join(parts).strip()
        slots = {S[p][0] for p in ps}
        if len(slots) == 1:
            ref = next(iter(slots))
            if len(ps) == slot_len[ref] and isinstance(ref[0], int):
                single_slot[vi] = ref
    untagged = []
    for vi, e in enumerate(wm):
        if not greek[vi]:
            t = next(t for c, v, t in master[e['b']] if c == e['c'] and v == e['v'])
            greek[vi] = t
            untagged.append((e['b'], e['c'], e['v'], t))

    # KJV reference of every verse, from the layout table just generated
    inc = os.path.join(bg.pc.REPO, 'include', 'lxx_brenton_defs.inc')
    kjv = bg.old_brenton_kjv(inc)

    shutil.copyfile(old_db, new_db)
    con = sqlite3.connect(new_db)
    cols = [r[1] for r in con.execute('PRAGMA table_info(pares)')]
    old_rows = con.execute('SELECT * FROM pares ORDER BY rowid').fetchall()
    ix = {c: i for i, c in enumerate(cols)}
    by_ref = {}
    for r in old_rows:
        ref = r[ix['pare_ref']] or ''
        if ref and ref not in by_ref:
            by_ref[ref] = r

    new_rows = []
    kept, moved_text, notes_rows = [], [], []
    index_in_chapter = collections.Counter()
    carried_refs = set()
    for vi, e in enumerate(wm):
        b, c, lab = e['b'], e['c'], e['v']
        index_in_chapter[(b, c)] += 1
        idx = index_in_chapter[(b, c)]
        kb, kc, kv, part = kjv[(b, c, lab)]
        ref = '%d,%d,%d' % (kb, kc, kv) if kb > 0 else ''
        row = {k: None for k in cols}
        row['pare_id'] = '%d,%d,%d' % (b, c, idx)
        row['pare_ref'] = ref
        row['pare_texto_origem'] = greek[vi]
        row['pare_situacao'] = 0
        row['pare_situacao2'] = 0
        old = None
        if vi in single_slot:
            sref = '%d,%d,%d' % single_slot[vi]
            cand = by_ref.get(sref)
            if cand is not None and (cand[ix['pare_texto_origem']] or '').strip() == greek[vi]:
                old = cand
                carried_refs.add(sref)
        if old is not None:
            for k in cols:
                if k not in ('pare_id', 'pare_ref', 'pare_texto_origem'):
                    row[k] = old[ix[k]]
            if any((old[ix[k]] or '').strip() for k in DEST_COLS):
                kept.append(row['pare_id'])
        if vi in notes:
            note = ' | '.join(notes[vi])
            row['pare_comentarios'] = ((row['pare_comentarios'] or '') + '\n' if row['pare_comentarios'] else '') + \
                'Greek note (not in Brenton\'s main text, kept from the tagged text): ' + note
            notes_rows.append((row['pare_id'], b, c, lab, note[:300]))
        new_rows.append(row)

    # old destination texts not kept with their verse: to the verse holding
    # most of their KJV verse's words
    pos_of = {}
    for i, row in enumerate(new_rows):
        pos_of[i] = row
    for r in old_rows:
        sref = r[ix['pare_ref']] or ''
        texts = {k: (r[ix[k]] or '').strip() for k in DEST_COLS}
        if not any(texts.values()) or sref in carried_refs:
            continue
        target = None
        if sref:
            t = tuple(map(int, sref.split(',')))
            vi = slot_start_owner.get(t)
            if vi is not None and vi >= 0:
                target = new_rows[vi]
            else:
                # its Greek slot is empty or went elsewhere: the verse whose
                # KJV reference it is
                target = next((x for x in new_rows if x['pare_ref'] == sref), None)
        if target is None:
            moved_text.append((r[ix['pare_id']], sref, '', 'NOT PLACED', texts['pare_texto_destino'][:200],
                               texts['pare_texto_consulta1'][:200]))
            continue
        for k, v in texts.items():
            if v:
                target[k] = ((target[k] or '').strip() + ' ' + v).strip()
        target['pare_comentarios'] = ((target['pare_comentarios'] or '') + '\n' if target['pare_comentarios'] else '') + \
            'Re-cut: Brenton\'s Greek verse break differs from old verse %s (old row %s); its text was added here without word links.' % (sref or '-', r[ix['pare_id']])
        moved_text.append((r[ix['pare_id']], sref, target['pare_id'], 'moved', texts['pare_texto_destino'][:200],
                           texts['pare_texto_consulta1'][:200]))

    con.execute('DELETE FROM pares')
    con.executemany('INSERT INTO pares (%s) VALUES (%s)' % (','.join(cols), ','.join('?' * len(cols))),
                    [tuple(r[k] for k in cols) for r in new_rows])
    con.execute('DROP TABLE IF EXISTS pares_kjv_unplaced')
    for t in ('association_memory_occurrences', 'traducoes', 'sintagmas_locucoes_origem',
              'sintagmas_locucoes_destino', 'locucoes_origem', 'locucoes_destino'):
        if con.execute("SELECT 1 FROM sqlite_master WHERE name=?", (t,)).fetchone():
            con.execute('DELETE FROM ' + t)
    for k, v in (('project.versification', 'lxx_brenton'), ('association.memory.built_revision', '0'),
                 ('tree.order', ''), ('marcador', '1,1,1')):
        con.execute('INSERT OR REPLACE INTO info (id, valor) VALUES (?, ?)', (k, v))
    con.commit()
    assert con.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    empty = con.execute("SELECT count(*) FROM pares WHERE trim(coalesce(pare_texto_origem,''))=''").fetchone()[0]
    total = con.execute('SELECT count(*) FROM pares').fetchone()[0]
    con.close()

    os.makedirs(report_dir, exist_ok=True)
    stamp = os.path.basename(new_db).rsplit('_', 2)
    def write(name, head, rows):
        with open(os.path.join(report_dir, name), 'w', newline='', encoding='utf-8-sig') as f:
            w = csv.writer(f)
            w.writerow(head)
            w.writerows(rows)
    sfx = os.path.splitext(os.path.basename(new_db))[0].split('_')[-2:]
    sfx = '_'.join(sfx)
    write('Brenton_recut_for_translator_%s.csv' % sfx,
          ['old row', 'old KJV verse', 'new row', 'what', 'Destination (Tagalog) text', 'Destination 1 text'],
          moved_text)
    write('Brenton_greek_notes_moved_to_comments_%s.csv' % sfx,
          ['new row', 'book', 'chapter', 'verse', 'note text'], notes_rows)
    write('Brenton_tagged_words_not_in_Brenton_Greek_%s.csv' % sfx,
          ['book', 'KJV slot of first word', 'words', 'kept as', 'chapter', 'verse', 'text'], report_left)
    write('Brenton_verses_with_untagged_Greek_%s.csv' % sfx,
          ['book', 'chapter', 'verse', 'Brenton Greek (untagged)'], untagged)
    print({'verses': total, 'empty Greek': empty, 'rows kept whole (with destination text)': len(kept),
           'old texts moved to a new verse': sum(1 for m in moved_text if m[3] == 'moved'),
           'old texts not placed': sum(1 for m in moved_text if m[3] != 'moved'),
           'verses with a Greek note in comments': len(notes_rows),
           'untagged Greek verses': len(untagged)})


if __name__ == '__main__':
    if len(sys.argv) != 9:
        sys.exit(__doc__)
    main(*sys.argv[1:])
