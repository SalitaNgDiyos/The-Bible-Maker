How include/lxx_rahlfs_defs.inc's Rahlfs -> KJV table was made (2.0.0.035)

1. build_map.py   evaluates the STEPBible TVTMS rules (CC BY 4.0) against the
                  CATSS Rahlfs verse list (eliranwong/LXX-Rahlfs-1935).
2. gen_final.py   turns that into a table; where no TVTMS rule fired, the Greek
                  words of each verse are matched against a KJV-ordered Brenton
                  project (content_overrides.tsv, made by refine.py).
3. merge2.py      merges it with the table shipped in 2.0.0.011: a TVTMS rule
                  that fired wins; otherwise the Greek of the verse decides.
                  CATSS Proverbs 32-36 are KJV Proverbs 25-29.
4. emit_defs.py   writes RahlfsKjvOverrides (with the KjvPart flag) and the
                  Rahlfs book order into include/lxx_rahlfs_defs.inc.

Steps 2-3 need the Brenton project, so they are run by hand, not in CI.
5. rename_proverbs.py renames CATSS Proverbs 32-36 to Rahlfs 25-29.
