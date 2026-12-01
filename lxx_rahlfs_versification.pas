// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright (C) 2026 Edmund P. Valdez

unit lxx_rahlfs_versification;

{ Versification profiles. KJV is TBM's own book/chapter/verse layout; every
  other profile (LXX Rahlfs, and the editions added later) is a data table:
  the books in that edition's order, each chapter's verse count, verse labels
  such as "1a", and the KJV (or KJV Apocrypha) verse each verse matches.
  The Rahlfs* functions are the same calls for the Rahlfs profile. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, BibleScope;

const
  PROJECT_VERSIFICATION_CONFIG_KEY = 'project.versification';
  PROJECT_VERSIFICATION_KJV = 'kjv';
  PROJECT_VERSIFICATION_LXX_RAHLFS = 'lxx_rahlfs';
  PROJECT_VERSIFICATION_LXX_SWETE = 'lxx_swete';
  PROJECT_VERSIFICATION_LXX_BRENTON = 'lxx_brenton';
  PROJECT_VERSIFICATION_CATHOLIC_DOUAY = 'catholic_douay';
  PROJECT_VERSIFICATION_ORTHODOX = 'orthodox';

{$INCLUDE include/versification_types.inc}
{$INCLUDE include/lxx_rahlfs_defs.inc}
{$INCLUDE include/lxx_swete_defs.inc}
{$INCLUDE include/lxx_brenton_defs.inc}
{$INCLUDE include/lxx_catholic_defs.inc}
{$INCLUDE include/lxx_orthodox_defs.inc}

type
  PRahlfsChapterDef = ^TRahlfsChapterDef;
  PRahlfsVerseLabelDef = ^TRahlfsVerseLabelDef;
  PRahlfsKjvOverrideDef = ^TRahlfsKjvOverrideDef;

  TVersificationProfile = record
    BookOrder: PSmallInt;
    BookCount: Integer;
    Chapters: PRahlfsChapterDef;
    ChapterCount: Integer;
    Labels: PRahlfsVerseLabelDef;
    LabelCount: Integer;
    Overrides: PRahlfsKjvOverrideDef;
    OverrideCount: Integer;
    VerseCount: Integer;
  end;

function VersificationToConfig(Versification: TBibleVersification): string;
function VersificationFromConfig(const Value: string): TBibleVersification;
function VersificationCaption(Versification: TBibleVersification): string;

{ True for every versification that is a profile table (all but KJV). }
function IsProfileVersification(Versification: TBibleVersification): Boolean;
function TryGetVersificationProfile(Versification: TBibleVersification;
  out Profile: TVersificationProfile): Boolean;

{ OT and Deuterocanon books are laid out by the profile; the NT keeps KJV.
  All of these return False/0/'' for bvKJV. }
function IsProfileOTBook(Versification: TBibleVersification;
  BookID: Integer): Boolean;
function ProfileBookOrderIndex(Versification: TBibleVersification;
  BookID: Integer): Integer;
function ProfileBookCount(Versification: TBibleVersification): Integer;
{ Verses in the profile's OT and Deuterocanon books. }
function ProfileOTVerseCount(Versification: TBibleVersification): Integer;
function ProfileBookAt(Versification: TBibleVersification;
  ZeroBasedIndex: Integer): Integer;
function ProfileBookInScope(Versification: TBibleVersification;
  Scope: TEscopoTexto; BookID: Integer): Boolean;
function ProfileBookName(Versification: TBibleVersification;
  BookID: Integer): string;
function ProfileChapterCount(Versification: TBibleVersification;
  BookID: Integer): Integer;
function ProfileChapterNumberAt(Versification: TBibleVersification;
  BookID, ZeroBasedIndex: Integer): Integer;
function ProfileVerseCount(Versification: TBibleVersification;
  BookID, Chapter: Integer): Integer;
function ProfileChapterLabel(Versification: TBibleVersification;
  BookID, Chapter: Integer): string;
function ProfileVerseLabel(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): string;
function TryParseProfileVerseLabel(Versification: TBibleVersification;
  BookID, Chapter: Integer; const LabelText: string;
  out VerseIndex: Integer): Boolean;
function ProfileToKJVReference(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): string;
function ProfileKJVReferenceIsPart(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): Boolean;
{ True when some verse of the profile has its KJV reference in BookID (a KJV
  Apocrypha book such as Additions to Esther that the profile keeps inside
  another book). }
function ProfileHasKJVReferencesIn(Versification: TBibleVersification;
  BookID: Integer): Boolean;

function IsRahlfsOTBook(BookID: Integer): Boolean;
function RahlfsBookOrderIndex(BookID: Integer): Integer;
function RahlfsBookInScope(Scope: TEscopoTexto; BookID: Integer): Boolean;
function RahlfsBookName(BookID: Integer): string;
function RahlfsChapterCount(BookID: Integer): Integer;
function RahlfsChapterNumberAt(BookID, ZeroBasedIndex: Integer): Integer;
function RahlfsVerseCount(BookID, Chapter: Integer): Integer;
function RahlfsChapterLabel(BookID, Chapter: Integer): string;
function RahlfsVerseLabel(BookID, Chapter, VerseIndex: Integer): string;
function TryParseRahlfsVerseLabel(BookID, Chapter: Integer;
  const LabelText: string; out VerseIndex: Integer): Boolean;
function RahlfsToKJVReference(BookID, Chapter, VerseIndex: Integer): string;
function FormatKJVShortReference(const KJVReferenceID: string): string;
{ True when the Rahlfs verse is not the main verse for its KJV reference:
  a psalm title, a lettered or repeated text, or part of the KJV verse.
  Such a verse shares its KJV reference with a main verse and gets no text
  of its own when a KJV-ordered Bible or project is placed. }
function RahlfsKJVReferenceIsPart(BookID, Chapter, VerseIndex: Integer): Boolean;

implementation

uses
  bible_book_names, apocrypha_books;

resourcestring
  SVersificationKJV = 'KJV (Masoretic OT)';
  SVersificationLXXRahlfs = 'LXX (Rahlfs)';
  SVersificationLXXSwete = 'LXX (Swete)';
  SVersificationLXXBrenton = 'LXX (Brenton)';
  SVersificationCatholicDouay = 'Catholic (Douay-Rheims)';
  SVersificationOrthodox = 'Orthodox (Apostoliki Diakonia)';
  SOrthodox2Esdras = '2 Esdras (Ezra)';
  SBrenton1Kings = '1 Kings (1 Samuel)';
  SBrenton2Kings = '2 Kings (2 Samuel)';
  SBrenton3Kings = '3 Kings (1 Kings)';
  SBrenton4Kings = '4 Kings (2 Kings)';
  SDouayJoshua = 'Josue';
  SDouay1Paralipomenon = '1 Paralipomenon (1 Chronicles)';
  SDouay2Paralipomenon = '2 Paralipomenon (2 Chronicles)';
  SDouay1Esdras = '1 Esdras (Ezra)';
  SDouay2Esdras = '2 Esdras (Nehemiah)';
  SDouayTobias = 'Tobias';
  SDouaySong = 'Canticle of Canticles';
  SDouaySirach = 'Ecclesiasticus';
  SDouayIsaiah = 'Isaias';
  SDouayJeremiah = 'Jeremias';
  SDouayEzekiel = 'Ezechiel';
  SDouayHosea = 'Osee';
  SDouayObadiah = 'Abdias';
  SDouayJonah = 'Jonas';
  SDouayMicah = 'Micheas';
  SDouayHabakkuk = 'Habacuc';
  SDouayZephaniah = 'Sophonias';
  SDouayHaggai = 'Aggeus';
  SDouayZechariah = 'Zacharias';
  SDouayMalachi = 'Malachias';
  SDouay1Maccabees = '1 Machabees';
  SDouay2Maccabees = '2 Machabees';
  S1Kingdoms = '1 Kingdoms';
  S2Kingdoms = '2 Kingdoms';
  S3Kingdoms = '3 Kingdoms';
  S4Kingdoms = '4 Kingdoms';
  S1Paralipomenon = '1 Paralipomenon';
  S2Paralipomenon = '2 Paralipomenon';
  S1Esdras = '1 Esdras';
  S2Esdras = '2 Esdras';
  SPrologue = 'Prologue';

function VersificationToConfig(Versification: TBibleVersification): string;
begin
  case Versification of
    bvLXXRahlfs: Result := PROJECT_VERSIFICATION_LXX_RAHLFS;
    bvLXXSwete: Result := PROJECT_VERSIFICATION_LXX_SWETE;
    bvLXXBrenton: Result := PROJECT_VERSIFICATION_LXX_BRENTON;
    bvCatholicDouay: Result := PROJECT_VERSIFICATION_CATHOLIC_DOUAY;
    bvOrthodox: Result := PROJECT_VERSIFICATION_ORTHODOX;
  else
    Result := PROJECT_VERSIFICATION_KJV;
  end;
end;

function VersificationFromConfig(const Value: string): TBibleVersification;
var
  V: TBibleVersification;
begin
  for V := Low(TBibleVersification) to High(TBibleVersification) do
    if SameText(Trim(Value), VersificationToConfig(V)) then
      Exit(V);
  Result := bvKJV;
end;

function VersificationCaption(Versification: TBibleVersification): string;
begin
  case Versification of
    bvLXXRahlfs: Result := SVersificationLXXRahlfs;
    bvLXXSwete: Result := SVersificationLXXSwete;
    bvLXXBrenton: Result := SVersificationLXXBrenton;
    bvCatholicDouay: Result := SVersificationCatholicDouay;
    bvOrthodox: Result := SVersificationOrthodox;
  else
    Result := SVersificationKJV;
  end;
end;

function IsProfileVersification(Versification: TBibleVersification): Boolean;
begin
  Result := Versification <> bvKJV;
end;

function TryGetVersificationProfile(Versification: TBibleVersification;
  out Profile: TVersificationProfile): Boolean;
begin
  Result := True;
  case Versification of
    bvLXXRahlfs:
      begin
        Profile.BookOrder := @RahlfsOTBookOrder[0];
        Profile.BookCount := RAHLFS_OT_BOOK_COUNT;
        Profile.Chapters := @RahlfsChapters[0];
        Profile.ChapterCount := RAHLFS_OT_CHAPTER_COUNT;
        Profile.Labels := @RahlfsSpecialLabels[0];
        Profile.LabelCount := RAHLFS_SPECIAL_LABEL_COUNT;
        Profile.Overrides := @RahlfsKjvOverrides[0];
        Profile.OverrideCount := RAHLFS_KJV_OVERRIDE_COUNT;
        Profile.VerseCount := RAHLFS_OT_VERSE_COUNT;
      end;
    bvLXXSwete:
      begin
        Profile.BookOrder := @SweteOTBookOrder[0];
        Profile.BookCount := SWETE_OT_BOOK_COUNT;
        Profile.Chapters := @SweteChapters[0];
        Profile.ChapterCount := SWETE_OT_CHAPTER_COUNT;
        Profile.Labels := @SweteSpecialLabels[0];
        Profile.LabelCount := SWETE_SPECIAL_LABEL_COUNT;
        Profile.Overrides := @SweteKjvOverrides[0];
        Profile.OverrideCount := SWETE_KJV_OVERRIDE_COUNT;
        Profile.VerseCount := SWETE_OT_VERSE_COUNT;
      end;
    bvLXXBrenton:
      begin
        Profile.BookOrder := @BrentonOTBookOrder[0];
        Profile.BookCount := BRENTON_OT_BOOK_COUNT;
        Profile.Chapters := @BrentonChapters[0];
        Profile.ChapterCount := BRENTON_OT_CHAPTER_COUNT;
        Profile.Labels := @BrentonSpecialLabels[0];
        Profile.LabelCount := BRENTON_SPECIAL_LABEL_COUNT;
        Profile.Overrides := @BrentonKjvOverrides[0];
        Profile.OverrideCount := BRENTON_KJV_OVERRIDE_COUNT;
        Profile.VerseCount := BRENTON_OT_VERSE_COUNT;
      end;
    bvCatholicDouay:
      begin
        Profile.BookOrder := @CatholicOTBookOrder[0];
        Profile.BookCount := CATHOLIC_OT_BOOK_COUNT;
        Profile.Chapters := @CatholicChapters[0];
        Profile.ChapterCount := CATHOLIC_OT_CHAPTER_COUNT;
        Profile.Labels := @CatholicSpecialLabels[0];
        Profile.LabelCount := CATHOLIC_SPECIAL_LABEL_COUNT;
        Profile.Overrides := @CatholicKjvOverrides[0];
        Profile.OverrideCount := CATHOLIC_KJV_OVERRIDE_COUNT;
        Profile.VerseCount := CATHOLIC_OT_VERSE_COUNT;
      end;
    bvOrthodox:
      begin
        Profile.BookOrder := @OrthodoxOTBookOrder[0];
        Profile.BookCount := ORTHODOX_OT_BOOK_COUNT;
        Profile.Chapters := @OrthodoxChapters[0];
        Profile.ChapterCount := ORTHODOX_OT_CHAPTER_COUNT;
        Profile.Labels := @OrthodoxSpecialLabels[0];
        Profile.LabelCount := ORTHODOX_SPECIAL_LABEL_COUNT;
        Profile.Overrides := @OrthodoxKjvOverrides[0];
        Profile.OverrideCount := ORTHODOX_KJV_OVERRIDE_COUNT;
        Profile.VerseCount := ORTHODOX_OT_VERSE_COUNT;
      end;
  else
    FillChar(Profile, SizeOf(Profile), 0);
    Result := False;
  end;
end;

function ProfileBookOrderIndex(Versification: TBibleVersification;
  BookID: Integer): Integer;
var
  P: TVersificationProfile;
  I: Integer;
begin
  Result := -1;
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  for I := 0 to P.BookCount - 1 do
    if P.BookOrder[I] = BookID then
      Exit(I);
end;

function IsProfileOTBook(Versification: TBibleVersification;
  BookID: Integer): Boolean;
begin
  Result := ProfileBookOrderIndex(Versification, BookID) >= 0;
end;

function ProfileBookCount(Versification: TBibleVersification): Integer;
var
  P: TVersificationProfile;
begin
  if TryGetVersificationProfile(Versification, P) then
    Result := P.BookCount
  else
    Result := 0;
end;

function ProfileOTVerseCount(Versification: TBibleVersification): Integer;
var
  P: TVersificationProfile;
begin
  if TryGetVersificationProfile(Versification, P) then
    Result := P.VerseCount
  else
    Result := 0;
end;

function ProfileBookAt(Versification: TBibleVersification;
  ZeroBasedIndex: Integer): Integer;
var
  P: TVersificationProfile;
begin
  Result := 0;
  if TryGetVersificationProfile(Versification, P) and
     (ZeroBasedIndex >= 0) and (ZeroBasedIndex < P.BookCount) then
    Result := P.BookOrder[ZeroBasedIndex];
end;

function ProfileBookInScope(Versification: TBibleVersification;
  Scope: TEscopoTexto; BookID: Integer): Boolean;
begin
  case Scope of
    etOT:
      Result := IsProfileOTBook(Versification, BookID);
    etNT:
      Result := (BookID >= 40) and (BookID <= 66);
    etONT:
      Result := IsProfileOTBook(Versification, BookID) or
        ((BookID >= 40) and (BookID <= 66));
  else
    Result := False;
  end;
end;

function ProfileBookName(Versification: TBibleVersification;
  BookID: Integer): string;
begin
  Result := '';
  if Versification in [bvLXXBrenton, bvCatholicDouay] then
    case BookID of
      9: Result := SBrenton1Kings;
      10: Result := SBrenton2Kings;
      11: Result := SBrenton3Kings;
      12: Result := SBrenton4Kings;
    end;
  if (Result = '') and (Versification = bvCatholicDouay) then
    case BookID of
      6: Result := SDouayJoshua;
      13: Result := SDouay1Paralipomenon;
      14: Result := SDouay2Paralipomenon;
      15: Result := SDouay1Esdras;
      16: Result := SDouay2Esdras;
      22: Result := SDouaySong;
      23: Result := SDouayIsaiah;
      24: Result := SDouayJeremiah;
      26: Result := SDouayEzekiel;
      28: Result := SDouayHosea;
      31: Result := SDouayObadiah;
      32: Result := SDouayJonah;
      33: Result := SDouayMicah;
      35: Result := SDouayHabakkuk;
      36: Result := SDouayZephaniah;
      37: Result := SDouayHaggai;
      38: Result := SDouayZechariah;
      39: Result := SDouayMalachi;
      69: Result := SDouayTobias;
      71: Result := SDouay1Maccabees;
      72: Result := SDouay2Maccabees;
      77: Result := SDouaySirach;
    end
  else if Versification in [bvLXXRahlfs, bvLXXSwete, bvOrthodox] then
    case BookID of
      9: Result := S1Kingdoms;
      10: Result := S2Kingdoms;
      11: Result := S3Kingdoms;
      12: Result := S4Kingdoms;
      13: Result := S1Paralipomenon;
      14: Result := S2Paralipomenon;
      15: if Versification = bvOrthodox then Result := SOrthodox2Esdras
          else Result := S2Esdras;
      67: Result := S1Esdras;
    end;
  if Result <> '' then
    Exit;
  if BookID >= FIRST_APOCRYPHA_BOOK then
    Result := DefaultApocryphaBookName(BookID)
  else
    Result := LocalizedBookNameByID(BookID);
end;

function ProfileChapterCount(Versification: TBibleVersification;
  BookID: Integer): Integer;
var
  P: TVersificationProfile;
  I: Integer;
begin
  Result := 0;
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  for I := 0 to P.ChapterCount - 1 do
    if P.Chapters[I].BookID = BookID then
      Inc(Result);
end;

function ProfileChapterNumberAt(Versification: TBibleVersification;
  BookID, ZeroBasedIndex: Integer): Integer;
var
  P: TVersificationProfile;
  I, Seen: Integer;
begin
  Result := 0;
  if (ZeroBasedIndex < 0) or
     not TryGetVersificationProfile(Versification, P) then
    Exit;
  Seen := 0;
  for I := 0 to P.ChapterCount - 1 do
    if P.Chapters[I].BookID = BookID then
    begin
      if Seen = ZeroBasedIndex then
        Exit(P.Chapters[I].Chapter);
      Inc(Seen);
    end;
end;

function ProfileVerseCount(Versification: TBibleVersification;
  BookID, Chapter: Integer): Integer;
var
  P: TVersificationProfile;
  I: Integer;
begin
  Result := 0;
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  for I := 0 to P.ChapterCount - 1 do
    if (P.Chapters[I].BookID = BookID) and (P.Chapters[I].Chapter = Chapter) then
      Exit(P.Chapters[I].VerseCount);
end;

function ProfileChapterLabel(Versification: TBibleVersification;
  BookID, Chapter: Integer): string;
begin
  if (BookID = 77) and (Chapter = 0) then
    Result := SPrologue
  else
    Result := IntToStr(Chapter);
end;

function CompareTriple(A, B, C, X, Y, Z: Integer): Integer;
begin
  if A <> X then
    Exit(A - X);
  if B <> Y then
    Exit(B - Y);
  Result := C - Z;
end;

function FindProfileLabel(const P: TVersificationProfile;
  BookID, Chapter, VerseIndex: Integer): Integer;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Result := -1;
  Lo := 0;
  Hi := P.LabelCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareTriple(P.Labels[Mid].BookID, P.Labels[Mid].Chapter,
      P.Labels[Mid].VerseIndex, BookID, Chapter, VerseIndex);
    if Cmp = 0 then
      Exit(Mid)
    else if Cmp < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
end;

function ProfileVerseLabel(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): string;
var
  P: TVersificationProfile;
  Index: Integer;
begin
  Result := IntToStr(VerseIndex);
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  Index := FindProfileLabel(P, BookID, Chapter, VerseIndex);
  if Index >= 0 then
    Result := P.Labels[Index].LabelText;
end;

function TryParseProfileVerseLabel(Versification: TBibleVersification;
  BookID, Chapter: Integer; const LabelText: string;
  out VerseIndex: Integer): Boolean;
var
  P: TVersificationProfile;
  Clean: string;
  I, MaxVerses: Integer;
begin
  Result := False;
  VerseIndex := 0;
  Clean := LowerCase(Trim(LabelText));
  if (Clean = '') or not TryGetVersificationProfile(Versification, P) then
    Exit;

  MaxVerses := ProfileVerseCount(Versification, BookID, Chapter);
  if MaxVerses <= 0 then
    Exit;

  for I := 0 to P.LabelCount - 1 do
    if (P.Labels[I].BookID = BookID) and (P.Labels[I].Chapter = Chapter) and
       SameText(P.Labels[I].LabelText, Clean) then
    begin
      VerseIndex := P.Labels[I].VerseIndex;
      Exit(True);
    end;

  if TryStrToInt(Clean, VerseIndex) and (VerseIndex >= 1) and
     (VerseIndex <= MaxVerses) then
    Result := ProfileVerseLabel(Versification, BookID, Chapter, VerseIndex) =
      IntToStr(VerseIndex);
end;

function FindProfileOverride(const P: TVersificationProfile;
  BookID, Chapter, VerseIndex: Integer): Integer;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Result := -1;
  Lo := 0;
  Hi := P.OverrideCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareTriple(P.Overrides[Mid].BookID, P.Overrides[Mid].Chapter,
      P.Overrides[Mid].VerseIndex, BookID, Chapter, VerseIndex);
    if Cmp = 0 then
      Exit(Mid)
    else if Cmp < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
end;

function ProfileKJVReferenceIsPart(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): Boolean;
var
  P: TVersificationProfile;
  Index: Integer;
begin
  Result := False;
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  Index := FindProfileOverride(P, BookID, Chapter, VerseIndex);
  Result := (Index >= 0) and (P.Overrides[Index].KjvPart <> 0);
end;

{ The KJV verse of a profile verse. The Deuterocanon and the Greek additions
  (Rest of Esther, Prayer of Azariah, Psalm 151 ...) get the KJV Apocrypha
  reference. A verse with no entry keeps its own reference. }
function ProfileToKJVReference(Versification: TBibleVersification;
  BookID, Chapter, VerseIndex: Integer): string;
var
  P: TVersificationProfile;
  Index: Integer;
begin
  if (BookID >= 40) and (BookID <= 66) then
    Exit(Format('%d,%d,%d', [BookID, Chapter, VerseIndex]));
  if not TryGetVersificationProfile(Versification, P) then
    Exit(Format('%d,%d,%d', [BookID, Chapter, VerseIndex]));
  if (BookID <= 0) or not ((BookID <= 39) or
     IsProfileOTBook(Versification, BookID)) then
    Exit('');
  Index := FindProfileOverride(P, BookID, Chapter, VerseIndex);
  if Index < 0 then
    Exit(Format('%d,%d,%d', [BookID, Chapter, VerseIndex]));
  if P.Overrides[Index].KjvBook <= 0 then
    Result := ''
  else
    Result := Format('%d,%d,%d', [P.Overrides[Index].KjvBook,
      P.Overrides[Index].KjvChapter, P.Overrides[Index].KjvVerse]);
end;

function ProfileHasKJVReferencesIn(Versification: TBibleVersification;
  BookID: Integer): Boolean;
var
  P: TVersificationProfile;
  I: Integer;
begin
  Result := False;
  if not TryGetVersificationProfile(Versification, P) then
    Exit;
  for I := 0 to P.OverrideCount - 1 do
    if P.Overrides[I].KjvBook = BookID then
      Exit(True);
end;

function IsRahlfsOTBook(BookID: Integer): Boolean;
begin
  Result := IsProfileOTBook(bvLXXRahlfs, BookID);
end;

function RahlfsBookOrderIndex(BookID: Integer): Integer;
begin
  Result := ProfileBookOrderIndex(bvLXXRahlfs, BookID);
end;

function RahlfsBookInScope(Scope: TEscopoTexto; BookID: Integer): Boolean;
begin
  Result := ProfileBookInScope(bvLXXRahlfs, Scope, BookID);
end;

function RahlfsBookName(BookID: Integer): string;
begin
  Result := ProfileBookName(bvLXXRahlfs, BookID);
end;

function RahlfsChapterCount(BookID: Integer): Integer;
begin
  Result := ProfileChapterCount(bvLXXRahlfs, BookID);
end;

function RahlfsChapterNumberAt(BookID, ZeroBasedIndex: Integer): Integer;
begin
  Result := ProfileChapterNumberAt(bvLXXRahlfs, BookID, ZeroBasedIndex);
end;

function RahlfsVerseCount(BookID, Chapter: Integer): Integer;
begin
  Result := ProfileVerseCount(bvLXXRahlfs, BookID, Chapter);
end;

function RahlfsChapterLabel(BookID, Chapter: Integer): string;
begin
  Result := ProfileChapterLabel(bvLXXRahlfs, BookID, Chapter);
end;

function RahlfsVerseLabel(BookID, Chapter, VerseIndex: Integer): string;
begin
  Result := ProfileVerseLabel(bvLXXRahlfs, BookID, Chapter, VerseIndex);
end;

function TryParseRahlfsVerseLabel(BookID, Chapter: Integer;
  const LabelText: string; out VerseIndex: Integer): Boolean;
begin
  Result := TryParseProfileVerseLabel(bvLXXRahlfs, BookID, Chapter, LabelText,
    VerseIndex);
end;

function RahlfsToKJVReference(BookID, Chapter, VerseIndex: Integer): string;
begin
  Result := ProfileToKJVReference(bvLXXRahlfs, BookID, Chapter, VerseIndex);
end;

function RahlfsKJVReferenceIsPart(BookID, Chapter, VerseIndex: Integer): Boolean;
begin
  Result := ProfileKJVReferenceIsPart(bvLXXRahlfs, BookID, Chapter, VerseIndex);
end;

function FormatKJVShortReference(const KJVReferenceID: string): string;
var
  Parts: TStringArray;
  B, C, V: Integer;
begin
  Result := '';
  if Trim(KJVReferenceID) = '' then
    Exit;
  Parts := KJVReferenceID.Split(',');
  if (Length(Parts) <> 3) or not TryStrToInt(Parts[0], B) or
     not TryStrToInt(Parts[1], C) or not TryStrToInt(Parts[2], V) then
    Exit;
  Result := Format('%s %d:%d', [LocalizedBookNameByID(B), C, V]);
end;

end.
