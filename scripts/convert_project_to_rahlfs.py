#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
"""Convert a KJV-numbered .bib/.tbm project to LXX (Rahlfs) versification.

Reads the canonical Rahlfs chapter/verse/KJV-override definitions directly from
include/lxx_rahlfs_defs.inc so the converter stays in exact sync with The Bible
Maker. Preserves all verse texts, word links (pare_pares / pare_pares2),
statuses, comments, and info keys, sets project.versification='lxx_rahlfs', and
stores each verse's KJV reference in pare_ref.
"""

import argparse
import os
import re
import shutil
import sqlite3
from collections import defaultdict


def parse_lxx_rahlfs_inc(inc_path: str):
    with open(inc_path, "r", encoding="utf-8") as f:
        text = f.read()

    book_order_m = re.search(
        r"RahlfsOTBookOrder:\s*array\[[^\]]+\]\s*of\s*SmallInt\s*=\s*\(([^)]+)\);",
        text,
        re.S,
    )
    book_order = [int(x.strip()) for x in book_order_m.group(1).split(",")]

    chapters = []
    for m in re.finditer(
        r"\(BookID:\s*(\d+);\s*Chapter:\s*(\d+);\s*VerseCount:\s*(\d+)\)", text
    ):
        chapters.append((int(m.group(1)), int(m.group(2)), int(m.group(3))))

    kjv_overrides = {}
    for m in re.finditer(
        r"\(BookID:\s*(\d+);\s*Chapter:\s*(\d+);\s*VerseIndex:\s*(\d+);\s*"
        r"KjvBook:\s*(\d+);\s*KjvChapter:\s*(\d+);\s*KjvVerse:\s*(\d+)\)",
        text,
    ):
        key = (int(m.group(1)), int(m.group(2)), int(m.group(3)))
        val = (int(m.group(4)), int(m.group(5)), int(m.group(6)))
        kjv_overrides[key] = val

    return book_order, chapters, kjv_overrides


def build_rahlfs_rows(book_order, chapters, kjv_overrides):
    """Returns list of (rahlfs_ref_id, kjv_ref_id) for all 29,204 OT+DC verses."""
    by_book = defaultdict(list)
    for bid, ch, vc in chapters:
        by_book[bid].append((ch, vc))

    rows = []
    for bid in book_order:
        for ch, vc in by_book[bid]:
            for v in range(1, vc + 1):
                r_id = f"{bid},{ch},{v}"
                if bid <= 39:
                    ktup = kjv_overrides.get((bid, ch, v), (bid, ch, v))
                    k_id = f"{ktup[0]},{ktup[1]},{ktup[2]}" if ktup[0] > 0 else ""
                else:
                    k_id = ""
                rows.append((r_id, k_id))
    return rows


def convert_project(src_path: str, dst_path: str, inc_path: str):
    if os.path.abspath(src_path) != os.path.abspath(dst_path):
        shutil.copy2(src_path, dst_path)

    book_order, chapters, kjv_overrides = parse_lxx_rahlfs_inc(inc_path)
    rahlfs_rows = build_rahlfs_rows(book_order, chapters, kjv_overrides)

    conn = sqlite3.connect(dst_path)
    cur = conn.cursor()

    cur.execute("SELECT * FROM pares")
    col_names = [d[0] for d in cur.description]
    old_rows = cur.fetchall()
    idx_map = {name: i for i, name in enumerate(col_names)}

    by_id = {}
    nt_rows = []
    extra_rows = []
    rahlfs_book_set = set(book_order)

    for row in old_rows:
        pid = row[idx_map["pare_id"]]
        parts = pid.split(",")
        b = int(parts[0]) if len(parts) == 3 and parts[0].isdigit() else 0
        if 40 <= b <= 66:
            nt_rows.append(row)
        elif b > 66 and b not in rahlfs_book_set:
            extra_rows.append(row)
        else:
            by_id[pid] = row

    # Group old KJV rows by target Rahlfs id (handling splits if multiple Rahlfs map to 1 KJV)
    new_table_rows = []
    migrated = 0
    for r_id, k_id in rahlfs_rows:
        old = by_id.get(k_id) if k_id else None
        if old is None and not k_id:
            # Deuterocanon (67..86) or unmapped verse with same book/ch/v
            old = by_id.get(r_id)
        if old is not None:
            migrated += 1
            row_list = list(old)
            row_list[idx_map["pare_id"]] = r_id
            row_list[idx_map["pare_ref"]] = k_id
            new_table_rows.append(tuple(row_list))
        else:
            empty = [""] * len(col_names)
            for i, cname in enumerate(col_names):
                if "situacao" in cname:
                    empty[i] = 0
            empty[idx_map["pare_id"]] = r_id
            empty[idx_map["pare_ref"]] = k_id
            new_table_rows.append(tuple(empty))

    for row in extra_rows + nt_rows:
        new_table_rows.append(row)

    placeholders = ",".join(["?"] * len(col_names))
    cur.execute("DELETE FROM pares")
    cur.executemany(
        f"INSERT INTO pares ({','.join(col_names)}) VALUES ({placeholders})",
        new_table_rows,
    )
    cur.execute(
        "INSERT OR REPLACE INTO info (id, valor) VALUES (?, ?)",
        ("project.versification", "lxx_rahlfs"),
    )
    for tbl in (
        "association_memory_occurrences",
        "traducoes",
        "sintagmas_locucoes_origem",
        "sintagmas_locucoes_destino",
        "locucoes_origem",
        "locucoes_destino",
    ):
        if cur.execute(
            "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", (tbl,)
        ).fetchone():
            cur.execute(f"DELETE FROM {tbl}")
    cur.execute(
        "INSERT OR REPLACE INTO info (id, valor) VALUES (?, ?)",
        ("association.memory.built_revision", "0"),
    )
    cur.execute(
        "INSERT OR REPLACE INTO info (id, valor) VALUES (?, ?)",
        ("tree.order", ""),
    )
    row_m = cur.execute("SELECT valor FROM info WHERE id='marcador'").fetchone()
    if row_m and row_m[0]:
        old_m = row_m[0].strip()
        if old_m and not cur.execute(
            "SELECT 1 FROM pares WHERE pare_id=?", (old_m,)
        ).fetchone():
            mapped = cur.execute(
                "SELECT pare_id FROM pares WHERE pare_ref=? LIMIT 1", (old_m,)
            ).fetchone()
            new_m = mapped[0] if mapped else "1,1,1"
            cur.execute(
                "INSERT OR REPLACE INTO info (id, valor) VALUES (?, ?)",
                ("marcador", new_m),
            )
    conn.commit()
    conn.close()
    return len(rahlfs_rows), migrated, len(nt_rows)


def main():
    parser = argparse.ArgumentParser(
        description="Convert a KJV .bib/.tbm project to LXX (Rahlfs) versification."
    )
    parser.add_argument("input", help="Source .bib or .tbm SQLite project")
    parser.add_argument("output", help="Output .bib or .tbm SQLite project")
    parser.add_argument(
        "--inc",
        default=os.path.join(
            os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
            "include",
            "lxx_rahlfs_defs.inc",
        ),
        help="Path to include/lxx_rahlfs_defs.inc",
    )
    args = parser.parse_args()
    total_ot, migrated, nt_count = convert_project(args.input, args.output, args.inc)
    print(
        f"Converted {args.input} -> {args.output}: "
        f"{total_ot} Rahlfs OT+DC verses ({migrated} matched from source), {nt_count} NT verses."
    )


if __name__ == "__main__":
    main()
