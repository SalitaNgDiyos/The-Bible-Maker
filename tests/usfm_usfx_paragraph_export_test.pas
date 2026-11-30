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
    procedure TestContinuationPIVersesStayInlineInUSFMAndUSFX;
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
    Verses.Add('<TS1>Creation<Ts><CM>In the beginning.<CM><PI1><PF>');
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
    Verses.Add('<TS1>Creation<Ts><CM>In the beginning.<CM><PI1><PF>');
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

function CountOccurrences(const SubStr, Text: string): Integer;
var
  P: Integer;
begin
  Result := 0;
  P := Pos(SubStr, Text);
  while P > 0 do
  begin
    Inc(Result);
    P := Pos(SubStr, Copy(Text, P + Length(SubStr), MaxInt));
    if P > 0 then
      { restart using PosEx via loop below }
      Break;
  end;
  { exact PosEx loop }
  Result := 0;
  P := 1;
  while P <= Length(Text) do
  begin
    P := Pos(SubStr, Copy(Text, P, MaxInt)) + P - 1;
    if (P < 1) or (Copy(Text, P, Length(SubStr)) <> SubStr) then
      Break;
    Inc(Result);
    Inc(P, Length(SubStr));
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestContinuationPIVersesStayInlineInUSFMAndUSFX;
var
  Verses, Refs: TStringList;
  TempDir, UsfmFile, UsfxFile, UsfmTxt, UsfxTxt: string;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-pi-cont-test-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  Verses := TStringList.Create;
  Refs := TStringList.Create;
  try
    { Simulates Genesis 9:1-4 and 9:8-12:
      - v1 normal, v2 enters <PI1>, v3 repeats <PI1> without <CM> (stays inline),
      - v4 explicitly resets with <PI0> (reopens \p),
      - v8 ends with <CM>, v9 starts <PI1><PF>, v10 and v11 have NO <PI1> and NO <CM>
        (must stay inside v9's \pi1 until v11's trailing <CM> closes it before v12). }
    Refs.Add('1,9,1');
    Verses.Add('<CM>And God blessed Noah.');
    Refs.Add('1,9,2');
    Verses.Add('<PI1>And the fear of you shall be upon every beast.');
    Refs.Add('1,9,3');
    Verses.Add('<PI1>Every moving thing that lives shall be food for you.');
    Refs.Add('1,9,4');
    Verses.Add('<PI0>But flesh with its life you shall not eat.<CM>');
    Refs.Add('1,9,9');
    Verses.Add('<PI1><PF>"Behold, I establish My covenant with you,');
    Refs.Add('1,9,10');
    Verses.Add('and with every living creature with you.');
    Refs.Add('1,9,11');
    Verses.Add('And I will establish My covenant with you."<CM>');
    Refs.Add('1,9,12');
    Verses.Add('And God said to Noah,');

    UsfmFile := IncludeTrailingPathDelimiter(TempDir) + 'gen9.usfm';
    TESwordModule.ExportUSFMBible(Verses, Refs, UsfmFile, 'title=Test', True, False);
    UsfmTxt := ReadWholeFile(UsfmFile);

    AssertEquals('USFM should emit \mi once for v2-v3 (<PI1> without <PF>)', 1,
      CountOccurrences('\mi', UsfmTxt));
    AssertEquals('USFM should emit \pi1 once for v9-v11 (<PI1><PF> quote with first-line indent)', 1,
      CountOccurrences('\pi1', UsfmTxt));
    AssertEquals('USFM must not emit \p before untagged continuation v10', 0,
      Pos('\p' + #10 + '\v 10', StringReplace(UsfmTxt, #13#10, #10, [rfReplaceAll])));
    AssertTrue('USFM should emit \p before v12 after v11 trailing <CM>',
      Pos('\p' + #10 + '\v 12', StringReplace(UsfmTxt, #13#10, #10, [rfReplaceAll])) > 0);

    UsfxFile := IncludeTrailingPathDelimiter(TempDir) + 'gen9.usfx';
    TESwordModule.ExportUSFXBible(Verses, Refs, UsfxFile, 'title=Test', True, False);
    UsfxTxt := ReadWholeFile(UsfxFile);

    AssertEquals('USFX should emit <p sfm="mi"> once for v2-v3 (<PI1> without <PF>)', 1,
      CountOccurrences('<p sfm="mi">', UsfxTxt));
    AssertEquals('USFX should emit <p sfm="pi1"> once for v9-v11 (<PI1><PF> quote with first-line indent)', 1,
      CountOccurrences('<p sfm="pi1">', UsfxTxt));
    AssertEquals('USFX should open <p sfm="p"> three times (v1, v4 <PI0>, and v12 after v11 <CM>)', 3,
      CountOccurrences('<p sfm="p">', UsfxTxt));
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
