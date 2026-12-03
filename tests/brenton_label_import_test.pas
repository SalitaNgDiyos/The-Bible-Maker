{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }
unit brenton_label_import_test;

{ LXX (Brenton): USFM verse numbers are Brenton's printed labels. A lettered
  verse (3 Kingdoms 2:35a) and a number after verses the Greek lacks
  (1 Kingdoms 18:12, after 18:8; the Greek has no 18:1-5 or 18:9-11) must
  land on their own rows. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BibleScope, lxx_rahlfs_versification,
  bible_import_source, esword_usfm;

type
  TBrentonLabelImportTests = class(TTestCase)
  published
    procedure LabelsResolveToTheirRows;
    procedure LetteredAndSkippedVersesImportOnTheirRows;
    procedure LastVersesOfGenesis31And35ImportOnTheirRows;
  end;

implementation

function ResolveBrenton(BookID, Chapter: Integer; const LabelText: string;
  var VerseIndex: Integer): Boolean;
var
  Index: Integer;
begin
  Result := TryParseProfileVerseLabel(bvLXXBrenton, BookID, Chapter, LabelText, Index);
  if Result then
    VerseIndex := Index;
end;

procedure TBrentonLabelImportTests.LabelsResolveToTheirRows;
var
  Index: Integer;
begin
  AssertTrue(TryParseProfileVerseLabel(bvLXXBrenton, 9, 18, '12', Index));
  AssertEquals('1 Kgdm 18:12 is the 4th verse of the chapter (6, 7, 8, 12)', 4, Index);
  AssertTrue(TryParseProfileVerseLabel(bvLXXBrenton, 11, 2, '35a', Index));
  AssertEquals('3 Kgdm 2:35a', 36, Index);
  AssertEquals('35a', ProfileVerseLabel(bvLXXBrenton, 11, 2, 36));
end;

procedure TBrentonLabelImportTests.LetteredAndSkippedVersesImportOnTheirRows;
var
  L: TStringList;
  FileName, Err, T: string;
  S: TBibleImportSource;
  OldKeep: Boolean;
  OldResolver: TUSFMVerseLabelResolver;
begin
  FileName := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('brenton_labels_%x.usfm', [GetTickCount64]);
  L := TStringList.Create;
  S := TBibleImportSource.Create;
  OldKeep := USFMKeepOverflowVerses;
  OldResolver := USFMVerseLabelResolver;
  try
    L.Add('\id 1SA');
    L.Add('\c 18');
    L.Add('\p');
    L.Add('\v 8 Ikawalo.');
    L.Add('\v 12 Natakot si Saul.');
    L.Add('\id 1KI');
    L.Add('\c 2');
    L.Add('\p');
    L.Add('\v 35 Ikatatlumpu''t lima.');
    L.Add('\v 35a Lettered.');
    L.SaveToFile(FileName);
    USFMKeepOverflowVerses := True;
    USFMVerseLabelResolver := @ResolveBrenton;
    AssertTrue(Err, S.LoadFromFile(FileName, Err));
    AssertTrue('18:12 on row 4', S.TryGetText('9,18,4', T));
    AssertTrue(Pos('Saul', T) > 0);
    AssertTrue('18:8 on row 3', S.TryGetText('9,18,3', T));
    AssertEquals('row 3 holds only 18:8', 0, Pos('Saul', T));
    AssertTrue('2:35a on row 36', S.TryGetText('11,2,36', T));
    AssertTrue(Pos('Lettered', T) > 0);
    AssertTrue('2:35 on row 35', S.TryGetText('11,2,35', T));
    AssertEquals(0, Pos('Lettered', T));
  finally
    USFMKeepOverflowVerses := OldKeep;
    USFMVerseLabelResolver := OldResolver;
    S.Free;
    L.Free;
    DeleteFile(FileName);
  end;
end;

procedure TBrentonLabelImportTests.LastVersesOfGenesis31And35ImportOnTheirRows;
var
  L: TStringList;
  FileName, Err, T: string;
  S: TBibleImportSource;
  OldKeep: Boolean;
  OldResolver: TUSFMVerseLabelResolver;
  V: Integer;
begin
  FileName := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('brenton_gen_%x.usfm', [GetTickCount64]);
  L := TStringList.Create;
  S := TBibleImportSource.Create;
  OldKeep := USFMKeepOverflowVerses;
  OldResolver := USFMVerseLabelResolver;
  try
    L.Add('\id GEN');
    L.Add('\c 31');
    L.Add('\p');
    for V := 1 to 50 do
      L.Add(Format('\v %d Talata %d.', [V, V]));
    L.Add('\v 50a Talata 50a.');
    L.Add('\v 52 Talata 52.');
    L.Add('\v 53 Talata 53.');
    L.Add('\v 54 Huling talata 31.');
    L.Add('\c 35');
    L.Add('\p');
    for V := 1 to 20 do
      L.Add(Format('\v %d Talata %d.', [V, V]));
    for V := 22 to 28 do
      L.Add(Format('\v %d Talata %d.', [V, V]));
    L.Add('\v 29 Huling talata 35.');
    L.SaveToFile(FileName);
    USFMKeepOverflowVerses := True;
    USFMVerseLabelResolver := @ResolveBrenton;
    AssertTrue(Err, S.LoadFromFile(FileName, Err));
    AssertTrue('Gen 31:54 on row 54', S.TryGetText('1,31,54', T));
    AssertTrue(T, Pos('Huling talata 31', T) > 0);
    AssertTrue('Gen 35:29 on row 28', S.TryGetText('1,35,28', T));
    AssertTrue(T, Pos('Huling talata 35', T) > 0);
  finally
    USFMKeepOverflowVerses := OldKeep;
    USFMVerseLabelResolver := OldResolver;
    S.Free;
    L.Free;
    DeleteFile(FileName);
  end;
end;

initialization
  RegisterTest(TBrentonLabelImportTests);

end.
