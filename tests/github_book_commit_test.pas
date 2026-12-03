unit github_book_commit_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BibleScope, github_publisher;

type
  TGitHubBookCommitTest = class(TTestCase)
  published
    procedure TestFormatBookCodeFileName;
    procedure TestResolveBookCodeRepoPath;
    procedure TestBookAbbreviationByID;
    procedure TestFormatBookVerseLinePreservesParagraphTagsAndFlattensNewlines;
    procedure TestCountBookTextChangedLines;
    procedure TestFormatCodeCommitFileNameScopes;
    procedure TestSanitizeCustomCodeFileNameAndRepoPath;
    procedure TestParseVerseReferenceListAndMatching;
    procedure TestMergePlainDestinationTextPreservesUntouchedAndOrdersNew;
    procedure TestDescribeCustomRefsTargetBookPathsAutoRouting;
    procedure TestLXXRahlfsVersificationCommitFormattingParsingAndMerge;
    procedure TestCloseUncommittedGitHubPromptFormatting;
    procedure TestSingleVersePatchMergesOnlyEditedVerse;
  end;

implementation

procedure TGitHubBookCommitTest.TestFormatBookCodeFileName;
begin
  AssertEquals('01 Genesis', FormatBookCodeFileName(1, 'Genesis'));
  AssertEquals('02 Exodus', FormatBookCodeFileName(2, 'Exodus'));
  AssertEquals('09 1 Samuel', FormatBookCodeFileName(9, '1 Samuel'));
  AssertEquals('40 Matthew', FormatBookCodeFileName(40, 'Matthew'));
  AssertEquals('66 Revelation', FormatBookCodeFileName(66, 'Revelation'));
  AssertEquals('69 Tobit', FormatBookCodeFileName(69, 'Tobit'));
end;

procedure TGitHubBookCommitTest.TestResolveBookCodeRepoPath;
begin
  AssertEquals('01 Genesis', ResolveBookCodeRepoPath('', 1, 'Genesis'));
  AssertEquals('books/01 Genesis', ResolveBookCodeRepoPath('books', 1, 'Genesis'));
  AssertEquals('books/ot/01 Genesis', ResolveBookCodeRepoPath('/books\ot/', 1, 'Genesis'));
end;

procedure TGitHubBookCommitTest.TestBookAbbreviationByID;
begin
  AssertEquals('Gen', BookAbbreviationByID(1));
  AssertEquals('Exod', BookAbbreviationByID(2));
  AssertEquals('Ps', BookAbbreviationByID(19));
  AssertEquals('Matt', BookAbbreviationByID(40));
  AssertEquals('Rev', BookAbbreviationByID(66));
  AssertEquals('1Esd', BookAbbreviationByID(67));
  AssertEquals('Tob', BookAbbreviationByID(69));
  AssertEquals('3Macc', BookAbbreviationByID(73));
end;

procedure TGitHubBookCommitTest.TestFormatBookVerseLinePreservesParagraphTagsAndFlattensNewlines;
begin
  AssertEquals(
    'Gen 1:1 <CM>In the beginning God created the heavens and the earth.',
    FormatBookVerseLine('Gen', 1, 1, '<CM>In the beginning God created the heavens and the earth.'));
  AssertEquals(
    'Gen 1:2 <PI>The earth was formless and void.',
    FormatBookVerseLine('Gen', 1, 2, '<PI>The earth was' + #13#10 + 'formless and void.'));
end;

procedure TGitHubBookCommitTest.TestCountBookTextChangedLines;
var
  BaseText, UpdatedText: string;
begin
  BaseText :=
    'Gen 1:1 In the beginning.' + #10 +
    'Gen 1:2 The earth was void.' + #10;
  UpdatedText :=
    'Gen 1:1 In the beginning.' + #10 +
    'Gen 1:2 The earth was formless and void.' + #10;

  AssertEquals(0, CountBookTextChangedLines(BaseText, BaseText));
  AssertEquals(0, CountBookTextChangedLines(
    StringReplace(BaseText, #10, #13#10, [rfReplaceAll]), BaseText));
  AssertEquals(1, CountBookTextChangedLines(BaseText, UpdatedText));
  AssertEquals(2, CountBookTextChangedLines('', BaseText));
end;

procedure TGitHubBookCommitTest.TestFormatCodeCommitFileNameScopes;
begin
  AssertEquals('amb+', FormatCodeCommitFileName(gccEntireBible, 1, 'Genesis', 10, 1, 'amb+'));
  AssertEquals('Bible', FormatCodeCommitFileName(gccEntireBible, 1, 'Genesis', 10, 1, ''));
  AssertEquals('01 Genesis', FormatCodeCommitFileName(gccBook, 1, 'Genesis', 10, 1, 'amb+'));
  AssertEquals('01 Genesis 10', FormatCodeCommitFileName(gccChapter, 1, 'Genesis', 10, 1, 'amb+'));
  AssertEquals('01 Genesis 10-1', FormatCodeCommitFileName(gccVerse, 1, 'Genesis', 10, 1, 'amb+'));
end;

procedure TGitHubBookCommitTest.TestSanitizeCustomCodeFileNameAndRepoPath;
begin
  AssertEquals('Genesis-draft.txt', SanitizeCustomCodeFileName('  Genesis-draft.txt  '));
  AssertEquals('drafts/Gen 10-1', SanitizeCustomCodeFileName('/drafts\Gen 10:1'));
  AssertEquals('safe/file', SanitizeCustomCodeFileName('../safe/../file'));
  AssertEquals('books/MyCustomName', ResolveCodeCommitRepoPath('books', 'MyCustomName'));
  AssertEquals('MyCustomName', ResolveCodeCommitRepoPath('', 'MyCustomName'));
end;

procedure TGitHubBookCommitTest.TestParseVerseReferenceListAndMatching;
var
  Ranges: TGitHubVerseRefRangeArray;
  ErrMsg: string;
begin
  AssertTrue(ParseVerseReferenceList('Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10', Ranges, ErrMsg));
  AssertEquals('', ErrMsg);
  AssertEquals(4, Length(Ranges));

  AssertTrue(VerseMatchesRefRanges(1, 1, 1, Ranges));
  AssertTrue(VerseMatchesRefRanges(1, 1, 5, Ranges));
  AssertFalse(VerseMatchesRefRanges(1, 1, 6, Ranges));
  AssertTrue(VerseMatchesRefRanges(2, 1, 2, Ranges));
  AssertFalse(VerseMatchesRefRanges(2, 1, 3, Ranges));
  AssertTrue(VerseMatchesRefRanges(40, 5, 1, Ranges));
  AssertTrue(VerseMatchesRefRanges(40, 5, 48, Ranges));
  AssertFalse(VerseMatchesRefRanges(40, 6, 1, Ranges));
  AssertTrue(VerseMatchesRefRanges(66, 4, 1, Ranges));
  AssertTrue(VerseMatchesRefRanges(66, 10, 11, Ranges));
  AssertFalse(VerseMatchesRefRanges(66, 11, 1, Ranges));

  AssertFalse(ParseVerseReferenceList('NotABook 1:1', Ranges, ErrMsg));
  AssertTrue(ErrMsg <> '');
end;

procedure TGitHubBookCommitTest.TestMergePlainDestinationTextPreservesUntouchedAndOrdersNew;
var
  RemoteText, PatchText, Merged: string;
begin
  RemoteText :=
    'Gen 1:1 Old verse one.' + #10 +
    'Gen 1:2 Untouched verse two.' + #10 +
    'Gen 1:4 Untouched verse four.' + #10;
  PatchText :=
    'Gen 1:1 Updated verse one.' + #10 +
    'Gen 1:3 Inserted verse three.' + #10 +
    'Exod 1:2 Inserted Exodus verse.' + #10;

  Merged := MergePlainDestinationText(RemoteText, PatchText);
  AssertEquals(
    'Gen 1:1 Updated verse one.' + #10 +
    'Gen 1:2 Untouched verse two.' + #10 +
    'Gen 1:3 Inserted verse three.' + #10 +
    'Gen 1:4 Untouched verse four.' + #10 +
    'Exod 1:2 Inserted Exodus verse.' + #10,
    Merged);
end;

procedure TGitHubBookCommitTest.TestDescribeCustomRefsTargetBookPathsAutoRouting;
var
  Cnt: Integer;
begin
  AssertEquals('01 Genesis, 02 Exodus, 40 Matthew, 66 Revelation',
    DescribeCustomRefsTargetBookPaths(nil, '', 'Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10', Cnt));
  AssertEquals(4, Cnt);

  AssertEquals('books/01 Genesis, books/02 Exodus',
    DescribeCustomRefsTargetBookPaths(nil, 'books', 'Exo 1:2, Gen 1:1-5, Gen 2:3', Cnt));
  AssertEquals(2, Cnt);
end;

procedure TGitHubBookCommitTest.TestLXXRahlfsVersificationCommitFormattingParsingAndMerge;
var
  Ranges: TGitHubVerseRefRangeArray;
  ErrMsg, RemoteText, PatchText, Merged: string;
  Cnt: Integer;
begin
  { Rahlfs book names & order: 1 Kingdoms (9), 1 Esdras (67 -> #15), 2 Esdras (15 -> #16), Sirach (77 -> #31) }
  AssertEquals('15 1 Esdras', FormatBookCodeFileName(67, '1 Esdras', bvLXXRahlfs));
  AssertEquals('16 2 Esdras', FormatBookCodeFileName(15, '2 Esdras', bvLXXRahlfs));
  AssertEquals('1Kgdms', BookAbbreviationByID(9, '', bvLXXRahlfs));

  { Rahlfs multi-book routing sorts by Rahlfs book order, not raw BookID }
  AssertEquals('15 1 Esdras, 16 2 Esdras, 19 Tobit',
    DescribeCustomRefsTargetBookPaths(nil, '', 'Tob 1:1, 2 Esdras 1:1, 1 Esdras 1:1', Cnt, bvLXXRahlfs));
  AssertEquals(3, Cnt);

  { Rahlfs Sirach Prologue (chapter 0) & special verse labels (e.g. Esther 1:1a) }
  AssertTrue(ParseVerseReferenceList('Sir Prologue:1-5, 2 Esdras 1:1', Ranges, ErrMsg, bvLXXRahlfs));
  AssertEquals(2, Length(Ranges));
  AssertEquals(77, Ranges[0].BookID);
  AssertEquals(0, Ranges[0].StartChapter);
  AssertEquals(15, Ranges[1].BookID);

  AssertEquals('Sir Prologue:1 Whereas many great teachings...',
    FormatBookVerseLineForVersification(77, 0, 1, 'Sirach', 'Whereas many great teachings...', bvLXXRahlfs));

  { Merge preserves Rahlfs ordering & updates Rahlfs Prologue line cleanly }
  RemoteText :=
    'Sir Prologue:1 Old prologue line.' + #10 +
    'Sir 1:1 All wisdom is from the Lord.' + #10;
  PatchText :=
    'Sir Prologue:1 Updated prologue line.' + #10 +
    'Sir Prologue:2 Inserted prologue line.' + #10;
  Merged := MergePlainDestinationText(RemoteText, PatchText, bvLXXRahlfs);
  AssertEquals(
    'Sir Prologue:1 Updated prologue line.' + #10 +
    'Sir Prologue:2 Inserted prologue line.' + #10 +
    'Sir 1:1 All wisdom is from the Lord.' + #10,
    Merged);
end;

procedure TGitHubBookCommitTest.TestCloseUncommittedGitHubPromptFormatting;
var
  Prompt: string;
begin
  Prompt := BuildCloseUncommittedGitHubPrompt('SalitaNgDiyos/Ang-Malayang-Biblia-Translation');
  AssertTrue(Pos('SalitaNgDiyos/Ang-Malayang-Biblia-Translation', Prompt) > 0);
  AssertTrue(Pos('Push to GitHub now', Prompt) > 0);
  AssertTrue(Pos('Close without pushing', Prompt) > 0);
end;

procedure TGitHubBookCommitTest.TestSingleVersePatchMergesOnlyEditedVerse;
var
  RemoteText, PatchText, Merged: string;
  ParsedDt: TDateTime;
begin
  RemoteText :=
    'Gen 10:26 At si Joktan ay nagsilang kina Elmodad.' + #10 +
    'Gen 10:27 at Odorra, Aibel, at Dekla,' + #10 +
    'Gen 10:28 at Abimael, at Saba,' + #10;
  PatchText := BuildSingleVersePatchText(1, 'Genesis', 10, 27,
    'at Odorra, Aibel, Dekla, at Eval,', bvLXXBrenton);
  Merged := MergePlainDestinationText(RemoteText, PatchText, bvLXXBrenton);
  AssertEquals(
    'Gen 10:26 At si Joktan ay nagsilang kina Elmodad.' + #10 +
    'Gen 10:27 at Odorra, Aibel, Dekla, at Eval,' + #10 +
    'Gen 10:28 at Abimael, at Saba,' + #10,
    Merged);
  AssertEquals('', BuildSingleVersePatchText(1, 'Genesis', 10, 27, '   ', bvLXXBrenton));
  AssertTrue(TryParseIsoUtcDateTime('2026-12-03T05:12:34Z', ParsedDt));
  AssertFalse(TryParseIsoUtcDateTime('invalid-date', ParsedDt));
end;

initialization
  RegisterTest(TGitHubBookCommitTest);

end.
