// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright (C) 2026 Edmund P. Valdez

unit lxx_rahlfs_versification;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, BibleScope;

const
  PROJECT_VERSIFICATION_CONFIG_KEY = 'project.versification';
  PROJECT_VERSIFICATION_KJV = 'kjv';
  PROJECT_VERSIFICATION_LXX_RAHLFS = 'lxx_rahlfs';

{$INCLUDE include/lxx_rahlfs_defs.inc}

function VersificationToConfig(Versification: TBibleVersification): string;
function VersificationFromConfig(const Value: string): TBibleVersification;
function VersificationCaption(Versification: TBibleVersification): string;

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
  else
    Result := PROJECT_VERSIFICATION_KJV;
  end;
end;

function VersificationFromConfig(const Value: string): TBibleVersification;
begin
  if SameText(Trim(Value), PROJECT_VERSIFICATION_LXX_RAHLFS) then
    Result := bvLXXRahlfs
  else
    Result := bvKJV;
end;

function VersificationCaption(Versification: TBibleVersification): string;
begin
  case Versification of
    bvLXXRahlfs: Result := SVersificationLXXRahlfs;
  else
    Result := SVersificationKJV;
  end;
end;

function RahlfsBookOrderIndex(BookID: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to RAHLFS_OT_BOOK_COUNT - 1 do
    if RahlfsOTBookOrder[I] = BookID then
      Exit(I);
  Result := -1;
end;

function IsRahlfsOTBook(BookID: Integer): Boolean;
begin
  Result := RahlfsBookOrderIndex(BookID) >= 0;
end;

function RahlfsBookInScope(Scope: TEscopoTexto; BookID: Integer): Boolean;
begin
  case Scope of
    etOT:
      Result := IsRahlfsOTBook(BookID);
    etNT:
      Result := (BookID >= 40) and (BookID <= 66);
    etONT:
      Result := IsRahlfsOTBook(BookID) or ((BookID >= 40) and (BookID <= 66));
  else
    Result := False;
  end;
end;

function RahlfsBookName(BookID: Integer): string;
begin
  case BookID of
    9: Result := S1Kingdoms;
    10: Result := S2Kingdoms;
    11: Result := S3Kingdoms;
    12: Result := S4Kingdoms;
    13: Result := S1Paralipomenon;
    14: Result := S2Paralipomenon;
    15: Result := S2Esdras;
    67: Result := S1Esdras;
  else
    if BookID >= FIRST_APOCRYPHA_BOOK then
      Result := DefaultApocryphaBookName(BookID)
    else
      Result := LocalizedBookNameByID(BookID);
  end;
end;

function RahlfsChapterCount(BookID: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to RAHLFS_OT_CHAPTER_COUNT - 1 do
    if RahlfsChapters[I].BookID = BookID then
      Inc(Result);
end;

function RahlfsChapterNumberAt(BookID, ZeroBasedIndex: Integer): Integer;
var
  I, Seen: Integer;
begin
  Result := 0;
  if ZeroBasedIndex < 0 then
    Exit;
  Seen := 0;
  for I := 0 to RAHLFS_OT_CHAPTER_COUNT - 1 do
    if RahlfsChapters[I].BookID = BookID then
    begin
      if Seen = ZeroBasedIndex then
        Exit(RahlfsChapters[I].Chapter);
      Inc(Seen);
    end;
end;

function RahlfsVerseCount(BookID, Chapter: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to RAHLFS_OT_CHAPTER_COUNT - 1 do
    if (RahlfsChapters[I].BookID = BookID) and
       (RahlfsChapters[I].Chapter = Chapter) then
      Exit(RahlfsChapters[I].VerseCount);
end;

function RahlfsChapterLabel(BookID, Chapter: Integer): string;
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

function RahlfsVerseLabel(BookID, Chapter, VerseIndex: Integer): string;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Lo := 0;
  Hi := RAHLFS_SPECIAL_LABEL_COUNT - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareTriple(
      RahlfsSpecialLabels[Mid].BookID,
      RahlfsSpecialLabels[Mid].Chapter,
      RahlfsSpecialLabels[Mid].VerseIndex,
      BookID, Chapter, VerseIndex);
    if Cmp = 0 then
      Exit(RahlfsSpecialLabels[Mid].LabelText)
    else if Cmp < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := IntToStr(VerseIndex);
end;

function TryParseRahlfsVerseLabel(BookID, Chapter: Integer;
  const LabelText: string; out VerseIndex: Integer): Boolean;
var
  Clean: string;
  I, MaxVerses: Integer;
begin
  Result := False;
  VerseIndex := 0;
  Clean := LowerCase(Trim(LabelText));
  if Clean = '' then
    Exit;

  MaxVerses := RahlfsVerseCount(BookID, Chapter);
  if MaxVerses <= 0 then
    Exit;

  for I := 0 to RAHLFS_SPECIAL_LABEL_COUNT - 1 do
    if (RahlfsSpecialLabels[I].BookID = BookID) and
       (RahlfsSpecialLabels[I].Chapter = Chapter) and
       SameText(RahlfsSpecialLabels[I].LabelText, Clean) then
    begin
      VerseIndex := RahlfsSpecialLabels[I].VerseIndex;
      Exit(True);
    end;

  if TryStrToInt(Clean, VerseIndex) and (VerseIndex >= 1) and
     (VerseIndex <= MaxVerses) then
    Result := RahlfsVerseLabel(BookID, Chapter, VerseIndex) = IntToStr(VerseIndex);
end;

function FindKjvOverride(BookID, Chapter, VerseIndex: Integer): Integer;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Result := -1;
  Lo := 0;
  Hi := RAHLFS_KJV_OVERRIDE_COUNT - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareTriple(
      RahlfsKjvOverrides[Mid].BookID,
      RahlfsKjvOverrides[Mid].Chapter,
      RahlfsKjvOverrides[Mid].VerseIndex,
      BookID, Chapter, VerseIndex);
    if Cmp = 0 then
      Exit(Mid)
    else if Cmp < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
end;

function RahlfsKJVReferenceIsPart(BookID, Chapter, VerseIndex: Integer): Boolean;
var
  Index: Integer;
begin
  Index := FindKjvOverride(BookID, Chapter, VerseIndex);
  Result := (Index >= 0) and (RahlfsKjvOverrides[Index].KjvPart <> 0);
end;

{ The KJV verse of a Rahlfs verse. The Deuterocanon and the Greek additions
  (Rest of Esther, Prayer of Azariah, Psalm 151 ...) get the KJV Apocrypha
  reference. }
function RahlfsToKJVReference(BookID, Chapter, VerseIndex: Integer): string;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  if (BookID >= 40) and (BookID <= 66) then
    Exit(Format('%d,%d,%d', [BookID, Chapter, VerseIndex]));
  if (BookID <= 0) or not ((BookID <= 39) or IsRahlfsOTBook(BookID)) then
    Exit('');

  Lo := 0;
  Hi := RAHLFS_KJV_OVERRIDE_COUNT - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareTriple(
      RahlfsKjvOverrides[Mid].BookID,
      RahlfsKjvOverrides[Mid].Chapter,
      RahlfsKjvOverrides[Mid].VerseIndex,
      BookID, Chapter, VerseIndex);
    if Cmp = 0 then
    begin
      if RahlfsKjvOverrides[Mid].KjvBook <= 0 then
        Exit('')
      else
        Exit(Format('%d,%d,%d', [
          RahlfsKjvOverrides[Mid].KjvBook,
          RahlfsKjvOverrides[Mid].KjvChapter,
          RahlfsKjvOverrides[Mid].KjvVerse]));
    end
    else if Cmp < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := Format('%d,%d,%d', [BookID, Chapter, VerseIndex]);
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
