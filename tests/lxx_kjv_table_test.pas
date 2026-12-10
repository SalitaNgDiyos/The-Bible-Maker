{ SPDX-License-Identifier: AGPL-3.0-or-later
  Copyright (C) 2026 Edmund P. Valdez

  The Rahlfs -> KJV table: books whose LXX order differs from the KJV,
  verses the KJV does not have, the Deuterocanon, and the Rahlfs book order. }
unit lxx_kjv_table_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BibleScope, bible_versification,
  lxx_rahlfs_versification;

type
  TLXXKJVTableTests = class(TTestCase)
  private
    procedure Check(Book, Chapter: Integer; const VerseLabel, KJV: string);
  published
    procedure PsalmsAndMalachi;
    procedure JeremiahExodusNumbers;
    procedure ProverbsChapters25To29;
    procedure AdditionsAndDeuterocanon;
    procedure TitlesAreParts;
    procedure RahlfsBookOrder;
    procedure ProfileLayerMatchesRahlfs;
    procedure SweteProfile;
    procedure BrentonProfile;
    procedure CatholicProfile;
    procedure OrthodoxProfile;
  private
    procedure CheckProfile(V: TBibleVersification; Book, Chapter: Integer;
      const VerseLabel, KJV: string);
  end;

implementation

procedure TLXXKJVTableTests.Check(Book, Chapter: Integer; const VerseLabel, KJV: string);
var
  Index: Integer;
begin
  AssertTrue(Format('%d %d:%s exists', [Book, Chapter, VerseLabel]),
    TryParseRahlfsVerseLabel(Book, Chapter, VerseLabel, Index));
  AssertEquals(Format('%d %d:%s', [Book, Chapter, VerseLabel]), KJV,
    RahlfsToKJVReference(Book, Chapter, Index));
end;

procedure TLXXKJVTableTests.PsalmsAndMalachi;
begin
  Check(19, 22, '1', '19,23,1');
  Check(19, 9, '22', '19,10,1');
  Check(19, 17, '2', '19,18,1');
  Check(39, 3, '22', '39,4,5');
  Check(39, 3, '24', '39,4,4');
end;

procedure TLXXKJVTableTests.JeremiahExodusNumbers;
begin
  Check(24, 32, '15', '24,25,15');
  Check(24, 25, '14', '24,49,34');
  Check(24, 26, '2', '24,46,2');
  Check(2, 36, '8', '2,39,1');
  Check(2, 38, '1', '2,37,1');
  Check(4, 10, '34', '4,10,35');
  Check(15, 11, '1', '16,1,1');
end;

{ CATSS numbers them 32-36; Rahlfs prints 25-29 }
procedure TLXXKJVTableTests.ProverbsChapters25To29;
begin
  Check(20, 24, '23', '20,24,23');
  Check(20, 25, '1', '20,25,1');
  Check(20, 29, '1', '20,29,1');
  AssertEquals('no chapter 32', 0, RahlfsVerseCount(20, 32));
  AssertEquals(31, RahlfsChapterCount(20));
end;

procedure TLXXKJVTableTests.AdditionsAndDeuterocanon;
begin
  Check(27, 3, '91', '27,3,24');
  Check(17, 1, '1a', '83,11,2');
  Check(11, 2, '35a', '11,2,35');
  Check(69, 1, '1', '69,1,1');
  Check(19, 151, '1', '84,1,1');
end;

procedure TLXXKJVTableTests.TitlesAreParts;
var
  Index: Integer;
begin
  AssertTrue(TryParseRahlfsVerseLabel(19, 3, '1', Index));
  AssertTrue('Psalm 3 title', RahlfsKJVReferenceIsPart(19, 3, Index));
  AssertTrue(TryParseRahlfsVerseLabel(19, 3, '2', Index));
  AssertFalse('Psalm 3:2', RahlfsKJVReferenceIsPart(19, 3, Index));
end;

procedure TLXXKJVTableTests.RahlfsBookOrder;
begin
  AssertEquals('Amos after Hosea', RahlfsBookOrderIndex(28) + 1, RahlfsBookOrderIndex(30));
  AssertEquals('Micah after Amos', RahlfsBookOrderIndex(30) + 1, RahlfsBookOrderIndex(33));
  AssertEquals('Susanna before Daniel', RahlfsBookOrderIndex(81) + 1, RahlfsBookOrderIndex(27));
  AssertEquals('Bel after Daniel', RahlfsBookOrderIndex(27) + 1, RahlfsBookOrderIndex(82));
end;

{ The versification profile layer (2.0.0.038) gives the same answers as the
  Rahlfs calls, KJV is not a profile, and every versification round-trips
  through its project setting. }
procedure TLXXKJVTableTests.ProfileLayerMatchesRahlfs;
var
  V: TBibleVersification;
begin
  AssertTrue(IsProfileVersification(bvLXXRahlfs));
  AssertFalse(IsProfileVersification(bvKJV));
  AssertFalse(IsProfileOTBook(bvKJV, 1));
  AssertEquals(0, ProfileBookCount(bvKJV));
  AssertEquals(53, ProfileBookCount(bvLXXRahlfs));
  AssertEquals(29204, ProfileOTVerseCount(bvLXXRahlfs));
  AssertEquals(29204, CalculateBibleVerseCount(etOT, bvLXXRahlfs));
  AssertEquals(RahlfsVerseCount(19, 151), ProfileVerseCount(bvLXXRahlfs, 19, 151));
  AssertEquals('1a', ProfileVerseLabel(bvLXXRahlfs, 17, 1, 1));
  AssertEquals(RahlfsToKJVReference(19, 9, 22),
    ProfileToKJVReference(bvLXXRahlfs, 19, 9, 22));
  AssertEquals('19,9,22', ProfileToKJVReference(bvKJV, 19, 9, 22));
  for V := Low(TBibleVersification) to High(TBibleVersification) do
    AssertTrue(VersificationToConfig(V),
      VersificationFromConfig(VersificationToConfig(V)) = V);
end;

procedure TLXXKJVTableTests.CheckProfile(V: TBibleVersification;
  Book, Chapter: Integer; const VerseLabel, KJV: string);
var
  VerseIndex: Integer;
begin
  AssertTrue(Format('%s %d %d:%s exists', [VersificationCaption(V), Book, Chapter, VerseLabel]),
    TryParseProfileVerseLabel(V, Book, Chapter, VerseLabel, VerseIndex));
  AssertEquals(Format('%s %d %d:%s', [VersificationCaption(V), Book, Chapter, VerseLabel]),
    KJV, ProfileToKJVReference(V, Book, Chapter, VerseIndex));
end;

{ Swete (2.0.0.039): verses checked by hand against the Greek. }
procedure TLXXKJVTableTests.SweteProfile;
begin
  AssertEquals(53, ProfileBookCount(bvLXXSwete));
  AssertEquals(28887, CalculateBibleVerseCount(etOT, bvLXXSwete));
  CheckProfile(bvLXXSwete, 1, 3, '1', '1,2,25');      // "kai esan hoi duo gumnoi"
  CheckProfile(bvLXXSwete, 4, 1, '24', '4,1,26');     // Judah before Gad
  CheckProfile(bvLXXSwete, 19, 9, '22', '19,10,1');
  CheckProfile(bvLXXSwete, 19, 151, '1', '84,1,1');
  CheckProfile(bvLXXSwete, 27, 3, '24', '80,1,1');    // Song of the Three
  CheckProfile(bvLXXSwete, 27, 3, '91', '27,3,24');
  CheckProfile(bvLXXSwete, 15, 11, '1', '16,1,1');    // 2 Esdras 11 = Nehemiah 1
  CheckProfile(bvLXXSwete, 39, 4, '4', '39,4,5');
  AssertEquals('Prologue', ProfileChapterLabel(bvLXXSwete, 77, 0));
  AssertEquals('Esther after Sirach', ProfileBookOrderIndex(bvLXXSwete, 77) + 1,
    ProfileBookOrderIndex(bvLXXSwete, 17));
  AssertEquals('3 Kingdoms', ProfileBookName(bvLXXSwete, 11));
end;

{ Brenton (2.0.0.047): the verses of Brenton's Greek text (eBible.org's
  grcbrent), KJV verses found word by word in the tagged LXX Brenton+. }
procedure TLXXKJVTableTests.BrentonProfile;
begin
  AssertEquals(53, ProfileBookCount(bvLXXBrenton));
  AssertEquals(28597, CalculateBibleVerseCount(etOT, bvLXXBrenton));
  CheckProfile(bvLXXBrenton, 1, 8, '4', '1,8,4');       // the ark rested: its own verse
  CheckProfile(bvLXXBrenton, 1, 32, '1', '1,31,55');
  CheckProfile(bvLXXBrenton, 9, 18, '12', '9,18,12');   // 1 Kgdm 18:9-11 not in the Greek
  CheckProfile(bvLXXBrenton, 19, 9, '22', '19,10,1');
  CheckProfile(bvLXXBrenton, 19, 147, '1', '19,147,12');
  CheckProfile(bvLXXBrenton, 24, 51, '31', '24,45,1');
  CheckProfile(bvLXXBrenton, 39, 3, '22', '39,4,4');   // the KJV slot LXX Brenton+ uses
  CheckProfile(bvLXXBrenton, 39, 3, '24', '39,4,6');
  CheckProfile(bvLXXBrenton, 27, 3, '24', '80,1,1');
  CheckProfile(bvLXXBrenton, 79, 1, '1', '78,6,1');   // Epistle of Jeremy = KJV Baruch 6
  AssertTrue('3 Kingdoms 2:35a is part of KJV 1 Kings 2:35',
    ProfileKJVReferenceIsPart(bvLXXBrenton, 11, 2, 36));
  AssertEquals('Nehemiah after Ezra', ProfileBookOrderIndex(bvLXXBrenton, 15) + 1,
    ProfileBookOrderIndex(bvLXXBrenton, 16));
  AssertEquals('1 Esdras after Malachi', ProfileBookOrderIndex(bvLXXBrenton, 39) + 1,
    ProfileBookOrderIndex(bvLXXBrenton, 67));
  AssertEquals('1 Kings (1 Samuel)', ProfileBookName(bvLXXBrenton, 9));
end;

{ Catholic (2.0.0.040): the Douay-Rheims (Vulgate numbering), KJV verses
  from STEPBible TVTMS. }
procedure TLXXKJVTableTests.CatholicProfile;
begin
  AssertEquals(46, ProfileBookCount(bvCatholicDouay));
  AssertEquals(27860, CalculateBibleVerseCount(etOT, bvCatholicDouay));
  CheckProfile(bvCatholicDouay, 19, 50, '3', '19,51,1');   // Miserere
  AssertTrue('Psalm 50:1-2 are its title',
    ProfileKJVReferenceIsPart(bvCatholicDouay, 19, 50, 1));
  CheckProfile(bvCatholicDouay, 19, 10, '2', '19,11,1');
  CheckProfile(bvCatholicDouay, 19, 113, '9', '19,115,1');
  CheckProfile(bvCatholicDouay, 19, 147, '1', '19,147,12');
  CheckProfile(bvCatholicDouay, 27, 3, '24', '80,1,1');
  CheckProfile(bvCatholicDouay, 27, 3, '91', '27,3,24');
  CheckProfile(bvCatholicDouay, 27, 13, '1', '81,1,1');
  CheckProfile(bvCatholicDouay, 27, 13, '65', '82,1,1');
  CheckProfile(bvCatholicDouay, 17, 11, '2', '83,11,2');
  CheckProfile(bvCatholicDouay, 78, 6, '1', '78,6,1');
  AssertEquals('Tobias after 2 Esdras', ProfileBookOrderIndex(bvCatholicDouay, 16) + 1,
    ProfileBookOrderIndex(bvCatholicDouay, 69));
  AssertEquals('Ecclesiasticus', ProfileBookName(bvCatholicDouay, 77));
  AssertEquals('1 Esdras (Ezra)', ProfileBookName(bvCatholicDouay, 15));
end;

{ Orthodox (2.0.0.041): the Septuagint of the Apostoliki Diakonia (1904);
  verses checked by hand against its Greek. }
procedure TLXXKJVTableTests.OrthodoxProfile;
begin
  AssertEquals(53, ProfileBookCount(bvOrthodox));
  AssertEquals(28627, CalculateBibleVerseCount(etOT, bvOrthodox));
  CheckProfile(bvOrthodox, 19, 50, '3', '19,51,1');      // Miserere
  AssertTrue('Psalm 50:1 is its title',
    ProfileKJVReferenceIsPart(bvOrthodox, 19, 50, 1));
  CheckProfile(bvOrthodox, 19, 9, '22', '19,10,1');
  CheckProfile(bvOrthodox, 19, 151, '2', '84,1,2');      // Psalm 151 has its own chapter
  CheckProfile(bvOrthodox, 2, 37, '1', '2,36,8');        // the ten curtains
  CheckProfile(bvOrthodox, 9, 17, '12', '9,17,12');      // text the Rahlfs Greek lacks
  CheckProfile(bvOrthodox, 24, 29, '1', '24,47,1');      // Greek Jeremiah 29 = Hebrew 47
  CheckProfile(bvOrthodox, 27, 3, '33', '27,4,3');
  CheckProfile(bvOrthodox, 80, 1, '1', '80,1,2');        // Prayer of Azariah, numbered 1-67
  CheckProfile(bvOrthodox, 81, 1, '1', '81,1,1');        // Susanna
  CheckProfile(bvOrthodox, 82, 1, '42', '82,1,42');      // Bel and the Dragon
  CheckProfile(bvOrthodox, 16, 13, '1', '16,13,1');      // Nehemiah 13
  CheckProfile(bvOrthodox, 17, 1, '1a', '83,11,2');      // Esther's additions
  CheckProfile(bvOrthodox, 17, 1, '1', '17,1,1');
  CheckProfile(bvOrthodox, 79, 1, '1', '78,6,1');
  CheckProfile(bvOrthodox, 71, 3, '9', '71,3,9');        // printed "6" in the edition
  CheckProfile(bvOrthodox, 71, 3, '51', '71,3,51');      // printed "52" twice
  CheckProfile(bvOrthodox, 2, 38, '26', '2,38,8');       // the laver; printed "2"
  AssertEquals('Nehemiah after Ezra', ProfileBookOrderIndex(bvOrthodox, 15) + 1,
    ProfileBookOrderIndex(bvOrthodox, 16));
  AssertEquals('Susanna before Daniel', ProfileBookOrderIndex(bvOrthodox, 81) + 1,
    ProfileBookOrderIndex(bvOrthodox, 27));
  AssertEquals('4 Maccabees last', ProfileBookCount(bvOrthodox) - 1,
    ProfileBookOrderIndex(bvOrthodox, 74));
  AssertEquals('3 Kingdoms', ProfileBookName(bvOrthodox, 11));
  AssertEquals('2 Esdras (Ezra)', ProfileBookName(bvOrthodox, 15));
end;

initialization
  RegisterTest(TLXXKJVTableTests);
end.
