unit github_book_commit_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, github_publisher;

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
  end;

implementation

procedure TGitHubBookCommitTest.TestFormatBookCodeFileName;
begin
  AssertEquals('01 Genesis', FormatBookCodeFileName(1, 'Genesis'));
  AssertEquals('02 Exodus', FormatBookCodeFileName(2, 'Exodus'));
  AssertEquals('09 1 Samuel', FormatBookCodeFileName(9, '1 Samuel'));
  AssertEquals('40 Matthew', FormatBookCodeFileName(40, 'Matthew'));
  AssertEquals('66 Revelation', FormatBookCodeFileName(66, 'Revelation'));
  AssertEquals('67 Tobit', FormatBookCodeFileName(67, 'Tobit'));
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
  AssertEquals('Tob', BookAbbreviationByID(67));
  AssertEquals('3Macc', BookAbbreviationByID(82));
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

initialization
  RegisterTest(TGitHubBookCommitTest);

end.
