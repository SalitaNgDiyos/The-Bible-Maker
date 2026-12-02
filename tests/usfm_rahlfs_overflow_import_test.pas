{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }
unit usfm_rahlfs_overflow_import_test;

{ Book import into an lxx_rahlfs project: USFM \v N is the row position, so a
  verse beyond the KJV length of its chapter (Rahlfs Gen 32:33, Exo 7:26-29)
  must stay its own verse instead of being joined onto the KJV last verse. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, bible_import_source, esword_usfm;

type
  TUSFMRahlfsOverflowImportTests = class(TTestCase)
  private
    FFile: string;
    function Load(Keep: Boolean; Source: TBibleImportSource): Boolean;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OverflowVersesStaySeparateForProfileProjects;
    procedure KJVProjectsStillJoinOverflowVerses;
  end;

implementation

procedure TUSFMRahlfsOverflowImportTests.SetUp;
var
  L: TStringList;
begin
  inherited SetUp;
  FFile := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('rahlfs_overflow_%x.usfm', [GetTickCount64]);
  L := TStringList.Create;
  try
    L.Add('\id GEN');
    L.Add('\c 32');
    L.Add('\p');
    L.Add('\v 32 Sumikat ang araw.');
    L.Add('\v 33 Dahil dito ang litid.');
    L.Add('\c 33');
    L.Add('\p');
    L.Add('\v 1 Tumingala si Jacob.');
    L.Add('\id EXO');
    L.Add('\c 7');
    L.Add('\p');
    L.Add('\v 25 Pitong araw.');
    L.Add('\v 26 Pumunta ka kay Paraon.');
    L.Add('\v 27 Kung ayaw mo.');
    L.Add('\v 28 At ang ilog.');
    L.Add('\v 29 At sa iyo.');
    L.SaveToFile(FFile);
  finally
    L.Free;
  end;
end;

procedure TUSFMRahlfsOverflowImportTests.TearDown;
begin
  DeleteFile(FFile);
  inherited TearDown;
end;

function TUSFMRahlfsOverflowImportTests.Load(Keep: Boolean;
  Source: TBibleImportSource): Boolean;
var
  Err, Old: string;
  OldKeep: Boolean;
begin
  OldKeep := USFMKeepOverflowVerses;
  USFMKeepOverflowVerses := Keep;
  try
    Result := Source.LoadFromFile(FFile, Err);
  finally
    USFMKeepOverflowVerses := OldKeep;
  end;
  AssertTrue('loaded: ' + Err, Result);
end;

procedure TUSFMRahlfsOverflowImportTests.OverflowVersesStaySeparateForProfileProjects;
var
  S: TBibleImportSource;
  T: string;
begin
  S := TBibleImportSource.Create;
  try
    Load(True, S);
    AssertTrue('Gen 32:32 present', S.TryGetText('1,32,32', T));
    AssertEquals('Gen 32:32 alone', 0, Pos('litid', T));
    AssertTrue('Gen 32:33 is its own verse', S.TryGetText('1,32,33', T));
    AssertTrue('Gen 32:33 text', Pos('litid', T) > 0);
    AssertTrue('Exo 7:25', S.TryGetText('2,7,25', T));
    AssertEquals('Exo 7:25 alone', 0, Pos('Paraon', T));
    AssertTrue('Exo 7:26', S.TryGetText('2,7,26', T));
    AssertTrue('Exo 7:26 text', Pos('Paraon', T) > 0);
    AssertTrue('Exo 7:29', S.TryGetText('2,7,29', T));
    AssertTrue('Gen 33:1 still there', S.TryGetText('1,33,1', T));
  finally
    S.Free;
  end;
end;

procedure TUSFMRahlfsOverflowImportTests.KJVProjectsStillJoinOverflowVerses;
var
  S: TBibleImportSource;
  T: string;
begin
  S := TBibleImportSource.Create;
  try
    Load(False, S);
    AssertTrue('Gen 32:32 present', S.TryGetText('1,32,32', T));
    AssertTrue('KJV-shaped import keeps the old join', Pos('litid', T) > 0);
    AssertFalse('no separate Gen 32:33', S.TryGetText('1,32,33', T));
  finally
    S.Free;
  end;
end;

initialization
  RegisterTest(TUSFMRahlfsOverflowImportTests);

end.
