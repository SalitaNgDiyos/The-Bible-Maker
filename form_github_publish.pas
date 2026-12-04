unit form_github_publish;

{ Skinned modal dialog for linking an iBiblia project to a GitHub repository
  and publishing exported Bible modules directly to GitHub Releases, branches,
  and the Timotheos Bible app (real-time live AMB updates). }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles, Controls, Forms,
  Project, github_publisher;

function ShowGitHubPublishDialog(AOwner: TComponent; AProject: TProject;
  AIni: TIniFile): Boolean;

function ShowGitHubCodeCommitDialog(AOwner: TComponent; AProject: TProject;
  AIni: TIniFile; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; out SelectedScope: TGitHubCodeCommitScope;
  out FileName, CommitMessage, CustomRefsSpec: string;
  SelectedTreeRefs: TStrings = nil): Boolean;

implementation

uses
  StdCtrls, ExtCtrls, ComCtrls, Dialogs, Graphics, LCLIntf, LazFileUtils, FileUtil,
  Math, StrUtils,
  ui_style, unitskins, project_change_log, BibleScope, lxx_rahlfs_versification,
  FormExportSelection;

type
  TGitHubPublishForm = class;

  TGitHubPublishWorker = class(TThread)
  private
    FOwnerForm: TGitHubPublishForm;
    FToken: string;
    FLink: TGitHubProjectLink;
    FFiles: TStringList;
    FTheWordFile: string;
    FCommitMsg: string;
    FPendingLogMsg: string;
    FSuccess: Boolean;
    FResultSummary: string;
    FErrMsg: string;
    procedure ThreadProgress(const Msg: string);
    procedure SyncAppendLog;
    procedure SyncCompleted;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwnerForm: TGitHubPublishForm; const AToken: string;
      const ALink: TGitHubProjectLink; AFiles: TStrings;
      const ATheWordFile, ACommitMsg: string);
    destructor Destroy; override;
  end;

  TGitHubPublishForm = class(TForm)
  private
    FProject: TProject;
    FIni: TIniFile;
    FPageControl: TPageControl;
    FTabPublish: TTabSheet;
    FTabConnection: TTabSheet;

    // Publish tab
    FGrpRepo: TGroupBox;
    FLblDestSlot: TLabel;
    FComboDestSlot: TComboBox;
    FCurrentSlotUseInactive: Boolean;
    FLblRepo: TLabel;
    FEditRepoUrl: TEdit;
    FLblTokenBadge: TLabel;

    FGrpContent: TGroupBox;
    FLblTextKind: TLabel;
    FComboTextKind: TComboBox;
    FLblBaseName: TLabel;
    FEditBaseName: TEdit;
    FLblFormats: TLabel;
    FCbFmtTheWord: TCheckBox;
    FCbFmtUsfmZip: TCheckBox;
    FCbFmtESwordBbli: TCheckBox;
    FCbSyncReadmeAbout: TCheckBox;
    FLblPreview: TLabel;

    FGrpTargets: TGroupBox;
    FCbUpdateRelease: TCheckBox;
    FLblReleaseTag: TLabel;
    FEditReleaseTag: TEdit;
    FCbCommitBranch: TCheckBox;
    FEditBranchName: TEdit;
    FLblBranchFolder: TLabel;
    FEditBranchFolder: TEdit;
    FCbTimotheos: TCheckBox;
    FLblTimotheosSummary: TLabel;

    FLblCommitMsg: TLabel;
    FEditCommitMsg: TEdit;
    FProgressBar: TProgressBar;
    FMemoLog: TMemo;

    // Connection & Timotheos tab
    FGrpAuth: TGroupBox;
    FLblAuthHelp: TLabel;
    FLblToken: TLabel;
    FEditToken: TEdit;
    FBtnDetectCLI: TButton;
    FBtnOpenTokenPage: TButton;
    FBtnSaveToken: TButton;
    FBtnClearToken: TButton;
    FBtnTestConn: TButton;
    FLblConnStatus: TLabel;

    FGrpTimotheosCfg: TGroupBox;
    FLblTimRepo: TLabel;
    FEditTimRepo: TEdit;
    FLblTimBranch: TLabel;
    FEditTimBranch: TEdit;
    FLblTimPath: TLabel;
    FEditTimPath: TEdit;
    FCbTimSkipCI: TCheckBox;

    FGrpBookCommitCfg: TGroupBox;
    FLblBookCommitBranch: TLabel;
    FEditBookCommitBranch: TEdit;
    FLblBookCommitFolder: TLabel;
    FEditBookCommitFolder: TEdit;
    FCbAutoCommitOnVerseChange: TCheckBox;
    FCbConfirmPushOnClose: TCheckBox;
    FLblBookCommitSummary: TLabel;

    // Footer
    FFooterPanel: TPanel;
    FLblLastPublished: TLabel;
    FBtnSave: TButton;
    FBtnPublish: TButton;
    FBtnClose: TButton;

    FPublishing: Boolean;
    FSettingsSaved: Boolean;
    FTempDir: string;
    FWorker: TGitHubPublishWorker;
    FClosingAfterDone: Boolean;

    procedure BuildUI;
    procedure LayoutControls;
    procedure ApplyTheme;
    function SelectedSlotUseInactive: Boolean;
    function SelectedDestLabel: string;
    procedure DestSlotChangeHandler(Sender: TObject);
    procedure LoadFromProject;
    function CollectLinkFromUI: TGitHubProjectLink;
    procedure RefreshPreviews(Sender: TObject);
    procedure RefreshTokenStatusBadge;
    procedure AppendLog(const Msg: string);
    procedure SetControlsEnabledForPublish(Idle: Boolean);
    procedure FormShowHandler(Sender: TObject);
    procedure FormResizeHandler(Sender: TObject);
    procedure FormCloseQueryHandler(Sender: TObject; var CanClose: Boolean);
    procedure PageControlChangeHandler(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure PublishClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure DetectCLIClick(Sender: TObject);
    procedure OpenTokenPageClick(Sender: TObject);
    procedure SaveTokenClick(Sender: TObject);
    procedure ClearTokenClick(Sender: TObject);
    procedure TestConnClick(Sender: TObject);
    procedure WorkerFinished(ASuccess: Boolean; const ASummary, AErrMsg: string;
      const APublishedLink: TGitHubProjectLink);
  public
    constructor CreateDialog(AOwner: TComponent; AProject: TProject; AIni: TIniFile);
    destructor Destroy; override;
    property SettingsSaved: Boolean read FSettingsSaved;
  end;

function ShowGitHubPublishDialog(AOwner: TComponent; AProject: TProject;
  AIni: TIniFile): Boolean;
var
  Dlg: TGitHubPublishForm;
begin
  Result := False;
  if not Assigned(AProject) then
    Exit;
  Dlg := TGitHubPublishForm.CreateDialog(AOwner, AProject, AIni);
  try
    Dlg.ShowModal;
    Result := Dlg.SettingsSaved;
  finally
    Dlg.Free;
  end;
end;

{ ----------------------------------------------------- TGitHubPublishWorker -- }

constructor TGitHubPublishWorker.Create(AOwnerForm: TGitHubPublishForm;
  const AToken: string; const ALink: TGitHubProjectLink; AFiles: TStrings;
  const ATheWordFile, ACommitMsg: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FOwnerForm := AOwnerForm;
  FToken := AToken;
  FLink := ALink;
  FFiles := TStringList.Create;
  if Assigned(AFiles) then
    FFiles.AddStrings(AFiles);
  FTheWordFile := ATheWordFile;
  FCommitMsg := ACommitMsg;
end;

destructor TGitHubPublishWorker.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

procedure TGitHubPublishWorker.ThreadProgress(const Msg: string);
begin
  FPendingLogMsg := Msg;
  Synchronize(@SyncAppendLog);
end;

procedure TGitHubPublishWorker.SyncAppendLog;
begin
  if Assigned(FOwnerForm) then
    FOwnerForm.AppendLog(FPendingLogMsg);
end;

procedure TGitHubPublishWorker.SyncCompleted;
begin
  if Assigned(FOwnerForm) then
    FOwnerForm.WorkerFinished(FSuccess, FResultSummary, FErrMsg, FLink);
end;

procedure TGitHubPublishWorker.Execute;
begin
  FSuccess := False;
  FResultSummary := '';
  FErrMsg := '';
  try
    FSuccess := PublishToGitHub(FToken, FLink, FFiles, FTheWordFile,
      FCommitMsg, @ThreadProgress, FResultSummary, FErrMsg);
  except
    on E: Exception do
    begin
      FSuccess := False;
      FErrMsg := E.Message;
    end;
  end;
  Synchronize(@SyncCompleted);
end;

{ ------------------------------------------------------- TGitHubPublishForm -- }

constructor TGitHubPublishForm.CreateDialog(AOwner: TComponent;
  AProject: TProject; AIni: TIniFile);
begin
  inherited CreateNew(AOwner);
  FProject := AProject;
  FIni := AIni;
  FPublishing := False;
  FSettingsSaved := False;
  FCurrentSlotUseInactive := False;
  FTempDir := '';
  FWorker := nil;
  FClosingAfterDone := False;
  BuildUI;
  LoadFromProject;
  ApplyTheme;
end;

destructor TGitHubPublishForm.Destroy;
begin
  if Assigned(FWorker) then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  if (FTempDir <> '') and DirectoryExists(FTempDir) then
    DeleteDirectory(FTempDir, False);
  inherited Destroy;
end;

procedure TGitHubPublishForm.BuildUI;
var
  M: Integer;
begin
  Caption := 'Publish to GitHub';
  Position := poMainFormCenter;
  BorderStyle := bsSizeable;
  Width := UIScale(Self, 780);
  Height := UIScale(Self, 680);
  Constraints.MinWidth := UIScale(Self, 700);
  Constraints.MinHeight := UIScale(Self, 620);
  OnShow := @FormShowHandler;
  OnResize := @FormResizeHandler;
  OnCloseQuery := @FormCloseQueryHandler;

  M := UIScale(Self, 12);

  FFooterPanel := TPanel.Create(Self);
  FFooterPanel.Parent := Self;
  FFooterPanel.Align := alBottom;
  FFooterPanel.Height := UIScale(Self, 52);
  FFooterPanel.BevelOuter := bvNone;

  FLblLastPublished := TLabel.Create(Self);
  FLblLastPublished.Parent := FFooterPanel;
  FLblLastPublished.AutoSize := False;
  FLblLastPublished.ShowAccelChar := False;

  FBtnClose := TButton.Create(Self);
  FBtnClose.Parent := FFooterPanel;
  FBtnClose.Caption := 'Close';
  FBtnClose.OnClick := @CloseClick;

  FBtnPublish := TButton.Create(Self);
  FBtnPublish.Parent := FFooterPanel;
  FBtnPublish.Caption := 'Publish Now';
  FBtnPublish.Default := True;
  FBtnPublish.OnClick := @PublishClick;

  FBtnSave := TButton.Create(Self);
  FBtnSave.Parent := FFooterPanel;
  FBtnSave.Caption := 'Save Settings';
  FBtnSave.OnClick := @SaveClick;

  FPageControl := TPageControl.Create(Self);
  FPageControl.Parent := Self;
  FPageControl.Align := alClient;
  FPageControl.BorderSpacing.Around := M;
  FPageControl.OnChange := @PageControlChangeHandler;

  FTabPublish := TTabSheet.Create(FPageControl);
  FTabPublish.PageControl := FPageControl;
  FTabPublish.Caption := 'Publish';

  FTabConnection := TTabSheet.Create(FPageControl);
  FTabConnection.PageControl := FPageControl;
  FTabConnection.Caption := 'GitHub Connection, Book Commit && Timotheos';

  { ---- Tab 1: Publish ---- }
  FGrpRepo := TGroupBox.Create(Self);
  FGrpRepo.Parent := FTabPublish;
  FGrpRepo.Caption := 'Linked GitHub Repository';

  FLblDestSlot := TLabel.Create(Self);
  FLblDestSlot.Parent := FGrpRepo;
  FLblDestSlot.Caption := 'Destination text:';

  FComboDestSlot := TComboBox.Create(Self);
  FComboDestSlot.Parent := FGrpRepo;
  FComboDestSlot.Style := csDropDownList;
  FComboDestSlot.Items.Add('Destination 1');
  FComboDestSlot.Items.Add('Destination 2');
  FComboDestSlot.ItemIndex := 0;
  FComboDestSlot.OnChange := @DestSlotChangeHandler;

  FLblRepo := TLabel.Create(Self);
  FLblRepo.Parent := FGrpRepo;
  FLblRepo.Caption := 'Repository URL:';

  FEditRepoUrl := TEdit.Create(Self);
  FEditRepoUrl.Parent := FGrpRepo;
  FEditRepoUrl.TextHint := 'https://github.com/SalitaNgDiyos/Ang-Malayang-Biblia-Translation';
  FEditRepoUrl.OnChange := @RefreshPreviews;

  FLblTokenBadge := TLabel.Create(Self);
  FLblTokenBadge.Parent := FGrpRepo;
  FLblTokenBadge.AutoSize := False;
  FLblTokenBadge.ShowAccelChar := False;

  FGrpContent := TGroupBox.Create(Self);
  FGrpContent.Parent := FTabPublish;
  FGrpContent.Caption := 'What to Export && Publish';

  FLblTextKind := TLabel.Create(Self);
  FLblTextKind.Parent := FGrpContent;
  FLblTextKind.Caption := 'Text to publish:';

  FComboTextKind := TComboBox.Create(Self);
  FComboTextKind.Parent := FGrpContent;
  FComboTextKind.Style := csDropDownList;
  FComboTextKind.Items.Add('Destination text (tagged with Strong''s & morphology)');
  FComboTextKind.Items.Add('Source text (interlinear)');
  FComboTextKind.Items.Add('Source text (plain)');
  FComboTextKind.OnChange := @RefreshPreviews;

  FLblBaseName := TLabel.Create(Self);
  FLblBaseName.Parent := FGrpContent;
  FLblBaseName.Caption := 'File name base:';

  FEditBaseName := TEdit.Create(Self);
  FEditBaseName.Parent := FGrpContent;
  FEditBaseName.TextHint := 'amb+';
  FEditBaseName.OnChange := @RefreshPreviews;

  FLblFormats := TLabel.Create(Self);
  FLblFormats.Parent := FGrpContent;
  FLblFormats.Caption := 'Formats:';

  FCbFmtTheWord := TCheckBox.Create(Self);
  FCbFmtTheWord.Parent := FGrpContent;
  FCbFmtTheWord.Caption := 'theWord (.nt / .ot / .ont)';
  FCbFmtTheWord.OnClick := @RefreshPreviews;

  FCbFmtUsfmZip := TCheckBox.Create(Self);
  FCbFmtUsfmZip.Parent := FGrpContent;
  FCbFmtUsfmZip.Caption := 'USFM 3.0 (.usfm.zip)';
  FCbFmtUsfmZip.OnClick := @RefreshPreviews;

  FCbFmtESwordBbli := TCheckBox.Create(Self);
  FCbFmtESwordBbli.Parent := FGrpContent;
  FCbFmtESwordBbli.Caption := 'e-Sword 11+ (.bbli)';
  FCbFmtESwordBbli.OnClick := @RefreshPreviews;

  FCbSyncReadmeAbout := TCheckBox.Create(Self);
  FCbSyncReadmeAbout.Parent := FGrpContent;
  FCbSyncReadmeAbout.Caption := 'Sync module About page from GitHub repository README.md';

  FLblPreview := TLabel.Create(Self);
  FLblPreview.Parent := FGrpContent;
  FLblPreview.AutoSize := False;
  FLblPreview.WordWrap := True;
  FLblPreview.ShowAccelChar := False;

  FGrpTargets := TGroupBox.Create(Self);
  FGrpTargets.Parent := FTabPublish;
  FGrpTargets.Caption := 'Where to Publish';

  FCbUpdateRelease := TCheckBox.Create(Self);
  FCbUpdateRelease.Parent := FGrpTargets;
  FCbUpdateRelease.Caption := 'Update GitHub Release';
  FCbUpdateRelease.OnClick := @RefreshPreviews;

  FLblReleaseTag := TLabel.Create(Self);
  FLblReleaseTag.Parent := FGrpTargets;
  FLblReleaseTag.Caption := 'Release tag (blank = latest):';

  FEditReleaseTag := TEdit.Create(Self);
  FEditReleaseTag.Parent := FGrpTargets;
  FEditReleaseTag.TextHint := '(auto: latest release)';
  FEditReleaseTag.OnChange := @RefreshPreviews;

  FCbCommitBranch := TCheckBox.Create(Self);
  FCbCommitBranch.Parent := FGrpTargets;
  FCbCommitBranch.Caption := 'Also commit file(s) to branch:';
  FCbCommitBranch.OnClick := @RefreshPreviews;

  FEditBranchName := TEdit.Create(Self);
  FEditBranchName.Parent := FGrpTargets;
  FEditBranchName.TextHint := '(default branch)';

  FLblBranchFolder := TLabel.Create(Self);
  FLblBranchFolder.Parent := FGrpTargets;
  FLblBranchFolder.Caption := 'Folder:';

  FEditBranchFolder := TEdit.Create(Self);
  FEditBranchFolder.Parent := FGrpTargets;
  FEditBranchFolder.TextHint := '(repo root)';

  FCbTimotheos := TCheckBox.Create(Self);
  FCbTimotheos.Parent := FGrpTargets;
  FCbTimotheos.Caption := 'Push updated Bible to Timotheos app (real-time update for PC && Android users)';
  FCbTimotheos.OnClick := @RefreshPreviews;

  FLblTimotheosSummary := TLabel.Create(Self);
  FLblTimotheosSummary.Parent := FGrpTargets;
  FLblTimotheosSummary.AutoSize := False;
  FLblTimotheosSummary.ShowAccelChar := False;

  FLblCommitMsg := TLabel.Create(Self);
  FLblCommitMsg.Parent := FTabPublish;
  FLblCommitMsg.Caption := 'Commit / Release Note (optional):';

  FEditCommitMsg := TEdit.Create(Self);
  FEditCommitMsg.Parent := FTabPublish;
  FEditCommitMsg.TextHint := 'e.g. Updated Matthew & Mark Strong''s tags and wording';

  FProgressBar := TProgressBar.Create(Self);
  FProgressBar.Parent := FTabPublish;
  FProgressBar.Visible := False;

  FMemoLog := TMemo.Create(Self);
  FMemoLog.Parent := FTabPublish;
  FMemoLog.ReadOnly := True;
  FMemoLog.ScrollBars := ssVertical;

  { ---- Tab 2: GitHub Connection & Timotheos ---- }
  FGrpAuth := TGroupBox.Create(Self);
  FGrpAuth.Parent := FTabConnection;
  FGrpAuth.Caption := 'GitHub Sign-In (saved securely on this computer)';

  FLblAuthHelp := TLabel.Create(Self);
  FLblAuthHelp.Parent := FGrpAuth;
  FLblAuthHelp.AutoSize := False;
  FLblAuthHelp.WordWrap := True;
  FLblAuthHelp.ShowAccelChar := False;
  FLblAuthHelp.Caption :=
    'Paste a GitHub Personal Access Token (ghp_... or github_pat_... with "repo" or Contents Read & Write permission) ' +
    'once. It is stored securely in your operating system credential store and never written inside any .tbm / .bib file. ' +
    'If GitHub CLI (gh) is installed and signed in, you can also detect it automatically.';

  FLblToken := TLabel.Create(Self);
  FLblToken.Parent := FGrpAuth;
  FLblToken.Caption := 'GitHub Token:';

  FEditToken := TEdit.Create(Self);
  FEditToken.Parent := FGrpAuth;
  FEditToken.PasswordChar := '*';

  FBtnDetectCLI := TButton.Create(Self);
  FBtnDetectCLI.Parent := FGrpAuth;
  FBtnDetectCLI.Caption := 'Detect gh CLI';
  FBtnDetectCLI.OnClick := @DetectCLIClick;

  FBtnOpenTokenPage := TButton.Create(Self);
  FBtnOpenTokenPage.Parent := FGrpAuth;
  FBtnOpenTokenPage.Caption := 'Get Token...';
  FBtnOpenTokenPage.OnClick := @OpenTokenPageClick;

  FBtnSaveToken := TButton.Create(Self);
  FBtnSaveToken.Parent := FGrpAuth;
  FBtnSaveToken.Caption := 'Save Token';
  FBtnSaveToken.OnClick := @SaveTokenClick;

  FBtnClearToken := TButton.Create(Self);
  FBtnClearToken.Parent := FGrpAuth;
  FBtnClearToken.Caption := 'Clear Saved Token';
  FBtnClearToken.OnClick := @ClearTokenClick;

  FBtnTestConn := TButton.Create(Self);
  FBtnTestConn.Parent := FGrpAuth;
  FBtnTestConn.Caption := 'Test Connection';
  FBtnTestConn.OnClick := @TestConnClick;

  FLblConnStatus := TLabel.Create(Self);
  FLblConnStatus.Parent := FGrpAuth;
  FLblConnStatus.AutoSize := False;
  FLblConnStatus.WordWrap := True;
  FLblConnStatus.ShowAccelChar := False;

  FGrpTimotheosCfg := TGroupBox.Create(Self);
  FGrpTimotheosCfg.Parent := FTabConnection;
  FGrpTimotheosCfg.Caption := 'Timotheos App Live Update Target';

  FLblTimRepo := TLabel.Create(Self);
  FLblTimRepo.Parent := FGrpTimotheosCfg;
  FLblTimRepo.Caption := 'Timotheos Repo URL:';

  FEditTimRepo := TEdit.Create(Self);
  FEditTimRepo.Parent := FGrpTimotheosCfg;
  FEditTimRepo.OnChange := @RefreshPreviews;

  FLblTimBranch := TLabel.Create(Self);
  FLblTimBranch.Parent := FGrpTimotheosCfg;
  FLblTimBranch.Caption := 'Target Branch:';

  FEditTimBranch := TEdit.Create(Self);
  FEditTimBranch.Parent := FGrpTimotheosCfg;
  FEditTimBranch.OnChange := @RefreshPreviews;

  FLblTimPath := TLabel.Create(Self);
  FLblTimPath.Parent := FGrpTimotheosCfg;
  FLblTimPath.Caption := 'Bundled File Path:';

  FEditTimPath := TEdit.Create(Self);
  FEditTimPath.Parent := FGrpTimotheosCfg;
  FEditTimPath.OnChange := @RefreshPreviews;

  FCbTimSkipCI := TCheckBox.Create(Self);
  FCbTimSkipCI.Parent := FGrpTimotheosCfg;
  FCbTimSkipCI.Caption := 'Add [skip ci] when committing bundled Bible to Timotheos (live auto-update still runs)';

  FGrpBookCommitCfg := TGroupBox.Create(Self);
  FGrpBookCommitCfg.Parent := FTabConnection;
  FGrpBookCommitCfg.Caption := 'Book Code Commit (Toolbar Button - Plain Destination Text, No Release)';

  FLblBookCommitBranch := TLabel.Create(Self);
  FLblBookCommitBranch.Parent := FGrpBookCommitCfg;
  FLblBookCommitBranch.Caption := 'Target Branch:';

  FEditBookCommitBranch := TEdit.Create(Self);
  FEditBookCommitBranch.Parent := FGrpBookCommitCfg;
  FEditBookCommitBranch.TextHint := '(blank = repo default branch)';
  FEditBookCommitBranch.OnChange := @RefreshPreviews;

  FLblBookCommitFolder := TLabel.Create(Self);
  FLblBookCommitFolder.Parent := FGrpBookCommitCfg;
  FLblBookCommitFolder.Caption := 'Folder:';

  FEditBookCommitFolder := TEdit.Create(Self);
  FEditBookCommitFolder.Parent := FGrpBookCommitCfg;
  FEditBookCommitFolder.TextHint := '(blank = repo root)';
  FEditBookCommitFolder.OnChange := @RefreshPreviews;

  FCbAutoCommitOnVerseChange := TCheckBox.Create(Self);
  FCbAutoCommitOnVerseChange.Parent := FGrpBookCommitCfg;
  FCbAutoCommitOnVerseChange.Caption := 'Auto-commit edited verse to GitHub on verse change (if online; only the newly saved verse)';

  FCbConfirmPushOnClose := TCheckBox.Create(Self);
  FCbConfirmPushOnClose.Parent := FGrpBookCommitCfg;
  FCbConfirmPushOnClose.Caption := 'Confirm before closing when uncommitted GitHub changes exist';

  FLblBookCommitSummary := TLabel.Create(Self);
  FLblBookCommitSummary.Parent := FGrpBookCommitCfg;
  FLblBookCommitSummary.AutoSize := False;
  FLblBookCommitSummary.WordWrap := True;
  FLblBookCommitSummary.ShowAccelChar := False;

  LayoutControls;
end;

procedure TGitHubPublishForm.LayoutControls;
var
  M, Gap, FW, FH, BtnH, BtnY, CloseW, PubW, SaveW: Integer;
  TW, TH, GW, IW: Integer;
  BaseEditW, BaseLblW, MsgTop, ProgTop, LogTop: Integer;
  TokenRowY, BtnRowY, GetTokW, DetectW: Integer;
begin
  M := UIScale(Self, 12);
  Gap := UIScale(Self, 8);

  { Footer }
  FW := FFooterPanel.ClientWidth;
  if FW <= 0 then FW := ClientWidth;
  if FW <= 0 then FW := UIScale(Self, 780);
  FH := FFooterPanel.ClientHeight;
  if FH <= 0 then FH := UIScale(Self, 52);
  BtnH := UIScale(Self, 32);
  BtnY := (FH - BtnH) div 2;
  CloseW := UIScale(Self, 92);
  PubW := UIScale(Self, 124);
  SaveW := UIScale(Self, 120);

  FBtnClose.SetBounds(FW - M - CloseW, BtnY, CloseW, BtnH);
  FBtnPublish.SetBounds(FBtnClose.Left - Gap - PubW, BtnY, PubW, BtnH);
  FBtnSave.SetBounds(FBtnPublish.Left - Gap - SaveW, BtnY, SaveW, BtnH);
  FLblLastPublished.SetBounds(M, (FH - UIScale(Self, 20)) div 2,
    Max(UIScale(Self, 120), FBtnSave.Left - Gap - M), UIScale(Self, 20));

  { Tab 1: Publish }
  TW := FTabPublish.ClientWidth;
  if TW <= 0 then TW := Max(UIScale(Self, 440), ClientWidth - M * 2 - UIScale(Self, 8));
  TH := FTabPublish.ClientHeight;
  if TH <= 0 then TH := Max(UIScale(Self, 420), ClientHeight - FFooterPanel.Height - M * 2 - UIScale(Self, 32));
  GW := Max(UIScale(Self, 400), TW - M * 2);

  if Assigned(FProject) and FProject.Destination2Enabled then
  begin
    FGrpRepo.SetBounds(M, UIScale(Self, 8), GW, UIScale(Self, 114));
    IW := FGrpRepo.ClientWidth;
    if IW <= 0 then IW := GW - UIScale(Self, 12);
    FLblDestSlot.Visible := True;
    FComboDestSlot.Visible := True;
    FLblDestSlot.SetBounds(M, UIScale(Self, 12), UIScale(Self, 110), UIScale(Self, 20));
    FComboDestSlot.SetBounds(UIScale(Self, 128), UIScale(Self, 8), UIScale(Self, 260), UIScale(Self, 26));
    FLblRepo.SetBounds(M, UIScale(Self, 46), UIScale(Self, 110), UIScale(Self, 20));
    FEditRepoUrl.SetBounds(UIScale(Self, 128), UIScale(Self, 42),
      Max(UIScale(Self, 180), IW - UIScale(Self, 128) - M), UIScale(Self, 26));
    FLblTokenBadge.SetBounds(M, UIScale(Self, 74),
      Max(UIScale(Self, 180), IW - M * 2), UIScale(Self, 20));
  end
  else
  begin
    FGrpRepo.SetBounds(M, UIScale(Self, 8), GW, UIScale(Self, 82));
    IW := FGrpRepo.ClientWidth;
    if IW <= 0 then IW := GW - UIScale(Self, 12);
    FLblDestSlot.Visible := False;
    FComboDestSlot.Visible := False;
    FLblRepo.SetBounds(M, UIScale(Self, 14), UIScale(Self, 110), UIScale(Self, 20));
    FEditRepoUrl.SetBounds(UIScale(Self, 128), UIScale(Self, 10),
      Max(UIScale(Self, 180), IW - UIScale(Self, 128) - M), UIScale(Self, 26));
    FLblTokenBadge.SetBounds(M, UIScale(Self, 42),
      Max(UIScale(Self, 180), IW - M * 2), UIScale(Self, 20));
  end;

  FGrpContent.SetBounds(M, FGrpRepo.Top + FGrpRepo.Height + Gap, GW, UIScale(Self, 158));
  IW := FGrpContent.ClientWidth;
  if IW <= 0 then IW := GW - UIScale(Self, 12);
  BaseEditW := UIScale(Self, 110);
  BaseLblW := UIScale(Self, 102);
  FEditBaseName.SetBounds(IW - M - BaseEditW, UIScale(Self, 8), BaseEditW, UIScale(Self, 26));
  FLblBaseName.SetBounds(FEditBaseName.Left - Gap - BaseLblW, UIScale(Self, 12), BaseLblW, UIScale(Self, 20));
  FLblTextKind.SetBounds(M, UIScale(Self, 12), UIScale(Self, 110), UIScale(Self, 20));
  FComboTextKind.SetBounds(UIScale(Self, 128), UIScale(Self, 8),
    Max(UIScale(Self, 160), FLblBaseName.Left - Gap - UIScale(Self, 128)), UIScale(Self, 26));
  FLblFormats.SetBounds(M, UIScale(Self, 44), UIScale(Self, 110), UIScale(Self, 20));
  FCbFmtTheWord.SetBounds(UIScale(Self, 128), UIScale(Self, 42), UIScale(Self, 180), UIScale(Self, 24));
  FCbFmtUsfmZip.SetBounds(UIScale(Self, 316), UIScale(Self, 42), UIScale(Self, 166), UIScale(Self, 24));
  FCbFmtESwordBbli.SetBounds(UIScale(Self, 490), UIScale(Self, 42),
    Max(UIScale(Self, 140), IW - M - UIScale(Self, 490)), UIScale(Self, 24));
  FCbSyncReadmeAbout.SetBounds(UIScale(Self, 128), UIScale(Self, 70),
    Max(UIScale(Self, 220), IW - M - UIScale(Self, 128)), UIScale(Self, 24));
  FLblPreview.SetBounds(M, UIScale(Self, 98),
    Max(UIScale(Self, 180), IW - M * 2), UIScale(Self, 32));

  FGrpTargets.SetBounds(M, FGrpContent.Top + FGrpContent.Height + Gap, GW, UIScale(Self, 134));
  IW := FGrpTargets.ClientWidth;
  if IW <= 0 then IW := GW - UIScale(Self, 12);
  FCbUpdateRelease.SetBounds(M, UIScale(Self, 10), UIScale(Self, 190), UIScale(Self, 24));
  FLblReleaseTag.SetBounds(UIScale(Self, 214), UIScale(Self, 13), UIScale(Self, 180), UIScale(Self, 20));
  FEditReleaseTag.SetBounds(UIScale(Self, 398), UIScale(Self, 9),
    Max(UIScale(Self, 120), IW - M - UIScale(Self, 398)), UIScale(Self, 26));
  FCbCommitBranch.SetBounds(M, UIScale(Self, 42), UIScale(Self, 198), UIScale(Self, 24));
  FEditBranchName.SetBounds(UIScale(Self, 214), UIScale(Self, 40), UIScale(Self, 136), UIScale(Self, 26));
  FLblBranchFolder.SetBounds(UIScale(Self, 360), UIScale(Self, 44), UIScale(Self, 48), UIScale(Self, 20));
  FEditBranchFolder.SetBounds(UIScale(Self, 412), UIScale(Self, 40),
    Max(UIScale(Self, 120), IW - M - UIScale(Self, 412)), UIScale(Self, 26));
  FCbTimotheos.SetBounds(M, UIScale(Self, 74),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 24));
  FLblTimotheosSummary.SetBounds(UIScale(Self, 32), UIScale(Self, 98),
    Max(UIScale(Self, 200), IW - M - UIScale(Self, 32)), UIScale(Self, 20));

  MsgTop := FGrpTargets.Top + FGrpTargets.Height + UIScale(Self, 10);
  FLblCommitMsg.SetBounds(M, MsgTop + UIScale(Self, 4), UIScale(Self, 210), UIScale(Self, 20));
  FEditCommitMsg.SetBounds(UIScale(Self, 224), MsgTop,
    Max(UIScale(Self, 180), GW + M - UIScale(Self, 224)), UIScale(Self, 26));
  ProgTop := FEditCommitMsg.Top + FEditCommitMsg.Height + Gap;
  FProgressBar.SetBounds(M, ProgTop, GW, UIScale(Self, 14));
  LogTop := FProgressBar.Top + FProgressBar.Height + Gap;
  FMemoLog.SetBounds(M, LogTop, GW, Max(UIScale(Self, 96), TH - M - LogTop));

  { Tab 2: GitHub Connection & Timotheos }
  TW := FTabConnection.ClientWidth;
  if TW <= 0 then TW := Max(UIScale(Self, 440), ClientWidth - M * 2 - UIScale(Self, 8));
  GW := Max(UIScale(Self, 400), TW - M * 2);

  FGrpAuth.SetBounds(M, UIScale(Self, 8), GW, UIScale(Self, 224));
  IW := FGrpAuth.ClientWidth;
  if IW <= 0 then IW := GW - UIScale(Self, 12);
  FLblAuthHelp.SetBounds(M, UIScale(Self, 10),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 54));
  TokenRowY := UIScale(Self, 72);
  GetTokW := UIScale(Self, 114);
  DetectW := UIScale(Self, 120);
  FBtnOpenTokenPage.SetBounds(IW - M - GetTokW, TokenRowY, GetTokW, UIScale(Self, 30));
  FBtnDetectCLI.SetBounds(FBtnOpenTokenPage.Left - Gap - DetectW, TokenRowY, DetectW, UIScale(Self, 30));
  FLblToken.SetBounds(M, TokenRowY + UIScale(Self, 5), UIScale(Self, 100), UIScale(Self, 20));
  FEditToken.SetBounds(UIScale(Self, 116), TokenRowY + UIScale(Self, 2),
    Max(UIScale(Self, 140), FBtnDetectCLI.Left - Gap - UIScale(Self, 116)), UIScale(Self, 26));
  BtnRowY := TokenRowY + UIScale(Self, 40);
  FBtnSaveToken.SetBounds(M, BtnRowY, UIScale(Self, 120), UIScale(Self, 30));
  FBtnClearToken.SetBounds(FBtnSaveToken.Left + FBtnSaveToken.Width + Gap, BtnRowY, UIScale(Self, 146), UIScale(Self, 30));
  FBtnTestConn.SetBounds(FBtnClearToken.Left + FBtnClearToken.Width + Gap, BtnRowY, UIScale(Self, 140), UIScale(Self, 30));
  FLblConnStatus.SetBounds(M, BtnRowY + UIScale(Self, 38),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 42));

  FGrpTimotheosCfg.SetBounds(M, FGrpAuth.Top + FGrpAuth.Height + UIScale(Self, 10), GW, UIScale(Self, 166));
  IW := FGrpTimotheosCfg.ClientWidth;
  if IW <= 0 then IW := GW - UIScale(Self, 12);
  FLblTimRepo.SetBounds(M, UIScale(Self, 12), UIScale(Self, 140), UIScale(Self, 20));
  FEditTimRepo.SetBounds(UIScale(Self, 160), UIScale(Self, 8),
    Max(UIScale(Self, 180), IW - UIScale(Self, 160) - M), UIScale(Self, 26));
  FLblTimBranch.SetBounds(M, UIScale(Self, 44), UIScale(Self, 140), UIScale(Self, 20));
  FEditTimBranch.SetBounds(UIScale(Self, 160), UIScale(Self, 40), UIScale(Self, 160), UIScale(Self, 26));
  FLblTimPath.SetBounds(M, UIScale(Self, 76), UIScale(Self, 140), UIScale(Self, 20));
  FEditTimPath.SetBounds(UIScale(Self, 160), UIScale(Self, 72),
    Max(UIScale(Self, 180), IW - UIScale(Self, 160) - M), UIScale(Self, 26));
  FCbTimSkipCI.SetBounds(M, UIScale(Self, 106),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 24));

  FGrpBookCommitCfg.SetBounds(M, FGrpTimotheosCfg.Top + FGrpTimotheosCfg.Height + UIScale(Self, 10), GW, UIScale(Self, 172));
  IW := FGrpBookCommitCfg.ClientWidth;
  if IW <= 0 then IW := GW - UIScale(Self, 12);
  FLblBookCommitBranch.SetBounds(M, UIScale(Self, 16), UIScale(Self, 110), UIScale(Self, 20));
  FEditBookCommitBranch.SetBounds(UIScale(Self, 124), UIScale(Self, 12), UIScale(Self, 170), UIScale(Self, 26));
  FLblBookCommitFolder.SetBounds(UIScale(Self, 308), UIScale(Self, 16), UIScale(Self, 54), UIScale(Self, 20));
  FEditBookCommitFolder.SetBounds(UIScale(Self, 366), UIScale(Self, 12),
    Max(UIScale(Self, 140), IW - M - UIScale(Self, 366)), UIScale(Self, 26));
  FCbAutoCommitOnVerseChange.SetBounds(M, UIScale(Self, 44),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 24));
  FCbConfirmPushOnClose.SetBounds(M, UIScale(Self, 68),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 24));
  FLblBookCommitSummary.SetBounds(M, UIScale(Self, 96),
    Max(UIScale(Self, 200), IW - M * 2), UIScale(Self, 40));
end;

procedure TGitHubPublishForm.ApplyTheme;
  procedure EnsureHandles(W: TWinControl);
  var
    I: Integer;
  begin
    if not Assigned(W) then Exit;
    W.HandleNeeded;
    for I := 0 to W.ControlCount - 1 do
      if W.Controls[I] is TWinControl then
        EnsureHandles(TWinControl(W.Controls[I]));
  end;
begin
  ApplyDialogStyle(Self);
  StyleControl(FFooterPanel, uirFooter);
  StyleControl(FLblTokenBadge, uirHint);
  StyleControl(FLblPreview, uirHint);
  StyleControl(FLblTimotheosSummary, uirHint);
  StyleControl(FLblBookCommitSummary, uirHint);
  StyleControl(FLblAuthHelp, uirHint);
  StyleControl(FLblLastPublished, uirHint);
  if Assigned(FMemoLog) then
  begin
    FMemoLog.Color := UIContentColor;
    FMemoLog.Font.Color := UITextColor;
    FMemoLog.Font.Name := UIMonoFontName;
    FMemoLog.Font.Size := 9;
  end;
  if HandleAllocated and (Visible or Showing) then
  begin
    if Assigned(FPageControl) and Assigned(FPageControl.ActivePage) then
      EnsureHandles(FPageControl.ActivePage);
    ApplyDarkModeToWindow(Self, CurrentSkin.IsDark);
    ApplySkinToForm(Self, CurrentSkin);
  end;
  RefreshTokenStatusBadge;
end;

function TGitHubPublishForm.SelectedSlotUseInactive: Boolean;
var
  ChosenDest: Integer;
begin
  if (not Assigned(FProject)) or (not FProject.Destination2Enabled) then
    Exit(False);
  if Assigned(FComboDestSlot) and (FComboDestSlot.ItemIndex = 1) then
    ChosenDest := 2
  else
    ChosenDest := 1;
  Result := ChosenDest <> FProject.ActiveDestination;
end;

function TGitHubPublishForm.SelectedDestLabel: string;
begin
  if Assigned(FProject) and FProject.Destination2Enabled then
  begin
    if Assigned(FComboDestSlot) and (FComboDestSlot.ItemIndex = 1) then
      Result := 'Destination 2'
    else
      Result := 'Destination 1';
  end
  else
    Result := 'Destination';
end;

procedure TGitHubPublishForm.DestSlotChangeHandler(Sender: TObject);
var
  PrevLink, NewLink: TGitHubProjectLink;
begin
  if not Assigned(FProject) then Exit;
  // Save edits made on the previous destination slot before switching
  PrevLink := CollectLinkFromUI;
  SaveGitHubProjectLink(FProject, PrevLink, FCurrentSlotUseInactive);
  FCurrentSlotUseInactive := SelectedSlotUseInactive;

  NewLink := LoadGitHubProjectLink(FProject, FCurrentSlotUseInactive);
  FEditRepoUrl.Text := NewLink.RepoUrl;
  FComboTextKind.ItemIndex := Ord(NewLink.TextKind);
  FEditBaseName.Text := NewLink.BaseFileName;
  FCbFmtTheWord.Checked := NewLink.PublishTheWord;
  FCbFmtUsfmZip.Checked := NewLink.PublishUSFMZip;
  FCbFmtESwordBbli.Checked := NewLink.PublishESwordBbli;
  FCbSyncReadmeAbout.Checked := NewLink.SyncAboutFromReadme;
  FCbUpdateRelease.Checked := NewLink.UpdateRelease;
  FEditReleaseTag.Text := NewLink.ReleaseTag;
  FCbCommitBranch.Checked := NewLink.CommitToBranch;
  FEditBranchName.Text := NewLink.BranchName;
  FEditBranchFolder.Text := NewLink.BranchFolder;
  FCbTimotheos.Checked := NewLink.TimotheosEnabled;
  FEditTimRepo.Text := NewLink.TimotheosRepoUrl;
  FEditTimBranch.Text := NewLink.TimotheosBranch;
  FEditTimPath.Text := NewLink.TimotheosFilePath;
  FCbTimSkipCI.Checked := NewLink.TimotheosSkipCI;
  FEditBookCommitBranch.Text := NewLink.BookCommitBranch;
  FEditBookCommitFolder.Text := NewLink.BookCommitFolder;
  FCbAutoCommitOnVerseChange.Checked := NewLink.AutoCommitOnVerseChange;

  if NewLink.LastPublishedAt <> '' then
    FLblLastPublished.Caption := SelectedDestLabel + ' last published: ' + NewLink.LastPublishedAt
  else
    FLblLastPublished.Caption := SelectedDestLabel + ': not published from The Bible Maker yet.';

  RefreshPreviews(nil);
  RefreshTokenStatusBadge;
end;

procedure TGitHubPublishForm.LoadFromProject;
var
  Link: TGitHubProjectLink;
  SavedTok, SourceLbl: string;
begin
  if Assigned(FProject) and FProject.Destination2Enabled and Assigned(FComboDestSlot) then
  begin
    FComboDestSlot.Items[0] := 'Destination 1' + IfThen(FProject.ActiveDestination = 1, ' (Active)', '');
    FComboDestSlot.Items[1] := 'Destination 2' + IfThen(FProject.ActiveDestination = 2, ' (Active)', '');
    if FProject.ActiveDestination = 2 then
      FComboDestSlot.ItemIndex := 1
    else
      FComboDestSlot.ItemIndex := 0;
  end;
  FCurrentSlotUseInactive := SelectedSlotUseInactive;
  Link := LoadGitHubProjectLink(FProject, FCurrentSlotUseInactive);
  FEditRepoUrl.Text := Link.RepoUrl;
  FComboTextKind.ItemIndex := Ord(Link.TextKind);
  FEditBaseName.Text := Link.BaseFileName;
  FCbFmtTheWord.Checked := Link.PublishTheWord;
  FCbFmtUsfmZip.Checked := Link.PublishUSFMZip;
  FCbFmtESwordBbli.Checked := Link.PublishESwordBbli;
  FCbSyncReadmeAbout.Checked := Link.SyncAboutFromReadme;
  FCbUpdateRelease.Checked := Link.UpdateRelease;
  FEditReleaseTag.Text := Link.ReleaseTag;
  FCbCommitBranch.Checked := Link.CommitToBranch;
  FEditBranchName.Text := Link.BranchName;
  FEditBranchFolder.Text := Link.BranchFolder;
  FCbTimotheos.Checked := Link.TimotheosEnabled;

  FEditTimRepo.Text := Link.TimotheosRepoUrl;
  FEditTimBranch.Text := Link.TimotheosBranch;
  FEditTimPath.Text := Link.TimotheosFilePath;
  FCbTimSkipCI.Checked := Link.TimotheosSkipCI;
  FEditBookCommitBranch.Text := Link.BookCommitBranch;
  FEditBookCommitFolder.Text := Link.BookCommitFolder;
  FCbAutoCommitOnVerseChange.Checked := Link.AutoCommitOnVerseChange;
  if Assigned(FIni) then
    FCbConfirmPushOnClose.Checked := FIni.ReadBool('opcoes', 'github.confirm_push_on_close', True)
  else
    FCbConfirmPushOnClose.Checked := True;

  SavedTok := LoadSavedGitHubToken(FIni);
  if SavedTok <> '' then
    FEditToken.Text := SavedTok
  else if ResolveGitHubToken(FIni, SourceLbl) <> '' then
  begin
    FLblConnStatus.Caption := 'Already signed in via ' + SourceLbl + ' — ready to publish without pasting a token.';
    FLblConnStatus.Font.Color := UISuccessTextColor;
  end;

  if Link.LastPublishedAt <> '' then
    FLblLastPublished.Caption := 'Last published: ' + Link.LastPublishedAt
  else
    FLblLastPublished.Caption := 'Not published from The Bible Maker yet.';

  RefreshPreviews(nil);
  RefreshTokenStatusBadge;
end;

function TGitHubPublishForm.CollectLinkFromUI: TGitHubProjectLink;
begin
  Result := DefaultGitHubProjectLink(FProject);
  Result.RepoUrl := NormalizeGitHubRepoUrl(FEditRepoUrl.Text);
  if (FComboTextKind.ItemIndex >= 0) and (FComboTextKind.ItemIndex <= Ord(ghtSourcePlain)) then
    Result.TextKind := TGitHubTextKind(FComboTextKind.ItemIndex);
  Result.BaseFileName := Trim(FEditBaseName.Text);
  Result.PublishTheWord := FCbFmtTheWord.Checked;
  Result.PublishUSFMZip := FCbFmtUsfmZip.Checked;
  Result.PublishESwordBbli := FCbFmtESwordBbli.Checked;
  Result.SyncAboutFromReadme := FCbSyncReadmeAbout.Checked;
  Result.UpdateRelease := FCbUpdateRelease.Checked;
  Result.ReleaseTag := Trim(FEditReleaseTag.Text);
  Result.CommitToBranch := FCbCommitBranch.Checked;
  Result.BranchName := Trim(FEditBranchName.Text);
  Result.BranchFolder := Trim(FEditBranchFolder.Text);
  Result.TimotheosEnabled := FCbTimotheos.Checked;
  Result.TimotheosRepoUrl := NormalizeGitHubRepoUrl(FEditTimRepo.Text);
  if Result.TimotheosRepoUrl = '' then
    Result.TimotheosRepoUrl := GITHUB_DEFAULT_TIMOTHEOS_REPO;
  Result.TimotheosBranch := Trim(FEditTimBranch.Text);
  if Result.TimotheosBranch = '' then
    Result.TimotheosBranch := GITHUB_DEFAULT_TIMOTHEOS_BRANCH;
  Result.TimotheosFilePath := Trim(FEditTimPath.Text);
  if Result.TimotheosFilePath = '' then
    Result.TimotheosFilePath := GITHUB_DEFAULT_TIMOTHEOS_PATH;
  Result.TimotheosSkipCI := FCbTimSkipCI.Checked;
  Result.BookCommitBranch := Trim(FEditBookCommitBranch.Text);
  Result.BookCommitFolder := Trim(FEditBookCommitFolder.Text);
  Result.AutoCommitOnVerseChange := FCbAutoCommitOnVerseChange.Checked;
end;

procedure TGitHubPublishForm.RefreshTokenStatusBadge;
var
  Tok, SourceLbl, RepoOwner, RepoName: string;
  HasRepo: Boolean;
begin
  Tok := Trim(FEditToken.Text);
  if Tok <> '' then
    SourceLbl := 'GitHub token ready'
  else
  begin
    Tok := ResolveGitHubToken(FIni, SourceLbl);
    if Tok <> '' then
      SourceLbl := 'Signed in via ' + SourceLbl;
  end;

  HasRepo := ParseGitHubOwnerRepo(FEditRepoUrl.Text, RepoOwner, RepoName);
  if Tok = '' then
  begin
    FLblTokenBadge.Caption := 'Not signed in yet — go to "GitHub Connection & Timotheos" to save a token.';
    FLblTokenBadge.Font.Color := UIWarningTextColor;
  end
  else if HasRepo then
  begin
    FLblTokenBadge.Caption := Format('%s · Target repo: %s/%s', [SourceLbl, RepoOwner, RepoName]);
    FLblTokenBadge.Font.Color := UISuccessTextColor;
  end
  else
  begin
    FLblTokenBadge.Caption := Format('%s · Enter your GitHub repository URL above (e.g. https://github.com/owner/repo).', [SourceLbl]);
    FLblTokenBadge.Font.Color := UITextColor;
  end;
end;

procedure TGitHubPublishForm.RefreshPreviews(Sender: TObject);
var
  Base, Ext, FilesStr, TimRepo, TimBranch, TimPath: string;
begin
  Base := Trim(FEditBaseName.Text);
  if Base = '' then Base := 'module';
  if Assigned(FProject) then
    Ext := ScopeTheWordExtension(FProject.Escopo)
  else
    Ext := '.nt';

  FilesStr := '';
  if FCbFmtTheWord.Checked then FilesStr := FilesStr + Base + Ext + '   ';
  if FCbFmtUsfmZip.Checked then FilesStr := FilesStr + Base + '.usfm.zip   ';
  if FCbFmtESwordBbli.Checked then FilesStr := FilesStr + Base + '.bbli';
  if Trim(FilesStr) = '' then
    FilesStr := '(none selected — select at least one format above)';
  FLblPreview.Caption := 'Files to publish: ' + Trim(FilesStr);

  FEditReleaseTag.Enabled := FCbUpdateRelease.Checked;
  FEditBranchName.Enabled := FCbCommitBranch.Checked;
  FEditBranchFolder.Enabled := FCbCommitBranch.Checked;

  TimRepo := Trim(FEditTimRepo.Text);
  if TimRepo = '' then TimRepo := GITHUB_DEFAULT_TIMOTHEOS_REPO;
  TimBranch := Trim(FEditTimBranch.Text);
  if TimBranch = '' then TimBranch := GITHUB_DEFAULT_TIMOTHEOS_BRANCH;
  TimPath := Trim(FEditTimPath.Text);
  if TimPath = '' then TimPath := GITHUB_DEFAULT_TIMOTHEOS_PATH;
  FLblTimotheosSummary.Caption := Format('Target: %s (branch %s) -> %s',
    [TimRepo, TimBranch, TimPath]);
  FLblTimotheosSummary.Enabled := FCbTimotheos.Checked;

  if Assigned(FLblBookCommitSummary) then
  begin
    if Trim(FEditBookCommitBranch.Text) <> '' then
      TimBranch := Trim(FEditBookCommitBranch.Text)
    else if Trim(FEditBranchName.Text) <> '' then
      TimBranch := Trim(FEditBranchName.Text)
    else
      TimBranch := 'default branch';
    FLblBookCommitSummary.Caption := Format(
      'Toolbar Commit writes Entire Bible, Book (e.g. %s), Chapter, or Verse as plain destination text (Gen 1:1 ...) to branch [%s] without publishing a release.',
      [ResolveBookCodeRepoPath(FEditBookCommitFolder.Text, 1, 'Genesis'), TimBranch]);
  end;

  RefreshTokenStatusBadge;
end;

procedure TGitHubPublishForm.AppendLog(const Msg: string);
begin
  if not Assigned(FMemoLog) then Exit;
  FMemoLog.Lines.Add('[' + FormatDateTime('hh:nn:ss', Now) + '] ' + Msg);
end;

procedure TGitHubPublishForm.SetControlsEnabledForPublish(Idle: Boolean);
begin
  FPageControl.Enabled := Idle;
  FBtnSave.Enabled := Idle;
  FBtnPublish.Enabled := Idle;
  FBtnClose.Enabled := Idle;
end;

procedure TGitHubPublishForm.FormShowHandler(Sender: TObject);
begin
  ApplyTheme;
  LayoutControls;
end;

procedure TGitHubPublishForm.FormResizeHandler(Sender: TObject);
begin
  LayoutControls;
end;

procedure TGitHubPublishForm.PageControlChangeHandler(Sender: TObject);
begin
  ApplyTheme;
  LayoutControls;
end;

procedure TGitHubPublishForm.FormCloseQueryHandler(Sender: TObject;
  var CanClose: Boolean);
begin
  CanClose := not FPublishing;
end;

procedure TGitHubPublishForm.SaveClick(Sender: TObject);
var
  Link: TGitHubProjectLink;
  RepoOwner, RepoName: string;
begin
  Link := CollectLinkFromUI;
  if (Link.RepoUrl <> '') and (not ParseGitHubOwnerRepo(Link.RepoUrl, RepoOwner, RepoName)) then
  begin
    MessageDlg(Caption, 'Please enter a valid GitHub repository URL (e.g. https://github.com/owner/repo).',
      mtWarning, [mbOK], 0);
    FEditRepoUrl.SetFocus;
    Exit;
  end;
  SaveGitHubProjectLink(FProject, Link, FCurrentSlotUseInactive);
  if Assigned(FIni) then
  begin
    FIni.WriteBool('opcoes', 'github.confirm_push_on_close', FCbConfirmPushOnClose.Checked);
    FIni.UpdateFile;
  end;
  FSettingsSaved := True;
  AppendLog(SelectedDestLabel + ' GitHub publishing settings saved.');
end;

procedure TGitHubPublishForm.DetectCLIClick(Sender: TObject);
var
  Tok: string;
begin
  if TryDetectGitHubCLIToken(Tok) then
  begin
    FEditToken.Text := Tok;
    FLblConnStatus.Caption := 'Detected GitHub token from gh CLI. Click "Save Token" to keep it saved.';
    FLblConnStatus.Font.Color := UISuccessTextColor;
    RefreshTokenStatusBadge;
  end
  else
  begin
    FLblConnStatus.Caption := 'GitHub CLI (gh) was not found or is not signed in. Paste a token or click "Get Token...".';
    FLblConnStatus.Font.Color := UIWarningTextColor;
  end;
end;

procedure TGitHubPublishForm.OpenTokenPageClick(Sender: TObject);
begin
  OpenURL('https://github.com/settings/tokens/new?scopes=repo&description=The-Bible-Maker');
end;

procedure TGitHubPublishForm.SaveTokenClick(Sender: TObject);
var
  Tok: string;
begin
  Tok := Trim(FEditToken.Text);
  if Tok = '' then
  begin
    if TryDetectGitHubCLIToken(Tok) then
    begin
      FEditToken.Text := Tok;
      SaveGitHubToken(FIni, Tok);
      FLblConnStatus.Caption := 'Detected and saved GitHub token from gh CLI securely.';
      FLblConnStatus.Font.Color := UISuccessTextColor;
      RefreshTokenStatusBadge;
      Exit;
    end;
    MessageDlg(Caption, 'Paste a GitHub token first (or click Get Token... to create one, or Clear Saved Token to remove it).',
      mtInformation, [mbOK], 0);
    Exit;
  end;
  SaveGitHubToken(FIni, Tok);
  FLblConnStatus.Caption := 'GitHub token saved securely in your system credential store.';
  FLblConnStatus.Font.Color := UISuccessTextColor;
  RefreshTokenStatusBadge;
end;

procedure TGitHubPublishForm.ClearTokenClick(Sender: TObject);
begin
  ClearGitHubToken(FIni);
  FEditToken.Text := '';
  FLblConnStatus.Caption := 'Saved GitHub token cleared.';
  FLblConnStatus.Font.Color := UITextColor;
  RefreshTokenStatusBadge;
end;

procedure TGitHubPublishForm.TestConnClick(Sender: TObject);
var
  Tok, SourceLbl, RepoOwner, RepoName, Login, DefBranch, LatestTag, ErrMsg: string;
begin
  Tok := Trim(FEditToken.Text);
  if Tok = '' then
    Tok := ResolveGitHubToken(FIni, SourceLbl);
  ParseGitHubOwnerRepo(FEditRepoUrl.Text, RepoOwner, RepoName);

  Screen.Cursor := crHourGlass;
  try
    if TestGitHubConnection(Tok, RepoOwner, RepoName, Login, DefBranch, LatestTag, ErrMsg) then
    begin
      if RepoOwner <> '' then
        FLblConnStatus.Caption := Format('Connected as %s · %s/%s (branch: %s, latest release: %s)',
          [Login, RepoOwner, RepoName, DefBranch, LatestTag])
      else
        FLblConnStatus.Caption := Format('Connected to GitHub as %s.', [Login]);
      FLblConnStatus.Font.Color := UISuccessTextColor;
    end
    else
    begin
      FLblConnStatus.Caption := 'Connection test failed: ' + ErrMsg;
      FLblConnStatus.Font.Color := UIErrorTextColor;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TGitHubPublishForm.PublishClick(Sender: TObject);
var
  Link: TGitHubProjectLink;
  Tok, SourceLbl, RepoOwner, RepoName, TheWordFile, ErrMsg: string;
  ExportedFiles: TStringList;
begin
  if FPublishing then Exit;

  Link := CollectLinkFromUI;
  if not (Link.UpdateRelease or Link.CommitToBranch or Link.TimotheosEnabled) then
  begin
    MessageDlg(Caption, 'Enable at least one publish target: Update GitHub Release, Commit to branch, or Timotheos app.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  if (Link.UpdateRelease or Link.CommitToBranch) and
     (not ParseGitHubOwnerRepo(Link.RepoUrl, RepoOwner, RepoName)) then
  begin
    MessageDlg(Caption, 'Enter the linked GitHub repository URL (e.g. https://github.com/SalitaNgDiyos/Ang-Malayang-Biblia-Translation).',
      mtWarning, [mbOK], 0);
    FEditRepoUrl.SetFocus;
    Exit;
  end;

  if (Link.UpdateRelease or Link.CommitToBranch) and
     not (Link.PublishTheWord or Link.PublishUSFMZip or Link.PublishESwordBbli) then
  begin
    MessageDlg(Caption, 'Select at least one Bible format to export and publish (.nt/.ot/.ont, .usfm.zip, or .bbli).',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  Tok := Trim(FEditToken.Text);
  if Tok = '' then
    Tok := ResolveGitHubToken(FIni, SourceLbl);
  if Tok = '' then
  begin
    MessageDlg(Caption, 'Please enter and save a GitHub token (or sign in with GitHub CLI) on the GitHub Connection tab.',
      mtWarning, [mbOK], 0);
    FPageControl.ActivePage := FTabConnection;
    ApplyTheme;
    Exit;
  end;

  // Save token if user typed one that wasn't saved yet
  if (Trim(FEditToken.Text) <> '') and (LoadSavedGitHubToken(FIni) <> Trim(FEditToken.Text)) then
    SaveGitHubToken(FIni, Trim(FEditToken.Text));

  SaveGitHubProjectLink(FProject, Link, FCurrentSlotUseInactive);
  if Assigned(FIni) then
  begin
    FIni.WriteBool('opcoes', 'github.confirm_push_on_close', FCbConfirmPushOnClose.Checked);
    FIni.UpdateFile;
  end;
  FSettingsSaved := True;

  FMemoLog.Clear;
  if Link.SyncAboutFromReadme then
    AppendLog('Syncing About page from repo README.md & exporting Bible module file(s)...')
  else
    AppendLog('Exporting Bible module file(s)...');
  SetControlsEnabledForPublish(False);
  FPublishing := True;
  FProgressBar.Visible := True;
  Application.ProcessMessages;

  if (FTempDir <> '') and DirectoryExists(FTempDir) then
    DeleteDirectory(FTempDir, False);
  FTempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'ibiblia-gh-' + IntToStr(GetTickCount64);

  ExportedFiles := TStringList.Create;
  try
    if not ExportProjectFilesForGitHub(FProject, Tok, Link, FTempDir, FProgressBar,
         ExportedFiles, TheWordFile, ErrMsg, FCurrentSlotUseInactive) then
    begin
      FPublishing := False;
      FProgressBar.Visible := False;
      SetControlsEnabledForPublish(True);
      AppendLog('Export failed: ' + ErrMsg);
      MessageDlg(Caption, 'Export failed: ' + ErrMsg, mtError, [mbOK], 0);
      Exit;
    end;

    AppendLog(Format('Export complete (%d file(s) staged). Uploading to GitHub...',
      [Max(ExportedFiles.Count, Ord(TheWordFile <> ''))]));
    FProgressBar.Visible := True;
    FProgressBar.Style := pbstMarquee;

    if Assigned(FWorker) then
    begin
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
    FWorker := TGitHubPublishWorker.Create(Self, Tok, Link, ExportedFiles,
      TheWordFile, Trim(FEditCommitMsg.Text));
    FWorker.Start;
  finally
    ExportedFiles.Free;
  end;
end;

procedure TGitHubPublishForm.WorkerFinished(ASuccess: Boolean;
  const ASummary, AErrMsg: string; const APublishedLink: TGitHubProjectLink);
var
  UpdatedLink: TGitHubProjectLink;
  Stamp: string;
begin
  FPublishing := False;
  FProgressBar.Style := pbstNormal;
  FProgressBar.Visible := False;
  SetControlsEnabledForPublish(True);

  if (FTempDir <> '') and DirectoryExists(FTempDir) then
  begin
    DeleteDirectory(FTempDir, False);
    FTempDir := '';
  end;

  if ASuccess then
  begin
    Stamp := FormatDateTime('yyyy-mm-dd hh:nn', Now);
    UpdatedLink := APublishedLink;
    UpdatedLink.LastPublishedAt := Stamp;
    UpdatedLink.LastPublishSummary := Trim(ASummary);
    SaveGitHubProjectLink(FProject, UpdatedLink, FCurrentSlotUseInactive);
    MarkGitHubChangesCommitted(FProject, FCurrentSlotUseInactive);
    FLblLastPublished.Caption := 'Last published: ' + Stamp;
    RecordProjectChange(FProject.FileName, 'GitHub',
      'Published module to GitHub', Trim(ASummary));
    AppendLog('DONE! Published successfully:');
    FMemoLog.Lines.Add(Trim(ASummary));
    MessageDlg(Caption, 'Published to GitHub successfully!' + LineEnding + LineEnding +
      Trim(ASummary), mtInformation, [mbOK], 0);
  end
  else
  begin
    AppendLog('Publish failed: ' + AErrMsg);
    MessageDlg(Caption, 'Publish failed: ' + AErrMsg, mtError, [mbOK], 0);
  end;
end;

procedure TGitHubPublishForm.CloseClick(Sender: TObject);
begin
  if not FPublishing then
    Close;
end;

type
  TGitHubCodeCommitDialog = class(TForm)
  private
    FProject: TProject;
    FIni: TIniFile;
    FBookID: Integer;
    FBookName: string;
    FChapter: Integer;
    FVerseNum: Integer;
    FLink: TGitHubProjectLink;
    FScopeValues: array[0..5] of TGitHubCodeCommitScope;
    FScopeCount: Integer;
    FCommitMsgEdited: Boolean;
    FUpdatingFields: Boolean;
    FSelectedTreeRefs: TStringList;
    FSelectedTreeTotal: Integer;

    FLblRepoInfo: TLabel;
    FLblScope: TLabel;
    FCmbScope: TComboBox;
    FLblCustomRefs: TLabel;
    FEditCustomRefs: TEdit;
    FBtnChooseBooks: TButton;
    FLblFileName: TLabel;
    FEditFileName: TEdit;
    FLblPathPreview: TLabel;
    FLblCommitMsg: TLabel;
    FEditCommitMsg: TEdit;
    FBtnSettings: TButton;
    FBtnCommit: TButton;
    FBtnCancel: TButton;

    procedure BuildUI;
    procedure RefreshLinkHeader;
    procedure ApplyDefaultFileNameForScope;
    procedure UpdatePreviewAndDefaultMessage;
    procedure ScopeChange(Sender: TObject);
    procedure CustomRefsChange(Sender: TObject);
    procedure FileNameChange(Sender: TObject);
    procedure CommitMsgChange(Sender: TObject);
    procedure ChooseBooksClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    procedure CommitClick(Sender: TObject);
  public
    constructor CreateDialog(AOwner: TComponent; AProject: TProject;
      AIni: TIniFile; ABookID: Integer; const ABookName: string;
      AChapter, AVerseNum: Integer);
    destructor Destroy; override;
    function SelectedScope: TGitHubCodeCommitScope;
    function SelectedFileName: string;
    function SelectedCommitMessage: string;
    function SelectedCustomRefs: string;
    property SelectedTreeRefs: TStringList read FSelectedTreeRefs;
  end;

constructor TGitHubCodeCommitDialog.CreateDialog(AOwner: TComponent;
  AProject: TProject; AIni: TIniFile; ABookID: Integer;
  const ABookName: string; AChapter, AVerseNum: Integer);
begin
  inherited CreateNew(AOwner);
  FProject := AProject;
  FIni := AIni;
  FBookID := ABookID;
  FBookName := ABookName;
  FChapter := AChapter;
  FVerseNum := AVerseNum;
  FCommitMsgEdited := False;
  FUpdatingFields := False;
  FSelectedTreeRefs := TStringList.Create;
  FSelectedTreeTotal := 0;
  FLink := LoadGitHubProjectLink(FProject);

  Caption := 'Commit Destination Text to GitHub';
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  ClientWidth := UIScale(Self, 560);
  ClientHeight := UIScale(Self, 326);

  BuildUI;
  ApplyDialogStyle(Self);
  StyleControl(FLblRepoInfo, uirHint);
  StyleControl(FLblPathPreview, uirHint);
  ApplySkinToForm(Self, CurrentSkin);
  RefreshLinkHeader;
  ApplyDefaultFileNameForScope;
end;

destructor TGitHubCodeCommitDialog.Destroy;
begin
  FSelectedTreeRefs.Free;
  inherited Destroy;
end;

procedure TGitHubCodeCommitDialog.BuildUI;
var
  M, LW, FieldX, FieldW, Y, BtnW, BtnH: Integer;
  BookLabel: string;
begin
  M := UIScale(Self, 16);
  LW := UIScale(Self, 112);
  FieldX := M + LW + UIScale(Self, 8);
  FieldW := ClientWidth - FieldX - M;
  Y := M;

  FLblRepoInfo := TLabel.Create(Self);
  FLblRepoInfo.Parent := Self;
  FLblRepoInfo.AutoSize := False;
  FLblRepoInfo.WordWrap := True;
  FLblRepoInfo.ShowAccelChar := False;
  FLblRepoInfo.SetBounds(M, Y, ClientWidth - M * 2, UIScale(Self, 38));
  Inc(Y, UIScale(Self, 46));

  FLblScope := TLabel.Create(Self);
  FLblScope.Parent := Self;
  FLblScope.Caption := 'What to commit:';
  FLblScope.SetBounds(M, Y + UIScale(Self, 4), LW, UIScale(Self, 20));

  FCmbScope := TComboBox.Create(Self);
  FCmbScope.Parent := Self;
  FCmbScope.Style := csDropDownList;
  FCmbScope.SetBounds(FieldX, Y, FieldW, UIScale(Self, 26));
  FCmbScope.OnChange := @ScopeChange;

  FScopeCount := 0;
  FCmbScope.Items.Add('Entire Bible (single file - all destination text)');
  FScopeValues[FScopeCount] := gccEntireBible;
  Inc(FScopeCount);

  FCmbScope.Items.Add('Individual Books / Chapters / Verses (separate file per book)');
  FScopeValues[FScopeCount] := gccSelectedBooks;
  Inc(FScopeCount);

  BookLabel := Trim(FBookName);
  if BookLabel = '' then
    BookLabel := 'Book ' + IntToStr(FBookID);

  if FBookID > 0 then
  begin
    FCmbScope.Items.Add(Format('Current Book (%s)', [BookLabel]));
    FScopeValues[FScopeCount] := gccBook;
    Inc(FScopeCount);
  end;
  if (FBookID > 0) and ((FChapter > 0) or (IsProfileVersification(ProjectVersificationOrDefault(FProject)) and (FBookID = 77) and (FChapter = 0))) then
  begin
    FCmbScope.Items.Add(Format('Current Chapter (%s %s)',
      [BookLabel, FormatProjectChapterLabel(FBookID, FChapter, ProjectVersificationOrDefault(FProject))]));
    FScopeValues[FScopeCount] := gccChapter;
    Inc(FScopeCount);
  end;
  if (FBookID > 0) and ((FChapter > 0) or (IsProfileVersification(ProjectVersificationOrDefault(FProject)) and (FBookID = 77) and (FChapter = 0))) and (FVerseNum > 0) then
  begin
    FCmbScope.Items.Add(Format('Current Verse (%s %s:%s)',
      [BookLabel,
       FormatProjectChapterLabel(FBookID, FChapter, ProjectVersificationOrDefault(FProject)),
       FormatProjectVerseLabel(FBookID, FChapter, FVerseNum, ProjectVersificationOrDefault(FProject))]));
    FScopeValues[FScopeCount] := gccVerse;
    Inc(FScopeCount);
  end;

  FCmbScope.Items.Add('Specific Verses / Chapters (auto-update/create book files)');
  FScopeValues[FScopeCount] := gccCustomRefs;
  Inc(FScopeCount);

  if FBookID > 0 then
    FCmbScope.ItemIndex := 2
  else
    FCmbScope.ItemIndex := 0;

  Inc(Y, UIScale(Self, 36));

  FLblCustomRefs := TLabel.Create(Self);
  FLblCustomRefs.Parent := Self;
  FLblCustomRefs.Caption := 'Verses / Chapters:';
  FLblCustomRefs.SetBounds(M, Y + UIScale(Self, 4), LW, UIScale(Self, 20));

  FEditCustomRefs := TEdit.Create(Self);
  FEditCustomRefs.Parent := Self;
  FEditCustomRefs.TextHint := 'e.g. Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10';
  FEditCustomRefs.SetBounds(FieldX, Y, FieldW - UIScale(Self, 126), UIScale(Self, 26));
  FEditCustomRefs.OnChange := @CustomRefsChange;

  FBtnChooseBooks := TButton.Create(Self);
  FBtnChooseBooks.Parent := Self;
  FBtnChooseBooks.Caption := 'Choose books...';
  FBtnChooseBooks.SetBounds(FieldX + FieldW - UIScale(Self, 118), Y - UIScale(Self, 1),
    UIScale(Self, 118), UIScale(Self, 28));
  FBtnChooseBooks.OnClick := @ChooseBooksClick;
  Inc(Y, UIScale(Self, 36));

  FLblFileName := TLabel.Create(Self);
  FLblFileName.Parent := Self;
  FLblFileName.Caption := 'File name:';
  FLblFileName.SetBounds(M, Y + UIScale(Self, 4), LW, UIScale(Self, 20));

  FEditFileName := TEdit.Create(Self);
  FEditFileName.Parent := Self;
  FEditFileName.TextHint := 'e.g. 01 Genesis (or custom name for a new file)';
  FEditFileName.SetBounds(FieldX, Y, FieldW, UIScale(Self, 26));
  FEditFileName.OnChange := @FileNameChange;
  Inc(Y, UIScale(Self, 32));

  FLblPathPreview := TLabel.Create(Self);
  FLblPathPreview.Parent := Self;
  FLblPathPreview.AutoSize := False;
  FLblPathPreview.WordWrap := True;
  FLblPathPreview.ShowAccelChar := False;
  FLblPathPreview.SetBounds(FieldX, Y, FieldW, UIScale(Self, 34));
  Inc(Y, UIScale(Self, 42));

  FLblCommitMsg := TLabel.Create(Self);
  FLblCommitMsg.Parent := Self;
  FLblCommitMsg.Caption := 'Commit message:';
  FLblCommitMsg.SetBounds(M, Y + UIScale(Self, 4), LW, UIScale(Self, 20));

  FEditCommitMsg := TEdit.Create(Self);
  FEditCommitMsg.Parent := Self;
  FEditCommitMsg.SetBounds(FieldX, Y, FieldW, UIScale(Self, 26));
  FEditCommitMsg.OnChange := @CommitMsgChange;
  Inc(Y, UIScale(Self, 44));

  BtnW := UIScale(Self, 100);
  BtnH := UIScale(Self, 30);

  FBtnSettings := TButton.Create(Self);
  FBtnSettings.Parent := Self;
  FBtnSettings.Caption := 'GitHub Settings...';
  FBtnSettings.SetBounds(M, Y, UIScale(Self, 136), BtnH);
  FBtnSettings.OnClick := @SettingsClick;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := Self;
  FBtnCancel.Caption := 'Cancel';
  FBtnCancel.Cancel := True;
  FBtnCancel.ModalResult := mrCancel;
  FBtnCancel.SetBounds(ClientWidth - M - BtnW, Y, BtnW, BtnH);

  FBtnCommit := TButton.Create(Self);
  FBtnCommit.Parent := Self;
  FBtnCommit.Caption := 'Commit';
  FBtnCommit.Default := True;
  FBtnCommit.SetBounds(FBtnCancel.Left - UIScale(Self, 8) - BtnW, Y, BtnW, BtnH);
  FBtnCommit.OnClick := @CommitClick;
end;

procedure TGitHubCodeCommitDialog.RefreshLinkHeader;
var
  RepoOwner, Repo, BranchLabel, DestLabel: string;
begin
  FLink := LoadGitHubProjectLink(FProject);
  if ParseGitHubOwnerRepo(FLink.RepoUrl, RepoOwner, Repo) then
    Repo := RepoOwner + '/' + Repo
  else
    Repo := '(not configured - click GitHub Settings...)';

  BranchLabel := Trim(FLink.BookCommitBranch);
  if BranchLabel = '' then
    BranchLabel := Trim(FLink.BranchName);
  if BranchLabel = '' then
    BranchLabel := 'default branch';

  if Assigned(FProject) and FProject.Destination2Enabled then
    DestLabel := Format('Destination %d  |  ', [FProject.ActiveDestination])
  else
    DestLabel := '';

  FLblRepoInfo.Caption := Format(
    '%sRepository: %s   Branch: %s   Versification: %s' + LineEnding +
    'Plain destination text (one verse per line, paragraph tags kept, no Strong''s/Morph tags, no release).',
    [DestLabel, Repo, BranchLabel, VersificationCaption(ProjectVersificationOrDefault(FProject))]);
end;

function TGitHubCodeCommitDialog.SelectedScope: TGitHubCodeCommitScope;
var
  Idx: Integer;
begin
  Idx := FCmbScope.ItemIndex;
  if (Idx < 0) or (Idx >= FScopeCount) then
    Exit(gccEntireBible);
  Result := FScopeValues[Idx];
end;

function TGitHubCodeCommitDialog.SelectedFileName: string;
begin
  Result := SanitizeCustomCodeFileName(FEditFileName.Text);
end;

function TGitHubCodeCommitDialog.SelectedCommitMessage: string;
begin
  Result := Trim(FEditCommitMsg.Text);
end;

function TGitHubCodeCommitDialog.SelectedCustomRefs: string;
begin
  Result := Trim(FEditCustomRefs.Text);
end;

procedure TGitHubCodeCommitDialog.ApplyDefaultFileNameForScope;
var
  DefName: string;
  IsCustom, IsTree: Boolean;
  BookCnt: Integer;
begin
  IsCustom := (SelectedScope = gccCustomRefs);
  IsTree := (SelectedScope = gccSelectedBooks);
  FLblCustomRefs.Enabled := IsCustom or IsTree;
  FEditCustomRefs.Enabled := IsCustom or IsTree;
  FEditCustomRefs.ReadOnly := IsTree;
  FBtnChooseBooks.Enabled := IsTree;
  FEditFileName.Enabled := not IsTree;
  FLblFileName.Enabled := not IsTree;

  if IsTree then
  begin
    FLblCustomRefs.Caption := 'Selected items:';
    FEditCustomRefs.TextHint := 'Click "Choose books..." to pick books, chapters, or verses';
    FEditFileName.TextHint := '(separate file per book in target folder)';
    FUpdatingFields := True;
    try
      if FSelectedTreeRefs.Count > 0 then
      begin
        DescribeSelectedTreeTargetBookPaths(FProject, FLink.BookCommitFolder,
          FSelectedTreeRefs, BookCnt);
        FEditCustomRefs.Text := Format('%d book(s), %d verse(s) selected',
          [BookCnt, FSelectedTreeRefs.Count]);
      end
      else
        FEditCustomRefs.Text := '';
    finally
      FUpdatingFields := False;
    end;
  end
  else
  begin
    FLblCustomRefs.Caption := 'Verses / Chapters:';
    FEditCustomRefs.TextHint := 'e.g. Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10';
    if IsCustom then
      FEditFileName.TextHint := '(leave blank to auto-update/create each book file)'
    else
      FEditFileName.TextHint := 'e.g. 01 Genesis (or custom name for a new file)';
  end;

  DefName := FormatCodeCommitFileName(SelectedScope, FBookID, FBookName,
    FChapter, FVerseNum, FLink.BaseFileName, ProjectVersificationOrDefault(FProject));
  FUpdatingFields := True;
  try
    FEditFileName.Text := DefName;
  finally
    FUpdatingFields := False;
  end;
  UpdatePreviewAndDefaultMessage;
end;

procedure TGitHubCodeCommitDialog.UpdatePreviewAndDefaultMessage;
var
  CleanName, RepoPath, AutoPaths, AutoMsg: string;
  BookCnt: Integer;
begin
  CleanName := SanitizeCustomCodeFileName(FEditFileName.Text);
  if SelectedScope = gccSelectedBooks then
  begin
    AutoPaths := DescribeSelectedTreeTargetBookPaths(FProject, FLink.BookCommitFolder,
      FSelectedTreeRefs, BookCnt);
    if BookCnt > 0 then
    begin
      FLblPathPreview.Caption := 'Separate book files: ' + AutoPaths +
        ' (one file per book; merges partial chapters/verses)';
      if BookCnt <= 3 then
        AutoMsg := 'Update ' + AutoPaths
      else
        AutoMsg := Format('Update %d book file(s)', [BookCnt]);
    end
    else
    begin
      FLblPathPreview.Caption := 'Separate book files: click "Choose books..." to select books, chapters, or verses';
      AutoMsg := 'Update Bible book files';
    end;

    if not FCommitMsgEdited then
    begin
      FUpdatingFields := True;
      try
        FEditCommitMsg.Text := AutoMsg;
      finally
        FUpdatingFields := False;
      end;
    end;
    Exit;
  end;

  if (SelectedScope = gccCustomRefs) and (CleanName = '') then
  begin
    AutoPaths := DescribeCustomRefsTargetBookPaths(FProject, FLink.BookCommitFolder,
      FEditCustomRefs.Text, BookCnt);
    if BookCnt > 0 then
    begin
      FLblPathPreview.Caption := 'Auto book files: ' + AutoPaths +
        ' (creates missing books, merges existing)';
      if BookCnt <= 3 then
        AutoMsg := 'Update ' + AutoPaths
      else
        AutoMsg := Format('Update %d book file(s)', [BookCnt]);
    end
    else
    begin
      FLblPathPreview.Caption := 'Auto book files: type references above (creates missing books, merges existing)';
      AutoMsg := 'Update Bible book files';
    end;

    if not FCommitMsgEdited then
    begin
      FUpdatingFields := True;
      try
        FEditCommitMsg.Text := AutoMsg;
      finally
        FUpdatingFields := False;
      end;
    end;
    Exit;
  end;

  if CleanName = '' then
    CleanName := FormatCodeCommitFileName(SelectedScope, FBookID, FBookName,
      FChapter, FVerseNum, FLink.BaseFileName, ProjectVersificationOrDefault(FProject));
  RepoPath := ResolveCodeCommitRepoPath(FLink.BookCommitFolder, CleanName);
  if SelectedScope = gccCustomRefs then
    FLblPathPreview.Caption := 'Target path in repo: ' + RepoPath + ' (merges only the typed verses/chapters into this file)'
  else
    FLblPathPreview.Caption := 'Target path in repo: ' + RepoPath;

  if not FCommitMsgEdited then
  begin
    FUpdatingFields := True;
    try
      FEditCommitMsg.Text := 'Update ' + CleanName;
    finally
      FUpdatingFields := False;
    end;
  end;
end;

procedure TGitHubCodeCommitDialog.ScopeChange(Sender: TObject);
begin
  ApplyDefaultFileNameForScope;
end;

procedure TGitHubCodeCommitDialog.CustomRefsChange(Sender: TObject);
begin
  if not FUpdatingFields then
    UpdatePreviewAndDefaultMessage;
end;

procedure TGitHubCodeCommitDialog.FileNameChange(Sender: TObject);
begin
  if not FUpdatingFields then
    UpdatePreviewAndDefaultMessage;
end;

procedure TGitHubCodeCommitDialog.CommitMsgChange(Sender: TObject);
begin
  if not FUpdatingFields then
    FCommitMsgEdited := True;
end;

procedure TGitHubCodeCommitDialog.ChooseBooksClick(Sender: TObject);
begin
  if not Assigned(FProject) then
    Exit;
  if ChooseExportVerses(FProject, FSelectedTreeRefs, FSelectedTreeTotal,
       'Select books, chapters and verses to commit') then
    ApplyDefaultFileNameForScope;
end;

procedure TGitHubCodeCommitDialog.SettingsClick(Sender: TObject);
begin
  ShowGitHubPublishDialog(Self, FProject, FIni);
  RefreshLinkHeader;
  UpdatePreviewAndDefaultMessage;
end;

procedure TGitHubCodeCommitDialog.CommitClick(Sender: TObject);
var
  Ranges: TGitHubVerseRefRangeArray;
  RefErr: string;
begin
  if SelectedScope = gccSelectedBooks then
  begin
    if FSelectedTreeRefs.Count = 0 then
    begin
      if not ChooseExportVerses(FProject, FSelectedTreeRefs, FSelectedTreeTotal,
           'Select books, chapters and verses to commit') then
        Exit;
      ApplyDefaultFileNameForScope;
    end;
    if FSelectedTreeRefs.Count = 0 then
    begin
      MessageDlg(Caption, 'Please select at least one book, chapter, or verse to commit.',
        mtWarning, [mbOK], 0);
      Exit;
    end;
    ModalResult := mrOK;
    Exit;
  end;
  if SelectedScope = gccCustomRefs then
  begin
    if not ParseVerseReferenceList(FEditCustomRefs.Text, Ranges, RefErr,
         ProjectVersificationOrDefault(FProject)) then
    begin
      MessageDlg(Caption, RefErr, mtWarning, [mbOK], 0);
      FEditCustomRefs.SetFocus;
      Exit;
    end;
  end;
  if (SelectedScope <> gccCustomRefs) and (SanitizeCustomCodeFileName(FEditFileName.Text) = '') then
  begin
    MessageDlg(Caption, 'Please enter a valid file name for this commit.',
      mtWarning, [mbOK], 0);
    FEditFileName.SetFocus;
    Exit;
  end;
  ModalResult := mrOK;
end;

function ShowGitHubCodeCommitDialog(AOwner: TComponent; AProject: TProject;
  AIni: TIniFile; BookID: Integer; const BookName: string;
  Chapter, VerseNum: Integer; out SelectedScope: TGitHubCodeCommitScope;
  out FileName, CommitMessage, CustomRefsSpec: string;
  SelectedTreeRefs: TStrings): Boolean;
var
  Dlg: TGitHubCodeCommitDialog;
begin
  Result := False;
  SelectedScope := gccBook;
  FileName := '';
  CommitMessage := '';
  CustomRefsSpec := '';
  if Assigned(SelectedTreeRefs) then
    SelectedTreeRefs.Clear;
  Dlg := TGitHubCodeCommitDialog.CreateDialog(AOwner, AProject, AIni,
    BookID, BookName, Chapter, VerseNum);
  try
    if Dlg.ShowModal = mrOK then
    begin
      SelectedScope := Dlg.SelectedScope;
      FileName := Dlg.SelectedFileName;
      CommitMessage := Dlg.SelectedCommitMessage;
      CustomRefsSpec := Dlg.SelectedCustomRefs;
      if Assigned(SelectedTreeRefs) then
        SelectedTreeRefs.Assign(Dlg.SelectedTreeRefs);
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
