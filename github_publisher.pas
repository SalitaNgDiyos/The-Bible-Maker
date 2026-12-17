unit github_publisher;

{ Direct GitHub publishing & Timotheos live AMB update engine for The Bible Maker.

  Stores per-project GitHub repository settings in the .bib SQLite info table,
  stores the GitHub Personal Access Token securely via CreateAICredentialStore
  (never inside .bib), exports enabled formats (.nt/.ot/.ont, .usfm.zip, .bbli),
  uploads release assets and/or commits to a branch via the GitHub Git Data API,
  and optionally commits the bundled Bible file to the Timotheos repo so users
  receive the updated Bible automatically in real time. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles, ComCtrls,
  Project, BibleScope, project_exporter, lxx_rahlfs_versification, apocrypha_books;

const
  GITHUB_DEFAULT_TIMOTHEOS_REPO = 'https://github.com/SalitaNgDiyos/Timotheos';
  GITHUB_DEFAULT_TIMOTHEOS_BRANCH = 'Neon';
  GITHUB_DEFAULT_TIMOTHEOS_PATH = 'app/renderer/bundled/amb.nt';

type
  TGitHubTextKind = (
    ghtDestinationTagged,
    ghtInterlinearSource,
    ghtSourcePlain
  );

  TGitHubCodeCommitScope = (
    gccEntireBible,
    gccSelectedBooks,
    gccBook,
    gccChapter,
    gccVerse,
    gccCustomRefs
  );

  TGitHubVerseRefRange = record
    BookID: Integer;
    StartChapter: Integer;
    StartVerse: Integer;
    EndChapter: Integer;
    EndVerse: Integer;
  end;
  TGitHubVerseRefRangeArray = array of TGitHubVerseRefRange;

  TGitHubProjectLink = record
    RepoUrl: string;
    TextKind: TGitHubTextKind;
    BaseFileName: string;
    PublishTheWord: Boolean;
    PublishUSFMZip: Boolean;
    PublishESwordBbli: Boolean;
    SyncAboutFromReadme: Boolean;
    UpdateRelease: Boolean;
    ReleaseTag: string;
    CommitToBranch: Boolean;
    BranchName: string;
    BranchFolder: string;
    BookCommitBranch: string;
    BookCommitFolder: string;
    AutoCommitOnVerseChange: Boolean;
    LastBookCommitAt: string;
    TimotheosEnabled: Boolean;
    TimotheosRepoUrl: string;
    TimotheosBranch: string;
    TimotheosFilePath: string;
    TimotheosSkipCI: Boolean;
    LastPublishedAt: string;
    LastPublishSummary: string;
  end;

  TGitHubPublishProgressProc = procedure(const Msg: string) of object;
  TGitHubAutoVerseCommitNotify = procedure(const StatusText: string;
    Succeeded: Boolean) of object;

  TGitHubStartupDiffResult = record
    Success: Boolean;
    ProjectFile: string;
    BookID: Integer;
    BookName: string;
    RepoPath: string;
    BranchName: string;
    RemoteExists: Boolean;
    ChangedLines: Integer;
    LocalIsMoreRecent: Boolean;
    RemoteCommitDateIso: string;
    ErrMsg: string;
  end;

  TGitHubStartupDiffNotify = procedure(Success, RemoteExists, LocalIsMoreRecent: Boolean;
    BookID, ChangedLines: Integer;
    const ProjectFile, BookName, RepoPath, BranchName: string) of object;

function DefaultGitHubProjectLink(Project: TProject): TGitHubProjectLink;
function LoadGitHubProjectLink(Project: TProject;
  UseInactiveDestination: Boolean = False): TGitHubProjectLink;
procedure SaveGitHubProjectLink(Project: TProject; const Link: TGitHubProjectLink;
  UseInactiveDestination: Boolean = False);
procedure MarkGitHubChangesUncommitted(Project: TProject;
  UseInactiveDestination: Boolean = False);
procedure MarkGitHubChangesCommitted(Project: TProject;
  UseInactiveDestination: Boolean = False);
function HasPendingGitHubCommit(Project: TProject; out RepoSummary: string;
  UseInactiveDestination: Boolean = False): Boolean;
function BuildCloseUncommittedGitHubPrompt(const RepoSummary: string): string;

function ParseGitHubOwnerRepo(const Input: string; out Owner, Repo: string): Boolean;
function NormalizeGitHubRepoUrl(const Input: string): string;
function ScopeTheWordExtension(Scope: TEscopoTexto): string;

function LoadSavedGitHubToken(Ini: TIniFile): string;
procedure SaveGitHubToken(Ini: TIniFile; const Token: string);
procedure ClearGitHubToken(Ini: TIniFile);
function TryDetectGitHubCLIToken(out Token: string): Boolean;
function ResolveGitHubToken(Ini: TIniFile; out SourceLabel: string): string;

function TestGitHubConnection(const Token, Owner, Repo: string;
  out Login, DefaultBranch, LatestTag, ErrMsg: string): Boolean;

function FetchGitHubRepoReadme(const Token, Owner, Repo: string;
  out ReadmeText, ErrMsg: string): Boolean;
function NormalizeReadmeToAboutHtml(const RawReadme: string): string;

function ExportProjectFilesForGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; const OutDir: string;
  ProgressBar: TProgressBar; ExportedFiles: TStrings;
  out TheWordFile, ErrMsg: string;
  UseInactiveDestination: Boolean = False): Boolean;

function PublishToGitHub(const Token: string; const Link: TGitHubProjectLink;
  ExportedFiles: TStrings; const TheWordFile, CommitMessage: string;
  Progress: TGitHubPublishProgressProc; out ResultSummary, ErrMsg: string): Boolean;

function ProjectVersificationOrDefault(Project: TProject): TBibleVersification;
function BookSortRankForVersification(BookID: Integer;
  Versification: TBibleVersification = bvKJV): Integer;
function FormatProjectChapterLabel(BookID, Chapter: Integer;
  Versification: TBibleVersification = bvKJV): string;
function FormatProjectVerseLabel(BookID, Chapter, VerseIndex: Integer;
  Versification: TBibleVersification = bvKJV): string;
function BookAbbreviationByID(BookID: Integer; const FallbackName: string = '';
  Versification: TBibleVersification = bvKJV): string;
function DefaultBookNameByID(BookID: Integer;
  Versification: TBibleVersification = bvKJV): string;
function ResolveProjectBookName(Project: TProject; BookID: Integer): string;
function DescribeCustomRefsTargetBookPaths(Project: TProject;
  const Folder, CustomRefsSpec: string; out BookCount: Integer;
  Versification: TBibleVersification = bvKJV): string;
function DescribeSelectedTreeTargetBookPaths(Project: TProject;
  const Folder: string; SelectedRefs: TStrings; out BookCount: Integer): string;
function TryResolveBookIDFromToken(const Token: string; out BookID: Integer;
  Versification: TBibleVersification = bvKJV): Boolean;
function ParseVerseReferenceList(const Spec: string;
  out Ranges: TGitHubVerseRefRangeArray; out ErrMsg: string;
  Versification: TBibleVersification = bvKJV): Boolean;
function VerseMatchesRefRanges(BookID, Chapter, VerseNum: Integer;
  const Ranges: TGitHubVerseRefRangeArray): Boolean;
function MergePlainDestinationText(const ExistingRemoteText, PatchText: string;
  Versification: TBibleVersification = bvKJV): string;
function FormatBookCodeFileName(BookID: Integer; const BookName: string;
  Versification: TBibleVersification = bvKJV): string;
function SanitizeCustomCodeFileName(const CustomName: string): string;
function FormatCodeCommitFileName(Scope: TGitHubCodeCommitScope; BookID: Integer;
  const BookName: string; Chapter, VerseNum: Integer;
  const BibleBaseName: string = '';
  Versification: TBibleVersification = bvKJV): string;
function ResolveCodeCommitRepoPath(const Folder, FileName: string): string;
function ResolveBookCodeRepoPath(const Folder: string; BookID: Integer;
  const BookName: string; Versification: TBibleVersification = bvKJV): string;
function FormatBookVerseLine(const BookAbbrev: string; Chapter, VerseNum: Integer;
  const RawDestinationText: string): string;
function FormatBookVerseLineForVersification(BookID, Chapter, VerseIndex: Integer;
  const FallbackBookName, RawDestinationText: string;
  Versification: TBibleVersification = bvKJV): string;
function CountBookTextChangedLines(const OldText, NewText: string): Integer;
function BuildScopedPlainDestinationText(Project: TProject;
  Scope: TGitHubCodeCommitScope; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; out VerseCount: Integer; out ErrMsg: string;
  UseInactiveDestination: Boolean = False;
  const CustomRefsSpec: string = ''): string;
function BuildBookPlainDestinationText(Project: TProject; BookID: Integer;
  const BookName: string; out VerseCount: Integer; out ErrMsg: string;
  UseInactiveDestination: Boolean = False): string;
function FetchGitHubRepoFileText(const Token, Owner, Repo, Branch, RepoPath: string;
  out FileExistsRemote: Boolean; out FileText, ErrMsg: string): Boolean;
function CommitScopedCodeToGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; Scope: TGitHubCodeCommitScope;
  BookID: Integer; const BookName: string; Chapter, VerseNum: Integer;
  const CustomFileName, CommitMessage: string; Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean = False;
  const CustomRefsSpec: string = '';
  SelectedTreeRefs: TStrings = nil): Boolean;
function CommitBookCodeToGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer;
  const BookName, CommitMessage: string; Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean = False): Boolean;
function BuildSingleVersePatchText(BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification = bvKJV): string;
function CommitSingleVerseToGitHub(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification;
  out RepoPath, FinalBranch, CommitUrl: string;
  out NoChanges: Boolean; out ErrMsg: string): Boolean;
function TryParseIsoUtcDateTime(const IsoStr: string; out UtcDt: TDateTime): Boolean;
function CommitFullBookSnapshotToGitHub(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  const FullBookPlainText: string; Versification: TBibleVersification;
  const CommitMessage: string; out RepoPath, FinalBranch, CommitUrl: string;
  out ChangedLines: Integer; out NoChanges: Boolean; out ErrMsg: string): Boolean;
procedure EnqueueGitHubAutoVerseCommit(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification; OnNotify: TGitHubAutoVerseCommitNotify;
  const OverrideFullBookText: string = '');
procedure StartGitHubStartupDiffCheck(const ProjectFile, Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  const LocalBookPlainText: string; LocalModTimeUtc: TDateTime;
  Versification: TBibleVersification; OnNotify: TGitHubStartupDiffNotify);
procedure ShutdownGitHubAutoVerseCommitWorker;

implementation

uses
  StrUtils, DateUtils, Process, SyncObjs, fpjson, jsonparser, base64, fphttpclient,
  tls_runtime, ai_credential_store, destination_slots, FileUtil, LazFileUtils;

const
  GITHUB_INI_SECTION = 'GitHub';
  GITHUB_INI_TOKEN_REF_KEY = 'TokenRef';
  GITHUB_API_BASE = 'https://api.github.com';
  GITHUB_UPLOADS_BASE = 'https://uploads.github.com';

  KEY_REPO_URL = 'github.repo_url';
  KEY_TEXT_KIND = 'github.text_kind';
  KEY_BASE_FILENAME = 'github.base_filename';
  KEY_FMT_THEWORD = 'github.fmt.theword';
  KEY_FMT_USFM_ZIP = 'github.fmt.usfm_zip';
  KEY_FMT_ESWORD_BBLI = 'github.fmt.esword_bbli';
  KEY_SYNC_README_ABOUT = 'github.sync_readme_about';
  KEY_UPDATE_RELEASE = 'github.update_release';
  KEY_RELEASE_TAG = 'github.release_tag';
  KEY_COMMIT_BRANCH = 'github.commit_branch_enabled';
  KEY_BRANCH_NAME = 'github.branch_name';
  KEY_BRANCH_FOLDER = 'github.branch_folder';
  KEY_BOOK_COMMIT_BRANCH = 'github.book_commit_branch';
  KEY_BOOK_COMMIT_FOLDER = 'github.book_commit_folder';
  KEY_LAST_BOOK_COMMIT_AT = 'github.last_book_commit_at';
  KEY_TIM_ENABLED = 'github.timotheos.enabled';
  KEY_TIM_REPO = 'github.timotheos.repo_url';
  KEY_TIM_BRANCH = 'github.timotheos.branch';
  KEY_TIM_PATH = 'github.timotheos.file_path';
  KEY_TIM_SKIP_CI = 'github.timotheos.skip_ci';
  KEY_LAST_PUB_AT = 'github.last_published_at';
  KEY_LAST_PUB_SUMMARY = 'github.last_publish_summary';
  KEY_HAS_UNCOMMITTED_CHANGES = 'github.has_uncommitted_changes';
  KEY_AUTO_COMMIT_ON_VERSE_CHANGE = 'github.auto_commit_on_verse_change';

var
  GTempCommitDirSeq: LongInt = 0;

function BoolStr(Value: Boolean): string;
begin
  if Value then Result := '1' else Result := '0';
end;

function StrToBoolDefault(const S: string; DefaultVal: Boolean): Boolean;
var
  T: string;
begin
  T := Trim(LowerCase(S));
  if T = '' then Exit(DefaultVal);
  Result := (T = '1') or (T = 'true') or (T = 'yes');
end;

function ScopeTheWordExtension(Scope: TEscopoTexto): string;
begin
  case Scope of
    etOT: Result := '.ot';
    etNT: Result := '.nt';
    etONT: Result := '.ont';
  else
    Result := '.nt';
  end;
end;

function TextKindToStr(Kind: TGitHubTextKind): string;
begin
  case Kind of
    ghtDestinationTagged: Result := 'destination';
    ghtInterlinearSource: Result := 'interlinear';
    ghtSourcePlain: Result := 'source_plain';
  else
    Result := 'destination';
  end;
end;

function StrToTextKind(const S: string): TGitHubTextKind;
var
  T: string;
begin
  T := Trim(LowerCase(S));
  if T = 'interlinear' then Result := ghtInterlinearSource
  else if T = 'source_plain' then Result := ghtSourcePlain
  else Result := ghtDestinationTagged;
end;

function DefaultBaseNameForProject(Project: TProject): string;
var
  Raw, Clean: string;
  I: Integer;
begin
  Raw := '';
  if Assigned(Project) then
    Raw := Trim(ChangeFileExt(ExtractFileName(Project.FileName), ''));
  Clean := '';
  for I := 1 to Length(Raw) do
    if Raw[I] in ['A'..'Z', 'a'..'z', '0'..'9', '+', '-', '_', '.'] then
      Clean := Clean + Raw[I];
  if Clean = '' then
    Clean := 'module';
  Result := Clean;
end;

function DefaultGitHubProjectLink(Project: TProject): TGitHubProjectLink;
begin
  Initialize(Result);
  Result.RepoUrl := '';
  Result.TextKind := ghtDestinationTagged;
  Result.BaseFileName := DefaultBaseNameForProject(Project);
  Result.PublishTheWord := True;
  Result.PublishUSFMZip := True;
  Result.PublishESwordBbli := True;
  Result.SyncAboutFromReadme := True;
  Result.UpdateRelease := True;
  Result.ReleaseTag := '';
  Result.CommitToBranch := False;
  Result.BranchName := '';
  Result.BranchFolder := '';
  Result.BookCommitBranch := '';
  Result.BookCommitFolder := '';
  Result.AutoCommitOnVerseChange := False;
  Result.LastBookCommitAt := '';
  Result.TimotheosEnabled := False;
  Result.TimotheosRepoUrl := GITHUB_DEFAULT_TIMOTHEOS_REPO;
  Result.TimotheosBranch := GITHUB_DEFAULT_TIMOTHEOS_BRANCH;
  Result.TimotheosFilePath := GITHUB_DEFAULT_TIMOTHEOS_PATH;
  Result.TimotheosSkipCI := True;
  Result.LastPublishedAt := '';
  Result.LastPublishSummary := '';
end;

function GitHubSlotKey(const BaseKey: string; UseInactiveDestination: Boolean): string;
begin
  if UseInactiveDestination then
    Result := BaseKey + DEST_INACTIVE_SUFFIX
  else
    Result := BaseKey;
end;

function LoadGitHubProjectLink(Project: TProject;
  UseInactiveDestination: Boolean): TGitHubProjectLink;
var
  V: string;
  function K(const BaseKey: string): string;
  begin
    Result := GitHubSlotKey(BaseKey, UseInactiveDestination);
  end;
begin
  Result := DefaultGitHubProjectLink(Project);
  if not Assigned(Project) then
    Exit;

  V := Trim(Project.GetInfo(K(KEY_REPO_URL)));
  if V <> '' then Result.RepoUrl := V;

  V := Trim(Project.GetInfo(K(KEY_TEXT_KIND)));
  if V <> '' then Result.TextKind := StrToTextKind(V);

  V := Trim(Project.GetInfo(K(KEY_BASE_FILENAME)));
  if V <> '' then
    Result.BaseFileName := V
  else if Pos('ang-malayang-biblia-translation', LowerCase(Result.RepoUrl)) > 0 then
    Result.BaseFileName := 'amb+';

  Result.PublishTheWord := StrToBoolDefault(Project.GetInfo(K(KEY_FMT_THEWORD)), True);
  Result.PublishUSFMZip := StrToBoolDefault(Project.GetInfo(K(KEY_FMT_USFM_ZIP)), True);
  Result.PublishESwordBbli := StrToBoolDefault(Project.GetInfo(K(KEY_FMT_ESWORD_BBLI)), True);
  Result.SyncAboutFromReadme := StrToBoolDefault(Project.GetInfo(K(KEY_SYNC_README_ABOUT)), True);
  Result.UpdateRelease := StrToBoolDefault(Project.GetInfo(K(KEY_UPDATE_RELEASE)), True);
  Result.ReleaseTag := Trim(Project.GetInfo(K(KEY_RELEASE_TAG)));
  Result.CommitToBranch := StrToBoolDefault(Project.GetInfo(K(KEY_COMMIT_BRANCH)), False);
  Result.BranchName := Trim(Project.GetInfo(K(KEY_BRANCH_NAME)));
  Result.BranchFolder := Trim(Project.GetInfo(K(KEY_BRANCH_FOLDER)));
  Result.BookCommitBranch := Trim(Project.GetInfo(K(KEY_BOOK_COMMIT_BRANCH)));
  Result.BookCommitFolder := Trim(Project.GetInfo(K(KEY_BOOK_COMMIT_FOLDER)));
  Result.AutoCommitOnVerseChange := StrToBoolDefault(
    Project.GetInfo(K(KEY_AUTO_COMMIT_ON_VERSE_CHANGE)), False);
  Result.LastBookCommitAt := Trim(Project.GetInfo(K(KEY_LAST_BOOK_COMMIT_AT)));
  Result.TimotheosEnabled := StrToBoolDefault(Project.GetInfo(K(KEY_TIM_ENABLED)), False);

  V := Trim(Project.GetInfo(K(KEY_TIM_REPO)));
  if V <> '' then Result.TimotheosRepoUrl := V;
  V := Trim(Project.GetInfo(K(KEY_TIM_BRANCH)));
  if V <> '' then Result.TimotheosBranch := V;
  V := Trim(Project.GetInfo(K(KEY_TIM_PATH)));
  if V <> '' then Result.TimotheosFilePath := V;
  Result.TimotheosSkipCI := StrToBoolDefault(Project.GetInfo(K(KEY_TIM_SKIP_CI)), True);

  Result.LastPublishedAt := Trim(Project.GetInfo(K(KEY_LAST_PUB_AT)));
  Result.LastPublishSummary := Trim(Project.GetInfo(K(KEY_LAST_PUB_SUMMARY)));
end;

procedure SaveGitHubProjectLink(Project: TProject; const Link: TGitHubProjectLink;
  UseInactiveDestination: Boolean);
  function K(const BaseKey: string): string;
  begin
    Result := GitHubSlotKey(BaseKey, UseInactiveDestination);
  end;
begin
  if not Assigned(Project) then
    Exit;
  Project.SetInfo(K(KEY_REPO_URL), NormalizeGitHubRepoUrl(Link.RepoUrl));
  Project.SetInfo(K(KEY_TEXT_KIND), TextKindToStr(Link.TextKind));
  Project.SetInfo(K(KEY_BASE_FILENAME), Trim(Link.BaseFileName));
  Project.SetInfo(K(KEY_FMT_THEWORD), BoolStr(Link.PublishTheWord));
  Project.SetInfo(K(KEY_FMT_USFM_ZIP), BoolStr(Link.PublishUSFMZip));
  Project.SetInfo(K(KEY_FMT_ESWORD_BBLI), BoolStr(Link.PublishESwordBbli));
  Project.SetInfo(K(KEY_SYNC_README_ABOUT), BoolStr(Link.SyncAboutFromReadme));
  Project.SetInfo(K(KEY_UPDATE_RELEASE), BoolStr(Link.UpdateRelease));
  Project.SetInfo(K(KEY_RELEASE_TAG), Trim(Link.ReleaseTag));
  Project.SetInfo(K(KEY_COMMIT_BRANCH), BoolStr(Link.CommitToBranch));
  Project.SetInfo(K(KEY_BRANCH_NAME), Trim(Link.BranchName));
  Project.SetInfo(K(KEY_BRANCH_FOLDER), Trim(Link.BranchFolder));
  Project.SetInfo(K(KEY_BOOK_COMMIT_BRANCH), Trim(Link.BookCommitBranch));
  Project.SetInfo(K(KEY_BOOK_COMMIT_FOLDER), Trim(Link.BookCommitFolder));
  Project.SetInfo(K(KEY_AUTO_COMMIT_ON_VERSE_CHANGE), BoolStr(Link.AutoCommitOnVerseChange));
  if Link.LastBookCommitAt <> '' then
    Project.SetInfo(K(KEY_LAST_BOOK_COMMIT_AT), Link.LastBookCommitAt);
  Project.SetInfo(K(KEY_TIM_ENABLED), BoolStr(Link.TimotheosEnabled));
  Project.SetInfo(K(KEY_TIM_REPO), NormalizeGitHubRepoUrl(Link.TimotheosRepoUrl));
  Project.SetInfo(K(KEY_TIM_BRANCH), Trim(Link.TimotheosBranch));
  Project.SetInfo(K(KEY_TIM_PATH), Trim(Link.TimotheosFilePath));
  Project.SetInfo(K(KEY_TIM_SKIP_CI), BoolStr(Link.TimotheosSkipCI));
  if Link.LastPublishedAt <> '' then
    Project.SetInfo(K(KEY_LAST_PUB_AT), Link.LastPublishedAt);
  if Link.LastPublishSummary <> '' then
    Project.SetInfo(K(KEY_LAST_PUB_SUMMARY), Link.LastPublishSummary);
end;

procedure MarkGitHubChangesUncommitted(Project: TProject;
  UseInactiveDestination: Boolean);
var
  Link: TGitHubProjectLink;
  RepoOwner, Repo: string;
begin
  if not Assigned(Project) then
    Exit;
  Link := LoadGitHubProjectLink(Project, UseInactiveDestination);
  if ParseGitHubOwnerRepo(Link.RepoUrl, RepoOwner, Repo) then
    Project.SetInfo(GitHubSlotKey(KEY_HAS_UNCOMMITTED_CHANGES, UseInactiveDestination), '1');
end;

procedure MarkGitHubChangesCommitted(Project: TProject;
  UseInactiveDestination: Boolean);
begin
  if not Assigned(Project) then
    Exit;
  Project.SetInfo(GitHubSlotKey(KEY_HAS_UNCOMMITTED_CHANGES, UseInactiveDestination), '0');
end;

function HasPendingGitHubCommit(Project: TProject; out RepoSummary: string;
  UseInactiveDestination: Boolean): Boolean;
var
  Link: TGitHubProjectLink;
  RepoOwner, Repo, DirtyFlag: string;
  SlotNum: Integer;
begin
  Result := False;
  RepoSummary := '';
  if not Assigned(Project) then
    Exit;
  if UseInactiveDestination and (not Project.Destination2Enabled) then
    Exit;

  Link := LoadGitHubProjectLink(Project, UseInactiveDestination);
  if not ParseGitHubOwnerRepo(Link.RepoUrl, RepoOwner, Repo) then
    Exit;

  DirtyFlag := Trim(Project.GetInfo(GitHubSlotKey(KEY_HAS_UNCOMMITTED_CHANGES, UseInactiveDestination)));
  if (DirtyFlag <> '1') and (UseInactiveDestination or (not Project.Modificado)) then
    Exit;

  if Project.Destination2Enabled then
  begin
    if UseInactiveDestination then
    begin
      if Project.ActiveDestination = 1 then SlotNum := 2 else SlotNum := 1;
    end
    else
      SlotNum := Project.ActiveDestination;
    RepoSummary := Format('Work Text %d (%s/%s)', [SlotNum, RepoOwner, Repo]);
  end
  else
    RepoSummary := RepoOwner + '/' + Repo;
  Result := True;
end;

function BuildCloseUncommittedGitHubPrompt(const RepoSummary: string): string;
begin
  Result := Format(
    'This project has changes that have not been pushed to GitHub yet (%s).' + LineEnding + LineEnding +
    'Would you like to push your changes to GitHub before closing The Bible Maker?' + LineEnding + LineEnding +
    'Yes = Push to GitHub now' + LineEnding +
    'No = Close without pushing' + LineEnding +
    'Cancel = Keep The Bible Maker open',
    [RepoSummary]);
end;

function ParseGitHubOwnerRepo(const Input: string; out Owner, Repo: string): Boolean;
var
  S, PathPart: string;
  P, SlashPos: Integer;
  Parts: TStringList;
begin
  Result := False;
  Owner := '';
  Repo := '';
  S := Trim(Input);
  if S = '' then Exit;

  // Strip query or fragment
  P := Pos('?', S);
  if P > 0 then S := Copy(S, 1, P - 1);
  P := Pos('#', S);
  if P > 0 then S := Copy(S, 1, P - 1);

  if AnsiStartsText('git@github.com:', S) then
    PathPart := Copy(S, Length('git@github.com:') + 1, MaxInt)
  else if AnsiStartsText('https://github.com/', S) or AnsiStartsText('http://github.com/', S) then
  begin
    P := Pos('github.com/', LowerCase(S));
    PathPart := Copy(S, P + Length('github.com/'), MaxInt);
  end
  else if AnsiStartsText('https://www.github.com/', S) or AnsiStartsText('http://www.github.com/', S) then
  begin
    P := Pos('github.com/', LowerCase(S));
    PathPart := Copy(S, P + Length('github.com/'), MaxInt);
  end
  else if (Pos('://', S) = 0) and (Pos('/', S) > 0) then
    PathPart := S
  else
    Exit;

  Parts := TStringList.Create;
  try
    Parts.Delimiter := '/';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := Trim(PathPart);
    while (Parts.Count > 0) and (Parts[0] = '') do Parts.Delete(0);
    if Parts.Count < 2 then Exit;
    Owner := Trim(Parts[0]);
    Repo := Trim(Parts[1]);
    if AnsiEndsText('.git', Repo) then
      Delete(Repo, Length(Repo) - 3, 4);
    SlashPos := Pos(' ', Owner);
    if (Owner = '') or (Repo = '') or (SlashPos > 0) or (Pos(' ', Repo) > 0) then
    begin
      Owner := '';
      Repo := '';
      Exit;
    end;
    Result := True;
  finally
    Parts.Free;
  end;
end;

function NormalizeGitHubRepoUrl(const Input: string): string;
var
  Owner, Repo: string;
begin
  if ParseGitHubOwnerRepo(Input, Owner, Repo) then
    Result := 'https://github.com/' + Owner + '/' + Repo
  else
    Result := Trim(Input);
end;

{ ------------------------------------------------ Credential storage & gh -- }

function LoadSavedGitHubToken(Ini: TIniFile): string;
var
  Ref: string;
  Store: IAICredentialStore;
begin
  Result := '';
  if not Assigned(Ini) then Exit;
  Ref := Trim(Ini.ReadString(GITHUB_INI_SECTION, GITHUB_INI_TOKEN_REF_KEY, ''));
  if Ref = '' then Exit;
  Store := CreateAICredentialStore;
  try
    if not Store.TryRead(Ref, Result) then
      Result := '';
  except
    Result := '';
  end;
  Result := Trim(Result);
end;

procedure SaveGitHubToken(Ini: TIniFile; const Token: string);
var
  Ref, CleanToken: string;
  Store: IAICredentialStore;
begin
  if not Assigned(Ini) then Exit;
  CleanToken := Trim(Token);
  if CleanToken = '' then
  begin
    ClearGitHubToken(Ini);
    Exit;
  end;
  Store := CreateAICredentialStore;
  Ref := Trim(Ini.ReadString(GITHUB_INI_SECTION, GITHUB_INI_TOKEN_REF_KEY, ''));
  if Ref = '' then
    Ref := NewAICredentialReference;
  Store.Write(Ref, CleanToken);
  Ini.WriteString(GITHUB_INI_SECTION, GITHUB_INI_TOKEN_REF_KEY, Ref);
  Ini.UpdateFile;
end;

procedure ClearGitHubToken(Ini: TIniFile);
var
  Ref: string;
  Store: IAICredentialStore;
begin
  if not Assigned(Ini) then Exit;
  Ref := Trim(Ini.ReadString(GITHUB_INI_SECTION, GITHUB_INI_TOKEN_REF_KEY, ''));
  if Ref <> '' then
  begin
    Store := CreateAICredentialStore;
    try
      Store.Delete(Ref);
    except
    end;
    Ini.DeleteKey(GITHUB_INI_SECTION, GITHUB_INI_TOKEN_REF_KEY);
    Ini.UpdateFile;
  end;
end;

function FindGitHubCLIExecutable: string;
var
  Candidate: string;
begin
  Result := FindDefaultExecutablePath('gh');
  if Result <> '' then Exit;
  {$IFDEF UNIX}
  Candidate := IncludeTrailingPathDelimiter(GetUserDir) + '.local/bin/gh';
  if FileExists(Candidate) then Exit(Candidate);
  if FileExists('/usr/local/bin/gh') then Exit('/usr/local/bin/gh');
  {$ELSE}
  Candidate := GetEnvironmentVariable('ProgramFiles') + '\GitHub CLI\gh.exe';
  if FileExists(Candidate) then Exit(Candidate);
  Candidate := GetEnvironmentVariable('LOCALAPPDATA') + '\Programs\GitHub CLI\gh.exe';
  if FileExists(Candidate) then Exit(Candidate);
  {$ENDIF}
end;

function TryDetectGitHubCLIToken(out Token: string): Boolean;
var
  Exe: string;
  Proc: TProcess;
  OutStream: TMemoryStream;
  Buf: array[0..4095] of Byte;
  N: LongInt;
  Raw: AnsiString;
begin
  Result := False;
  Token := '';
  Exe := FindGitHubCLIExecutable;
  if Exe = '' then Exit;

  Proc := TProcess.Create(nil);
  OutStream := TMemoryStream.Create;
  try
    Proc.Executable := Exe;
    Proc.Parameters.Add('auth');
    Proc.Parameters.Add('token');
    Proc.Options := [poUsePipes, poNoConsole];
    try
      Proc.Execute;
      while Proc.Running do
      begin
        while Proc.Output.NumBytesAvailable > 0 do
        begin
          N := Proc.Output.Read(Buf, SizeOf(Buf));
          if N > 0 then OutStream.Write(Buf, N);
        end;
        Sleep(20);
      end;
      while Proc.Output.NumBytesAvailable > 0 do
      begin
        N := Proc.Output.Read(Buf, SizeOf(Buf));
        if N > 0 then OutStream.Write(Buf, N);
      end;
      if Proc.ExitStatus = 0 then
      begin
        SetString(Raw, PAnsiChar(OutStream.Memory), OutStream.Size);
        Token := Trim(string(Raw));
        Result := Length(Token) >= 20;
        if not Result then Token := '';
      end;
    except
      Token := '';
      Result := False;
    end;
  finally
    OutStream.Free;
    Proc.Free;
  end;
end;

function ResolveGitHubToken(Ini: TIniFile; out SourceLabel: string): string;
begin
  SourceLabel := '';
  Result := LoadSavedGitHubToken(Ini);
  if Result <> '' then
  begin
    SourceLabel := 'Saved secure token';
    Exit;
  end;
  if TryDetectGitHubCLIToken(Result) then
  begin
    SourceLabel := 'GitHub CLI (gh)';
    Exit;
  end;
end;

{ ----------------------------------------------------- GitHub HTTP Helpers -- }

function RuntimeDir: string;
begin
  Result := ExtractFilePath(ExpandFileName(ParamStr(0)));
end;

function ExtractGitHubErrorMessage(const Body: string; StatusCode: Integer): string;
var
  Root: TJSONData;
  Msg: string;
begin
  Result := Format('HTTP %d', [StatusCode]);
  if Trim(Body) <> '' then
  begin
    try
      Root := GetJSON(Body);
      try
        if (Root <> nil) and (Root.JSONType = jtObject) then
        begin
          Msg := TJSONObject(Root).Get('message', '');
          if Msg <> '' then
            Result := Format('HTTP %d: %s', [StatusCode, Msg]);
        end;
      finally
        Root.Free;
      end;
    except
    end;
  end;
  if StatusCode = 401 then
    Result := Result + ' (Token is invalid or expired.)'
  else if StatusCode = 403 then
    Result := Result + ' (Permission denied: make sure the token has the "repo" scope.)';
end;

function GitHubRequest(const Method, FullUrl, Token, ContentType: string;
  ReqStream: TStream; out RespCode: Integer; out RespBody, ErrMsg: string): Boolean;
var
  Client: TIBibliaHTTPSClient;
  RespStream: TMemoryStream;
  Raw: AnsiString;
begin
  Result := False;
  RespCode := 0;
  RespBody := '';
  ErrMsg := '';
  Client := TIBibliaHTTPSClient.CreateForRuntime(nil, RuntimeDir);
  RespStream := TMemoryStream.Create;
  try
    Client.AllowRedirect := True;
    Client.ConnectTimeout := 15000;
    Client.IOTimeout := 120000;
    Client.AddHeader('User-Agent', 'The-Bible-Maker');
    Client.AddHeader('Accept', 'application/vnd.github+json');
    Client.AddHeader('X-GitHub-Api-Version', '2022-11-28');
    if Token <> '' then
      Client.AddHeader('Authorization', 'Bearer ' + Token);
    if ContentType <> '' then
      Client.AddHeader('Content-Type', ContentType);
    if Assigned(ReqStream) then
    begin
      ReqStream.Position := 0;
      Client.RequestBody := ReqStream;
    end;
    try
      Client.HTTPMethod(Method, FullUrl, RespStream, []);
      RespCode := Client.ResponseStatusCode;
      if RespStream.Size > 0 then
      begin
        SetString(Raw, PAnsiChar(RespStream.Memory), RespStream.Size);
        RespBody := string(Raw);
      end;
      Result := (RespCode >= 200) and (RespCode < 300);
      if not Result then
        ErrMsg := ExtractGitHubErrorMessage(RespBody, RespCode);
    except
      on E: Exception do
      begin
        RespCode := Client.ResponseStatusCode;
        ErrMsg := E.Message;
        Result := False;
      end;
    end;
  finally
    Client.RequestBody := nil;
    RespStream.Free;
    Client.Free;
  end;
end;

function GitHubJsonRequest(const Method, ApiPath, Token: string;
  ReqObj: TJSONObject; out RespCode: Integer; out RespJson: TJSONData;
  out ErrMsg: string): Boolean;
var
  JsonStr, RespBody: string;
  ReqStream: TStringStream;
begin
  RespJson := nil;
  ReqStream := nil;
  try
    if Assigned(ReqObj) then
    begin
      JsonStr := ReqObj.AsJSON;
      ReqStream := TStringStream.Create(JsonStr);
    end;
    Result := GitHubRequest(Method, GITHUB_API_BASE + ApiPath, Token,
      'application/json; charset=utf-8', ReqStream, RespCode, RespBody, ErrMsg);
    if Trim(RespBody) <> '' then
    begin
      try
        RespJson := GetJSON(RespBody);
      except
        RespJson := nil;
      end;
    end;
  finally
    ReqStream.Free;
  end;
end;

function TestGitHubConnection(const Token, Owner, Repo: string;
  out Login, DefaultBranch, LatestTag, ErrMsg: string): Boolean;
var
  Code: Integer;
  Data: TJSONData;
  Perms: TJSONObject;
begin
  Result := False;
  Login := '';
  DefaultBranch := '';
  LatestTag := '';
  ErrMsg := '';
  if Trim(Token) = '' then
  begin
    ErrMsg := 'No GitHub token is configured.';
    Exit;
  end;

  if not GitHubJsonRequest('GET', '/user', Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if Assigned(Data) and (Data.JSONType = jtObject) then
      Login := TJSONObject(Data).Get('login', '');
  finally
    Data.Free;
  end;

  if (Owner = '') or (Repo = '') then
  begin
    Result := True;
    Exit;
  end;

  if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo, Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if Assigned(Data) and (Data.JSONType = jtObject) then
    begin
      DefaultBranch := TJSONObject(Data).Get('default_branch', 'main');
      Perms := TJSONObject(Data).Get('permissions', TJSONObject(nil));
      if Assigned(Perms) and (not Perms.Get('push', True)) then
      begin
        ErrMsg := Format('Signed in as "%s", but this account does not have write (push) access to %s/%s.',
          [Login, Owner, Repo]);
        Exit;
      end;
    end;
  finally
    Data.Free;
  end;

  if GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo + '/releases/latest',
       Token, nil, Code, Data, ErrMsg) then
  begin
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
        LatestTag := TJSONObject(Data).Get('tag_name', '');
    finally
      Data.Free;
    end;
  end
  else
  begin
    Data.Free;
    if Code = 404 then
    begin
      LatestTag := '(none yet)';
      ErrMsg := '';
    end
    else
      Exit;
  end;
  Result := True;
end;

{ --------------------------------------------- Release Asset Upload Engine -- }

function CreateOrLoadRelease(const Token, Owner, Repo, RequestedTag, ReleaseNotes: string;
  Progress: TGitHubPublishProgressProc; out ReleaseId: Int64; out FinalTag, ReleaseUrl: string;
  out AssetsArray: TJSONArray; out ErrMsg: string): Boolean;
var
  Code: Integer;
  Data: TJSONData;
  Obj, ReqObj: TJSONObject;
  TagToCreate, NotesText: string;

  procedure ExtractReleaseInfo(Src: TJSONData);
  var
    A: TJSONArray;
  begin
    Obj := TJSONObject(Src);
    ReleaseId := Obj.Get('id', Int64(0));
    FinalTag := Obj.Get('tag_name', '');
    ReleaseUrl := Obj.Get('html_url', '');
    A := Obj.Get('assets', TJSONArray(nil));
    if Assigned(A) then
      AssetsArray := TJSONArray(A.Clone)
    else
      AssetsArray := TJSONArray.Create;
  end;

begin
  Result := False;
  ReleaseId := 0;
  FinalTag := '';
  ReleaseUrl := '';
  AssetsArray := nil;
  ErrMsg := '';

  if RequestedTag = '' then
  begin
    if GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo + '/releases/latest',
         Token, nil, Code, Data, ErrMsg) then
    begin
      try
        if Assigned(Data) and (Data.JSONType = jtObject) then
        begin
          ExtractReleaseInfo(Data);
          Exit(True);
        end;
      finally
        Data.Free;
      end;
    end
    else
    begin
      Data.Free;
      if Code <> 404 then Exit(False);
    end;
    TagToCreate := FormatDateTime('yyyy.mm.dd', Now);
  end
  else
  begin
    if GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo + '/releases/tags/' +
         EncodeURLElement(RequestedTag), Token, nil, Code, Data, ErrMsg) then
    begin
      try
        if Assigned(Data) and (Data.JSONType = jtObject) then
        begin
          ExtractReleaseInfo(Data);
          Exit(True);
        end;
      finally
        Data.Free;
      end;
    end
    else
    begin
      Data.Free;
      if Code <> 404 then Exit(False);
    end;
    TagToCreate := RequestedTag;
  end;

  if Assigned(Progress) then
    Progress('Creating release "' + TagToCreate + '" on ' + Owner + '/' + Repo + '...');

  NotesText := Trim(ReleaseNotes);
  if NotesText = '' then
    NotesText := 'Published from The Bible Maker.';

  ReqObj := TJSONObject.Create;
  try
    ReqObj.Add('tag_name', TagToCreate);
    ReqObj.Add('name', TagToCreate);
    ReqObj.Add('body', NotesText);
    ReqObj.Add('draft', False);
    ReqObj.Add('prerelease', False);
    if not GitHubJsonRequest('POST', '/repos/' + Owner + '/' + Repo + '/releases',
         Token, ReqObj, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit(False);
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
      begin
        ExtractReleaseInfo(Data);
        Result := True;
      end
      else
        ErrMsg := 'Unexpected JSON response when creating release.';
    finally
      Data.Free;
    end;
  finally
    ReqObj.Free;
  end;
end;

function UploadReleaseAssets(const Token, Owner, Repo, RequestedTag, ReleaseNotes: string;
  Files: TStrings; Progress: TGitHubPublishProgressProc;
  out FinalTag, ReleaseUrl, ErrMsg: string): Boolean;
var
  ReleaseId, AssetId: Int64;
  Assets: TJSONArray;
  I, J, Code: Integer;
  FilePath, AssetName, ExistingName, UploadUrl, RespBody: string;
  AssetObj: TJSONObject;
  DummyData: TJSONData;
  FS: TFileStream;
begin
  Result := False;
  FinalTag := '';
  ReleaseUrl := '';
  ErrMsg := '';
  Assets := nil;

  if not CreateOrLoadRelease(Token, Owner, Repo, RequestedTag, ReleaseNotes,
       Progress, ReleaseId, FinalTag, ReleaseUrl, Assets, ErrMsg) then
    Exit;

  try
    for I := 0 to Files.Count - 1 do
    begin
      FilePath := Files[I];
      AssetName := ExtractFileName(FilePath);

      // Remove existing asset with the same filename so re-uploads replace cleanly
      if Assigned(Assets) then
      begin
        for J := 0 to Assets.Count - 1 do
        begin
          if Assets[J].JSONType <> jtObject then Continue;
          AssetObj := TJSONObject(Assets[J]);
          ExistingName := AssetObj.Get('name', '');
          if SameText(ExistingName, AssetName) then
          begin
            AssetId := AssetObj.Get('id', Int64(0));
            if AssetId > 0 then
            begin
              if Assigned(Progress) then
                Progress('Replacing existing release file: ' + AssetName + '...');
              if not GitHubJsonRequest('DELETE',
                   Format('/repos/%s/%s/releases/assets/%d', [Owner, Repo, AssetId]),
                   Token, nil, Code, DummyData, ErrMsg) then
              begin
                DummyData.Free;
                Exit(False);
              end;
              DummyData.Free;
            end;
          end;
        end;
      end;

      if Assigned(Progress) then
        Progress('Uploading ' + AssetName + ' to release ' + FinalTag + '...');

      UploadUrl := Format('%s/repos/%s/%s/releases/%d/assets?name=%s',
        [GITHUB_UPLOADS_BASE, Owner, Repo, ReleaseId, EncodeURLElement(AssetName)]);
      FS := TFileStream.Create(FilePath, fmOpenRead or fmShareDenyWrite);
      try
        if not GitHubRequest('POST', UploadUrl, Token, 'application/octet-stream',
             FS, Code, RespBody, ErrMsg) then
          Exit(False);
      finally
        FS.Free;
      end;
    end;
    Result := True;
  finally
    Assets.Free;
  end;
end;

{ ------------------------------------------ Atomic Multi-File Branch Commit -- }

function Base64EncodeFile(const FilePath: string): AnsiString;
var
  MS: TMemoryStream;
  Enc: TBase64EncodingStream;
  OutStr: TStringStream;
begin
  MS := TMemoryStream.Create;
  OutStr := TStringStream.Create('');
  try
    MS.LoadFromFile(FilePath);
    MS.Position := 0;
    Enc := TBase64EncodingStream.Create(OutStr);
    try
      if MS.Size > 0 then
        Enc.CopyFrom(MS, MS.Size);
    finally
      Enc.Free;
    end;
    Result := OutStr.DataString;
  finally
    OutStr.Free;
    MS.Free;
  end;
end;

function NormalizeRepoRelativePath(const RepoPath: string): string;
begin
  Result := StringReplace(Trim(RepoPath), '\', '/', [rfReplaceAll]);
  while (Result <> '') and (Result[1] = '/') do
    Delete(Result, 1, 1);
end;

function CommitFilesToBranch(const Token, Owner, Repo, RequestedBranch, CommitMsg: string;
  LocalPaths, RepoPaths: TStrings; Progress: TGitHubPublishProgressProc;
  out FinalBranch, CommitSha, CommitUrl, ErrMsg: string): Boolean;
var
  Code, I: Integer;
  Data: TJSONData;
  Obj, ReqObj, TreeItem: TJSONObject;
  TreeArr, ParentsArr: TJSONArray;
  HeadSha, BaseTreeSha, BlobSha, NewTreeSha, MsgToUse, B64: string;
begin
  Result := False;
  FinalBranch := Trim(RequestedBranch);
  CommitSha := '';
  CommitUrl := '';
  ErrMsg := '';

  if LocalPaths.Count = 0 then
  begin
    ErrMsg := 'No files to commit.';
    Exit;
  end;
  if LocalPaths.Count <> RepoPaths.Count then
  begin
    ErrMsg := 'Internal mismatch between local files and repository paths.';
    Exit;
  end;

  // 1. Determine default branch if blank
  if FinalBranch = '' then
  begin
    if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo,
         Token, nil, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
        FinalBranch := TJSONObject(Data).Get('default_branch', 'main')
      else
        FinalBranch := 'main';
    finally
      Data.Free;
    end;
  end;

  // 2. Get HEAD commit SHA of branch
  if not GitHubJsonRequest('GET',
       '/repos/' + Owner + '/' + Repo + '/git/ref/heads/' + EncodeURLElement(FinalBranch),
       Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if Assigned(Data) and (Data.JSONType = jtObject) then
    begin
      Obj := TJSONObject(Data).Get('object', TJSONObject(nil));
      if Assigned(Obj) then
        HeadSha := Obj.Get('sha', '');
    end;
  finally
    Data.Free;
  end;
  if HeadSha = '' then
  begin
    ErrMsg := Format('Could not resolve branch "%s" on %s/%s.', [FinalBranch, Owner, Repo]);
    Exit;
  end;

  // 3. Get base tree SHA from HEAD commit
  if not GitHubJsonRequest('GET',
       '/repos/' + Owner + '/' + Repo + '/git/commits/' + HeadSha,
       Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if Assigned(Data) and (Data.JSONType = jtObject) then
    begin
      Obj := TJSONObject(Data).Get('tree', TJSONObject(nil));
      if Assigned(Obj) then
        BaseTreeSha := Obj.Get('sha', '');
    end;
  finally
    Data.Free;
  end;
  if BaseTreeSha = '' then
  begin
    ErrMsg := 'Could not read base tree SHA from HEAD commit.';
    Exit;
  end;

  // 4. Create blobs for each file and assemble tree
  TreeArr := TJSONArray.Create;
  try
    for I := 0 to LocalPaths.Count - 1 do
    begin
      if Assigned(Progress) then
        Progress('Uploading ' + ExtractFileName(LocalPaths[I]) + ' to ' +
          Owner + '/' + Repo + ' (' + FinalBranch + ')...');

      B64 := Base64EncodeFile(LocalPaths[I]);
      ReqObj := TJSONObject.Create;
      try
        ReqObj.Add('content', B64);
        ReqObj.Add('encoding', 'base64');
        if not GitHubJsonRequest('POST', '/repos/' + Owner + '/' + Repo + '/git/blobs',
             Token, ReqObj, Code, Data, ErrMsg) then
        begin
          Data.Free;
          Exit;
        end;
        try
          BlobSha := '';
          if Assigned(Data) and (Data.JSONType = jtObject) then
            BlobSha := TJSONObject(Data).Get('sha', '');
        finally
          Data.Free;
        end;
      finally
        ReqObj.Free;
      end;
      if BlobSha = '' then
      begin
        ErrMsg := 'GitHub did not return a blob SHA for ' + RepoPaths[I];
        Exit;
      end;

      TreeItem := TJSONObject.Create;
      TreeItem.Add('path', NormalizeRepoRelativePath(RepoPaths[I]));
      TreeItem.Add('mode', '100644');
      TreeItem.Add('type', 'blob');
      TreeItem.Add('sha', BlobSha);
      TreeArr.Add(TreeItem);
    end;

    // 5. Create new tree
    ReqObj := TJSONObject.Create;
    try
      ReqObj.Add('base_tree', BaseTreeSha);
      ReqObj.Add('tree', TreeArr);
      TreeArr := nil; // owned by ReqObj now
      if not GitHubJsonRequest('POST', '/repos/' + Owner + '/' + Repo + '/git/trees',
           Token, ReqObj, Code, Data, ErrMsg) then
      begin
        Data.Free;
        Exit;
      end;
      try
        NewTreeSha := '';
        if Assigned(Data) and (Data.JSONType = jtObject) then
          NewTreeSha := TJSONObject(Data).Get('sha', '');
      finally
        Data.Free;
      end;
    finally
      ReqObj.Free;
    end;
  finally
    TreeArr.Free;
  end;

  if NewTreeSha = '' then
  begin
    ErrMsg := 'GitHub did not return a new tree SHA.';
    Exit;
  end;

  // 6. Create commit
  MsgToUse := Trim(CommitMsg);
  if MsgToUse = '' then
    MsgToUse := 'Update module from The Bible Maker';

  ReqObj := TJSONObject.Create;
  try
    ReqObj.Add('message', MsgToUse);
    ReqObj.Add('tree', NewTreeSha);
    ParentsArr := TJSONArray.Create;
    ParentsArr.Add(HeadSha);
    ReqObj.Add('parents', ParentsArr);
    if not GitHubJsonRequest('POST', '/repos/' + Owner + '/' + Repo + '/git/commits',
         Token, ReqObj, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
      begin
        CommitSha := TJSONObject(Data).Get('sha', '');
        CommitUrl := TJSONObject(Data).Get('html_url', '');
      end;
    finally
      Data.Free;
    end;
  finally
    ReqObj.Free;
  end;
  if CommitSha = '' then
  begin
    ErrMsg := 'GitHub did not return a commit SHA.';
    Exit;
  end;

  // 7. Advance branch ref
  ReqObj := TJSONObject.Create;
  try
    ReqObj.Add('sha', CommitSha);
    ReqObj.Add('force', False);
    if not GitHubJsonRequest('PATCH',
         '/repos/' + Owner + '/' + Repo + '/git/refs/heads/' + EncodeURLElement(FinalBranch),
         Token, ReqObj, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    Data.Free;
  finally
    ReqObj.Free;
  end;

  if CommitUrl = '' then
    CommitUrl := Format('https://github.com/%s/%s/commit/%s', [Owner, Repo, CommitSha]);
  Result := True;
end;

{ -------------------------------------------------- Project Export Staging -- }

function BuildSavedDestinationOptions(Project: TProject;
  UseInactiveDestination: Boolean): TOpcoesExportacao;
  function ReadOpt(const BaseKey: string): Boolean;
  var
    Raw: string;
  begin
    if UseInactiveDestination then
    begin
      Raw := Trim(Project.GetInfo(BaseKey + DEST_INACTIVE_SUFFIX));
      if Raw <> '' then
        Exit(StrToBoolDefault(Raw, False));
    end;
    Result := StrToBoolDefault(Project.GetInfo(BaseKey), False);
  end;
begin
  Result := [];
  if ReadOpt('opcoes.exportar.na.como.italicos') then
    Include(Result, oeExportarNAComoItalicos);
  if ReadOpt('opcoes.exportar.comentarios') then
    Include(Result, oeExportarComentarios);
  if ReadOpt('opcoes.exportar.morfologia') then
    Include(Result, oeExportarMorfologia);
  if ReadOpt('opcoes.exportar.strongs.reutilizados') then
    Include(Result, oeStrongsReutilizados);
  if ReadOpt('opcoes.exportar.strongs.nao.traduzidos') then
    Include(Result, oeStrongsNaoTraduzidos);
end;

function RunSingleExport(Project: TProject; Kind: TGitHubTextKind;
  const FileName: string; ProgressBar: TProgressBar;
  const Opts: TOpcoesExportacao; UseInactiveDestination: Boolean;
  out ErrMsg: string): Boolean;
var
  Res: TExportResult;
begin
  ErrMsg := '';
  case Kind of
    ghtDestinationTagged:
      Res := Project.ExportDestinationTextWithStrongs(FileName, ProgressBar, Opts,
        UseInactiveDestination);
    ghtInterlinearSource:
      Res := Project.ExportInterlinearText(FileName, ProgressBar, []);
    ghtSourcePlain:
      Res := Project.ExportPlainSourceText(FileName, ProgressBar);
  else
    Res := Project.ExportDestinationTextWithStrongs(FileName, ProgressBar, Opts,
      UseInactiveDestination);
  end;
  Result := Res.Status <> esFailed;
  if not Result then
    ErrMsg := Res.ErrorMessage;
end;

function FetchGitHubRepoReadme(const Token, Owner, Repo: string;
  out ReadmeText, ErrMsg: string): Boolean;
var
  Code: Integer;
  Data: TJSONData;
  Obj: TJSONObject;
  Enc, B64, CleanB64: string;
  I: Integer;
begin
  Result := False;
  ReadmeText := '';
  ErrMsg := '';
  if (Trim(Owner) = '') or (Trim(Repo) = '') then
  begin
    ErrMsg := 'Invalid GitHub repository.';
    Exit;
  end;

  if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo + '/readme',
       Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if (not Assigned(Data)) or (Data.JSONType <> jtObject) then
    begin
      ErrMsg := 'Unexpected GitHub README response.';
      Exit;
    end;
    Obj := TJSONObject(Data);
    Enc := LowerCase(Trim(Obj.Get('encoding', '')));
    B64 := Obj.Get('content', '');
    if (Enc = 'base64') and (B64 <> '') then
    begin
      CleanB64 := '';
      for I := 1 to Length(B64) do
        if not (B64[I] in [#10, #13, ' ', #9]) then
          CleanB64 := CleanB64 + B64[I];
      ReadmeText := DecodeStringBase64(CleanB64);
      Result := True;
    end
    else if B64 <> '' then
    begin
      ReadmeText := B64;
      Result := True;
    end
    else
      ErrMsg := 'Repository README is empty.';
  finally
    Data.Free;
  end;
end;

function NormalizeReadmeToAboutHtml(const RawReadme: string): string;
var
  S: string;
begin
  S := Trim(RawReadme);
  if S = '' then Exit('');
  // Strip UTF-8 BOM if present
  if (Length(S) >= 3) and (S[1] = #$EF) and (S[2] = #$BB) and (S[3] = #$BF) then
    Delete(S, 1, 3);
  S := StringReplace(S, #13#10, ' ', [rfReplaceAll]);
  S := StringReplace(S, #13, ' ', [rfReplaceAll]);
  S := StringReplace(S, #10, ' ', [rfReplaceAll]);
  while Pos('  ', S) > 0 do
    S := StringReplace(S, '  ', ' ', [rfReplaceAll]);
  S := StringReplace(S, '> <', '><', [rfReplaceAll]);
  Result := Trim(S);
end;

function UpsertAboutInProperties(const Props, AboutHtml: string): string;
var
  Lines: TStringList;
  I: Integer;
  Found: Boolean;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := Props;
    Found := False;
    for I := 0 to Lines.Count - 1 do
    begin
      if AnsiStartsText('about=', TrimLeft(Lines[I])) then
      begin
        while (Lines[I] <> '') and (Lines[I][Length(Lines[I])] = '\') and (I + 1 < Lines.Count) do
          Lines.Delete(I + 1);
        Lines[I] := 'about=' + AboutHtml;
        Found := True;
        Break;
      end;
    end;
    if not Found then
      Lines.Add('about=' + AboutHtml);
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

function ExportProjectFilesForGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; const OutDir: string;
  ProgressBar: TProgressBar; ExportedFiles: TStrings;
  out TheWordFile, ErrMsg: string;
  UseInactiveDestination: Boolean): Boolean;
var
  Base, Ext, FPath, Owner, Repo, RawReadme, AboutHtml, ReadmeErr, PropKey: string;
  Opts: TOpcoesExportacao;
begin
  Result := False;
  TheWordFile := '';
  ErrMsg := '';
  ExportedFiles.Clear;

  if not Assigned(Project) then
  begin
    ErrMsg := 'No project is open.';
    Exit;
  end;

  if Link.SyncAboutFromReadme and ParseGitHubOwnerRepo(Link.RepoUrl, Owner, Repo) then
  begin
    if FetchGitHubRepoReadme(Token, Owner, Repo, RawReadme, ReadmeErr) then
    begin
      AboutHtml := NormalizeReadmeToAboutHtml(RawReadme);
      if AboutHtml <> '' then
      begin
        if Link.TextKind = ghtDestinationTagged then
        begin
          if UseInactiveDestination then
            PropKey := 'propriedades.referencia1'
          else
            PropKey := 'propriedades.destino';
        end
        else
          PropKey := 'propriedades.origem';
        Project.SetInfo(PropKey, UpsertAboutInProperties(Project.GetInfo(PropKey), AboutHtml));
      end;
    end;
  end;

  Base := Trim(Link.BaseFileName);
  if Base = '' then
    Base := DefaultBaseNameForProject(Project);
  Ext := ScopeTheWordExtension(Project.Escopo);
  Opts := BuildSavedDestinationOptions(Project, UseInactiveDestination);
  ForceDirectories(OutDir);

  if Link.PublishTheWord or Link.TimotheosEnabled then
  begin
    FPath := IncludeTrailingPathDelimiter(OutDir) + Base + Ext;
    if not RunSingleExport(Project, Link.TextKind, FPath, ProgressBar, Opts,
         UseInactiveDestination, ErrMsg) then
      Exit;
    TheWordFile := FPath;
    if Link.PublishTheWord then
      ExportedFiles.Add(FPath);
  end;

  if Link.PublishUSFMZip then
  begin
    FPath := IncludeTrailingPathDelimiter(OutDir) + Base + '.usfm.zip';
    if not RunSingleExport(Project, Link.TextKind, FPath, ProgressBar, Opts,
         UseInactiveDestination, ErrMsg) then
      Exit;
    ExportedFiles.Add(FPath);
  end;

  if Link.PublishESwordBbli then
  begin
    FPath := IncludeTrailingPathDelimiter(OutDir) + Base + '.bbli';
    if not RunSingleExport(Project, Link.TextKind, FPath, ProgressBar, Opts,
         UseInactiveDestination, ErrMsg) then
      Exit;
    ExportedFiles.Add(FPath);
  end;

  if (ExportedFiles.Count = 0) and (not Link.TimotheosEnabled) then
  begin
    ErrMsg := 'Select at least one export format or enable Timotheos publishing.';
    Exit;
  end;

  Result := True;
end;

function PublishToGitHub(const Token: string; const Link: TGitHubProjectLink;
  ExportedFiles: TStrings; const TheWordFile, CommitMessage: string;
  Progress: TGitHubPublishProgressProc; out ResultSummary, ErrMsg: string): Boolean;
var
  Owner, Repo, TimOwner, TimRepo: string;
  FinalTag, ReleaseUrl, FinalBranch, CommitSha, CommitUrl: string;
  TimBranch, TimSha, TimUrl, TimMsg: string;
  RepoPaths, TimLocal, TimRemote: TStringList;
  Folder, RelPath, BaseMsg: string;
  I: Integer;
  SummaryParts: TStringList;
begin
  Result := False;
  ResultSummary := '';
  ErrMsg := '';

  if Trim(Token) = '' then
  begin
    ErrMsg := 'No GitHub token is configured. Go to the GitHub Connection tab to sign in.';
    Exit;
  end;

  SummaryParts := TStringList.Create;
  try
    if Link.UpdateRelease or Link.CommitToBranch then
    begin
      if not ParseGitHubOwnerRepo(Link.RepoUrl, Owner, Repo) then
      begin
        ErrMsg := 'Invalid project GitHub repository URL: ' + Link.RepoUrl;
        Exit;
      end;

      if Link.UpdateRelease and (ExportedFiles.Count > 0) then
      begin
        if not UploadReleaseAssets(Token, Owner, Repo, Link.ReleaseTag,
             CommitMessage, ExportedFiles, Progress, FinalTag, ReleaseUrl, ErrMsg) then
          Exit;
        SummaryParts.Add('Release ' + FinalTag + ': ' + ReleaseUrl);
      end;

      if Link.CommitToBranch and (ExportedFiles.Count > 0) then
      begin
        RepoPaths := TStringList.Create;
        try
          Folder := NormalizeRepoRelativePath(Link.BranchFolder);
          for I := 0 to ExportedFiles.Count - 1 do
          begin
            if Folder <> '' then
              RelPath := Folder + '/' + ExtractFileName(ExportedFiles[I])
            else
              RelPath := ExtractFileName(ExportedFiles[I]);
            RepoPaths.Add(RelPath);
          end;
          BaseMsg := Trim(CommitMessage);
          if BaseMsg = '' then
            BaseMsg := 'Update ' + Trim(Link.BaseFileName) + ' from The Bible Maker';
          if not CommitFilesToBranch(Token, Owner, Repo, Link.BranchName, BaseMsg,
               ExportedFiles, RepoPaths, Progress, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
            Exit;
          SummaryParts.Add('Branch ' + FinalBranch + ': ' + CommitUrl);
        finally
          RepoPaths.Free;
        end;
      end;
    end;

    if Link.TimotheosEnabled then
    begin
      if (TheWordFile = '') or (not FileExists(TheWordFile)) then
      begin
        ErrMsg := 'Internal error: missing exported theWord Bible file for Timotheos.';
        Exit;
      end;
      if not ParseGitHubOwnerRepo(Link.TimotheosRepoUrl, TimOwner, TimRepo) then
      begin
        ErrMsg := 'Invalid Timotheos repository URL: ' + Link.TimotheosRepoUrl;
        Exit;
      end;

      TimLocal := TStringList.Create;
      TimRemote := TStringList.Create;
      try
        TimLocal.Add(TheWordFile);
        RelPath := NormalizeRepoRelativePath(Link.TimotheosFilePath);
        if RelPath = '' then
          RelPath := GITHUB_DEFAULT_TIMOTHEOS_PATH;
        TimRemote.Add(RelPath);

        TimMsg := Trim(CommitMessage);
        if TimMsg = '' then
          TimMsg := 'Update bundled Bible (' + ExtractFileName(TheWordFile) + ') from The Bible Maker';
        if Link.TimotheosSkipCI and (Pos('[skip ci]', LowerCase(TimMsg)) = 0) then
          TimMsg := TimMsg + ' [skip ci]';

        if not CommitFilesToBranch(Token, TimOwner, TimRepo, Link.TimotheosBranch,
             TimMsg, TimLocal, TimRemote, Progress, TimBranch, TimSha, TimUrl, ErrMsg) then
          Exit;
        SummaryParts.Add('Timotheos (' + TimBranch + '): ' + TimUrl);
      finally
        TimLocal.Free;
        TimRemote.Free;
      end;
    end;

    if SummaryParts.Count = 0 then
    begin
      ErrMsg := 'No publishing target was enabled (Release, Branch commit, or Timotheos).';
      Exit;
    end;

    ResultSummary := SummaryParts.Text;
    Result := True;
  finally
    SummaryParts.Free;
  end;
end;

{ ---------------------------------------------- Single-Book Plain Text Commit }

function ProjectVersificationOrDefault(Project: TProject): TBibleVersification;
begin
  if Assigned(Project) then
    Result := Project.Versification
  else
    Result := bvKJV;
end;

function BookSortRankForVersification(BookID: Integer;
  Versification: TBibleVersification): Integer;
var
  Idx: Integer;
begin
  if IsProfileVersification(Versification) then
  begin
    Idx := ProfileBookOrderIndex(Versification, BookID);
    if Idx >= 0 then
      Exit(Idx + 1);
    if (BookID >= 40) and (BookID <= 66) then
      Exit(100 + BookID);
    Exit(200 + BookID);
  end;
  Result := BookID;
end;

function FormatProjectChapterLabel(BookID, Chapter: Integer;
  Versification: TBibleVersification): string;
begin
  if IsProfileOTBook(Versification, BookID) then
    Result := ProfileChapterLabel(Versification, BookID, Chapter)
  else
    Result := IntToStr(Chapter);
end;

function FormatProjectVerseLabel(BookID, Chapter, VerseIndex: Integer;
  Versification: TBibleVersification): string;
begin
  if IsProfileOTBook(Versification, BookID) then
    Result := ProfileVerseLabel(Versification, BookID, Chapter, VerseIndex)
  else
    Result := IntToStr(VerseIndex);
end;

function BookAbbreviationByID(BookID: Integer; const FallbackName: string;
  Versification: TBibleVersification): string;
const
  CanonicalAbbrevs: array[1..66] of string = (
    'Gen', 'Exod', 'Lev', 'Num', 'Deut', 'Josh', 'Judg', 'Ruth',
    '1Sam', '2Sam', '1Kgs', '2Kgs', '1Chr', '2Chr', 'Ezra', 'Neh',
    'Esth', 'Job', 'Ps', 'Prov', 'Eccl', 'Song', 'Isa', 'Jer',
    'Lam', 'Ezek', 'Dan', 'Hos', 'Joel', 'Amos', 'Obad', 'Jonah',
    'Mic', 'Nah', 'Hab', 'Zeph', 'Hag', 'Zech', 'Mal',
    'Matt', 'Mark', 'Luke', 'John', 'Acts', 'Rom', '1Cor', '2Cor',
    'Gal', 'Eph', 'Phil', 'Col', '1Thess', '2Thess', '1Tim', '2Tim',
    'Titus', 'Phlm', 'Heb', 'Jas', '1Pet', '2Pet', '1John', '2John',
    '3John', 'Jude', 'Rev'
  );
begin
  if IsProfileVersification(Versification) then
  begin
    case BookID of
      9: Exit('1Kgdms');
      10: Exit('2Kgdms');
      11: Exit('3Kgdms');
      12: Exit('4Kgdms');
      13: Exit('1Par');
      14: Exit('2Par');
      15: Exit('2Esd');
    end;
  end;
  if (BookID >= 1) and (BookID <= 66) then
    Exit(CanonicalAbbrevs[BookID]);
  case BookID of
    67: Result := '1Esd';
    68: Result := '2Esd';
    69: Result := 'Tob';
    70: Result := 'Jdt';
    71: Result := '1Macc';
    72: Result := '2Macc';
    73: Result := '3Macc';
    74: Result := '4Macc';
    75: Result := 'PrMan';
    76: Result := 'Wis';
    77: Result := 'Sir';
    78: Result := 'Bar';
    79: Result := 'EpJer';
    80: Result := 'PrAzar';
    81: Result := 'Sus';
    82: Result := 'Bel';
    83: Result := 'AddEsth';
    84: Result := 'Ps151';
    85: Result := 'PsSol';
    86: Result := 'Odes';
    87: Result := 'Laod';
  else
    Result := Trim(FallbackName);
    if Result = '' then
      Result := 'Book' + IntToStr(BookID);
  end;
end;

function DefaultBookNameByID(BookID: Integer;
  Versification: TBibleVersification): string;
begin
  if IsProfileOTBook(Versification, BookID) then
    Exit(ProfileBookName(Versification, BookID));
  if BookID >= FIRST_APOCRYPHA_BOOK then
    Exit(DefaultApocryphaBookName(BookID));
  case BookID of
    1: Result := 'Genesis';
    2: Result := 'Exodus';
    3: Result := 'Leviticus';
    4: Result := 'Numbers';
    5: Result := 'Deuteronomy';
    6: Result := 'Joshua';
    7: Result := 'Judges';
    8: Result := 'Ruth';
    9: Result := '1 Samuel';
    10: Result := '2 Samuel';
    11: Result := '1 Kings';
    12: Result := '2 Kings';
    13: Result := '1 Chronicles';
    14: Result := '2 Chronicles';
    15: Result := 'Ezra';
    16: Result := 'Nehemiah';
    17: Result := 'Esther';
    18: Result := 'Job';
    19: Result := 'Psalms';
    20: Result := 'Proverbs';
    21: Result := 'Ecclesiastes';
    22: Result := 'Song of Solomon';
    23: Result := 'Isaiah';
    24: Result := 'Jeremiah';
    25: Result := 'Lamentations';
    26: Result := 'Ezekiel';
    27: Result := 'Daniel';
    28: Result := 'Hosea';
    29: Result := 'Joel';
    30: Result := 'Amos';
    31: Result := 'Obadiah';
    32: Result := 'Jonah';
    33: Result := 'Micah';
    34: Result := 'Nahum';
    35: Result := 'Habakkuk';
    36: Result := 'Zephaniah';
    37: Result := 'Haggai';
    38: Result := 'Zechariah';
    39: Result := 'Malachi';
    40: Result := 'Matthew';
    41: Result := 'Mark';
    42: Result := 'Luke';
    43: Result := 'John';
    44: Result := 'Acts';
    45: Result := 'Romans';
    46: Result := '1 Corinthians';
    47: Result := '2 Corinthians';
    48: Result := 'Galatians';
    49: Result := 'Ephesians';
    50: Result := 'Philippians';
    51: Result := 'Colossians';
    52: Result := '1 Thessalonians';
    53: Result := '2 Thessalonians';
    54: Result := '1 Timothy';
    55: Result := '2 Timothy';
    56: Result := 'Titus';
    57: Result := 'Philemon';
    58: Result := 'Hebrews';
    59: Result := 'James';
    60: Result := '1 Peter';
    61: Result := '2 Peter';
    62: Result := '1 John';
    63: Result := '2 John';
    64: Result := '3 John';
    65: Result := 'Jude';
    66: Result := 'Revelation';
    67: Result := 'Tobit';
    68: Result := 'Judith';
    69: Result := 'Additions to Esther';
    70: Result := 'Wisdom';
    71: Result := 'Sirach';
    72: Result := 'Baruch';
    73: Result := 'Letter of Jeremiah';
    74: Result := 'Prayer of Azariah';
    75: Result := 'Susanna';
    76: Result := 'Bel and the Dragon';
    77: Result := '1 Maccabees';
    78: Result := '2 Maccabees';
    79: Result := '1 Esdras';
    80: Result := 'Prayer of Manasseh';
    81: Result := 'Psalm 151';
    82: Result := '3 Maccabees';
    83: Result := '2 Esdras';
    84: Result := '4 Maccabees';
    85: Result := 'Odes';
    86: Result := 'Psalms of Solomon';
  else
    Result := 'Book ' + IntToStr(BookID);
  end;
end;

function ResolveProjectBookName(Project: TProject; BookID: Integer): string;
begin
  Result := '';
  if Assigned(Project) and (BookID > 0) then
    Result := Trim(Project.TreeBookName(BookID));
  if Result = '' then
    Result := DefaultBookNameByID(BookID, ProjectVersificationOrDefault(Project));
end;

function NormalizeBookLookupKey(const Raw: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(Raw) do
  begin
    C := Raw[I];
    if C in ['A'..'Z'] then
      Result := Result + Chr(Ord(C) + 32)
    else if C in ['a'..'z', '0'..'9'] then
      Result := Result + C;
  end;
end;

function TryResolveBookIDFromToken(const Token: string; out BookID: Integer;
  Versification: TBibleVersification): Boolean;
var
  K: string;
  I: Integer;
begin
  Result := False;
  BookID := 0;
  K := NormalizeBookLookupKey(Token);
  if K = '' then
    Exit;

  if IsProfileVersification(Versification) then
  begin
    if (K = '1kgdms') or (K = '1kingdoms') or (K = '1kdm') then begin BookID := 9; Exit(True); end
    else if (K = '2kgdms') or (K = '2kingdoms') or (K = '2kdm') then begin BookID := 10; Exit(True); end
    else if (K = '3kgdms') or (K = '3kingdoms') or (K = '3kdm') then begin BookID := 11; Exit(True); end
    else if (K = '4kgdms') or (K = '4kingdoms') or (K = '4kdm') then begin BookID := 12; Exit(True); end
    else if (K = '1par') or (K = '1paralipomenon') then begin BookID := 13; Exit(True); end
    else if (K = '2par') or (K = '2paralipomenon') then begin BookID := 14; Exit(True); end
    else if (K = '2esd') or (K = '2esdras') then begin BookID := 15; Exit(True); end;
  end;

  for I := 1 to 87 do
    if NormalizeBookLookupKey(BookAbbreviationByID(I, '', Versification)) = K then
    begin
      BookID := I;
      Exit(True);
    end;

  if (K = 'gen') or (K = 'ge') or (K = 'gn') or (K = 'genesis') then BookID := 1
  else if (K = 'exo') or (K = 'ex') or (K = 'exod') or (K = 'exodus') then BookID := 2
  else if (K = 'lev') or (K = 'le') or (K = 'lv') or (K = 'leviticus') then BookID := 3
  else if (K = 'num') or (K = 'nu') or (K = 'nm') or (K = 'nb') or (K = 'numbers') then BookID := 4
  else if (K = 'deu') or (K = 'deut') or (K = 'dt') or (K = 'deuteronomy') then BookID := 5
  else if (K = 'jos') or (K = 'josh') or (K = 'joshua') then BookID := 6
  else if (K = 'jdg') or (K = 'judg') or (K = 'jg') or (K = 'judges') then BookID := 7
  else if (K = 'rut') or (K = 'ruth') or (K = 'ru') then BookID := 8
  else if (K = '1sa') or (K = '1sam') or (K = '1sm') or (K = '1samuel') then BookID := 9
  else if (K = '2sa') or (K = '2sam') or (K = '2sm') or (K = '2samuel') then BookID := 10
  else if (K = '1ki') or (K = '1kgs') or (K = '1kg') or (K = '1kings') then BookID := 11
  else if (K = '2ki') or (K = '2kgs') or (K = '2kg') or (K = '2kings') then BookID := 12
  else if (K = '1ch') or (K = '1chr') or (K = '1chron') or (K = '1chronicles') then BookID := 13
  else if (K = '2ch') or (K = '2chr') or (K = '2chron') or (K = '2chronicles') then BookID := 14
  else if (K = 'ezr') or (K = 'ezra') then BookID := 15
  else if (K = 'neh') or (K = 'nehemiah') then BookID := 16
  else if (K = 'est') or (K = 'esth') or (K = 'esther') then BookID := 17
  else if (K = 'job') or (K = 'jb') or (K = 'iob') then BookID := 18
  else if (K = 'ps') or (K = 'psa') or (K = 'psm') or (K = 'psalm') or (K = 'psalms') then BookID := 19
  else if (K = 'pro') or (K = 'prov') or (K = 'pr') or (K = 'proverbs') then BookID := 20
  else if (K = 'ecc') or (K = 'eccl') or (K = 'eccles') or (K = 'ecclesiastes') or (K = 'qoh') then BookID := 21
  else if (K = 'sng') or (K = 'song') or (K = 'sos') or (K = 'cant') or (K = 'songofsongs') or (K = 'songofsolomon') then BookID := 22
  else if (K = 'isa') or (K = 'is') or (K = 'isaiah') or (K = 'esaias') then BookID := 23
  else if (K = 'jer') or (K = 'je') or (K = 'jeremiah') or (K = 'ieremias') then BookID := 24
  else if (K = 'lam') or (K = 'la') or (K = 'lamentations') then BookID := 25
  else if (K = 'ezk') or (K = 'eze') or (K = 'ezek') or (K = 'ezekiel') then BookID := 26
  else if (K = 'dan') or (K = 'da') or (K = 'dn') or (K = 'daniel') then BookID := 27
  else if (K = 'hos') or (K = 'ho') or (K = 'hosea') then BookID := 28
  else if (K = 'jol') or (K = 'joe') or (K = 'joel') then BookID := 29
  else if (K = 'amo') or (K = 'am') or (K = 'amos') then BookID := 30
  else if (K = 'oba') or (K = 'ob') or (K = 'obad') or (K = 'obadiah') then BookID := 31
  else if (K = 'jon') or (K = 'jnh') or (K = 'jonah') then BookID := 32
  else if (K = 'mic') or (K = 'mi') or (K = 'micah') then BookID := 33
  else if (K = 'nam') or (K = 'nah') or (K = 'na') or (K = 'nahum') then BookID := 34
  else if (K = 'hab') or (K = 'hb') or (K = 'habakkuk') then BookID := 35
  else if (K = 'zep') or (K = 'zeph') or (K = 'zp') or (K = 'zephaniah') then BookID := 36
  else if (K = 'hag') or (K = 'hg') or (K = 'haggai') then BookID := 37
  else if (K = 'zec') or (K = 'zech') or (K = 'zc') or (K = 'zechariah') then BookID := 38
  else if (K = 'mal') or (K = 'ml') or (K = 'malachi') then BookID := 39
  else if (K = 'mat') or (K = 'matt') or (K = 'mt') or (K = 'matthew') then BookID := 40
  else if (K = 'mrk') or (K = 'mar') or (K = 'mark') or (K = 'mk') then BookID := 41
  else if (K = 'luk') or (K = 'luke') or (K = 'lk') then BookID := 42
  else if (K = 'jhn') or (K = 'joh') or (K = 'john') or (K = 'jn') then BookID := 43
  else if (K = 'act') or (K = 'acts') or (K = 'ac') then BookID := 44
  else if (K = 'rom') or (K = 'ro') or (K = 'rm') or (K = 'romans') then BookID := 45
  else if (K = '1co') or (K = '1cor') or (K = '1corinthians') then BookID := 46
  else if (K = '2co') or (K = '2cor') or (K = '2corinthians') then BookID := 47
  else if (K = 'gal') or (K = 'ga') or (K = 'galatians') then BookID := 48
  else if (K = 'eph') or (K = 'ephesians') then BookID := 49
  else if (K = 'php') or (K = 'phil') or (K = 'philippians') then BookID := 50
  else if (K = 'col') or (K = 'colossians') then BookID := 51
  else if (K = '1th') or (K = '1thess') or (K = '1thessalonians') then BookID := 52
  else if (K = '2th') or (K = '2thess') or (K = '2thessalonians') then BookID := 53
  else if (K = '1ti') or (K = '1tim') or (K = '1timothy') then BookID := 54
  else if (K = '2ti') or (K = '2tim') or (K = '2timothy') then BookID := 55
  else if (K = 'tit') or (K = 'titus') then BookID := 56
  else if (K = 'phm') or (K = 'phlm') or (K = 'philemon') then BookID := 57
  else if (K = 'heb') or (K = 'hebrews') then BookID := 58
  else if (K = 'jas') or (K = 'jam') or (K = 'james') then BookID := 59
  else if (K = '1pe') or (K = '1pet') or (K = '1peter') or (K = '1pt') then BookID := 60
  else if (K = '2pe') or (K = '2pet') or (K = '2peter') or (K = '2pt') then BookID := 61
  else if (K = '1jn') or (K = '1joh') or (K = '1john') or (K = '1jo') then BookID := 62
  else if (K = '2jn') or (K = '2joh') or (K = '2john') or (K = '2jo') then BookID := 63
  else if (K = '3jn') or (K = '3joh') or (K = '3john') or (K = '3jo') then BookID := 64
  else if (K = 'jud') or (K = 'jude') then BookID := 65
  else if (K = 'rev') or (K = 're') or (K = 'rv') or (K = 'revelation') or (K = 'apocalypse') then BookID := 66
  else if (K = '1kgdms') or (K = '1kingdoms') then BookID := 9
  else if (K = '2kgdms') or (K = '2kingdoms') then BookID := 10
  else if (K = '3kgdms') or (K = '3kingdoms') then BookID := 11
  else if (K = '4kgdms') or (K = '4kingdoms') then BookID := 12
  else if (K = '1par') or (K = '1paralipomenon') then BookID := 13
  else if (K = '2par') or (K = '2paralipomenon') then BookID := 14
  else if (K = '1esd') or (K = '1esdras') then BookID := 67
  else if (K = '2esd') or (K = '2esdras') then BookID := 68
  else if (K = 'tob') or (K = 'tobit') then BookID := 69
  else if (K = 'jdt') or (K = 'judith') then BookID := 70
  else if (K = '1mac') or (K = '1macc') or (K = '1maccabees') then BookID := 71
  else if (K = '2mac') or (K = '2macc') or (K = '2maccabees') then BookID := 72
  else if (K = '3mac') or (K = '3macc') or (K = '3maccabees') then BookID := 73
  else if (K = '4mac') or (K = '4macc') or (K = '4maccabees') then BookID := 74
  else if (K = 'prman') or (K = 'man') or (K = 'prayerofmanasseh') then BookID := 75
  else if (K = 'wis') or (K = 'wisdom') or (K = 'wisd') then BookID := 76
  else if (K = 'sir') or (K = 'sirach') or (K = 'ecclus') then BookID := 77
  else if (K = 'bar') or (K = 'baruch') or (K = 'barouch') then BookID := 78
  else if (K = 'epjer') or (K = 'lje') or (K = 'letterofjeremiah') then BookID := 79
  else if (K = 'prazar') or (K = 's3y') then BookID := 80
  else if (K = 'sus') or (K = 'susanna') then BookID := 81
  else if (K = 'bel') or (K = 'belandthedragon') then BookID := 82
  else if (K = 'addesth') or (K = 'esg') then BookID := 83
  else if (K = 'ps151') or (K = 'psalm151') then BookID := 84
  else if (K = 'pssol') or (K = 'psalmsofsolomon') then BookID := 85
  else if (K = 'odes') or (K = 'ode') then BookID := 86
  else if (K = 'laod') or (K = 'laodiceans') then BookID := 87;

  Result := BookID > 0;
end;

function SplitBookAndRefSpec(const Item: string; out BookPart, RefPart: string): Boolean;
var
  S: string;
  I, FirstRefIdx: Integer;
begin
  Result := False;
  BookPart := '';
  RefPart := '';
  S := Trim(Item);
  if S = '' then
    Exit;

  { Skip optional leading book ordinal like "1 Sam", "2 Cor", "3 John" }
  I := 1;
  if (Length(S) >= 2) and (S[1] in ['1'..'4']) then
  begin
    Inc(I);
    while (I <= Length(S)) and (S[I] = ' ') do
      Inc(I);
  end;

  { Check for Rahlfs Sirach "Prologue" chapter keyword after book name }
  FirstRefIdx := 0;
  while I <= Length(S) do
  begin
    if (S[I] in ['0'..'9']) and ((I = 1) or (S[I - 1] in [' ', #9])) then
    begin
      FirstRefIdx := I;
      Break;
    end;
    if (I > 1) and (S[I - 1] in [' ', #9]) and
       AnsiStartsText('prologue', Copy(S, I, MaxInt)) then
    begin
      FirstRefIdx := I;
      Break;
    end;
    Inc(I);
  end;

  if FirstRefIdx > 1 then
  begin
    BookPart := Trim(Copy(S, 1, FirstRefIdx - 1));
    RefPart := Trim(Copy(S, FirstRefIdx, MaxInt));
    Result := True;
  end
  else if (FirstRefIdx = 1) then
  begin
    BookPart := '';
    RefPart := S;
    Result := True;
  end
  else
  begin
    { Book name only, e.g. "Gen" or "Jude" }
    BookPart := S;
    RefPart := '';
    Result := True;
  end;
end;

function ParseChapterToken(BookID: Integer; const ChapStr: string;
  Versification: TBibleVersification; out Chap: Integer): Boolean;
var
  S: string;
begin
  Result := False;
  Chap := 0;
  S := Trim(ChapStr);
  if S = '' then
    Exit;
  if (IsProfileVersification(Versification)) and (BookID = 77) and SameText(S, 'prologue') then
  begin
    Chap := 0;
    Exit(True);
  end;
  if TryStrToInt(S, Chap) then
  begin
    if (IsProfileVersification(Versification)) and (BookID = 77) and (Chap = 0) then
      Exit(True);
    Result := Chap > 0;
  end;
end;

function ParseVerseToken(BookID, Chap: Integer; const VerseStr: string;
  Versification: TBibleVersification; out VerseNum: Integer): Boolean;
var
  S: string;
begin
  Result := False;
  VerseNum := 0;
  S := Trim(VerseStr);
  if S = '' then
    Exit;
  if IsProfileOTBook(Versification, BookID) then
  begin
    if TryParseProfileVerseLabel(Versification, BookID, Chap, S, VerseNum) then
      Exit(True);
  end;
  Result := TryStrToInt(S, VerseNum) and (VerseNum > 0);
end;

function ParseChapterVersePoint(BookID: Integer; const Part: string;
  Versification: TBibleVersification; out Chap, VerseNum: Integer;
  out HasColon: Boolean): Boolean;
var
  S: string;
  ColonPos: Integer;
begin
  Result := False;
  Chap := 0;
  VerseNum := 0;
  HasColon := False;
  S := Trim(Part);
  if S = '' then
    Exit;
  ColonPos := Pos(':', S);
  if ColonPos > 0 then
  begin
    HasColon := True;
    Result := ParseChapterToken(BookID, Copy(S, 1, ColonPos - 1), Versification, Chap) and
      ParseVerseToken(BookID, Chap, Copy(S, ColonPos + 1, MaxInt), Versification, VerseNum);
  end
  else
  begin
    Result := ParseChapterToken(BookID, S, Versification, Chap);
    VerseNum := 0;
  end;
end;

function ParseVerseReferenceList(const Spec: string;
  out Ranges: TGitHubVerseRefRangeArray; out ErrMsg: string;
  Versification: TBibleVersification): Boolean;
var
  CleanSpec, Item, BookPart, RefPart, LeftPart, RightPart: string;
  Items: TStringArray;
  I, DashPos, LastBookID, LastChap, CurBook: Integer;
  LastHadVerse, LeftHasColon, RightHasColon: Boolean;
  R: TGitHubVerseRefRange;
  SC, SV, EC, EV: Integer;
begin
  Result := False;
  SetLength(Ranges, 0);
  ErrMsg := '';
  CleanSpec := Trim(Spec);
  if CleanSpec = '' then
  begin
    ErrMsg := 'Enter at least one verse or chapter reference (e.g. Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10).';
    Exit;
  end;

  CleanSpec := StringReplace(CleanSpec, ';', ',', [rfReplaceAll]);
  Items := CleanSpec.Split(',');
  LastBookID := 0;
  LastChap := 0;
  LastHadVerse := False;

  for I := 0 to High(Items) do
  begin
    Item := Trim(Items[I]);
    if Item = '' then
      Continue;

    if not SplitBookAndRefSpec(Item, BookPart, RefPart) then
    begin
      ErrMsg := Format('Could not parse reference "%s".', [Item]);
      Exit;
    end;

    if BookPart <> '' then
    begin
      if not TryResolveBookIDFromToken(BookPart, CurBook, Versification) then
      begin
        ErrMsg := Format('Unknown Bible book "%s" in "%s".', [BookPart, Item]);
        Exit;
      end;
      LastBookID := CurBook;
      LastChap := 0;
      LastHadVerse := False;
    end
    else
    begin
      if LastBookID <= 0 then
      begin
        ErrMsg := Format('Missing book name before "%s".', [Item]);
        Exit;
      end;
      CurBook := LastBookID;
    end;

    FillChar(R, SizeOf(R), 0);
    R.BookID := CurBook;

    if RefPart = '' then
    begin
      { Whole book }
      R.StartChapter := -1;
      R.StartVerse := 0;
      R.EndChapter := -1;
      R.EndVerse := 0;
      LastChap := 0;
      LastHadVerse := False;
    end
    else
    begin
      DashPos := Pos('-', RefPart);
      if DashPos > 0 then
      begin
        LeftPart := Trim(Copy(RefPart, 1, DashPos - 1));
        RightPart := Trim(Copy(RefPart, DashPos + 1, MaxInt));
        if not ParseChapterVersePoint(CurBook, LeftPart, Versification, SC, SV, LeftHasColon) then
        begin
          ErrMsg := Format('Invalid start reference in "%s".', [Item]);
          Exit;
        end;
        if LeftHasColon and (Pos(':', RightPart) = 0) then
        begin
          { Same-chapter verse range: Gen 1:1-5 or Rahlfs Esth 1:1a-1d }
          RightHasColon := False;
          if not ParseVerseToken(CurBook, SC, RightPart, Versification, EV) then
          begin
            ErrMsg := Format('Invalid end verse in "%s".', [Item]);
            Exit;
          end;
          EC := SC;
        end
        else if not ParseChapterVersePoint(CurBook, RightPart, Versification, EC, EV, RightHasColon) then
        begin
          ErrMsg := Format('Invalid end reference in "%s".', [Item]);
          Exit;
        end;

        if LeftHasColon and (not RightHasColon) then
        begin
          { Same-chapter verse range: Gen 1:1-5 or Esth 1:1a-1d }
          R.StartChapter := SC;
          R.StartVerse := SV;
          R.EndChapter := SC;
          R.EndVerse := EV;
          LastChap := SC;
          LastHadVerse := True;
        end
        else if LeftHasColon and RightHasColon then
        begin
          { Cross-chapter verse range: Gen 1:28-2:3 }
          R.StartChapter := SC;
          R.StartVerse := SV;
          R.EndChapter := EC;
          R.EndVerse := EV;
          LastChap := EC;
          LastHadVerse := True;
        end
        else if (not LeftHasColon) and (not RightHasColon) then
        begin
          if (BookPart = '') and LastHadVerse and (LastChap > 0) then
          begin
            { Continuation verse range in same chapter: Gen 1:1-5, 8-10 }
            R.StartChapter := LastChap;
            R.StartVerse := SC;
            R.EndChapter := LastChap;
            R.EndVerse := EC;
          end
          else
          begin
            { Chapter range: Rev 4-10 }
            R.StartChapter := SC;
            R.StartVerse := 0;
            R.EndChapter := EC;
            R.EndVerse := 0;
            LastChap := EC;
            LastHadVerse := False;
          end;
        end
        else
        begin
          { Chapter to Chapter:Verse: e.g. Gen 1-2:3 }
          R.StartChapter := SC;
          R.StartVerse := 1;
          R.EndChapter := EC;
          R.EndVerse := EV;
          LastChap := EC;
          LastHadVerse := True;
        end;

        if (R.StartChapter > R.EndChapter) or
           ((R.StartChapter = R.EndChapter) and (R.StartVerse > 0) and (R.EndVerse > 0) and (R.StartVerse > R.EndVerse)) then
        begin
          ErrMsg := Format('Reference range "%s" has start after end.', [Item]);
          Exit;
        end;
      end
      else
      begin
        if not ParseChapterVersePoint(CurBook, RefPart, Versification, SC, SV, LeftHasColon) then
        begin
          ErrMsg := Format('Invalid reference "%s".', [Item]);
          Exit;
        end;
        if LeftHasColon then
        begin
          { Single verse: Exo 1:2 }
          R.StartChapter := SC;
          R.StartVerse := SV;
          R.EndChapter := SC;
          R.EndVerse := SV;
          LastChap := SC;
          LastHadVerse := True;
        end
        else if (BookPart = '') and LastHadVerse and (LastChap > 0) then
        begin
          { Continuation single verse in same chapter: Gen 1:1-5, 8 }
          R.StartChapter := LastChap;
          R.StartVerse := SC;
          R.EndChapter := LastChap;
          R.EndVerse := SC;
        end
        else
        begin
          { Whole single chapter: Matt 5 }
          R.StartChapter := SC;
          R.StartVerse := 0;
          R.EndChapter := SC;
          R.EndVerse := 0;
          LastChap := SC;
          LastHadVerse := False;
        end;
      end;
    end;

    SetLength(Ranges, Length(Ranges) + 1);
    Ranges[High(Ranges)] := R;
  end;

  if Length(Ranges) = 0 then
  begin
    ErrMsg := 'Enter at least one verse or chapter reference.';
    Exit;
  end;
  Result := True;
end;

function VerseMatchesRefRanges(BookID, Chapter, VerseNum: Integer;
  const Ranges: TGitHubVerseRefRangeArray): Boolean;
var
  I: Integer;
  R: TGitHubVerseRefRange;
  CurPos, StartPos, EndPos: Int64;
begin
  Result := False;
  for I := 0 to High(Ranges) do
  begin
    R := Ranges[I];
    if R.BookID <> BookID then
      Continue;
    if R.StartChapter < 0 then
      Exit(True);
    if (R.StartVerse <= 0) and (R.EndVerse <= 0) then
    begin
      if (Chapter >= R.StartChapter) and (Chapter <= R.EndChapter) then
        Exit(True);
    end
    else
    begin
      CurPos := Int64(Chapter) * 10000 + Int64(VerseNum);
      if R.StartVerse > 0 then
        StartPos := Int64(R.StartChapter) * 10000 + Int64(R.StartVerse)
      else
        StartPos := Int64(R.StartChapter) * 10000;
      if R.EndVerse > 0 then
        EndPos := Int64(R.EndChapter) * 10000 + Int64(R.EndVerse)
      else
        EndPos := Int64(R.EndChapter) * 10000 + 9999;
      if (CurPos >= StartPos) and (CurPos <= EndPos) then
        Exit(True);
    end;
  end;
end;

function TryParseBookVerseLineKey(const Line: string;
  Versification: TBibleVersification;
  out BookID, Chapter, VerseNum: Integer): Boolean;
var
  S, Tok1, Tok2: string;
  Sp1, Sp2, ColonPos: Integer;
begin
  Result := False;
  BookID := 0;
  Chapter := 0;
  VerseNum := 0;
  S := Trim(Line);
  if S = '' then
    Exit;
  Sp1 := Pos(' ', S);
  if Sp1 <= 1 then
    Exit;
  Tok1 := Copy(S, 1, Sp1 - 1);
  if not TryResolveBookIDFromToken(Tok1, BookID, Versification) then
    Exit;
  S := TrimLeft(Copy(S, Sp1 + 1, MaxInt));
  Sp2 := Pos(' ', S);
  if Sp2 > 1 then
    Tok2 := Copy(S, 1, Sp2 - 1)
  else
    Tok2 := S;
  ColonPos := Pos(':', Tok2);
  if ColonPos <= 1 then
    Exit;
  Result := ParseChapterToken(BookID, Copy(Tok2, 1, ColonPos - 1), Versification, Chapter) and
    ParseVerseToken(BookID, Chapter, Copy(Tok2, ColonPos + 1, MaxInt), Versification, VerseNum);
end;

function MakeVerseSortKey(BookID, Chapter, VerseNum: Integer;
  Versification: TBibleVersification): Int64;
begin
  Result := Int64(BookSortRankForVersification(BookID, Versification)) * 100000000 +
    Int64(Chapter + 1) * 10000 + Int64(VerseNum);
end;

function MergePlainDestinationText(const ExistingRemoteText, PatchText: string;
  Versification: TBibleVersification): string;
type
  TMergeLine = record
    HasKey: Boolean;
    SortKey: Int64;
    TextLine: string;
  end;
var
  ExistingLines, PatchLines, OutLines: TStringList;
  Items: array of TMergeLine;
  I, J, InsertPos, B, C, V: Integer;
  LineText: string;
  Key: Int64;
  Found: Boolean;
begin
  if Trim(ExistingRemoteText) = '' then
    Exit(StringReplace(StringReplace(PatchText, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]));

  ExistingLines := TStringList.Create;
  PatchLines := TStringList.Create;
  OutLines := TStringList.Create;
  try
    ExistingLines.LineBreak := #10;
    PatchLines.LineBreak := #10;
    OutLines.LineBreak := #10;

    ExistingLines.Text := StringReplace(StringReplace(ExistingRemoteText, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
    if (ExistingLines.Count > 0) and (ExistingLines[ExistingLines.Count - 1] = '') then
      ExistingLines.Delete(ExistingLines.Count - 1);

    PatchLines.Text := StringReplace(StringReplace(PatchText, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
    if (PatchLines.Count > 0) and (PatchLines[PatchLines.Count - 1] = '') then
      PatchLines.Delete(PatchLines.Count - 1);

    SetLength(Items, ExistingLines.Count);
    for I := 0 to ExistingLines.Count - 1 do
    begin
      Items[I].TextLine := ExistingLines[I];
      Items[I].HasKey := TryParseBookVerseLineKey(ExistingLines[I], Versification, B, C, V);
      if Items[I].HasKey then
        Items[I].SortKey := MakeVerseSortKey(B, C, V, Versification)
      else
        Items[I].SortKey := -1;
    end;

    for I := 0 to PatchLines.Count - 1 do
    begin
      LineText := PatchLines[I];
      if Trim(LineText) = '' then
        Continue;
      if not TryParseBookVerseLineKey(LineText, Versification, B, C, V) then
        Continue;
      Key := MakeVerseSortKey(B, C, V, Versification);

      Found := False;
      for J := 0 to High(Items) do
        if Items[J].HasKey and (Items[J].SortKey = Key) then
        begin
          Items[J].TextLine := LineText;
          Found := True;
          Break;
        end;

      if not Found then
      begin
        InsertPos := Length(Items);
        for J := 0 to High(Items) do
          if Items[J].HasKey and (Items[J].SortKey > Key) then
          begin
            InsertPos := J;
            Break;
          end;
        SetLength(Items, Length(Items) + 1);
        for J := High(Items) downto InsertPos + 1 do
          Items[J] := Items[J - 1];
        Items[InsertPos].HasKey := True;
        Items[InsertPos].SortKey := Key;
        Items[InsertPos].TextLine := LineText;
      end;
    end;

    for I := 0 to High(Items) do
      OutLines.Add(Items[I].TextLine);
    Result := OutLines.Text;
  finally
    OutLines.Free;
    PatchLines.Free;
    ExistingLines.Free;
  end;
end;

function DescribeCustomRefsTargetBookPaths(Project: TProject;
  const Folder, CustomRefsSpec: string; out BookCount: Integer;
  Versification: TBibleVersification): string;
var
  Ranges: TGitHubVerseRefRangeArray;
  BookIDs: array of Integer;
  Err: string;
  I, J, Tmp: Integer;
  Exists: Boolean;
  PathItem, BName: string;
  EffVers: TBibleVersification;
begin
  Result := '';
  BookCount := 0;
  SetLength(BookIDs, 0);
  if Assigned(Project) then
    EffVers := Project.Versification
  else
    EffVers := Versification;

  if not ParseVerseReferenceList(CustomRefsSpec, Ranges, Err, EffVers) then
    Exit;

  for I := 0 to High(Ranges) do
  begin
    Exists := False;
    for J := 0 to High(BookIDs) do
      if BookIDs[J] = Ranges[I].BookID then
      begin
        Exists := True;
        Break;
      end;
    if not Exists then
    begin
      SetLength(BookIDs, Length(BookIDs) + 1);
      BookIDs[High(BookIDs)] := Ranges[I].BookID;
    end;
  end;

  { Sort in active project versification order }
  for I := 0 to High(BookIDs) - 1 do
    for J := I + 1 to High(BookIDs) do
      if BookSortRankForVersification(BookIDs[J], EffVers) <
         BookSortRankForVersification(BookIDs[I], EffVers) then
      begin
        Tmp := BookIDs[I];
        BookIDs[I] := BookIDs[J];
        BookIDs[J] := Tmp;
      end;

  BookCount := Length(BookIDs);
  for I := 0 to High(BookIDs) do
  begin
    if I >= 6 then
    begin
      Result := Result + Format(', ... (+%d more)', [BookCount - I]);
      Break;
    end;
    if Assigned(Project) then
      BName := ResolveProjectBookName(Project, BookIDs[I])
    else
      BName := DefaultBookNameByID(BookIDs[I], EffVers);
    PathItem := ResolveBookCodeRepoPath(Folder, BookIDs[I], BName, EffVers);
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + PathItem;
  end;
end;

function DescribeSelectedTreeTargetBookPaths(Project: TProject;
  const Folder: string; SelectedRefs: TStrings; out BookCount: Integer): string;
var
  BookIDs: array of Integer;
  Parts: TStringArray;
  I, J, VBook, Tmp: Integer;
  Exists: Boolean;
  BookName, RepoPath: string;
  Versif: TBibleVersification;
begin
  Result := '';
  BookCount := 0;
  if (SelectedRefs = nil) or (SelectedRefs.Count = 0) then
    Exit;

  Versif := ProjectVersificationOrDefault(Project);
  SetLength(BookIDs, 0);
  for I := 0 to SelectedRefs.Count - 1 do
  begin
    Parts := SelectedRefs[I].Split(',');
    if (Length(Parts) >= 1) and TryStrToInt(Parts[0], VBook) and (VBook > 0) then
    begin
      Exists := False;
      for J := 0 to High(BookIDs) do
        if BookIDs[J] = VBook then
        begin
          Exists := True;
          Break;
        end;
      if not Exists then
      begin
        J := Length(BookIDs);
        SetLength(BookIDs, J + 1);
        BookIDs[J] := VBook;
      end;
    end;
  end;

  BookCount := Length(BookIDs);
  if BookCount = 0 then
    Exit;

  for I := 0 to High(BookIDs) - 1 do
    for J := I + 1 to High(BookIDs) do
      if BookSortRankForVersification(BookIDs[J], Versif) <
         BookSortRankForVersification(BookIDs[I], Versif) then
      begin
        Tmp := BookIDs[I];
        BookIDs[I] := BookIDs[J];
        BookIDs[J] := Tmp;
      end;

  for I := 0 to High(BookIDs) do
  begin
    if I >= 6 then
    begin
      Result := Result + Format(', ... (+%d more)', [BookCount - 6]);
      Break;
    end;
    BookName := ResolveProjectBookName(Project, BookIDs[I]);
    RepoPath := ResolveBookCodeRepoPath(Folder, BookIDs[I], BookName, Versif);
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + RepoPath;
  end;
end;

function FormatBookCodeFileName(BookID: Integer; const BookName: string;
  Versification: TBibleVersification): string;
var
  CleanName: string;
  OrderNum, RahlfsIdx: Integer;
begin
  CleanName := Trim(BookName);
  CleanName := StringReplace(CleanName, '/', '-', [rfReplaceAll]);
  CleanName := StringReplace(CleanName, '\', '-', [rfReplaceAll]);
  if CleanName = '' then
    CleanName := BookAbbreviationByID(BookID, '', Versification);

  OrderNum := BookID;
  if IsProfileVersification(Versification) then
  begin
    RahlfsIdx := ProfileBookOrderIndex(Versification, BookID);
    if RahlfsIdx >= 0 then
      OrderNum := RahlfsIdx + 1;
  end;

  if OrderNum < 10 then
    Result := Format('%.2d %s', [OrderNum, CleanName])
  else
    Result := Format('%d %s', [OrderNum, CleanName]);
end;

function SanitizeCustomCodeFileName(const CustomName: string): string;
var
  Raw, Seg, CleanSeg: string;
  Parts: TStringArray;
  I: Integer;
begin
  Result := '';
  Raw := Trim(CustomName);
  if Raw = '' then
    Exit;
  Raw := StringReplace(Raw, '\', '/', [rfReplaceAll]);
  Parts := Raw.Split('/');
  for I := 0 to High(Parts) do
  begin
    Seg := Trim(Parts[I]);
    if (Seg = '') or (Seg = '.') or (Seg = '..') then
      Continue;
    CleanSeg := StringReplace(Seg, ':', '-', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '*', '', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '?', '', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '"', '', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '<', '', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '>', '', [rfReplaceAll]);
    CleanSeg := StringReplace(CleanSeg, '|', '-', [rfReplaceAll]);
    CleanSeg := Trim(CleanSeg);
    if CleanSeg = '' then
      Continue;
    if Result <> '' then
      Result := Result + '/';
    Result := Result + CleanSeg;
  end;
end;

function FormatCodeCommitFileName(Scope: TGitHubCodeCommitScope; BookID: Integer;
  const BookName: string; Chapter, VerseNum: Integer;
  const BibleBaseName: string; Versification: TBibleVersification): string;
var
  Base, ChapLbl, VerseLbl: string;
begin
  case Scope of
    gccEntireBible:
      begin
        Base := SanitizeCustomCodeFileName(BibleBaseName);
        if Base = '' then
          Base := 'Bible';
        Result := Base;
      end;
    gccBook:
      Result := FormatBookCodeFileName(BookID, BookName, Versification);
    gccChapter:
      begin
        ChapLbl := FormatProjectChapterLabel(BookID, Chapter, Versification);
        Result := Format('%s %s', [FormatBookCodeFileName(BookID, BookName, Versification), ChapLbl]);
      end;
    gccVerse:
      begin
        ChapLbl := FormatProjectChapterLabel(BookID, Chapter, Versification);
        VerseLbl := FormatProjectVerseLabel(BookID, Chapter, VerseNum, Versification);
        Result := Format('%s %s-%s',
          [FormatBookCodeFileName(BookID, BookName, Versification), ChapLbl, VerseLbl]);
      end;
    gccSelectedBooks,
    gccCustomRefs:
      Result := '';
  else
    Result := FormatBookCodeFileName(BookID, BookName, Versification);
  end;
end;

function ResolveCodeCommitRepoPath(const Folder, FileName: string): string;
var
  CleanFolder, CleanFile: string;
begin
  CleanFolder := NormalizeRepoRelativePath(Folder);
  while (CleanFolder <> '') and (CleanFolder[Length(CleanFolder)] = '/') do
    Delete(CleanFolder, Length(CleanFolder), 1);
  CleanFile := SanitizeCustomCodeFileName(FileName);
  if CleanFile = '' then
    CleanFile := 'Bible';
  if CleanFolder <> '' then
    Result := CleanFolder + '/' + CleanFile
  else
    Result := CleanFile;
end;

function ResolveBookCodeRepoPath(const Folder: string; BookID: Integer;
  const BookName: string; Versification: TBibleVersification): string;
begin
  Result := ResolveCodeCommitRepoPath(Folder,
    FormatBookCodeFileName(BookID, BookName, Versification));
end;

function FormatBookVerseLine(const BookAbbrev: string; Chapter, VerseNum: Integer;
  const RawDestinationText: string): string;
var
  SingleLine: string;
begin
  SingleLine := RawDestinationText;
  SingleLine := StringReplace(SingleLine, #13#10, ' ', [rfReplaceAll]);
  SingleLine := StringReplace(SingleLine, #13, ' ', [rfReplaceAll]);
  SingleLine := StringReplace(SingleLine, #10, ' ', [rfReplaceAll]);
  SingleLine := Trim(SingleLine);
  Result := Format('%s %d:%d %s', [Trim(BookAbbrev), Chapter, VerseNum, SingleLine]);
end;

function FormatBookVerseLineForVersification(BookID, Chapter, VerseIndex: Integer;
  const FallbackBookName, RawDestinationText: string;
  Versification: TBibleVersification): string;
var
  SingleLine, Abbrev, ChapLbl, VerseLbl: string;
begin
  Abbrev := BookAbbreviationByID(BookID, FallbackBookName, Versification);
  ChapLbl := FormatProjectChapterLabel(BookID, Chapter, Versification);
  VerseLbl := FormatProjectVerseLabel(BookID, Chapter, VerseIndex, Versification);
  SingleLine := RawDestinationText;
  SingleLine := StringReplace(SingleLine, #13#10, ' ', [rfReplaceAll]);
  SingleLine := StringReplace(SingleLine, #13, ' ', [rfReplaceAll]);
  SingleLine := StringReplace(SingleLine, #10, ' ', [rfReplaceAll]);
  SingleLine := Trim(SingleLine);
  Result := Format('%s %s:%s %s', [Trim(Abbrev), ChapLbl, VerseLbl, SingleLine]);
end;

function NormalizeLFText(const S: string): string;
begin
  Result := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

function CountBookTextChangedLines(const OldText, NewText: string): Integer;
var
  OldLines, NewLines: TStringList;
  OldSet, NewSet: TStringList;
  I, Idx: Integer;
begin
  OldLines := TStringList.Create;
  NewLines := TStringList.Create;
  OldSet := TStringList.Create;
  NewSet := TStringList.Create;
  try
    OldLines.LineBreak := #10;
    NewLines.LineBreak := #10;
    OldLines.Text := NormalizeLFText(OldText);
    NewLines.Text := NormalizeLFText(NewText);
    if (OldLines.Count > 0) and (OldLines[OldLines.Count - 1] = '') then
      OldLines.Delete(OldLines.Count - 1);
    if (NewLines.Count > 0) and (NewLines[NewLines.Count - 1] = '') then
      NewLines.Delete(NewLines.Count - 1);

    if NormalizeLFText(OldText) = NormalizeLFText(NewText) then
      Exit(0);

    OldSet.Sorted := True;
    OldSet.Duplicates := dupAccept;
    for I := 0 to OldLines.Count - 1 do
      OldSet.Add(OldLines[I]);

    NewSet.Sorted := True;
    NewSet.Duplicates := dupAccept;
    for I := 0 to NewLines.Count - 1 do
      NewSet.Add(NewLines[I]);

    Result := 0;
    for I := 0 to NewLines.Count - 1 do
    begin
      if OldSet.Find(NewLines[I], Idx) then
        OldSet.Delete(Idx)
      else
        Inc(Result);
    end;
    if Result = 0 then
      Result := OldSet.Count;
    if (Result = 0) and (OldLines.Count <> NewLines.Count) then
      Result := Abs(NewLines.Count - OldLines.Count);
  finally
    NewSet.Free;
    OldSet.Free;
    NewLines.Free;
    OldLines.Free;
  end;
end;

function BuildScopedPlainDestinationText(Project: TProject;
  Scope: TGitHubCodeCommitScope; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; out VerseCount: Integer; out ErrMsg: string;
  UseInactiveDestination: Boolean; const CustomRefsSpec: string): string;
var
  Refs, Texts, OutLines: TStringList;
  Parts: TStringArray;
  Ranges: TGitHubVerseRefRangeArray;
  I, VBook, Chap, VNum: Integer;
  Abbrev: string;
  FilterBook, FilterChap, FilterVerse: Integer;
begin
  Result := '';
  VerseCount := 0;
  ErrMsg := '';
  SetLength(Ranges, 0);
  if not Assigned(Project) then
  begin
    ErrMsg := 'No project is open.';
    Exit;
  end;

  FilterBook := 0;
  FilterChap := 0;
  FilterVerse := 0;
  case Scope of
    gccEntireBible: ;
    gccBook:
      begin
        if BookID <= 0 then
        begin
          ErrMsg := 'No Bible book is currently selected.';
          Exit;
        end;
        FilterBook := BookID;
      end;
    gccChapter:
      begin
        if (BookID <= 0) or (Chapter <= 0) then
        begin
          ErrMsg := 'No Bible chapter is currently selected.';
          Exit;
        end;
        FilterBook := BookID;
        FilterChap := Chapter;
      end;
    gccVerse:
      begin
        if (BookID <= 0) or (Chapter <= 0) or (VerseNum <= 0) then
        begin
          ErrMsg := 'No Bible verse is currently selected.';
          Exit;
        end;
        FilterBook := BookID;
        FilterChap := Chapter;
        FilterVerse := VerseNum;
      end;
    gccCustomRefs:
      begin
        if not ParseVerseReferenceList(CustomRefsSpec, Ranges, ErrMsg,
             ProjectVersificationOrDefault(Project)) then
          Exit;
        { Optimize DB scan if all ranges target one single book }
        FilterBook := Ranges[0].BookID;
        for I := 1 to High(Ranges) do
          if Ranges[I].BookID <> FilterBook then
          begin
            FilterBook := 0;
            Break;
          end;
      end;
  end;

  Refs := TStringList.Create;
  Texts := TStringList.Create;
  OutLines := TStringList.Create;
  try
    Project.CollectDestinationVersesByScope(FilterBook, FilterChap, FilterVerse,
      Refs, Texts, UseInactiveDestination);
    OutLines.LineBreak := #10;
    for I := 0 to Refs.Count - 1 do
    begin
      Parts := Refs[I].Split(',');
      if (Length(Parts) = 3) and TryStrToInt(Parts[0], VBook) and
         TryStrToInt(Parts[1], Chap) and TryStrToInt(Parts[2], VNum) then
      begin
        if (Scope = gccCustomRefs) and (not VerseMatchesRefRanges(VBook, Chap, VNum, Ranges)) then
          Continue;
        if Scope in [gccEntireBible, gccCustomRefs] then
          Abbrev := ''
        else
          Abbrev := BookName;
        OutLines.Add(FormatBookVerseLineForVersification(VBook, Chap, VNum,
          Abbrev, Texts[I], ProjectVersificationOrDefault(Project)));
        Inc(VerseCount);
      end;
    end;
    if VerseCount > 0 then
      Result := OutLines.Text;
  finally
    OutLines.Free;
    Texts.Free;
    Refs.Free;
  end;
end;

function BuildBookPlainDestinationText(Project: TProject; BookID: Integer;
  const BookName: string; out VerseCount: Integer; out ErrMsg: string;
  UseInactiveDestination: Boolean): string;
begin
  Result := BuildScopedPlainDestinationText(Project, gccBook, BookID, BookName,
    0, 0, VerseCount, ErrMsg, UseInactiveDestination);
end;

function EncodeGitHubContentPath(const RelPath: string): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := '';
  Parts := NormalizeRepoRelativePath(RelPath).Split('/');
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + '/';
    Result := Result + EncodeURLElement(Parts[I]);
  end;
end;

function FetchGitHubRepoFileText(const Token, Owner, Repo, Branch, RepoPath: string;
  out FileExistsRemote: Boolean; out FileText, ErrMsg: string): Boolean;
var
  Code, I: Integer;
  Data: TJSONData;
  Obj: TJSONObject;
  ApiPath, Enc, B64, CleanB64: string;
begin
  Result := False;
  FileExistsRemote := False;
  FileText := '';
  ErrMsg := '';

  ApiPath := '/repos/' + Owner + '/' + Repo + '/contents/' + EncodeGitHubContentPath(RepoPath);
  if Trim(Branch) <> '' then
    ApiPath := ApiPath + '?ref=' + EncodeURLElement(Trim(Branch));

  if not GitHubJsonRequest('GET', ApiPath, Token, nil, Code, Data, ErrMsg) then
  begin
    Data.Free;
    if Code = 404 then
    begin
      FileExistsRemote := False;
      ErrMsg := '';
      Result := True;
    end;
    Exit;
  end;
  try
    if (not Assigned(Data)) or (Data.JSONType <> jtObject) then
    begin
      ErrMsg := 'Unexpected GitHub file response.';
      Exit;
    end;
    Obj := TJSONObject(Data);
    Enc := LowerCase(Trim(Obj.Get('encoding', '')));
    B64 := Obj.Get('content', '');
    FileExistsRemote := True;
    if (Enc = 'base64') and (B64 <> '') then
    begin
      CleanB64 := '';
      for I := 1 to Length(B64) do
        if not (B64[I] in [#10, #13, ' ', #9]) then
          CleanB64 := CleanB64 + B64[I];
      FileText := DecodeStringBase64(CleanB64);
    end
    else
      FileText := B64;
    Result := True;
  finally
    Data.Free;
  end;
end;

function CommitMultiBookRefsToGitHub(Project: TProject; const Token, Owner, Repo,
  TargetBranch: string; const Link: TGitHubProjectLink;
  const CustomRefsSpec, CommitMessage: string; Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean): Boolean;
type
  TBookGroup = record
    BookID: Integer;
    Lines: TStringList;
  end;
var
  Ranges: TGitHubVerseRefRangeArray;
  Refs, Texts, LocalPaths, RepoPaths: TStringList;
  Groups: array of TBookGroup;
  Parts: TStringArray;
  I, J, GroupIdx, FilterBook, VBook, Chap, VNum, CreatedCnt, UpdatedCnt: Integer;
  TmpGroup: TBookGroup;
  ThisBookName, ThisRepoPath, GroupText, RemoteText, FinalText, CommitSha, MsgToUse: string;
  TempDir, TempFile, SummaryList: string;
  RemoteExists: Boolean;
  FS: TFileStream;
  RawBytes: RawByteString;
begin
  Result := False;
  RepoPath := '';
  FinalBranch := TargetBranch;
  CommitUrl := '';
  VerseCount := 0;
  ChangedLines := 0;
  NoChanges := False;
  ErrMsg := '';
  SetLength(Groups, 0);

  if not ParseVerseReferenceList(CustomRefsSpec, Ranges, ErrMsg,
       ProjectVersificationOrDefault(Project)) then
    Exit;

  FilterBook := Ranges[0].BookID;
  for I := 1 to High(Ranges) do
    if Ranges[I].BookID <> FilterBook then
    begin
      FilterBook := 0;
      Break;
    end;

  Refs := TStringList.Create;
  Texts := TStringList.Create;
  LocalPaths := TStringList.Create;
  RepoPaths := TStringList.Create;
  TempDir := '';
  try
    Project.CollectDestinationVersesByScope(FilterBook, 0, 0, Refs, Texts,
      UseInactiveDestination);

    for I := 0 to Refs.Count - 1 do
    begin
      Parts := Refs[I].Split(',');
      if (Length(Parts) = 3) and TryStrToInt(Parts[0], VBook) and
         TryStrToInt(Parts[1], Chap) and TryStrToInt(Parts[2], VNum) then
      begin
        if not VerseMatchesRefRanges(VBook, Chap, VNum, Ranges) then
          Continue;

        GroupIdx := -1;
        for J := 0 to High(Groups) do
          if Groups[J].BookID = VBook then
          begin
            GroupIdx := J;
            Break;
          end;
        if GroupIdx < 0 then
        begin
          GroupIdx := Length(Groups);
          SetLength(Groups, GroupIdx + 1);
          Groups[GroupIdx].BookID := VBook;
          Groups[GroupIdx].Lines := TStringList.Create;
          Groups[GroupIdx].Lines.LineBreak := #10;
        end;
        Groups[GroupIdx].Lines.Add(FormatBookVerseLineForVersification(VBook,
          Chap, VNum, '', Texts[I], ProjectVersificationOrDefault(Project)));
        Inc(VerseCount);
      end;
    end;

    if (VerseCount = 0) or (Length(Groups) = 0) then
    begin
      ErrMsg := Format('No destination text verses were found for %s.', [Trim(CustomRefsSpec)]);
      Exit;
    end;

    { Sort book groups in active project versification order }
    for I := 0 to High(Groups) - 1 do
      for J := I + 1 to High(Groups) do
        if BookSortRankForVersification(Groups[J].BookID, ProjectVersificationOrDefault(Project)) <
           BookSortRankForVersification(Groups[I].BookID, ProjectVersificationOrDefault(Project)) then
        begin
          TmpGroup := Groups[I];
          Groups[I] := Groups[J];
          Groups[J] := TmpGroup;
        end;

    TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
      'tbm-multibook-commit-' + IntToStr(GetTickCount64);
    ForceDirectories(TempDir);

    CreatedCnt := 0;
    UpdatedCnt := 0;
    SummaryList := '';

    for I := 0 to High(Groups) do
    begin
      ThisBookName := ResolveProjectBookName(Project, Groups[I].BookID);
      ThisRepoPath := ResolveBookCodeRepoPath(Link.BookCommitFolder,
        Groups[I].BookID, ThisBookName, ProjectVersificationOrDefault(Project));
      GroupText := Groups[I].Lines.Text;

      if Assigned(Progress) then
        Progress('Checking ' + ThisRepoPath + ' on ' + Owner + '/' + Repo + ' (' + TargetBranch + ')...');

      if not FetchGitHubRepoFileText(Token, Owner, Repo, TargetBranch, ThisRepoPath,
           RemoteExists, RemoteText, ErrMsg) then
        Exit;

      if RemoteExists then
      begin
        FinalText := MergePlainDestinationText(RemoteText, GroupText,
          ProjectVersificationOrDefault(Project));
        if NormalizeLFText(RemoteText) = NormalizeLFText(FinalText) then
          Continue;
        Inc(ChangedLines, CountBookTextChangedLines(RemoteText, FinalText));
        Inc(UpdatedCnt);
      end
      else
      begin
        FinalText := GroupText;
        Inc(ChangedLines, Groups[I].Lines.Count);
        Inc(CreatedCnt);
      end;

      TempFile := IncludeTrailingPathDelimiter(TempDir) +
        Format('book_%.3d.txt', [Groups[I].BookID]);
      RawBytes := NormalizeLFText(FinalText);
      FS := TFileStream.Create(TempFile, fmCreate);
      try
        if Length(RawBytes) > 0 then
          FS.WriteBuffer(RawBytes[1], Length(RawBytes));
      finally
        FS.Free;
      end;

      LocalPaths.Add(TempFile);
      RepoPaths.Add(ThisRepoPath);
      if RepoPaths.Count <= 6 then
      begin
        if SummaryList <> '' then
          SummaryList := SummaryList + ', ';
        SummaryList := SummaryList + ThisRepoPath;
      end;
    end;

    if RepoPaths.Count = 0 then
    begin
      NoChanges := True;
      ChangedLines := 0;
      RepoPath := DescribeCustomRefsTargetBookPaths(Project, Link.BookCommitFolder,
        CustomRefsSpec, I);
      Result := True;
      Exit;
    end;

    if RepoPaths.Count > 6 then
      SummaryList := SummaryList + Format(', ... (+%d more)', [RepoPaths.Count - 6]);
    RepoPath := SummaryList;

    MsgToUse := Trim(CommitMessage);
    if MsgToUse = '' then
    begin
      if RepoPaths.Count = 1 then
      begin
        if CreatedCnt = 1 then
          MsgToUse := Format('Add %s (%d verse(s))', [RepoPaths[0], VerseCount])
        else
          MsgToUse := Format('Update %s (%d verse(s), %d changed)', [RepoPaths[0], VerseCount, ChangedLines]);
      end
      else
        MsgToUse := Format('Update %d book file(s) (%d verse(s), %d changed)',
          [RepoPaths.Count, VerseCount, ChangedLines]);
    end;

    if not CommitFilesToBranch(Token, Owner, Repo, TargetBranch, MsgToUse,
         LocalPaths, RepoPaths, Progress, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
      Exit;

    Result := True;
  finally
    for I := 0 to High(Groups) do
      Groups[I].Lines.Free;
    RepoPaths.Free;
    LocalPaths.Free;
    Texts.Free;
    Refs.Free;
    if (TempDir <> '') and DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

function CommitSelectedBooksToGitHub(Project: TProject; const Token, Owner, Repo,
  TargetBranch: string; const Link: TGitHubProjectLink;
  SelectedRefs: TStrings; const CommitMessage: string;
  Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean): Boolean;
type
  TBookGroup = record
    BookID: Integer;
    Lines: TStringList;
    TotalBookVerses: Integer;
  end;
var
  SelectedSet, Refs, Texts, LocalPaths, RepoPaths: TStringList;
  Groups: array of TBookGroup;
  Parts: TStringArray;
  I, J, GroupIdx, FilterBook, VBook, Chap, VNum, CreatedCnt, UpdatedCnt, DummyInt: Integer;
  TmpGroup: TBookGroup;
  ThisBookName, ThisRepoPath, GroupText, RemoteText, FinalText, CommitSha, MsgToUse: string;
  TempDir, TempFile, SummaryList: string;
  RemoteExists, IsFullBook: Boolean;
  FS: TFileStream;
  RawBytes: RawByteString;
  Versif: TBibleVersification;
begin
  Result := False;
  RepoPath := '';
  FinalBranch := TargetBranch;
  CommitUrl := '';
  VerseCount := 0;
  ChangedLines := 0;
  NoChanges := False;
  ErrMsg := '';
  SetLength(Groups, 0);

  if (SelectedRefs = nil) or (SelectedRefs.Count = 0) then
  begin
    ErrMsg := 'Please choose at least one book, chapter, or verse to commit.';
    Exit;
  end;

  Versif := ProjectVersificationOrDefault(Project);
  SelectedSet := TStringList.Create;
  Refs := TStringList.Create;
  Texts := TStringList.Create;
  LocalPaths := TStringList.Create;
  RepoPaths := TStringList.Create;
  TempDir := '';
  try
    SelectedSet.Sorted := True;
    SelectedSet.Duplicates := dupIgnore;
    FilterBook := -1;
    for I := 0 to SelectedRefs.Count - 1 do
    begin
      Parts := Trim(SelectedRefs[I]).Split(',');
      if (Length(Parts) = 3) and TryStrToInt(Parts[0], VBook) and
         TryStrToInt(Parts[1], Chap) and TryStrToInt(Parts[2], VNum) and (VBook > 0) then
      begin
        SelectedSet.Add(Format('%d,%d,%d', [VBook, Chap, VNum]));
        if FilterBook = -1 then
          FilterBook := VBook
        else if FilterBook <> VBook then
          FilterBook := 0;
      end;
    end;

    if SelectedSet.Count = 0 then
    begin
      ErrMsg := 'Please choose at least one valid book, chapter, or verse to commit.';
      Exit;
    end;
    if FilterBook < 0 then
      FilterBook := 0;

    Project.CollectDestinationVersesByScope(FilterBook, 0, 0, Refs, Texts,
      UseInactiveDestination);

    for I := 0 to Refs.Count - 1 do
    begin
      Parts := Refs[I].Split(',');
      if (Length(Parts) = 3) and TryStrToInt(Parts[0], VBook) and
         TryStrToInt(Parts[1], Chap) and TryStrToInt(Parts[2], VNum) then
      begin
        if SelectedSet.IndexOf(Format('%d,%d,%d', [VBook, Chap, VNum])) < 0 then
        begin
          for J := 0 to High(Groups) do
            if Groups[J].BookID = VBook then
            begin
              Inc(Groups[J].TotalBookVerses);
              Break;
            end;
          Continue;
        end;

        GroupIdx := -1;
        for J := 0 to High(Groups) do
          if Groups[J].BookID = VBook then
          begin
            GroupIdx := J;
            Break;
          end;
        if GroupIdx < 0 then
        begin
          GroupIdx := Length(Groups);
          SetLength(Groups, GroupIdx + 1);
          Groups[GroupIdx].BookID := VBook;
          Groups[GroupIdx].Lines := TStringList.Create;
          Groups[GroupIdx].Lines.LineBreak := #10;
          Groups[GroupIdx].TotalBookVerses := 0;
          for J := 0 to I - 1 do
            if Pos(IntToStr(VBook) + ',', Refs[J]) = 1 then
              Inc(Groups[GroupIdx].TotalBookVerses);
        end;
        Inc(Groups[GroupIdx].TotalBookVerses);
        Groups[GroupIdx].Lines.Add(FormatBookVerseLineForVersification(VBook,
          Chap, VNum, '', Texts[I], Versif));
        Inc(VerseCount);
      end;
    end;

    if (VerseCount = 0) or (Length(Groups) = 0) then
    begin
      ErrMsg := 'No destination text verses were found for the selected books/chapters/verses.';
      Exit;
    end;

    for I := 0 to High(Groups) - 1 do
      for J := I + 1 to High(Groups) do
        if BookSortRankForVersification(Groups[J].BookID, Versif) <
           BookSortRankForVersification(Groups[I].BookID, Versif) then
        begin
          TmpGroup := Groups[I];
          Groups[I] := Groups[J];
          Groups[J] := TmpGroup;
        end;

    TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
      'tbm-selectedbooks-commit-' + IntToStr(GetTickCount64);
    ForceDirectories(TempDir);

    CreatedCnt := 0;
    UpdatedCnt := 0;
    SummaryList := '';

    for I := 0 to High(Groups) do
    begin
      ThisBookName := ResolveProjectBookName(Project, Groups[I].BookID);
      ThisRepoPath := ResolveBookCodeRepoPath(Link.BookCommitFolder,
        Groups[I].BookID, ThisBookName, Versif);
      GroupText := Groups[I].Lines.Text;
      IsFullBook := (Groups[I].Lines.Count >= Groups[I].TotalBookVerses);

      if Assigned(Progress) then
        Progress('Checking ' + ThisRepoPath + ' on ' + Owner + '/' + Repo + ' (' + TargetBranch + ')...');

      if not FetchGitHubRepoFileText(Token, Owner, Repo, TargetBranch, ThisRepoPath,
           RemoteExists, RemoteText, ErrMsg) then
        Exit;

      if RemoteExists then
      begin
        if IsFullBook then
          FinalText := GroupText
        else
          FinalText := MergePlainDestinationText(RemoteText, GroupText, Versif);
        if NormalizeLFText(RemoteText) = NormalizeLFText(FinalText) then
          Continue;
        Inc(ChangedLines, CountBookTextChangedLines(RemoteText, FinalText));
        Inc(UpdatedCnt);
      end
      else
      begin
        FinalText := GroupText;
        Inc(ChangedLines, Groups[I].Lines.Count);
        Inc(CreatedCnt);
      end;

      TempFile := IncludeTrailingPathDelimiter(TempDir) +
        Format('book_%.3d.txt', [Groups[I].BookID]);
      RawBytes := NormalizeLFText(FinalText);
      FS := TFileStream.Create(TempFile, fmCreate);
      try
        if Length(RawBytes) > 0 then
          FS.WriteBuffer(RawBytes[1], Length(RawBytes));
      finally
        FS.Free;
      end;

      LocalPaths.Add(TempFile);
      RepoPaths.Add(ThisRepoPath);
      if RepoPaths.Count <= 6 then
      begin
        if SummaryList <> '' then
          SummaryList := SummaryList + ', ';
        SummaryList := SummaryList + ThisRepoPath;
      end;
    end;

    if RepoPaths.Count = 0 then
    begin
      NoChanges := True;
      ChangedLines := 0;
      RepoPath := DescribeSelectedTreeTargetBookPaths(Project, Link.BookCommitFolder,
        SelectedRefs, DummyInt);
      Result := True;
      Exit;
    end;

    if RepoPaths.Count > 6 then
      SummaryList := SummaryList + Format(', ... (+%d more)', [RepoPaths.Count - 6]);
    RepoPath := SummaryList;

    MsgToUse := Trim(CommitMessage);
    if MsgToUse = '' then
    begin
      if RepoPaths.Count = 1 then
      begin
        if CreatedCnt = 1 then
          MsgToUse := Format('Add %s (%d verse(s))', [RepoPaths[0], VerseCount])
        else
          MsgToUse := Format('Update %s (%d verse(s), %d changed)', [RepoPaths[0], VerseCount, ChangedLines]);
      end
      else
        MsgToUse := Format('Update %d book file(s) (%d verse(s), %d changed)',
          [RepoPaths.Count, VerseCount, ChangedLines]);
    end;

    if not CommitFilesToBranch(Token, Owner, Repo, TargetBranch, MsgToUse,
         LocalPaths, RepoPaths, Progress, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
      Exit;

    Result := True;
  finally
    for I := 0 to High(Groups) do
      Groups[I].Lines.Free;
    RepoPaths.Free;
    LocalPaths.Free;
    Texts.Free;
    Refs.Free;
    SelectedSet.Free;
    if (TempDir <> '') and DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

function CommitScopedCodeToGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; Scope: TGitHubCodeCommitScope;
  BookID: Integer; const BookName: string; Chapter, VerseNum: Integer;
  const CustomFileName, CommitMessage: string; Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean;
  const CustomRefsSpec: string;
  SelectedTreeRefs: TStrings): Boolean;
var
  Owner, Repo, TargetBranch, NewText, FinalText, RemoteText, CommitSha, MsgToUse: string;
  TempDir, TempFile, FileName, ScopeDesc: string;
  RemoteExists: Boolean;
  LocalPaths, RepoPaths: TStringList;
  FS: TFileStream;
  RawBytes: RawByteString;
  Code: Integer;
  Data: TJSONData;
begin
  Result := False;
  RepoPath := '';
  FinalBranch := '';
  CommitUrl := '';
  VerseCount := 0;
  ChangedLines := 0;
  NoChanges := False;
  ErrMsg := '';

  if Trim(Token) = '' then
  begin
    ErrMsg := 'No GitHub token is configured. Open Project -> Publish to GitHub to sign in.';
    Exit;
  end;
  if not ParseGitHubOwnerRepo(Link.RepoUrl, Owner, Repo) then
  begin
    ErrMsg := 'No valid GitHub repository URL is configured. Open Project -> Publish to GitHub to link a repository.';
    Exit;
  end;

  TargetBranch := Trim(Link.BookCommitBranch);
  if TargetBranch = '' then
    TargetBranch := Trim(Link.BranchName);
  if TargetBranch = '' then
  begin
    if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo,
         Token, nil, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
        TargetBranch := TJSONObject(Data).Get('default_branch', 'main')
      else
        TargetBranch := 'main';
    finally
      Data.Free;
    end;
  end;
  FinalBranch := TargetBranch;

  { When committing specific verses/chapters without an explicit custom file name,
    automatically route each book's verses to its own book file (creating missing
    book files and merging into existing book files in one atomic commit). }
  if Scope = gccSelectedBooks then
  begin
    Result := CommitSelectedBooksToGitHub(Project, Token, Owner, Repo, TargetBranch,
      Link, SelectedTreeRefs, CommitMessage, Progress, RepoPath, FinalBranch,
      CommitUrl, VerseCount, ChangedLines, NoChanges, ErrMsg, UseInactiveDestination);
    Exit;
  end;

  if (Scope = gccCustomRefs) and (SanitizeCustomCodeFileName(CustomFileName) = '') then
  begin
    Result := CommitMultiBookRefsToGitHub(Project, Token, Owner, Repo, TargetBranch,
      Link, CustomRefsSpec, CommitMessage, Progress, RepoPath, FinalBranch,
      CommitUrl, VerseCount, ChangedLines, NoChanges, ErrMsg, UseInactiveDestination);
    Exit;
  end;

  NewText := BuildScopedPlainDestinationText(Project, Scope, BookID, BookName,
    Chapter, VerseNum, VerseCount, ErrMsg, UseInactiveDestination, CustomRefsSpec);
  if ErrMsg <> '' then
    Exit;
  if VerseCount = 0 then
  begin
    case Scope of
      gccEntireBible: ScopeDesc := 'the project';
      gccBook: ScopeDesc := BookName;
      gccChapter: ScopeDesc := Format('%s %d', [BookName, Chapter]);
      gccVerse: ScopeDesc := Format('%s %d:%d', [BookName, Chapter, VerseNum]);
      gccCustomRefs: ScopeDesc := Trim(CustomRefsSpec);
    else
      ScopeDesc := BookName;
    end;
    ErrMsg := Format('No destination text verses were found in %s.', [ScopeDesc]);
    Exit;
  end;

  FileName := SanitizeCustomCodeFileName(CustomFileName);
  if FileName = '' then
    FileName := FormatCodeCommitFileName(Scope, BookID, BookName, Chapter, VerseNum,
      Link.BaseFileName, ProjectVersificationOrDefault(Project));
  RepoPath := ResolveCodeCommitRepoPath(Link.BookCommitFolder, FileName);

  if Assigned(Progress) then
    Progress('Checking existing ' + RepoPath + ' on ' + Owner + '/' + Repo + ' (' + FinalBranch + ')...');

  if not FetchGitHubRepoFileText(Token, Owner, Repo, FinalBranch, RepoPath,
       RemoteExists, RemoteText, ErrMsg) then
    Exit;

  if RemoteExists and (Scope = gccCustomRefs) then
    FinalText := MergePlainDestinationText(RemoteText, NewText,
      ProjectVersificationOrDefault(Project))
  else
    FinalText := NewText;

  if RemoteExists and (NormalizeLFText(RemoteText) = NormalizeLFText(FinalText)) then
  begin
    NoChanges := True;
    ChangedLines := 0;
    Result := True;
    Exit;
  end;

  if RemoteExists then
    ChangedLines := CountBookTextChangedLines(RemoteText, FinalText)
  else
    ChangedLines := VerseCount;

  MsgToUse := Trim(CommitMessage);
  if MsgToUse = '' then
  begin
    if RemoteExists then
      MsgToUse := Format('Update %s (%d verse(s), %d changed)', [FileName, VerseCount, ChangedLines])
    else
      MsgToUse := Format('Add %s (%d verse(s))', [FileName, VerseCount]);
  end;

  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-book-commit-' + IntToStr(GetTickCount64);
  ForceDirectories(TempDir);
  TempFile := IncludeTrailingPathDelimiter(TempDir) + 'payload.txt';
  LocalPaths := TStringList.Create;
  RepoPaths := TStringList.Create;
  try
    RawBytes := NormalizeLFText(FinalText);
    FS := TFileStream.Create(TempFile, fmCreate);
    try
      if Length(RawBytes) > 0 then
        FS.WriteBuffer(RawBytes[1], Length(RawBytes));
    finally
      FS.Free;
    end;

    LocalPaths.Add(TempFile);
    RepoPaths.Add(RepoPath);
    if not CommitFilesToBranch(Token, Owner, Repo, TargetBranch, MsgToUse,
         LocalPaths, RepoPaths, Progress, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
      Exit;
    Result := True;
  finally
    RepoPaths.Free;
    LocalPaths.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

function CommitBookCodeToGitHub(Project: TProject; const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer;
  const BookName, CommitMessage: string; Progress: TGitHubPublishProgressProc;
  out RepoPath, FinalBranch, CommitUrl: string;
  out VerseCount, ChangedLines: Integer; out NoChanges: Boolean;
  out ErrMsg: string; UseInactiveDestination: Boolean): Boolean;
begin
  Result := CommitScopedCodeToGitHub(Project, Token, Link, gccBook, BookID,
    BookName, 0, 0, '', CommitMessage, Progress, RepoPath, FinalBranch,
    CommitUrl, VerseCount, ChangedLines, NoChanges, ErrMsg, UseInactiveDestination);
end;

function BuildSingleVersePatchText(BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification): string;
begin
  Result := '';
  if (BookID <= 0) or (VerseNum <= 0) or (Trim(RawDestinationText) = '') then
    Exit;
  Result := FormatBookVerseLineForVersification(BookID, Chapter, VerseNum,
    BookName, RawDestinationText, Versification) + #10;
end;

function CommitSingleVerseToGitHub(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification;
  out RepoPath, FinalBranch, CommitUrl: string;
  out NoChanges: Boolean; out ErrMsg: string): Boolean;
var
  Owner, Repo, TargetBranch, PatchText, RemoteText, FinalText: string;
  CommitSha, MsgToUse, ChapLbl, VerseLbl, DisplayBook: string;
  TempDir, TempFile: string;
  RemoteExists: Boolean;
  LocalPaths, RepoPaths: TStringList;
  FS: TFileStream;
  RawBytes: RawByteString;
  Code: Integer;
  Data: TJSONData;
begin
  Result := False;
  RepoPath := '';
  FinalBranch := '';
  CommitUrl := '';
  NoChanges := False;
  ErrMsg := '';

  if Trim(Token) = '' then
  begin
    ErrMsg := 'No GitHub token is configured.';
    Exit;
  end;
  if not ParseGitHubOwnerRepo(Link.RepoUrl, Owner, Repo) then
  begin
    ErrMsg := 'No valid GitHub repository URL is configured.';
    Exit;
  end;
  PatchText := BuildSingleVersePatchText(BookID, BookName, Chapter, VerseNum,
    RawDestinationText, Versification);
  if PatchText = '' then
  begin
    NoChanges := True;
    Result := True;
    Exit;
  end;

  TargetBranch := Trim(Link.BookCommitBranch);
  if TargetBranch = '' then
    TargetBranch := Trim(Link.BranchName);
  if TargetBranch = '' then
  begin
    if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo,
         Token, nil, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
        TargetBranch := TJSONObject(Data).Get('default_branch', 'main')
      else
        TargetBranch := 'main';
    finally
      Data.Free;
    end;
  end;
  FinalBranch := TargetBranch;

  RepoPath := ResolveBookCodeRepoPath(Link.BookCommitFolder, BookID, BookName,
    Versification);
  if not FetchGitHubRepoFileText(Token, Owner, Repo, FinalBranch, RepoPath,
       RemoteExists, RemoteText, ErrMsg) then
    Exit;

  if RemoteExists then
    FinalText := MergePlainDestinationText(RemoteText, PatchText, Versification)
  else
    FinalText := PatchText;

  if RemoteExists and (NormalizeLFText(RemoteText) = NormalizeLFText(FinalText)) then
  begin
    NoChanges := True;
    Result := True;
    Exit;
  end;

  DisplayBook := Trim(BookName);
  if DisplayBook = '' then
    DisplayBook := DefaultBookNameByID(BookID, Versification);
  ChapLbl := FormatProjectChapterLabel(BookID, Chapter, Versification);
  VerseLbl := FormatProjectVerseLabel(BookID, Chapter, VerseNum, Versification);
  MsgToUse := Format('Update %s %s:%s', [DisplayBook, ChapLbl, VerseLbl]);

  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-verse-commit-' + IntToStr(GetTickCount64) + '-' +
    IntToStr(InterlockedIncrement(GTempCommitDirSeq));
  ForceDirectories(TempDir);
  TempFile := IncludeTrailingPathDelimiter(TempDir) + 'payload.txt';
  LocalPaths := TStringList.Create;
  RepoPaths := TStringList.Create;
  try
    RawBytes := NormalizeLFText(FinalText);
    FS := TFileStream.Create(TempFile, fmCreate);
    try
      if Length(RawBytes) > 0 then
        FS.WriteBuffer(RawBytes[1], Length(RawBytes));
    finally
      FS.Free;
    end;

    LocalPaths.Add(TempFile);
    RepoPaths.Add(RepoPath);
    if not CommitFilesToBranch(Token, Owner, Repo, TargetBranch, MsgToUse,
         LocalPaths, RepoPaths, nil, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
      Exit;
    Result := True;
  finally
    RepoPaths.Free;
    LocalPaths.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

function TryParseIsoUtcDateTime(const IsoStr: string; out UtcDt: TDateTime): Boolean;
var
  S: string;
  Yr, Mo, Dy, Hr, Mn, Sc: Integer;
begin
  Result := False;
  UtcDt := 0;
  S := Trim(IsoStr);
  if Length(S) < 19 then
    Exit;
  if (S[5] <> '-') or (S[8] <> '-') or ((S[11] <> 'T') and (S[11] <> ' ')) or
     (S[14] <> ':') or (S[17] <> ':') then
    Exit;
  if not (TryStrToInt(Copy(S, 1, 4), Yr) and
          TryStrToInt(Copy(S, 6, 2), Mo) and
          TryStrToInt(Copy(S, 9, 2), Dy) and
          TryStrToInt(Copy(S, 12, 2), Hr) and
          TryStrToInt(Copy(S, 15, 2), Mn) and
          TryStrToInt(Copy(S, 18, 2), Sc)) then
    Exit;
  Result := TryEncodeDateTime(Yr, Mo, Dy, Hr, Mn, Sc, 0, UtcDt);
end;

function FetchGitHubFileLastCommitIso(const Token, Owner, Repo, Branch,
  RepoPath: string; out CommitIso: string): Boolean;
var
  Code: Integer;
  Data: TJSONData;
  Arr: TJSONArray;
  FirstObj, CommitObj, SubObj: TJSONObject;
  ErrIgnore, Endpoint: string;
begin
  Result := False;
  CommitIso := '';
  Endpoint := '/repos/' + Owner + '/' + Repo + '/commits?path=' +
    EncodeURLElement(NormalizeRepoRelativePath(RepoPath)) +
    '&sha=' + EncodeURLElement(Branch) + '&per_page=1';
  if not GitHubJsonRequest('GET', Endpoint, Token, nil, Code, Data, ErrIgnore) then
  begin
    Data.Free;
    Exit;
  end;
  try
    if Assigned(Data) and (Data.JSONType = jtArray) then
    begin
      Arr := TJSONArray(Data);
      if (Arr.Count > 0) and (Arr.Items[0].JSONType = jtObject) then
      begin
        FirstObj := TJSONObject(Arr.Items[0]);
        CommitObj := FirstObj.Find('commit', jtObject) as TJSONObject;
        if Assigned(CommitObj) then
        begin
          SubObj := CommitObj.Find('committer', jtObject) as TJSONObject;
          if Assigned(SubObj) then
            CommitIso := Trim(SubObj.Get('date', ''));
          if CommitIso = '' then
          begin
            SubObj := CommitObj.Find('author', jtObject) as TJSONObject;
            if Assigned(SubObj) then
              CommitIso := Trim(SubObj.Get('date', ''));
          end;
          Result := CommitIso <> '';
        end;
      end;
    end;
  finally
    Data.Free;
  end;
end;

function CommitFullBookSnapshotToGitHub(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  const FullBookPlainText: string; Versification: TBibleVersification;
  const CommitMessage: string; out RepoPath, FinalBranch, CommitUrl: string;
  out ChangedLines: Integer; out NoChanges: Boolean; out ErrMsg: string): Boolean;
var
  Owner, Repo, TargetBranch, RemoteText, CommitSha, MsgToUse, DisplayBook: string;
  TempDir, TempFile: string;
  RemoteExists: Boolean;
  LocalPaths, RepoPaths: TStringList;
  FS: TFileStream;
  RawBytes: RawByteString;
  Code: Integer;
  Data: TJSONData;
begin
  Result := False;
  RepoPath := '';
  FinalBranch := '';
  CommitUrl := '';
  ChangedLines := 0;
  NoChanges := False;
  ErrMsg := '';

  if Trim(Token) = '' then
  begin
    ErrMsg := 'No GitHub token is configured.';
    Exit;
  end;
  if not ParseGitHubOwnerRepo(Link.RepoUrl, Owner, Repo) then
  begin
    ErrMsg := 'No valid GitHub repository URL is configured.';
    Exit;
  end;
  if Trim(FullBookPlainText) = '' then
  begin
    NoChanges := True;
    Result := True;
    Exit;
  end;

  TargetBranch := Trim(Link.BookCommitBranch);
  if TargetBranch = '' then
    TargetBranch := Trim(Link.BranchName);
  if TargetBranch = '' then
  begin
    if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo,
         Token, nil, Code, Data, ErrMsg) then
    begin
      Data.Free;
      Exit;
    end;
    try
      if Assigned(Data) and (Data.JSONType = jtObject) then
        TargetBranch := TJSONObject(Data).Get('default_branch', 'main')
      else
        TargetBranch := 'main';
    finally
      Data.Free;
    end;
  end;
  FinalBranch := TargetBranch;

  RepoPath := ResolveBookCodeRepoPath(Link.BookCommitFolder, BookID, BookName,
    Versification);
  if not FetchGitHubRepoFileText(Token, Owner, Repo, FinalBranch, RepoPath,
       RemoteExists, RemoteText, ErrMsg) then
    Exit;

  if RemoteExists and (NormalizeLFText(RemoteText) = NormalizeLFText(FullBookPlainText)) then
  begin
    NoChanges := True;
    Result := True;
    Exit;
  end;

  if RemoteExists then
    ChangedLines := CountBookTextChangedLines(RemoteText, FullBookPlainText)
  else
    ChangedLines := CountBookTextChangedLines('', FullBookPlainText);

  DisplayBook := Trim(BookName);
  if DisplayBook = '' then
    DisplayBook := DefaultBookNameByID(BookID, Versification);
  MsgToUse := Trim(CommitMessage);
  if MsgToUse = '' then
    MsgToUse := Format('Sync %s (%d line(s) updated from The Bible Maker)',
      [DisplayBook, ChangedLines]);

  TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'tbm-book-sync-' + IntToStr(GetTickCount64) + '-' +
    IntToStr(InterlockedIncrement(GTempCommitDirSeq));
  ForceDirectories(TempDir);
  TempFile := IncludeTrailingPathDelimiter(TempDir) + 'payload.txt';
  LocalPaths := TStringList.Create;
  RepoPaths := TStringList.Create;
  try
    RawBytes := NormalizeLFText(FullBookPlainText);
    FS := TFileStream.Create(TempFile, fmCreate);
    try
      if Length(RawBytes) > 0 then
        FS.WriteBuffer(RawBytes[1], Length(RawBytes));
    finally
      FS.Free;
    end;

    LocalPaths.Add(TempFile);
    RepoPaths.Add(RepoPath);
    if not CommitFilesToBranch(Token, Owner, Repo, TargetBranch, MsgToUse,
         LocalPaths, RepoPaths, nil, FinalBranch, CommitSha, CommitUrl, ErrMsg) then
      Exit;
    Result := True;
  finally
    RepoPaths.Free;
    LocalPaths.Free;
    if DirectoryExists(TempDir) then
      DeleteDirectory(TempDir, False);
  end;
end;

type
  TGitHubAutoVerseCommitJob = record
    Token: string;
    Link: TGitHubProjectLink;
    BookID: Integer;
    BookName: string;
    Chapter: Integer;
    VerseNum: Integer;
    RawDestinationText: string;
    OverrideFullBookText: string;
    Versification: TBibleVersification;
  end;

  TGitHubAutoVerseCommitWorker = class(TThread)
  private
    FLock: TCriticalSection;
    FWakeEvent: TEvent;
    FJobs: array of TGitHubAutoVerseCommitJob;
    FNotifyMsgs: TStringList;
    FNotifyFlags: array of Boolean;
    FOnNotify: TGitHubAutoVerseCommitNotify;
    procedure PostStatus(const Msg: string; Succeeded: Boolean);
    procedure DispatchNotify;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Enqueue(const Job: TGitHubAutoVerseCommitJob;
      OnNotify: TGitHubAutoVerseCommitNotify);
    procedure ClearNotify;
  end;

var
  GAutoVerseCommitWorker: TGitHubAutoVerseCommitWorker = nil;
  GAutoVerseCommitLock: TCriticalSection = nil;

constructor TGitHubAutoVerseCommitWorker.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FLock := TCriticalSection.Create;
  FWakeEvent := TEvent.Create(nil, False, False, '');
  FNotifyMsgs := TStringList.Create;
  SetLength(FJobs, 0);
  SetLength(FNotifyFlags, 0);
  FOnNotify := nil;
  Start;
end;

destructor TGitHubAutoVerseCommitWorker.Destroy;
begin
  FNotifyMsgs.Free;
  FWakeEvent.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TGitHubAutoVerseCommitWorker.ClearNotify;
begin
  FLock.Enter;
  try
    FOnNotify := nil;
    FNotifyMsgs.Clear;
    SetLength(FNotifyFlags, 0);
  finally
    FLock.Leave;
  end;
end;

procedure TGitHubAutoVerseCommitWorker.Enqueue(const Job: TGitHubAutoVerseCommitJob;
  OnNotify: TGitHubAutoVerseCommitNotify);
var
  N: Integer;
begin
  FLock.Enter;
  try
    if Assigned(OnNotify) then
      FOnNotify := OnNotify;
    N := Length(FJobs);
    SetLength(FJobs, N + 1);
    FJobs[N] := Job;
  finally
    FLock.Leave;
  end;
  FWakeEvent.SetEvent;
end;

procedure TGitHubAutoVerseCommitWorker.PostStatus(const Msg: string; Succeeded: Boolean);
var
  N: Integer;
begin
  if Terminated then Exit;
  FLock.Enter;
  try
    if not Assigned(FOnNotify) then Exit;
    N := Length(FNotifyFlags);
    SetLength(FNotifyFlags, N + 1);
    FNotifyFlags[N] := Succeeded;
    FNotifyMsgs.Add(Msg);
  finally
    FLock.Leave;
  end;
  TThread.Queue(Self, @DispatchNotify);
end;

procedure TGitHubAutoVerseCommitWorker.DispatchNotify;
var
  Msgs: TStringList;
  Flags: array of Boolean;
  Callback: TGitHubAutoVerseCommitNotify;
  I: Integer;
begin
  Msgs := TStringList.Create;
  try
    SetLength(Flags, 0);
    Callback := nil;
    FLock.Enter;
    try
      Callback := FOnNotify;
      Msgs.Assign(FNotifyMsgs);
      Flags := Copy(FNotifyFlags);
      FNotifyMsgs.Clear;
      SetLength(FNotifyFlags, 0);
    finally
      FLock.Leave;
    end;
    if Assigned(Callback) then
      for I := 0 to Msgs.Count - 1 do
        if I < Length(Flags) then
          Callback(Msgs[I], Flags[I]);
  finally
    Msgs.Free;
  end;
end;

procedure TGitHubAutoVerseCommitWorker.Execute;
var
  Job: TGitHubAutoVerseCommitJob;
  HasJob, NoChanges, Ok: Boolean;
  RepoPath, FinalBranch, CommitUrl, ErrMsg, RefLbl, DisplayBook: string;
  I, ChangedLines: Integer;
begin
  while not Terminated do
  begin
    HasJob := False;
    FLock.Enter;
    try
      if Length(FJobs) > 0 then
      begin
        Job := FJobs[0];
        for I := 0 to High(FJobs) - 1 do
          FJobs[I] := FJobs[I + 1];
        SetLength(FJobs, Length(FJobs) - 1);
        HasJob := True;
      end;
    finally
      FLock.Leave;
    end;

    if not HasJob then
    begin
      FWakeEvent.WaitFor(500);
      Continue;
    end;

    DisplayBook := Trim(Job.BookName);
    if DisplayBook = '' then
      DisplayBook := DefaultBookNameByID(Job.BookID, Job.Versification);
    RefLbl := Format('%s %s:%s', [DisplayBook,
      FormatProjectChapterLabel(Job.BookID, Job.Chapter, Job.Versification),
      FormatProjectVerseLabel(Job.BookID, Job.Chapter, Job.VerseNum, Job.Versification)]);

    try
      if Trim(Job.OverrideFullBookText) <> '' then
      begin
        Ok := CommitFullBookSnapshotToGitHub(Job.Token, Job.Link, Job.BookID,
          DisplayBook, Job.OverrideFullBookText, Job.Versification, '',
          RepoPath, FinalBranch, CommitUrl, ChangedLines, NoChanges, ErrMsg);
        if Ok then
        begin
          if not NoChanges then
            PostStatus(Format('GitHub: synced %s (%d line(s) updated in %s)',
              [DisplayBook, ChangedLines, RepoPath]), True);
        end
        else
          PostStatus(Format('GitHub auto-commit skipped for %s (offline/error)', [DisplayBook]), False);
      end
      else
      begin
        Ok := CommitSingleVerseToGitHub(Job.Token, Job.Link, Job.BookID,
          DisplayBook, Job.Chapter, Job.VerseNum, Job.RawDestinationText,
          Job.Versification, RepoPath, FinalBranch, CommitUrl, NoChanges, ErrMsg);
        if Ok then
        begin
          if not NoChanges then
            PostStatus(Format('GitHub: committed %s (%s)', [RefLbl, RepoPath]), True);
        end
        else
          PostStatus(Format('GitHub auto-commit skipped for %s (offline/error)', [RefLbl]), False);
      end;
    except
      PostStatus(Format('GitHub auto-commit skipped for %s (offline/error)', [RefLbl]), False);
    end;
  end;
end;

procedure EnqueueGitHubAutoVerseCommit(const Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; const RawDestinationText: string;
  Versification: TBibleVersification; OnNotify: TGitHubAutoVerseCommitNotify;
  const OverrideFullBookText: string);
var
  Job: TGitHubAutoVerseCommitJob;
begin
  Job.Token := Token;
  Job.Link := Link;
  Job.BookID := BookID;
  Job.BookName := BookName;
  Job.Chapter := Chapter;
  Job.VerseNum := VerseNum;
  Job.RawDestinationText := RawDestinationText;
  Job.OverrideFullBookText := OverrideFullBookText;
  Job.Versification := Versification;
  GAutoVerseCommitLock.Enter;
  try
    if GAutoVerseCommitWorker = nil then
      GAutoVerseCommitWorker := TGitHubAutoVerseCommitWorker.Create;
    GAutoVerseCommitWorker.Enqueue(Job, OnNotify);
  finally
    GAutoVerseCommitLock.Leave;
  end;
end;

type
  TGitHubStartupDiffThread = class(TThread)
  private
    FProjectFile: string;
    FToken: string;
    FLink: TGitHubProjectLink;
    FBookID: Integer;
    FBookName: string;
    FLocalBookPlainText: string;
    FLocalModTimeUtc: TDateTime;
    FVersification: TBibleVersification;
    FOnNotify: TGitHubStartupDiffNotify;
    FResult: TGitHubStartupDiffResult;
    procedure DispatchResult;
  protected
    procedure Execute; override;
  public
    constructor Create(const AProjectFile, AToken: string;
      const ALink: TGitHubProjectLink; ABookID: Integer; const ABookName: string;
      const ALocalBookPlainText: string; ALocalModTimeUtc: TDateTime;
      AVersification: TBibleVersification; AOnNotify: TGitHubStartupDiffNotify);
  end;

var
  GStartupDiffActiveNotify: TGitHubStartupDiffNotify = nil;

constructor TGitHubStartupDiffThread.Create(const AProjectFile, AToken: string;
  const ALink: TGitHubProjectLink; ABookID: Integer; const ABookName: string;
  const ALocalBookPlainText: string; ALocalModTimeUtc: TDateTime;
  AVersification: TBibleVersification; AOnNotify: TGitHubStartupDiffNotify);
begin
  inherited Create(True);
  FreeOnTerminate := True;
  FProjectFile := AProjectFile;
  FToken := AToken;
  FLink := ALink;
  FBookID := ABookID;
  FBookName := ABookName;
  FLocalBookPlainText := ALocalBookPlainText;
  FLocalModTimeUtc := ALocalModTimeUtc;
  FVersification := AVersification;
  FOnNotify := AOnNotify;
  Start;
end;

procedure TGitHubStartupDiffThread.DispatchResult;
var
  Callback: TGitHubStartupDiffNotify;
begin
  Callback := nil;
  if Assigned(GAutoVerseCommitLock) then
  begin
    GAutoVerseCommitLock.Enter;
    try
      if Assigned(GStartupDiffActiveNotify) then
        Callback := FOnNotify;
    finally
      GAutoVerseCommitLock.Leave;
    end;
  end;
  if Assigned(Callback) then
    Callback(FResult.Success, FResult.RemoteExists, FResult.LocalIsMoreRecent,
      FResult.BookID, FResult.ChangedLines, FResult.ProjectFile,
      FResult.BookName, FResult.RepoPath, FResult.BranchName);
end;

procedure TGitHubStartupDiffThread.Execute;
var
  Owner, Repo, TargetBranch, RemoteText, ErrMsg, CommitIso: string;
  RemoteExists: Boolean;
  Code: Integer;
  Data: TJSONData;
  RemoteUtc: TDateTime;
begin
  FResult := Default(TGitHubStartupDiffResult);
  FResult.ProjectFile := FProjectFile;
  FResult.BookID := FBookID;
  FResult.BookName := FBookName;
  try
    if (Trim(FToken) = '') or (Trim(FLocalBookPlainText) = '') or
       (not ParseGitHubOwnerRepo(FLink.RepoUrl, Owner, Repo)) then
      Exit;

    TargetBranch := Trim(FLink.BookCommitBranch);
    if TargetBranch = '' then
      TargetBranch := Trim(FLink.BranchName);
    if TargetBranch = '' then
    begin
      if not GitHubJsonRequest('GET', '/repos/' + Owner + '/' + Repo,
           FToken, nil, Code, Data, ErrMsg) then
      begin
        Data.Free;
        FResult.ErrMsg := ErrMsg;
        Exit;
      end;
      try
        if Assigned(Data) and (Data.JSONType = jtObject) then
          TargetBranch := TJSONObject(Data).Get('default_branch', 'main')
        else
          TargetBranch := 'main';
      finally
        Data.Free;
      end;
    end;
    FResult.BranchName := TargetBranch;
    FResult.RepoPath := ResolveBookCodeRepoPath(FLink.BookCommitFolder,
      FBookID, FBookName, FVersification);

    if not FetchGitHubRepoFileText(FToken, Owner, Repo, TargetBranch,
         FResult.RepoPath, RemoteExists, RemoteText, ErrMsg) then
    begin
      FResult.ErrMsg := ErrMsg;
      Exit;
    end;

    FResult.RemoteExists := RemoteExists;
    if RemoteExists then
    begin
      if NormalizeLFText(RemoteText) = NormalizeLFText(FLocalBookPlainText) then
        FResult.ChangedLines := 0
      else
        FResult.ChangedLines := CountBookTextChangedLines(RemoteText, FLocalBookPlainText);
      if (FResult.ChangedLines > 0) and
         FetchGitHubFileLastCommitIso(FToken, Owner, Repo, TargetBranch,
           FResult.RepoPath, CommitIso) then
      begin
        FResult.RemoteCommitDateIso := CommitIso;
        if TryParseIsoUtcDateTime(CommitIso, RemoteUtc) and (FLocalModTimeUtc > 0) then
          FResult.LocalIsMoreRecent := FLocalModTimeUtc > RemoteUtc
        else
          FResult.LocalIsMoreRecent := True;
      end
      else
        FResult.LocalIsMoreRecent := FResult.ChangedLines > 0;
    end
    else
    begin
      FResult.ChangedLines := CountBookTextChangedLines('', FLocalBookPlainText);
      FResult.LocalIsMoreRecent := FResult.ChangedLines > 0;
    end;

    FResult.Success := True;
    if not Terminated then
      TThread.Queue(Self, @DispatchResult);
  except
    on E: Exception do
      FResult.ErrMsg := E.Message;
  end;
end;

procedure StartGitHubStartupDiffCheck(const ProjectFile, Token: string;
  const Link: TGitHubProjectLink; BookID: Integer; const BookName: string;
  const LocalBookPlainText: string; LocalModTimeUtc: TDateTime;
  Versification: TBibleVersification; OnNotify: TGitHubStartupDiffNotify);
begin
  if (GAutoVerseCommitLock = nil) or (Trim(Token) = '') or
     (Trim(LocalBookPlainText) = '') then
    Exit;
  GAutoVerseCommitLock.Enter;
  try
    GStartupDiffActiveNotify := OnNotify;
  finally
    GAutoVerseCommitLock.Leave;
  end;
  TGitHubStartupDiffThread.Create(ProjectFile, Token, Link, BookID, BookName,
    LocalBookPlainText, LocalModTimeUtc, Versification, OnNotify);
end;

procedure ShutdownGitHubAutoVerseCommitWorker;
var
  W: TGitHubAutoVerseCommitWorker;
begin
  if GAutoVerseCommitLock = nil then Exit;
  GAutoVerseCommitLock.Enter;
  try
    GStartupDiffActiveNotify := nil;
  finally
    GAutoVerseCommitLock.Leave;
  end;
  W := nil;
  GAutoVerseCommitLock.Enter;
  try
    W := GAutoVerseCommitWorker;
    GAutoVerseCommitWorker := nil;
  finally
    GAutoVerseCommitLock.Leave;
  end;
  if Assigned(W) then
  begin
    W.ClearNotify;
    W.Terminate;
    W.FWakeEvent.SetEvent;
    W.WaitFor;
    W.Free;
  end;
end;

initialization
  GAutoVerseCommitLock := TCriticalSection.Create;

finalization
  ShutdownGitHubAutoVerseCommitWorker;
  FreeAndNil(GAutoVerseCommitLock);

end.
