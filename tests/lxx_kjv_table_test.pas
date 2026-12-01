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

initialization
  RegisterTest(TLXXKJVTableTests);
end.
