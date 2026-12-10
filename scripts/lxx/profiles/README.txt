Versification profiles (2.0.0.038 and later)

A profile is the verse layout of one LXX edition: its books in the edition's
order, the verses of each chapter, verse labels such as "35a", and the KJV
(or KJV Apocrypha) verse each verse matches. TBM reads them from
include/lxx_<name>_defs.inc (record types: include/versification_types.inc;
code: lxx_rahlfs_versification.pas). KJV projects keep their own layout.

  Rahlfs   include/lxx_rahlfs_defs.inc   scripts/lxx (see ../README.txt)
  Swete    include/lxx_swete_defs.inc    build_swete.py
  Brenton  include/lxx_brenton_defs.inc  build_brenton.py
  Catholic include/lxx_catholic_defs.inc build_catholic.py (+ tvtms_rules.py)

build_swete.py SWETE_VERSIFICATION_CSV SWETELXX_MODULE SWORD_CANONS_JSON [SWETE_WORDS_CSV]
  verse list: 00-Swete_versification.csv of eliranwong/LXX-Swete-1930 (only
  the verse numbers are used); KJV verses: the Swete numbers marked in the
  SweteLXX+ theWord module (SalitaNgDiyos/LXX-Strongs-and-Morph-Codes).
  With the optional 01-Swete_word_with_punctuations.csv the 523 verses that
  hold no word (Gen 31:51, 1Sa 17:12-31, Ode 10:1-51 ...) are left out.

build_brenton.py BRENTON_USFM_DIR KJV_SLOTTED_BRENTON_BIB SWORD_CANONS_JSON
  verse list: eBible.org's public-domain Brenton English Septuagint
  (eng-Brenton_usfm.zip); KJV verses: Brenton's English wording matched with a
  TBM project holding Brenton's English in KJV verses.

build_catholic.py DOUAY_RHEIMS_USFM_DIR TVTMS_TXT
  verse list: eBible.org's public-domain Douay-Rheims 1899 American Edition
  (engDRA_usfm.zip), the Vulgate's chapters and verses; KJV / KJV Apocrypha
  verses: the STEPBible TVTMS rules (CC BY 4.0) that fit this verse list
  (tvtms_rules.py, as scripts/lxx/build_map.py does for Rahlfs).

build_orthodox.py APOSTOLIKI_DIAKONIA_ODT RAHLFS_WORK_DIR
  verse list: the Apostoliki Diakonia Greek Old Testament (.odt) of the Greek
  Orthodox Church. Each verse is matched to a Rahlfs verse by its Greek words,
  and the KJV / KJV Apocrypha verses come from that match. Susanna, Bel and
  Azariah are separate books, Psalm 151 is its own chapter, the Esther additions
  are 1a-1r, and repeated verse numbers get letters (22, 22a). The two
  duplicated Psalms (7 and 79) of the file are read once. Run it without -I.

Swete and Brenton use the Rahlfs table for the Greek additions (Esther, Daniel 3, Psalm
151) and the KJV Apocrypha verse counts of the SWORD KJVA versification
(PySword canons, MIT; Timotheos app/lib/sword_canons.json) to tell which
Deuterocanon books an edition numbers like the KJV Apocrypha.

Checks run before release: every verse has a KJV verse or none on purpose; no
KJV verse is the main verse of two verses; converting a KJV Brenton project
to each profile loses and copies no Greek, English or link
(tests/lxx_kjv_table_test.pas holds hand-checked verses).
