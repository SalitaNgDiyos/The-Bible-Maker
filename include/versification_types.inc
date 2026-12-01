{ SPDX-License-Identifier: AGPL-3.0-or-later
  Copyright (C) 2026 Edmund P. Valdez
  Record types shared by every versification profile table
  (include/lxx_*_defs.inc). }

type
  TRahlfsChapterDef = record
    BookID: SmallInt;
    Chapter: SmallInt;
    VerseCount: SmallInt;
  end;

  TRahlfsVerseLabelDef = record
    BookID: SmallInt;
    Chapter: SmallInt;
    VerseIndex: SmallInt;
    LabelText: string[8];
  end;

  TRahlfsKjvOverrideDef = record
    BookID: SmallInt;
    Chapter: SmallInt;
    VerseIndex: SmallInt;
    KjvBook: SmallInt;
    KjvChapter: SmallInt;
    KjvVerse: SmallInt;
    KjvPart: SmallInt;   // 1: a title, an added or repeated text, or part of the KJV verse
  end;

