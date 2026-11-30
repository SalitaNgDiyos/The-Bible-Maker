unit usfm_usfx_paragraph_export_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, FileUtil, esword_usfm;

type
  TUSFMUSFXParagraphExportTest = class(TTestCase)
  published
    procedure TestUSFMExportsParagraphIndentHeadingAndTrailingCarry;
    procedure TestUSFXExportsParagraphIndentPoetryAndHeadingLevels;
  end;

implementation

function ReadWholeFile(const Path: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.LoadFromFile(Path);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestUSFMExportsParagraphIndentHeadingAndTrailingCarry;
var
  Verses, Refs: TStringList;
  TempDir, OutFile, Txt: string;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-usfm-para-test-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  Verses := TStringList.Create;
  Refs := TStringList.Create;
  try
    Refs.Add('1,1,1');
    Verses.Add('<TS1>Creation<Ts><CM>In the beginning.<CM><PI1>');
    Refs.Add('1,1,2');
    Verses.Add('Indented from trailing carry.<CL><PI2>Second poetry line.');
    Refs.Add('1,1,3');
    Verses.Add('<CI>No-gap continuation line.<PI1>Mid-verse indented line.');
    Refs.Add('1,1,4');
    Verses.Add('<TS2>Subheading<Ts><CM><PF1>First-line indented paragraph.');

    OutFile := IncludeTrailingPathDelimiter(TempDir) + 'test.usfm';
    TESwordModule.ExportUSFMBible(Verses, Refs, OutFile, 'title=Test', True, False);
    Txt := ReadWholeFile(OutFile);

    AssertTrue('Expected \s1 Creation', Pos('\s1 Creation', Txt) > 0);
    AssertTrue('Expected \p before v1', Pos('\p', Txt) > 0);
    AssertTrue('Expected \pi1 carried into v2', Pos('\pi1', Txt) > 0);
    AssertTrue('Expected \q2 for mid-verse <CL><PI2>', Pos('\q2 Second poetry line.', Txt) > 0);
    AssertTrue('Expected \m for <CI>', Pos('\m', Txt) > 0);
    AssertTrue('Expected \q1 for mid-verse <PI1>', Pos('\q1 Mid-verse indented line.', Txt) > 0);
    AssertTrue('Expected \s2 Subheading', Pos('\s2 Subheading', Txt) > 0);
  finally
    Refs.Free;
    Verses.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestUSFXExportsParagraphIndentPoetryAndHeadingLevels;
var
  Verses, Refs: TStringList;
  TempDir, OutFile, Txt: string;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-usfx-para-test-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  Verses := TStringList.Create;
  Refs := TStringList.Create;
  try
    Refs.Add('1,1,1');
    Verses.Add('<TS1>Creation<Ts><CM>In the beginning.<CM><PI1>');
    Refs.Add('1,1,2');
    Verses.Add('Indented from trailing carry.<CL><PI2>Second poetry line.');
    Refs.Add('1,1,3');
    Verses.Add('<CI>No-gap continuation line.<PI1>Mid-verse indented line.');
    Refs.Add('1,1,4');
    Verses.Add('<TS2>Subheading<Ts><CM><PF1>First-line indented paragraph.');

    OutFile := IncludeTrailingPathDelimiter(TempDir) + 'test.usfx';
    TESwordModule.ExportUSFXBible(Verses, Refs, OutFile, 'title=Test', True, False);
    Txt := ReadWholeFile(OutFile);

    AssertTrue('Expected <s level="1">Creation</s>', Pos('<s level="1">Creation</s>', Txt) > 0);
    AssertTrue('Expected <p sfm="p">', Pos('<p sfm="p">', Txt) > 0);
    AssertTrue('Expected <p sfm="pi1">', Pos('<p sfm="pi1">', Txt) > 0);
    AssertTrue('Expected <q level="2" sfm="q2">', Pos('<q level="2" sfm="q2">', Txt) > 0);
    AssertTrue('Expected <p sfm="m">', Pos('<p sfm="m">', Txt) > 0);
    AssertTrue('Expected <q level="1" sfm="q1">', Pos('<q level="1" sfm="q1">', Txt) > 0);
    AssertTrue('Expected <s level="2">Subheading</s>', Pos('<s level="2">Subheading</s>', Txt) > 0);
    AssertTrue('Expected closing </p>', Pos('</p>', Txt) > 0);
    AssertTrue('Expected closing </q>', Pos('</q>', Txt) > 0);
    AssertTrue('Expected closing </usfx>', Pos('</usfx>', Txt) > 0);
  finally
    Refs.Free;
    Verses.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

initialization
  RegisterTest(TUSFMUSFXParagraphExportTest);

end.
