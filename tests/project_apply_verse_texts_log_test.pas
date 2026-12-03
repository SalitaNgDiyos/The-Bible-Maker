{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }
unit project_apply_verse_texts_log_test;

{ A book replace (TProject.ApplyVerseTexts) must leave the project change
  tracker a verse-by-verse Before/After block, so the tracker can show a diff
  instead of only a general comment. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, Forms, ExtCtrls, StdCtrls,
  Project, BibleScope, project_database_bootstrap, project_change_log;

type
  TProjectApplyVerseTextsLogTests = class(TTestCase)
  private
    FDestinationPanel: TScrollBox;
    FHost: TForm;
    FProject: TProject;
    FSourcePanel: TScrollBox;
    FStatusCombo: TComboBox;
    FTempDir: string;
    FDatabaseFile: string;
    procedure OpenFixtureProject;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OnlyChangedVersesAreListedWithBeforeAndAfter;
    procedure IdenticalReplaceLeavesNoDetails;
    procedure WithLastApplyChangesAppendsTheBlockAfterTheBaseText;
    procedure StoredDetailsRoundTripThroughTheChangeLog;
    procedure LongDetailsAreNotTruncatedWhenReadBack;
    procedure ActiveVerseRetainsReplacedTextAfterSave;
  end;

implementation

procedure TProjectApplyVerseTextsLogTests.SetUp;
begin
  inherited SetUp;
  Forms.Application.Initialize;
  FProject := nil;
  FTempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('ibiblia_apply_log_%x_%x', [PtrUInt(Self), GetTickCount64]);
  ForceDirectories(FTempDir);
  FDatabaseFile := FTempDir + PathDelim + 'apply-log.bib';

  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(0, 0, 900, 500);
  FSourcePanel := TScrollBox.Create(FHost);
  FSourcePanel.Parent := FHost;
  FSourcePanel.SetBounds(0, 0, 900, 240);
  FDestinationPanel := TScrollBox.Create(FHost);
  FDestinationPanel.Parent := FHost;
  FDestinationPanel.SetBounds(0, 250, 900, 240);
  FStatusCombo := TComboBox.Create(FHost);
  FStatusCombo.Parent := FHost;
  FHost.Show;
  Application.ProcessMessages;
end;

procedure TProjectApplyVerseTextsLogTests.TearDown;
begin
  if Assigned(FProject) then
  begin
    FProject.CloseProject(False);
    FreeAndNil(FProject);
  end;
  FHost.Free;
  DeleteFile(FDatabaseFile);
  DeleteFile(FDatabaseFile + '-journal');
  RemoveDir(FTempDir);
  inherited TearDown;
end;

procedure TProjectApplyVerseTextsLogTests.OpenFixtureProject;
begin
  TProjectDatabaseBootstrap.CreateProjectDatabaseFixture(FDatabaseFile, etNT, 3);
  FProject := TProject.Create([FSourcePanel, FDestinationPanel], nil,
    FStatusCombo, nil);
  FProject.Escopo := etNT;
  FProject.OpenProject(FDatabaseFile);
  Application.ProcessMessages;
end;

procedure TProjectApplyVerseTextsLogTests.OnlyChangedVersesAreListedWithBeforeAndAfter;
var
  Refs, Texts: TStringList;
  Err, Details: string;
  Applied: Integer;
begin
  OpenFixtureProject;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  try
    { first put known texts in, then replace two of three }
    Refs.CommaText := '"40,1,1","40,1,2","40,1,3"';
    Texts.Add('Old one');
    Texts.Add('Old two');
    Texts.Add('Old three');
    AssertEquals(3, FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False,
      nil, Err));
    AssertEquals('', Err);

    Texts.Clear;
    Texts.Add('Old one');
    Texts.Add('New two');
    Texts.Add('New three');
    Applied := FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    AssertEquals('all three verses were applied', 3, Applied);
    AssertEquals('', Err);

    Details := FProject.LastApplyChangeDetails(tbDestino);
    AssertTrue('summary line: ' + Details,
      Pos('Verses changed (2 of 3 applied, 1 already identical):', Details) > 0);
    AssertTrue('changed verse 2 listed: ' + Details,
      Pos(FormatReadableVerseRef('40,1,2') + ' (Destination text):', Details) > 0);
    AssertTrue('before text of verse 2', Pos('Before: Old two', Details) > 0);
    AssertTrue('after text of verse 2', Pos('After:  New two', Details) > 0);
    AssertTrue('before text of verse 3', Pos('Before: Old three', Details) > 0);
    AssertTrue('after text of verse 3', Pos('After:  New three', Details) > 0);
    AssertEquals('identical verse 1 is not listed', 0,
      Pos(FormatReadableVerseRef('40,1,1') + ' (', Details));
  finally
    Texts.Free;
    Refs.Free;
  end;
end;

procedure TProjectApplyVerseTextsLogTests.IdenticalReplaceLeavesNoDetails;
var
  Refs, Texts: TStringList;
  Err: string;
begin
  OpenFixtureProject;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  try
    Refs.CommaText := '"40,1,1"';
    Texts.Add('Same');
    FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    AssertEquals('', FProject.LastApplyChangeDetails(tbDestino));
  finally
    Texts.Free;
    Refs.Free;
  end;
end;

procedure TProjectApplyVerseTextsLogTests.WithLastApplyChangesAppendsTheBlockAfterTheBaseText;
var
  Refs, Texts: TStringList;
  Err, Full: string;
begin
  OpenFixtureProject;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  try
    Refs.CommaText := '"40,1,1"';
    Texts.Add('Changed text');
    FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    Full := FProject.WithLastApplyChanges('Source file: x.usfm', tbDestino);
    AssertEquals('base text comes first', 1, Pos('Source file: x.usfm', Full));
    AssertTrue('block follows', Pos('Verses changed (1 of 1 applied', Full) > 0);

    Texts[0] := 'Changed text';
    FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    AssertEquals('nothing changed: base text only', 'Source file: x.usfm',
      FProject.WithLastApplyChanges('Source file: x.usfm', tbDestino));
  finally
    Texts.Free;
    Refs.Free;
  end;
end;

procedure TProjectApplyVerseTextsLogTests.StoredDetailsRoundTripThroughTheChangeLog;
var
  Refs, Texts: TStringList;
  Err: string;
  Entries: TProjectChangeLogArray;
begin
  OpenFixtureProject;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  try
    Refs.CommaText := '"40,1,1"';
    Texts.Add('Round trip');
    FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err);
    { the application logs after saving, so the file is not locked }
    FProject.SaveProject;
    AssertTrue('log write: ' + Err, RecordProjectChange(FDatabaseFile, 'Replace',
      'Replaced in Destination text: Matthew (1 verse(s))',
      FProject.WithLastApplyChanges('Source file: x.usfm', tbDestino), Err));
    Entries := LoadProjectChangeLog(FDatabaseFile);
    AssertTrue('an entry was stored', Length(Entries) >= 1);
    AssertTrue('details hold the Before/After block',
      Pos('After:  Round trip', Entries[0].Details) > 0);
  finally
    Texts.Free;
    Refs.Free;
  end;
end;

procedure TProjectApplyVerseTextsLogTests.LongDetailsAreNotTruncatedWhenReadBack;
var
  Long, Err: string;
  I: Integer;
  Entries: TProjectChangeLogArray;
begin
  OpenFixtureProject;
  FProject.SaveProject;
  Long := 'Verses changed (400 of 400 applied, 0 already identical):';
  for I := 1 to 400 do
    Long := Long + LineEnding + Format('  - Genesis 1:%d (Destination text):', [I]) +
      LineEnding + '      Before: old text of the verse ' + IntToStr(I) +
      LineEnding + '      After:  new text of the verse ' + IntToStr(I);
  AssertTrue(RecordProjectChange(FDatabaseFile, 'Replace', 'Replaced', Long, Err));
  Entries := LoadProjectChangeLog(FDatabaseFile);
  AssertEquals('every character comes back', Length(Long), Length(Entries[0].Details));
end;

procedure TProjectApplyVerseTextsLogTests.ActiveVerseRetainsReplacedTextAfterSave;
var
  Refs, Texts: TStringList;
  Err: string;
begin
  OpenFixtureProject;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  try
    Refs.CommaText := '"40,1,1"';
    Texts.Add('Old active verse text');
    AssertEquals(1, FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err));
    AssertEquals('', Err);
    FProject.SaveProject;
    FProject.RefreshUI;
    AssertEquals('Old active verse text', FProject.GetPlainVerseText(tbDestino));

    Texts[0] := 'Updated active verse text with Eval';
    AssertEquals(1, FProject.ApplyVerseTexts(Refs, Texts, tbDestino, False, nil, Err));
    AssertEquals('', Err);
    FProject.SaveProject;
    AssertEquals('Updated active verse text with Eval',
      FProject.GetPlainVerseText(tbDestino));
    FProject.RefreshUI;
    AssertEquals('Updated active verse text with Eval',
      FProject.GetPlainVerseText(tbDestino));
  finally
    Texts.Free;
    Refs.Free;
  end;
end;

initialization
  RegisterTest(TProjectApplyVerseTextsLogTests);

end.
