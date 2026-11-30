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

initialization
  RegisterTest(TGitHubBookCommitTest);

end.
