unit usfm_usfx_paragraph_export_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, fpcunit, testregistry, FileUtil, esword_usfm;

type
  TUSFMUSFXParagraphExportTest = class(TTestCase)
  published
    procedure TestUSFMExportsParagraphIndentHeadingAndTrailingCarry;
    procedure TestUSFXExportsParagraphIndentPoetryAndHeadingLevels;
    procedure TestContinuationPIVersesStayInlineInUSFMAndUSFX;
    procedure TestUSFMImportPreservesPFAndRoundTripsQuotesAndMidVerseM;
    procedure TestUSFXRoundTripPreservesHeadingsParagraphsIndentsAndPF;
    procedure TestUSFMChapterOpeningParagraphKeepsPF;
    procedure TestBrentonIntoNonBrentonImportGuardDetectsLettersRemAndOverflow;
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

procedure TUSFMUSFXParagraphExportTest.TestUSFMImportPreservesPFAndRoundTripsQuotesAndMidVerseM;
var
  UsfmIn, Modulo, OutVerses, OutRefs: TStringList;
  Extra: TESwordExtraVerseArray;
  TempDir, InFile, OutFile, ApocInfo, ErrMsg, ReExported: string;
  HasOT, HasNT: Boolean;
  V1, V2, V3, V4: string;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-usfm-pf-rt-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  UsfmIn := TStringList.Create;
  Modulo := TStringList.Create;
  OutVerses := TStringList.Create;
  OutRefs := TStringList.Create;
  try
    UsfmIn.Add('\id GEN Genesis');
    UsfmIn.Add('\usfm 3.0');
    UsfmIn.Add('\c 1');
    UsfmIn.Add('\p');
    UsfmIn.Add('\v 1 And Noah said,');
    UsfmIn.Add('\p "Blessed be the Lord."');
    UsfmIn.Add('\m And he rested.');
    UsfmIn.Add('\pi1');
    UsfmIn.Add('\v 2 "Be fruitful and multiply."');
    UsfmIn.Add('\m So God spoke to Noah.');
    UsfmIn.Add('\mi');
    UsfmIn.Add('\v 3 Flush-left indented note.');
    UsfmIn.Add('\p');
    UsfmIn.Add('\v 4 Next normal paragraph.');

    InFile := IncludeTrailingPathDelimiter(TempDir) + '01-GEN.usfm';
    UsfmIn.SaveToFile(InFile);

    USFMSingleFileOnly := True;
    try
      AssertTrue('LoadUSFMBibleWithApocrypha failed: ' + ErrMsg,
        TESwordModule.LoadUSFMBibleWithApocrypha(InFile, Modulo, Extra, ApocInfo, HasOT, HasNT, ErrMsg));
    finally
      USFMSingleFileOnly := False;
    end;

    V1 := Modulo[0];
    V2 := Modulo[1];
    V3 := Modulo[2];
    V4 := Modulo[3];

    AssertTrue('v1 (the \p that opens the chapter) should start with <PF>: ' + V1, Pos('<PF>And Noah said,', V1) = 1);
    AssertTrue('v1 mid-verse \p should emit <CM><PF>": ' + V1, Pos('<CM><PF>"Blessed be the Lord."', V1) > 0);
    AssertTrue('v1 mid-verse \m after \p should emit <CM><PF0>: ' + V1, Pos('<CM><PF0>And he rested.', V1) > 0);
    AssertTrue('v1 should end with <CM> before \pi1: ' + V1, AnsiEndsStr('<CM>', V1));
    AssertTrue('v2 should start with <PI1><PF>" (strictly PI then PF): ' + V2,
      Pos('<PI1><PF>"Be fruitful and multiply."', V2) = 1);
    AssertTrue('v2 mid-verse \m after \pi1 should emit <CM><PI0><PF>: ' + V2,
      Pos('<CM><PI0><PF>So God spoke to Noah.', V2) > 0);
    AssertTrue('v3 from \mi should start with <PI1> without <PF>: ' + V3,
      (Pos('<PI1>', V3) = 1) and (Pos('<PF>', V3) = 0));
    AssertTrue('v4 from \p should start with <PF>: ' + V4, Pos('<PF>', V4) = 1);

    AssertEquals('No <PF><PF>', 0, Pos('<PF><PF>', V1 + V2 + V3 + V4));
    AssertEquals('No <PF><PI1>', 0, Pos('<PF><PI1>', V1 + V2 + V3 + V4));

    OutRefs.Add('1,1,1'); OutVerses.Add(V1);
    OutRefs.Add('1,1,2'); OutVerses.Add(V2);
    OutRefs.Add('1,1,3'); OutVerses.Add(V3);
    OutRefs.Add('1,1,4'); OutVerses.Add(V4);

    OutFile := IncludeTrailingPathDelimiter(TempDir) + 'roundtrip.usfm';
    TESwordModule.ExportUSFMBible(OutVerses, OutRefs, OutFile, 'title=Test', True, False);
    ReExported := ReadWholeFile(OutFile);

    AssertTrue('Round-trip should emit \p for human quote', Pos('\p "Blessed be the Lord."', ReExported) > 0);
    AssertTrue('Round-trip should emit \m for <CM><PF0>', Pos('\m And he rested.', ReExported) > 0);
    AssertTrue('Round-trip should emit \pi1 for divine quote', Pos('\pi1', ReExported) > 0);
    AssertTrue('Round-trip should emit \m for <CM><PI0><PF>', Pos('\m So God spoke to Noah.', ReExported) > 0);
    AssertTrue('Round-trip should emit \mi for <CM><PI1> without <PF>', Pos('\mi', ReExported) > 0);
  finally
    OutRefs.Free;
    OutVerses.Free;
    Modulo.Free;
    UsfmIn.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestUSFXRoundTripPreservesHeadingsParagraphsIndentsAndPF;
var
  OutVerses, OutRefs, Modulo, ReVerses, ReRefs: TStringList;
  Extra: TESwordExtraVerseArray;
  TempDir, Usfx1, Usfx2, ApocInfo, ErrMsg, Xml2: string;
  HasOT, HasNT: Boolean;
  V1, V2, V3: string;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-usfx-rt-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  OutVerses := TStringList.Create;
  OutRefs := TStringList.Create;
  Modulo := TStringList.Create;
  ReVerses := TStringList.Create;
  ReRefs := TStringList.Create;
  try
    OutRefs.Add('1,1,1');
    OutVerses.Add('<TS1>Heading One<Ts><CM>Narrative.<CM><PF>"Human quote."<CM><PF0>Back to narrative.<CM>');
    OutRefs.Add('1,1,2');
    OutVerses.Add('<PI1><PF>"Divine speech."<CM><PI0><PF>After divine speech.<CM>');
    OutRefs.Add('1,1,3');
    OutVerses.Add('<TS2>Sub Heading<Ts><CM><PI1>Flush-left indented block.<CL><PI2>Poetry line.');

    Usfx1 := IncludeTrailingPathDelimiter(TempDir) + 'first.usfx';
    TESwordModule.ExportUSFXBible(OutVerses, OutRefs, Usfx1, 'title=Test', True, False);

    AssertTrue('LoadUSFXBibleWithApocrypha failed: ' + ErrMsg,
      TESwordModule.LoadUSFXBibleWithApocrypha(Usfx1, Modulo, Extra, ApocInfo, HasOT, HasNT, ErrMsg));

    V1 := Modulo[0];
    V2 := Modulo[1];
    V3 := Modulo[2];

    AssertTrue('USFX import keeps <TS1>: ' + V1, Pos('<TS1>Heading One<Ts>', V1) > 0);
    AssertTrue('USFX import keeps <CM><PF>": ' + V1, Pos('<CM><PF>"Human quote."', V1) > 0);
    AssertTrue('USFX import keeps <CM><PF0>: ' + V1, Pos('<CM><PF0>Back to narrative.', V1) > 0);
    AssertTrue('USFX import keeps <PI1><PF>": ' + V2, Pos('<PI1><PF>"Divine speech."', V2) > 0);
    AssertTrue('USFX import keeps <CM><PI0><PF>: ' + V2, Pos('<CM><PI0><PF>After divine speech.', V2) > 0);
    AssertTrue('USFX import keeps <TS2>: ' + V3, Pos('<TS2>Sub Heading<Ts>', V3) > 0);
    AssertTrue('USFX import keeps <PI1> without <PF> for mi: ' + V3,
      (Pos('<PI1>Flush-left indented block.', V3) > 0) and (Pos('<PI1><PF>Flush-left', V3) = 0));
    AssertTrue('USFX import keeps <CL><PI2>: ' + V3, Pos('<CL><PI2>Poetry line.', V3) > 0);

    ReRefs.Add('1,1,1'); ReVerses.Add(V1);
    ReRefs.Add('1,1,2'); ReVerses.Add(V2);
    ReRefs.Add('1,1,3'); ReVerses.Add(V3);
    Usfx2 := IncludeTrailingPathDelimiter(TempDir) + 'second.usfx';
    TESwordModule.ExportUSFXBible(ReVerses, ReRefs, Usfx2, 'title=Test', True, False);
    Xml2 := ReadWholeFile(Usfx2);

    AssertTrue('USFX round-trip keeps <s level="1">', Pos('<s level="1">Heading One</s>', Xml2) > 0);
    AssertTrue('USFX round-trip keeps <s level="2">', Pos('<s level="2">Sub Heading</s>', Xml2) > 0);
    AssertTrue('USFX round-trip keeps <p sfm="pi1">', Pos('<p sfm="pi1">', Xml2) > 0);
    AssertTrue('USFX round-trip keeps <p sfm="mi">', Pos('<p sfm="mi">', Xml2) > 0);
    AssertTrue('USFX round-trip keeps <p sfm="m">', Pos('<p sfm="m">', Xml2) > 0);
    AssertTrue('USFX round-trip keeps <q level="2" sfm="q2">', Pos('<q level="2" sfm="q2">', Xml2) > 0);
  finally
    ReRefs.Free;
    ReVerses.Free;
    Modulo.Free;
    OutRefs.Free;
    OutVerses.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestUSFMChapterOpeningParagraphKeepsPF;
var
  UsfmIn, Modulo, Again, OutRefs: TStringList;
  Extra: TESwordExtraVerseArray;
  TempDir, InFile, OutFile, ApocInfo, ErrMsg: string;
  HasOT, HasNT: Boolean;
begin
  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-usfm-chap-pf-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  UsfmIn := TStringList.Create;
  Modulo := TStringList.Create;
  Again := TStringList.Create;
  OutRefs := TStringList.Create;
  try
    UsfmIn.Add('\id GEN Genesis');
    UsfmIn.Add('\usfm 3.0');
    UsfmIn.Add('\c 1');
    UsfmIn.Add('\p');
    UsfmIn.Add('\v 1 In the beginning.');
    UsfmIn.Add('\v 2 And the earth.');
    UsfmIn.Add('\c 2');
    UsfmIn.Add('\s1 The seventh day');
    UsfmIn.Add('\p');
    UsfmIn.Add('\v 1 Thus the heavens.');
    UsfmIn.Add('\c 3');
    UsfmIn.Add('\pi1');
    UsfmIn.Add('\v 1 "Speak to the people."');

    InFile := IncludeTrailingPathDelimiter(TempDir) + '01-GEN.usfm';
    UsfmIn.SaveToFile(InFile);
    USFMSingleFileOnly := True;
    try
      AssertTrue('LoadUSFMBibleWithApocrypha failed: ' + ErrMsg,
        TESwordModule.LoadUSFMBibleWithApocrypha(InFile, Modulo, Extra, ApocInfo, HasOT, HasNT, ErrMsg));
    finally
      USFMSingleFileOnly := False;
    end;

    AssertTrue('1:1 opens chapter 1 with <PF>: ' + Modulo[0], Pos('<PF>In the beginning.', Modulo[0]) = 1);
    AssertTrue('1:2 has no paragraph of its own: ' + Modulo[1], Pos('<PF>', Modulo[1]) = 0);
    AssertTrue('2:1 keeps the heading, then <PF>: ' + Modulo[31],
      Pos('<TS1>The seventh day<Ts><PF>Thus the heavens.', Modulo[31]) = 1);
    AssertTrue('3:1 opens with <PI1><PF>: ' + Modulo[56], Pos('<PI1><PF>"Speak to the people."', Modulo[56]) = 1);

    OutRefs.Add('1,1,1'); Again.Add(Modulo[0]);
    OutRefs.Add('1,1,2'); Again.Add(Modulo[1]);
    OutRefs.Add('1,2,1'); Again.Add(Modulo[31]);
    OutRefs.Add('1,3,1'); Again.Add(Modulo[56]);
    OutFile := IncludeTrailingPathDelimiter(TempDir) + 'out' + PathDelim + '01-GEN.usfm';
    ForceDirectories(ExtractFilePath(OutFile));
    TESwordModule.ExportUSFMBible(Again, OutRefs, OutFile, 'title=Test', True, False);
    Modulo.Clear;
    USFMSingleFileOnly := True;
    try
      AssertTrue('re-import failed: ' + ErrMsg,
        TESwordModule.LoadUSFMBibleWithApocrypha(OutFile, Modulo, Extra, ApocInfo, HasOT, HasNT, ErrMsg));
    finally
      USFMSingleFileOnly := False;
    end;
    AssertEquals('round trip 1:1', Again[0], Modulo[0]);
    AssertEquals('round trip 1:2', Again[1], Modulo[1]);
    AssertEquals('round trip 2:1', Again[2], Modulo[31]);
    AssertEquals('round trip 3:1', Again[3], Modulo[56]);
  finally
    OutRefs.Free;
    Again.Free;
    Modulo.Free;
    UsfmIn.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

procedure TUSFMUSFXParagraphExportTest.TestBrentonIntoNonBrentonImportGuardDetectsLettersRemAndOverflow;
var
  UsfmIn, Modulo: TStringList;
  Extra: TESwordExtraVerseArray;
  TempDir, InFile, ApocInfo, ErrMsg, WarnMsg: string;
  HasOT, HasNT: Boolean;
begin
  AssertTrue(IsLetteredUSFMVerseLabel('50a'));
  AssertTrue(IsLetteredUSFMVerseLabel('5a'));
  AssertTrue(IsLetteredUSFMVerseLabel('35b'));
  AssertFalse(IsLetteredUSFMVerseLabel('50'));
  AssertFalse(IsLetteredUSFMVerseLabel('1-2'));
  AssertFalse(IsLetteredUSFMVerseLabel('abc'));

  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-brenton-guard-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  UsfmIn := TStringList.Create;
  Modulo := TStringList.Create;
  try
    UsfmIn.Add('\id GEN Genesis');
    UsfmIn.Add('\usfm 3.0');
    UsfmIn.Add('\rem Brenton numbering (grcbrent)');
    UsfmIn.Add('\c 31');
    UsfmIn.Add('\p');
    UsfmIn.Add('\v 50 Verse fifty.');
    UsfmIn.Add('\v 50a Verse fifty-a.');

    InFile := IncludeTrailingPathDelimiter(TempDir) + '01-GEN.usfm';
    UsfmIn.SaveToFile(InFile);

    ResetUSFMImportMeta;
    USFMSingleFileOnly := True;
    try
      AssertTrue('LoadUSFMBibleWithApocrypha failed: ' + ErrMsg,
        TESwordModule.LoadUSFMBibleWithApocrypha(InFile, Modulo, Extra, ApocInfo, HasOT, HasNT, ErrMsg));
    finally
      USFMSingleFileOnly := False;
    end;

    AssertTrue('Expected WasUSFMOrUSFX', USFMImportMeta.WasUSFMOrUSFX);
    AssertTrue('Expected HasBrentonRem', USFMImportMeta.HasBrentonRem);
    AssertEquals('Expected 1 lettered verse', 1, USFMImportMeta.LetteredVerseCount);
    AssertTrue('Expected GEN 31:50a sample', Pos('GEN 31:50a', USFMImportMeta.LetteredVerseSamples) > 0);

    AssertTrue('Expected warning for non-Brenton project',
      CheckNonBrentonUSFMImportWarning('LXX (Rahlfs)', False, USFMImportMeta, 2,
        'Genesis 31:54, Genesis 35:29', WarnMsg));
    AssertTrue('Warning should mention Brenton numbering', Pos('Brenton numbering', WarnMsg) > 0);
    AssertTrue('Warning should mention GEN 31:50a', Pos('GEN 31:50a', WarnMsg) > 0);
    AssertTrue('Warning should mention unplaced verses', Pos('Genesis 31:54', WarnMsg) > 0);

    AssertFalse('Brenton project should not warn',
      CheckNonBrentonUSFMImportWarning('LXX (Brenton)', True, USFMImportMeta, 0, '', WarnMsg));

    ResetUSFMImportMeta;
    USFMImportMeta.WasUSFMOrUSFX := True;
    AssertFalse('Clean Rahlfs file should not warn',
      CheckNonBrentonUSFMImportWarning('LXX (Rahlfs)', False, USFMImportMeta, 0, '', WarnMsg));
  finally
    ResetUSFMImportMeta;
    Modulo.Free;
    UsfmIn.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

initialization
  RegisterTest(TUSFMUSFXParagraphExportTest);

end.
