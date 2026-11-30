unit FormProjectExport;

{$mode objfpc}{$H+}

interface

uses
  ui_style, Classes, SysUtils, StrUtils, Math, Types, FileUtil, LResources, Forms, Controls, Graphics, Dialogs,
  ComCtrls, StdCtrls, ExtCtrls, Spin, BibleScope, Project, LCLTranslator,
  LCLIntf, LazUTF8, UnitPleaseWait, project_exporter, ConcordanceExport,
  export_destination_history, FormExportSelection, module_properties_preview;

type

  TProjectExportForm = class(TForm)
    BtnExport: TButton;
    BtnCancel: TButton;
    CbExportUnassociatedAsItalics: TCheckBox;
    CbExportMorphology: TCheckBox;
    CbExportComments: TCheckBox;
    CbMarkReusedStrongs: TCheckBox;
    CbMarkUntranslatedStrongs: TCheckBox;
    LblTaggedDestinationProperties: TLabel;
    LblInterlinearSourceProperties: TLabel;
    lblConcordanceDescription: TLabel;
    lblConcordanceMaxCharacters: TLabel;
    lblConcordanceOutput: TLabel;
    EditAbbreviation: TLabeledEdit;
    BtnChooseBooks: TButton;
    LblBooksSummary: TLabel;
    MemoSourceFooter: TMemo;
    MemoDestinationFooter: TMemo;
    ExportPageControl: TPageControl;
    rgConcordanceContext: TRadioGroup;
    rgConcordanceType: TRadioGroup;
    SaveBibleModuleDialog: TSaveDialog;
    SaveConcordanceDialog: TSaveDialog;
    seConcordanceMaxCharacters: TSpinEdit;
    TaggedDestinationTab: TTabSheet;
    InterlinearSourceTab: TTabSheet;
    ConcordanceTab: TTabSheet;
    procedure ExportButtonClick(Sender: TObject);
    procedure ChooseBooksClick(Sender: TObject);
    procedure ExportPageChange(Sender: TObject);
    procedure ConcordanceContextClick(Sender: TObject);
    procedure ConcordanceTypeClick(Sender: TObject);
  private
    FProject: TProject;
    FAnalyticalAbbreviation: string;
    FSyntheticAbbreviation: string;
    FLastConcordanceType: Integer;
    FSelected: TStringList;     // verses chosen for the Bible module exports; empty = all
    FSelectedTotal: Integer;
    { index 0 = tagged destination (Destination 1), 1 = interlinear source,
      2 = Destination 2 }
    FPropsPageControls: array[0..2] of TPageControl;
    FPropsPreviewTabs: array[0..2] of TTabSheet;
    FPropsRawTabs: array[0..2] of TTabSheet;
    FPropsPreviews: array[0..2] of TModulePropertiesPreview;
    { Destination 2: which destinations one Export click writes, and a tab
      with the same options and module properties for each destination }
    FDestChoice: TRadioGroup;
    FDestPages: TPageControl;
    FDestTabs: array[0..1] of TTabSheet;
    FDestChecks: array[0..1, 0..4] of TCheckBox;
    FLblDest2: TLabel;
    FMemoDest2: TMemo;
    FExportingDestination: Integer;
    procedure EnsureDestinationTabs;
    procedure DestChoiceChange(Sender: TObject);
    procedure DestPagesChange(Sender: TObject);
    procedure LayoutDestinationTab(Sender: TObject);
    function Destination2Available: Boolean;
    function DestinationMemo(Destination: Integer): TMemo;
    function PropsMemo(Index: Integer): TMemo;
    procedure LoadDestinationSettings(Destination: Integer);
  private
    FLastAppliedSkinId: Integer;
    procedure EnsurePropertiesViewers;
    procedure ApplyPropertiesViewerTheme;
    procedure RefreshPropertiesPreview(Index: Integer; ForceRender: Boolean = False);
    procedure PropertiesModeTabChange(Sender: TObject);
    procedure PropertiesPreviewDblClick(Sender: TObject);
    procedure FormMouseWheel(Sender: TObject; Shift: TShiftState;
      WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure FormShow(Sender: TObject);
    procedure UpdateBooksSummary;
    function BuildTaggedDestinationOptions(Destination: Integer = 1): TOpcoesExportacao;
    function BuildConcordanceOptions: TOpcoesExportacao;
    function DefaultConcordanceAbbreviation: string;
    function ConcordanceFileSuffix: string;
    function ConcordanceDestinationKind: TExportDestinationKind;
    function SelectedConcordanceContextMode: TConcordanceContextMode;
    function SuggestedBaseFileName(const Suffix: string): string;
    procedure ExportTaggedDestinationText;
    procedure ExportInterlinearSourceText;
    procedure ExportConcordance;
    procedure PersistTaggedDestinationOptions(Destination: Integer = 1);
    procedure PersistInterlinearOptions;
    procedure PersistConcordanceOptions(const Abbreviation: string);
    procedure SetSelectedConcordanceContextMode(
      AValue: TConcordanceContextMode);
    procedure UpdateConcordanceAbbreviationDefault;
    procedure UpdateConcordanceContextControls;
    procedure UpdateConcordanceDescription;
    procedure ConcordanceExportProgress(Phase: TConcordanceExportPhase;
      Current, Total: Integer);
    procedure ConfigureBibleSaveDialog(const Suffix: string;
      Kind: TExportDestinationKind);
    procedure ConfigureConcordanceSaveDialog;
    function ConfirmExportDestination(Dialog: TSaveDialog;
      Kind: TExportDestinationKind; out PreferenceWarning: string): Boolean;
  protected
    function PerformTaggedDestinationExport(const FileName: string;
      Options: TOpcoesExportacao): TExportResult; virtual;
    function PerformInterlinearSourceExport(const FileName: string;
      Options: TOpcoesExportacao): TExportResult; virtual;
    function PerformConcordanceExport(const FileName: string;
      Options: TOpcoesExportacao; const Abbreviation: string;
      ContextMode: TConcordanceContextMode;
      ContextMaxCharacters: Integer): TExportResult; virtual;
    function BuildExportResultMessage(const ExportResult: TExportResult;
      const PreferenceWarning: string; out DialogTitle: string;
      out DialogType: TMsgDlgType): string;
  public
    procedure SetProject(Project: TProject);
    procedure SelectExportTab(PageIndex: Integer);
    procedure ShowExportResult(const ExportResult: TExportResult;
      const PreferenceWarning: string = ''); virtual;
  public
    procedure AfterConstruction; override;
    destructor Destroy; override;
  end;

var
  ProjectExportForm: TProjectExportForm;

resourcestring
  SExportTaggedDestinationTab = 'Tagged destination text';
  SExportInterlinearSourceTab = 'Interlinear source text';
  SExportConcordanceTab = 'Strong''s concordance';
  SExportModuleProperties = 'Module properties';
  SExportUnassociatedAddedWords = 'Export unassociated words as added words (italics)';
  SExportMorphologyCaption = 'Export morphology tags';
  SExportCommentsCaption = 'Export editorial comments as translator notes';
  SExportMarkReusedStrongs = 'Mark reused Strong''s numbers';
  SExportMarkUntranslatedStrongs = 'Mark untranslated Strong''s numbers';
  SExportButtonCaption = 'Export';
  SExportChooseBooks = 'Choose books...';
  SExportAllBooks = 'All books, chapters and verses';
  SExportSomeBooks = '%d of %d verses chosen';
  SConcordanceAbbreviationCaption = 'Abbreviation';
  STheWordOTModule = 'theWord Bible module (*.ot)';
  STheWordNTModule = 'theWord Bible module (*.nt)';
  STheWordONTModule = 'theWord Bible module (*.ont)';
  SMySwordModule   = 'MySword Bible module (*.bbl.mybible)';
  SOtherBibleFormats = '|e-Sword Bible, RTF (*.bblx)|*.bblx|e-Sword Bible, HTML (*.bbli)|*.bbli' +
    '|USFM 3.0 Bible (*.usfm, with per-book folder)|*.usfm|USFM 3.0 Bible, per-book files (*.zip)|*.zip|USFX Bible (*.usfx)|*.usfx';
  STheWordDictionaryModule = 'theWord dictionary module (*.dct.twm)';
  SSaveModuleAs = 'Save module as...';
  SAnalyticalConcordance = 'AnalyticalConcordance';
  SSyntheticConcordance = 'SyntheticConcordance';
  SExportTaggedDestinationTitle = 'Export project';
  SExportTaggedDestinationProgress = 'Exporting tagged destination text...';
  SExportInterlinearTitle = 'Export project';
  SExportInterlinearProgress = 'Exporting interlinear source text...';
  SExportConcordanceTitle = 'Export project';
  SExportConcordanceProgress = 'Exporting concordance...';
  SConcordanceReadingAssociations = 'Reading associations...';
  SConcordanceFormattingEntries = 'Formatting concordance entries...';
  SConcordanceWritingModule = 'Writing dictionary module...';
  SConcordanceFinalizing = 'Finalizing export...';
  SConcordanceAnalyticalDescription =
    'Shows each source form separately, with its translations and verse references.';
  SConcordanceSyntheticDescription =
    'Groups all source forms by Strong''s number for a compact translation overview.';
  SConcordanceTypeCaption = 'Concordance type';
  SConcordanceAnalyticalType = 'Analytical concordance';
  SConcordanceSyntheticType = 'Synthetic concordance';
  SConcordanceOutputDescription =
    'The exported dictionary is organized by Strong''s number, with compact frequency totals and clickable verse references.';
  SConcordanceReferenceTextCaption = 'Reference text';
  SConcordanceReferencesOnly = 'References only';
  SConcordanceRelevantExcerpt = 'Relevant excerpt';
  SConcordanceFullVerse = 'Full verse';
  SConcordanceMaxExcerptCharacters =
    'Maximum excerpt length (characters)';
  SExportCompletedTitle = 'Export completed';
  SExportCompletedPrompt = 'Export completed successfully.'#13#10#13#10'%s'#13#10#13#10'Open the exported file location?';
  SExportCompletedMessage = 'Export completed successfully.';
  SExportFailedTitle = 'Export failed';
  SExportWarningsTitle = 'Export completed with warnings';
  SExportWarningsMessage = 'The exported module contains %d warning(s).';
  SExportReportLocation = 'Warnings report: %s';
  SExportOpenLocation = 'Open the exported file location?';
  SExportDestinationPreferenceWarning = 'Could not remember the export destination locally: %s';
  SExportPropsPreviewTab = 'Preview';
  SExportPropsRawTab = 'Raw (Edit)';
  SExportPropsPreviewHint = 'Actual preview of module properties (double-click to edit raw HTML tags)';
  SExportDestinationChoice = 'Export';
  SExportDestination1 = 'Destination 1';
  SExportDestination2 = 'Destination 2';
  SExportBothDestinations = 'Both';
  SSaveDestinationModuleAs = 'Save Destination %d module as...';

implementation

uses formPrincipal, unitskins, destination_slots;

const
  SDestinationChoiceKey = 'opcoes.exportar.destinos';

const
  SConcordanceContextModeKey =
    'opcoes.exportar.concordancia.contexto.modo';
  SConcordanceContextMaxCharactersKey =
    'opcoes.exportar.concordancia.contexto.max.caracteres';
  SConcordanceContextReferencesOnlyValue = 'references-only';
  SConcordanceContextRelevantExcerptValue = 'relevant-excerpt';
  SConcordanceContextFullVerseValue = 'full-verse';

function BoolToConfigValue(Value: Boolean): string;
begin
  if Value then
    Result := '1'
  else
    Result := '0';
end;

procedure TProjectExportForm.UpdateBooksSummary;
begin
  if Assigned(BtnChooseBooks) then
  begin
    BtnChooseBooks.Visible := True;
    BtnChooseBooks.Caption := SExportChooseBooks;
  end;
  if Assigned(LblBooksSummary) then
  begin
    LblBooksSummary.Visible := True;
    if (FSelected = nil) or (FSelected.Count = 0) then
      LblBooksSummary.Caption := SExportAllBooks
    else
      LblBooksSummary.Caption := Format(SExportSomeBooks,
        [FSelected.Count, FSelectedTotal]);
  end;
end;

procedure TProjectExportForm.ExportPageChange(Sender: TObject);
begin
  UpdateBooksSummary;
end;

procedure TProjectExportForm.ChooseBooksClick(Sender: TObject);
var
  Work: TStringList;
  Total: Integer;
begin
  Work := TStringList.Create;
  try
    Work.Sorted := True;
    Work.Duplicates := dupIgnore;
    Work.AddStrings(FSelected);
    if ChooseExportVerses(FProject, Work, Total) then
    begin
      FSelectedTotal := Total;
      FSelected.Clear;
      { everything ticked is the same as no choice }
      if Work.Count < Total then
        FSelected.AddStrings(Work);
      UpdateBooksSummary;
    end;
  finally
    Work.Free;
  end;
end;

destructor TProjectExportForm.Destroy;
begin
  FreeAndNil(FSelected);
  inherited Destroy;
end;

procedure TProjectExportForm.ExportButtonClick(Sender: TObject);
begin
  ModalResult := mrNone;
  case ExportPageControl.PageIndex of
    0: ExportTaggedDestinationText;
    1: ExportInterlinearSourceText;
    2: ExportConcordance;
  end;
end;

procedure TProjectExportForm.ConcordanceContextClick(Sender: TObject);
begin
  UpdateConcordanceContextControls;
end;

procedure TProjectExportForm.ConcordanceTypeClick(Sender: TObject);
begin
  if FLastConcordanceType = 0 then
    FAnalyticalAbbreviation := Trim(EditAbbreviation.Text)
  else if FLastConcordanceType = 1 then
    FSyntheticAbbreviation := Trim(EditAbbreviation.Text);

  if rgConcordanceType.ItemIndex = 1 then
    EditAbbreviation.Text := FSyntheticAbbreviation
  else
    EditAbbreviation.Text := FAnalyticalAbbreviation;
  FLastConcordanceType := rgConcordanceType.ItemIndex;
  UpdateConcordanceAbbreviationDefault;
  UpdateConcordanceDescription;
end;

procedure TProjectExportForm.UpdateConcordanceDescription;
begin
  if rgConcordanceType.ItemIndex = 1 then
    lblConcordanceDescription.Caption := SConcordanceSyntheticDescription
  else
    lblConcordanceDescription.Caption := SConcordanceAnalyticalDescription;
end;

procedure TProjectExportForm.ConcordanceExportProgress(
  Phase: TConcordanceExportPhase; Current, Total: Integer);
begin
  case Phase of
    cepReadingAssociations:
      FormPleaseWait.SetMessage(SConcordanceReadingAssociations);
    cepFormattingEntries:
      FormPleaseWait.SetMessage(SConcordanceFormattingEntries);
    cepWritingModule:
      FormPleaseWait.SetMessage(SConcordanceWritingModule);
    cepFinalizing:
      FormPleaseWait.SetMessage(SConcordanceFinalizing);
  end;

  if Total > 0 then
  begin
    FormPleaseWait.ProgressBar1.Style := pbstNormal;
    FormPleaseWait.ProgressBar1.Max := Total;
    FormPleaseWait.ProgressBar1.Position := Min(Current, Total);
    FormPleaseWait.SetDetail(Format('%d / %d', [Current, Total]));
  end
  else
  begin
    FormPleaseWait.ProgressBar1.Style := pbstMarquee;
    FormPleaseWait.SetDetail('');
  end;
  FormPleaseWait.ProgressBar1.Update;
  Application.ProcessMessages;
end;

function TProjectExportForm.BuildTaggedDestinationOptions(
  Destination: Integer): TOpcoesExportacao;
var
  D: Integer;
begin
  Result := [];
  D := Destination - 1;
  if (D = 1) and Assigned(FDestChecks[1, 0]) then
  begin
    if FDestChecks[1, 0].Checked then
      Include(Result, oeExportarNAComoItalicos);
    if FDestChecks[1, 2].Checked then
      Include(Result, oeExportarComentarios);
    if FDestChecks[1, 1].Checked then
      Include(Result, oeExportarMorfologia);
    if FDestChecks[1, 3].Checked then
      Include(Result, oeStrongsReutilizados);
    if FDestChecks[1, 4].Checked then
      Include(Result, oeStrongsNaoTraduzidos);
    Exit;
  end;
  if CbExportUnassociatedAsItalics.Checked then
    Include(Result, oeExportarNAComoItalicos);
  if CbExportComments.Checked then
    Include(Result, oeExportarComentarios);
  if CbExportMorphology.Checked then
    Include(Result, oeExportarMorfologia);
  if CbMarkReusedStrongs.Checked then
    Include(Result, oeStrongsReutilizados);
  if CbMarkUntranslatedStrongs.Checked then
    Include(Result, oeStrongsNaoTraduzidos);
end;

function TProjectExportForm.BuildConcordanceOptions: TOpcoesExportacao;
begin
  Result := [];
  if rgConcordanceType.ItemIndex < 0 then
    rgConcordanceType.ItemIndex := 0;
  if rgConcordanceType.ItemIndex = 0 then
    Include(Result, oeConcordDetalhada);
end;

function TProjectExportForm.DefaultConcordanceAbbreviation: string;
begin
  if rgConcordanceType.ItemIndex = 1 then
    Result := SSyntheticConcordance
  else
    Result := SAnalyticalConcordance;
end;

function TProjectExportForm.ConcordanceFileSuffix: string;
begin
  if rgConcordanceType.ItemIndex = 1 then
    Result := 'synthetic-concordance'
  else
    Result := 'analytical-concordance';
end;

function TProjectExportForm.ConcordanceDestinationKind: TExportDestinationKind;
begin
  if rgConcordanceType.ItemIndex = 1 then
    Result := edSyntheticConcordance
  else
    Result := edAnalyticalConcordance;
end;

function TProjectExportForm.SelectedConcordanceContextMode:
  TConcordanceContextMode;
begin
  case rgConcordanceContext.ItemIndex of
    1: Result := ccmRelevantExcerpt;
    2: Result := ccmFullVerse;
    else
      Result := ccmReferencesOnly;
  end;
end;

function TProjectExportForm.SuggestedBaseFileName(const Suffix: string): string;
var
  BaseName: string;
  Directory: string;
begin
  BaseName := '';
  Directory := '';
  if Assigned(FProject) then
  begin
    BaseName := ChangeFileExt(ExtractFileName(FProject.FileName), '');
    Directory := ExtractFilePath(FProject.FileName);
  end;

  if BaseName = '' then
    BaseName := 'iBiblia';

  Result := Directory + BaseName;
  if Suffix <> '' then
    Result := Result + '-' + Suffix;
end;

{ The extensions the Filter offers ('*.nt' gives '.nt'), in order. }
function FilterExtensions(const Filter: string): TStringList;
var
  Parts: TStringList;
  I: Integer;
  Pattern: string;
begin
  Result := TStringList.Create;
  Parts := TStringList.Create;
  try
    Parts.Delimiter := '|';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := Filter;
    I := 1;
    while I < Parts.Count do
    begin
      Pattern := Trim(Parts[I]);
      if Copy(Pattern, 1, 1) = '*' then
        Delete(Pattern, 1, 1);
      Result.Add(Pattern);
      Inc(I, 2);
    end;
  finally
    Parts.Free;
  end;
end;

{ The file name without its extension, for the Name box. }
function NameWithoutExtension(const FileName: string; Extensions: TStringList): string;
var
  I: Integer;
begin
  Result := FileName;
  for I := 0 to Extensions.Count - 1 do
    if (Extensions[I] <> '') and AnsiEndsText(Extensions[I], FileName) then
      Exit(Copy(FileName, 1, Length(FileName) - Length(Extensions[I])));
  Result := ChangeFileExt(FileName, '');
end;

{ The Name box has no extension: the one of the chosen file type is added when
  the user did not type one of the offered extensions. }
procedure AddChosenExtension(Dialog: TSaveDialog);
var
  Extensions: TStringList;
  I: Integer;
begin
  Extensions := FilterExtensions(Dialog.Filter);
  try
    for I := 0 to Extensions.Count - 1 do
      if (Extensions[I] <> '') and AnsiEndsText(Extensions[I], Dialog.FileName) then
        Exit;
    if (Dialog.FilterIndex >= 1) and (Dialog.FilterIndex <= Extensions.Count) then
      Dialog.FileName := Dialog.FileName + Extensions[Dialog.FilterIndex - 1];
  finally
    Extensions.Free;
  end;
end;

function TProjectExportForm.ConfirmExportDestination(Dialog: TSaveDialog;
  Kind: TExportDestinationKind; out PreferenceWarning: string): Boolean;
var
  ErrorMessage: string;
begin
  PreferenceWarning := '';
  Result := Dialog.Execute;
  if not Result then Exit;
  AddChosenExtension(Dialog);
  Dialog.FileName := ExpandFileName(Dialog.FileName);
  if not TryRememberExportDestination(opts, FProject.FileName, Kind,
    Dialog.FileName, ErrorMessage) then
    PreferenceWarning := Format(SExportDestinationPreferenceWarning, [ErrorMessage]);
end;

procedure TProjectExportForm.ConfigureBibleSaveDialog(const Suffix: string;
  Kind: TExportDestinationKind);
var
  SuggestedFileName: string;
  Extensions: TStringList;
  I: Integer;
begin
  case FProject.Escopo of
    etOT:
    begin
      SaveBibleModuleDialog.DefaultExt := '.ot';
      SaveBibleModuleDialog.Filter := STheWordOTModule + '|*.ot' + '|' + SMySwordModule + '|*.bbl.mybible' + SOtherBibleFormats;
    end;
    etNT:
    begin
      SaveBibleModuleDialog.DefaultExt := '.nt';
      SaveBibleModuleDialog.Filter := STheWordNTModule + '|*.nt' + '|' + SMySwordModule + '|*.bbl.mybible' + SOtherBibleFormats;
    end;
    etONT:
    begin
      SaveBibleModuleDialog.DefaultExt := '.ont';
      SaveBibleModuleDialog.Filter := STheWordONTModule + '|*.ont' + '|' + SMySwordModule + '|*.bbl.mybible' + SOtherBibleFormats;
    end;
  end;
  SaveBibleModuleDialog.Title := SSaveModuleAs;
  SaveBibleModuleDialog.FilterIndex := 1;
  SuggestedFileName := SuggestedBaseFileName(Suffix) + SaveBibleModuleDialog.DefaultExt;
  // the folder goes in "Save in folder", the Name box holds only the file
  // name, without an extension (the file type adds it)
  SuggestedFileName := ReadExportDestination(opts, FProject.FileName, Kind,
    SuggestedFileName);
  Extensions := FilterExtensions(SaveBibleModuleDialog.Filter);
  try
    for I := 0 to Extensions.Count - 1 do
      if (Extensions[I] <> '') and AnsiEndsText(Extensions[I], SuggestedFileName) then
      begin
        SaveBibleModuleDialog.FilterIndex := I + 1;
        Break;
      end;
    SaveBibleModuleDialog.InitialDir := ExtractFilePath(SuggestedFileName);
    SaveBibleModuleDialog.FileName :=
      NameWithoutExtension(ExtractFileName(SuggestedFileName), Extensions);
  finally
    Extensions.Free;
  end;
  SaveBibleModuleDialog.DefaultExt := '';
  SaveBibleModuleDialog.Options := SaveBibleModuleDialog.Options + [ofOverwritePrompt, ofPathMustExist, ofForceShowHidden];
end;

procedure TProjectExportForm.ConfigureConcordanceSaveDialog;
var
  SuggestedFileName: string;
begin
  SaveConcordanceDialog.Title := SSaveModuleAs;
  SaveConcordanceDialog.DefaultExt := '.dct.twm';
  SaveConcordanceDialog.Filter := STheWordDictionaryModule + '|*.dct.twm';
  SaveConcordanceDialog.FilterIndex := 1;
  SuggestedFileName := SuggestedBaseFileName(ConcordanceFileSuffix) + '.dct.twm';
  SuggestedFileName := ReadExportDestination(opts, FProject.FileName,
    ConcordanceDestinationKind, SuggestedFileName);
  SaveConcordanceDialog.InitialDir := ExtractFilePath(SuggestedFileName);
  SaveConcordanceDialog.FileName := ExtractFileName(SuggestedFileName);
  if AnsiEndsText('.dct.twm', SaveConcordanceDialog.FileName) then
    SaveConcordanceDialog.FileName := Copy(SaveConcordanceDialog.FileName, 1,
      Length(SaveConcordanceDialog.FileName) - Length('.dct.twm'));
  SaveConcordanceDialog.DefaultExt := '';
  SaveConcordanceDialog.Options := SaveConcordanceDialog.Options + [ofOverwritePrompt, ofPathMustExist, ofForceShowHidden];
end;

procedure TProjectExportForm.PersistTaggedDestinationOptions(Destination: Integer);
var
  Memo: TMemo;
  Opts: TOpcoesExportacao;
begin
  if not Destination2Available then
  begin
    FProject.SetInfo('propriedades.destino', MemoDestinationFooter.Text);
    FProject.SetInfo('opcoes.exportar.comentarios', BoolToConfigValue(CbExportComments.Checked));
    FProject.SetInfo('opcoes.exportar.morfologia', BoolToConfigValue(CbExportMorphology.Checked));
    FProject.SetInfo('opcoes.exportar.na.como.italicos', BoolToConfigValue(CbExportUnassociatedAsItalics.Checked));
    FProject.SetInfo('opcoes.exportar.strongs.reutilizados', BoolToConfigValue(CbMarkReusedStrongs.Checked));
    FProject.SetInfo('opcoes.exportar.strongs.nao.traduzidos', BoolToConfigValue(CbMarkUntranslatedStrongs.Checked));
    Exit;
  end;

  Memo := DestinationMemo(Destination);
  { the destination being worked on keeps its settings in the Destination
    places; the other one in the Reference 1 places }
  if FProject.TextTypeForDestination(Destination) = tbDestino then
    FProject.SetInfo('propriedades.destino', Memo.Text)
  else
    FProject.SetInfo('propriedades.referencia1', Memo.Text);
  Opts := BuildTaggedDestinationOptions(Destination);
  FProject.SetInfo(FProject.DestinationInfoKey(Destination, 'opcoes.exportar.comentarios'),
    BoolToConfigValue(oeExportarComentarios in Opts));
  FProject.SetInfo(FProject.DestinationInfoKey(Destination, 'opcoes.exportar.morfologia'),
    BoolToConfigValue(oeExportarMorfologia in Opts));
  FProject.SetInfo(FProject.DestinationInfoKey(Destination, 'opcoes.exportar.na.como.italicos'),
    BoolToConfigValue(oeExportarNAComoItalicos in Opts));
  FProject.SetInfo(FProject.DestinationInfoKey(Destination, 'opcoes.exportar.strongs.reutilizados'),
    BoolToConfigValue(oeStrongsReutilizados in Opts));
  FProject.SetInfo(FProject.DestinationInfoKey(Destination, 'opcoes.exportar.strongs.nao.traduzidos'),
    BoolToConfigValue(oeStrongsNaoTraduzidos in Opts));
  if Assigned(FDestChoice) then
    FProject.SetInfo(SDestinationChoiceKey, IntToStr(FDestChoice.ItemIndex + 1));
end;

procedure TProjectExportForm.PersistInterlinearOptions;
begin
  FProject.SetInfo('propriedades.origem', MemoSourceFooter.Text);
end;

procedure TProjectExportForm.PersistConcordanceOptions(const Abbreviation: string);
var
  ContextMode: TConcordanceContextMode;
  ContextModeValue: string;
begin
  if rgConcordanceType.ItemIndex = 1 then
    FSyntheticAbbreviation := Abbreviation
  else
    FAnalyticalAbbreviation := Abbreviation;
  FProject.SetInfo('propriedades.abbrev', Abbreviation);
  FProject.SetInfo('opcoes.exportar.concordancia.analitica.abbrev',
    FAnalyticalAbbreviation);
  FProject.SetInfo('opcoes.exportar.concordancia.sintetica.abbrev',
    FSyntheticAbbreviation);
  FProject.SetInfo('opcoes.exportar.concordancia.detalhada',
    BoolToConfigValue(oeConcordDetalhada in BuildConcordanceOptions));
  ContextMode := SelectedConcordanceContextMode;
  case ContextMode of
    ccmRelevantExcerpt:
      ContextModeValue := SConcordanceContextRelevantExcerptValue;
    ccmFullVerse:
      ContextModeValue := SConcordanceContextFullVerseValue;
    else
      ContextModeValue := SConcordanceContextReferencesOnlyValue;
  end;
  FProject.SetInfo(SConcordanceContextModeKey, ContextModeValue);
  FProject.SetInfo(SConcordanceContextMaxCharactersKey,
    IntToStr(seConcordanceMaxCharacters.Value));
  FProject.SetInfo('opcoes.exportar.concordancia.contexto',
    BoolToConfigValue(ContextMode <> ccmReferencesOnly));
end;

procedure TProjectExportForm.SetSelectedConcordanceContextMode(
  AValue: TConcordanceContextMode);
begin
  rgConcordanceContext.ItemIndex := Ord(AValue);
  UpdateConcordanceContextControls;
end;

procedure TProjectExportForm.UpdateConcordanceAbbreviationDefault;
var
  CurrentText: string;
begin
  CurrentText := Trim(EditAbbreviation.Text);
  if (CurrentText = '') or SameText(CurrentText, SAnalyticalConcordance) or
    SameText(CurrentText, SSyntheticConcordance) then
    EditAbbreviation.Text := DefaultConcordanceAbbreviation;
end;

procedure TProjectExportForm.UpdateConcordanceContextControls;
var
  RelevantExcerptSelected: Boolean;
begin
  RelevantExcerptSelected :=
    SelectedConcordanceContextMode = ccmRelevantExcerpt;
  lblConcordanceMaxCharacters.Enabled := RelevantExcerptSelected;
  seConcordanceMaxCharacters.Enabled := RelevantExcerptSelected;
end;

procedure TProjectExportForm.ExportTaggedDestinationText;
var
  Options: TOpcoesExportacao;
  ExportResult: TExportResult;
  PreferenceWarning: string;
  Destinations: array of Integer;
  FileNames, Warnings: array of string;
  Index, Destination: Integer;
  Kind: TExportDestinationKind;
begin
  if not Destination2Available then
  begin
    Options := BuildTaggedDestinationOptions;
    ConfigureBibleSaveDialog('tagged-destination', edTaggedTheWord);

    if ConfirmExportDestination(SaveBibleModuleDialog, edTaggedTheWord,
      PreferenceWarning) then
    begin
      PersistTaggedDestinationOptions;
      FExportingDestination := 1;
      ExportResult := PerformTaggedDestinationExport(
        SaveBibleModuleDialog.FileName, Options);
      ShowExportResult(ExportResult, PreferenceWarning);
    end;
    Exit;
  end;

  case FDestChoice.ItemIndex of
    0: Destinations := [1];
    1: Destinations := [2];
  else
    Destinations := [1, 2];
  end;

  { ask for every file name first, so the exports then run without stopping }
  SetLength(FileNames, Length(Destinations));
  SetLength(Warnings, Length(Destinations));
  for Index := 0 to High(Destinations) do
  begin
    Destination := Destinations[Index];
    if Destination = 2 then
    begin
      Kind := edTaggedTheWord2;
      ConfigureBibleSaveDialog('tagged-destination-2', Kind);
    end
    else
    begin
      Kind := edTaggedTheWord;
      ConfigureBibleSaveDialog('tagged-destination', Kind);
    end;
    SaveBibleModuleDialog.Title := Format(SSaveDestinationModuleAs, [Destination]);
    if not ConfirmExportDestination(SaveBibleModuleDialog, Kind, Warnings[Index]) then
      Exit;
    FileNames[Index] := SaveBibleModuleDialog.FileName;
  end;

  for Index := 0 to High(Destinations) do
  begin
    Destination := Destinations[Index];
    PersistTaggedDestinationOptions(Destination);
    Options := BuildTaggedDestinationOptions(Destination);
    FExportingDestination := Destination;
    ExportResult := PerformTaggedDestinationExport(FileNames[Index], Options);
    ShowExportResult(ExportResult, Warnings[Index]);
  end;
end;

procedure TProjectExportForm.ExportInterlinearSourceText;
var
  ExportResult: TExportResult;
  PreferenceWarning: string;
begin
  ConfigureBibleSaveDialog('interlinear-source', edInterlinearTheWord);

  if ConfirmExportDestination(SaveBibleModuleDialog, edInterlinearTheWord,
    PreferenceWarning) then
  begin
    PersistInterlinearOptions;
    ExportResult := PerformInterlinearSourceExport(
      SaveBibleModuleDialog.FileName, []);
    ShowExportResult(ExportResult, PreferenceWarning);
  end;
end;

procedure TProjectExportForm.ExportConcordance;
var
  Options: TOpcoesExportacao;
  Abbreviation: string;
  ContextMode: TConcordanceContextMode;
  ExportResult: TExportResult;
  PreferenceWarning: string;
begin
  Options := BuildConcordanceOptions;
  ContextMode := SelectedConcordanceContextMode;
  UpdateConcordanceAbbreviationDefault;

  Abbreviation := Trim(EditAbbreviation.Text);
  if Abbreviation = '' then
    Abbreviation := DefaultConcordanceAbbreviation;

  ConfigureConcordanceSaveDialog;
  if ConfirmExportDestination(SaveConcordanceDialog, ConcordanceDestinationKind,
    PreferenceWarning) then
  begin
    EditAbbreviation.Text := Abbreviation;
    ExportResult := PerformConcordanceExport(SaveConcordanceDialog.FileName,
      Options, Abbreviation, ContextMode, seConcordanceMaxCharacters.Value);
    if ExportResult.Status <> esFailed then
      PersistConcordanceOptions(Abbreviation);
    ShowExportResult(ExportResult, PreferenceWarning);
  end;
end;

function TProjectExportForm.PerformTaggedDestinationExport(
  const FileName: string; Options: TOpcoesExportacao): TExportResult;
begin
  FormPleaseWait.BeginOperation(Self, SExportTaggedDestinationTitle,
    SExportTaggedDestinationProgress, 1, FileName);
  try
    if FSelected.Count > 0 then
      FProject.ExportSelection := FSelected;
    try
      Result := FProject.ExportDestinationTextWithStrongs(FileName,
        FormPleaseWait.ProgressBar1, Options,
        FProject.Destination2Enabled and (FExportingDestination in [1, 2]) and
        (FExportingDestination <> FProject.ActiveDestination));
    finally
      FProject.ExportSelection := nil;
    end;
  finally
    FormPleaseWait.FinishOperation;
  end;
end;

function TProjectExportForm.PerformInterlinearSourceExport(
  const FileName: string; Options: TOpcoesExportacao): TExportResult;
begin
  FormPleaseWait.BeginOperation(Self, SExportInterlinearTitle,
    SExportInterlinearProgress, 1, FileName);
  try
    if FSelected.Count > 0 then
      FProject.ExportSelection := FSelected;
    try
      Result := FProject.ExportInterlinearText(FileName,
        FormPleaseWait.ProgressBar1, Options);
    finally
      FProject.ExportSelection := nil;
    end;
  finally
    FormPleaseWait.FinishOperation;
  end;
end;

function TProjectExportForm.PerformConcordanceExport(const FileName: string;
  Options: TOpcoesExportacao; const Abbreviation: string;
  ContextMode: TConcordanceContextMode;
  ContextMaxCharacters: Integer): TExportResult;
var
  UseIndexedOccurrences: Boolean;
begin
  UseIndexedOccurrences := not (oeConcordDetalhada in Options) and
    (ContextMode = ccmReferencesOnly);
  if UseIndexedOccurrences then
    UseIndexedOccurrences := FProject.PrepareConcordanceExport(True);
  FormPleaseWait.BeginOperation(Self, SExportConcordanceTitle,
    SExportConcordanceProgress, 1, FileName);
  try
    if (FSelected <> nil) and (FSelected.Count > 0) then
      FProject.ExportSelection := FSelected;
    try
      Result := FProject.ExportConcordance(FileName,
        FormPleaseWait.ProgressBar1, Options, Abbreviation,
        ContextMode, ContextMaxCharacters, UseIndexedOccurrences,
        @ConcordanceExportProgress);
    finally
      FProject.ExportSelection := nil;
    end;
  finally
    FormPleaseWait.FinishOperation;
  end;
end;

function TProjectExportForm.BuildExportResultMessage(
  const ExportResult: TExportResult; const PreferenceWarning: string;
  out DialogTitle: string; out DialogType: TMsgDlgType): string;
begin
  if (ExportResult.Status = esSuccess) and (PreferenceWarning = '') then
  begin
    DialogTitle := SExportCompletedTitle;
    DialogType := mtConfirmation;
    Exit(Format(SExportCompletedPrompt, [ExportResult.OutputFileName]));
  end;

  if ExportResult.Status = esFailed then
  begin
    DialogTitle := SExportFailedTitle;
    DialogType := mtError;
    Result := ExportResult.ErrorMessage;
  end
  else
  begin
    DialogTitle := SExportCompletedTitle;
    DialogType := mtConfirmation;
    Result := SExportCompletedMessage + LineEnding + LineEnding +
      ExportResult.OutputFileName;
    if ExportResult.Status = esWarnings then
    begin
      DialogTitle := SExportWarningsTitle;
      DialogType := mtWarning;
      Result := Format(SExportWarningsMessage, [ExportResult.WarningCount]) +
        LineEnding + LineEnding + ExportResult.OutputFileName;
      if ExportResult.ErrorReportFileName <> '' then
        Result := Result + LineEnding + LineEnding +
          Format(SExportReportLocation, [ExportResult.ErrorReportFileName]);
      if ExportResult.ErrorMessage <> '' then
        Result := Result + LineEnding + LineEnding + ExportResult.ErrorMessage;
    end;
  end;

  if PreferenceWarning <> '' then
  begin
    Result := Result + LineEnding + LineEnding + PreferenceWarning;
    if ExportResult.Status <> esFailed then
    begin
      DialogTitle := SExportWarningsTitle;
      DialogType := mtWarning;
    end;
  end;
  if ExportResult.Status <> esFailed then
    Result := Result + LineEnding + LineEnding + SExportOpenLocation;
end;

procedure TProjectExportForm.ShowExportResult(const ExportResult: TExportResult;
  const PreferenceWarning: string);
var
  MessageText, DialogTitle: string;
  DialogType: TMsgDlgType;
begin
  MessageText := BuildExportResultMessage(ExportResult, PreferenceWarning,
    DialogTitle, DialogType);
  if ExportResult.Status = esFailed then
  begin
    MessageDlg(DialogTitle, MessageText, DialogType, [mbOK], 0);
    Exit;
  end;
  if MessageDlg(DialogTitle, MessageText, DialogType, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  {$IFDEF WINDOWS}
  SysUtils.ExecuteProcess(UTF8ToSys('explorer.exe'),
    '/select,"' + ExportResult.OutputFileName + '"', []);
  {$ELSE}
  OpenDocument(ExtractFilePath(ExportResult.OutputFileName));
  {$ENDIF}
end;

procedure TProjectExportForm.SelectExportTab(PageIndex: Integer);
begin
  if Assigned(ExportPageControl) and (PageIndex >= 0) and
     (PageIndex < ExportPageControl.PageCount) then
    ExportPageControl.PageIndex := PageIndex;
end;

procedure TProjectExportForm.EnsurePropertiesViewers;
var
  Index, BoxTop, BoxHeight, OldBottom: Integer;
  Tab: TWinControl;
  Lbl: TLabel;
  Memo: TMemo;
begin
  for Index := 0 to 2 do
  begin
    if Assigned(FPropsPageControls[Index]) then
      Continue;
    if Index = 0 then
    begin
      if Assigned(FDestTabs[0]) then
        Tab := FDestTabs[0]
      else
        Tab := TaggedDestinationTab;
      Lbl := LblTaggedDestinationProperties;
      Memo := MemoDestinationFooter;
    end
    else if Index = 1 then
    begin
      Tab := InterlinearSourceTab;
      Lbl := LblInterlinearSourceProperties;
      Memo := MemoSourceFooter;
    end
    else
    begin
      Tab := FDestTabs[1];
      Lbl := FLblDest2;
      Memo := FMemoDest2;
    end;
    if not Assigned(Tab) or not Assigned(Memo) or (Memo.Parent <> Tab) then
      Continue;

    OldBottom := Memo.Top + Memo.Height;
    if Assigned(Lbl) then
    begin
      if (Index in [0, 2]) and Assigned(CbExportMorphology) and
         ((not Assigned(CbExportComments)) or (not CbExportComments.Visible)) then
        Lbl.Top := CbExportMorphology.Top + CbExportMorphology.Height +
          UIScale(Self, 14)
      else if Index = 1 then
        Lbl.Top := UIScale(Self, 12);
      BoxTop := Lbl.Top + Max(Lbl.Height, UIScale(Self, 20)) +
        UIScale(Self, 6);
    end
    else
      BoxTop := Memo.Top;
    BoxHeight := Max(UIScale(Self, 160), OldBottom - BoxTop);

    FPropsPageControls[Index] := TPageControl.Create(Self);
    FPropsPageControls[Index].Parent := Tab;
    FPropsPageControls[Index].SetBounds(Memo.Left, BoxTop,
      Memo.Width, BoxHeight);
    FPropsPageControls[Index].Anchors :=
      [akTop, akLeft, akRight, akBottom];
    FPropsPageControls[Index].TabOrder := Memo.TabOrder;
    FPropsPageControls[Index].Tag := Index;
    FPropsPageControls[Index].OnChange := @PropertiesModeTabChange;

    FPropsPreviewTabs[Index] := TTabSheet.Create(FPropsPageControls[Index]);
    FPropsPreviewTabs[Index].PageControl := FPropsPageControls[Index];
    FPropsPreviewTabs[Index].Caption := SExportPropsPreviewTab;

    FPropsRawTabs[Index] := TTabSheet.Create(FPropsPageControls[Index]);
    FPropsRawTabs[Index].PageControl := FPropsPageControls[Index];
    FPropsRawTabs[Index].Caption := SExportPropsRawTab;

    FPropsPreviews[Index] := TModulePropertiesPreview.Create(Self);
    FPropsPreviews[Index].Parent := FPropsPreviewTabs[Index];
    FPropsPreviews[Index].Align := alClient;
    FPropsPreviews[Index].Tag := Index;
    FPropsPreviews[Index].Hint := SExportPropsPreviewHint;
    FPropsPreviews[Index].ShowHint := True;
    FPropsPreviews[Index].OnDblClick := @PropertiesPreviewDblClick;

    Memo.Parent := FPropsRawTabs[Index];
    Memo.Align := alClient;
    Memo.WordWrap := True;
    Memo.ScrollBars := ssAutoVertical;

    FPropsPageControls[Index].ActivePageIndex := 0;
  end;
end;

procedure TProjectExportForm.ApplyPropertiesViewerTheme;
var
  Index: Integer;
begin
  for Index := 0 to 2 do
    if Assigned(FPropsPreviews[Index]) then
      FPropsPreviews[Index].ApplySkinColors;
  if Assigned(FMemoDest2) then
  begin
    FMemoDest2.Color := UIContentColor;
    FMemoDest2.Font.Color := UITextColor;
  end;
  if Assigned(MemoDestinationFooter) then
  begin
    MemoDestinationFooter.Color := UIContentColor;
    MemoDestinationFooter.Font.Color := UITextColor;
  end;
  if Assigned(MemoSourceFooter) then
  begin
    MemoSourceFooter.Color := UIContentColor;
    MemoSourceFooter.Font.Color := UITextColor;
  end;
end;

procedure TProjectExportForm.RefreshPropertiesPreview(Index: Integer;
  ForceRender: Boolean);
var
  RawProps: string;
begin
  if (Index < 0) or (Index > 2) or not Assigned(FPropsPreviews[Index]) or
     not Assigned(PropsMemo(Index)) then
    Exit;
  RawProps := PropsMemo(Index).Text;
  FPropsPreviews[Index].SetPropertiesText(RawProps, ForceRender);
end;

procedure TProjectExportForm.PropertiesModeTabChange(Sender: TObject);
var
  Index: Integer;
  Memo: TMemo;
begin
  if not (Sender is TPageControl) then
    Exit;
  Index := Integer(TPageControl(Sender).Tag);
  if (Index < 0) or (Index > 2) then
    Exit;
  if TPageControl(Sender).ActivePageIndex = 0 then
  begin
    RefreshPropertiesPreview(Index, True);
    if Visible and Assigned(FPropsPreviews[Index]) and
       FPropsPreviews[Index].CanFocus then
      FPropsPreviews[Index].SetFocus;
  end
  else
  begin
    Memo := PropsMemo(Index);
    if Assigned(Memo) then
    begin
      {$IFNDEF WINDOWS}
      Memo.Color := clDefault;
      Memo.Font.Color := clDefault;
      {$ENDIF}
      Memo.Color := UIContentColor;
      Memo.Font.Color := UITextColor;
      if Visible and Memo.CanFocus then
        Memo.SetFocus;
    end;
  end;
end;

procedure TProjectExportForm.PropertiesPreviewDblClick(Sender: TObject);
var
  Index: Integer;
begin
  if not (Sender is TComponent) then
    Exit;
  Index := Integer(TComponent(Sender).Tag);
  if (Index < 0) or (Index > 2) or not Assigned(FPropsPageControls[Index]) then
    Exit;
  FPropsPageControls[Index].ActivePageIndex := 1;
  PropertiesModeTabChange(FPropsPageControls[Index]);
end;

procedure TProjectExportForm.FormMouseWheel(Sender: TObject;
  Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
  var Handled: Boolean);
var
  Index, CurSize, NewSize: Integer;
  Preview: TModulePropertiesPreview;
  Memo: TMemo;
  CurPos, LocalPos: TPoint;
begin
  if (WheelDelta = 0) or not Visible or not Assigned(ExportPageControl) then
    Exit;
  Index := ExportPageControl.ActivePageIndex;
  if (Index < 0) or (Index > 1) then
    Exit;
  if (Index = 0) and Assigned(FDestPages) and (FDestPages.ActivePageIndex = 1) then
    Index := 2;
  if not Assigned(FPropsPageControls[Index]) then
    Exit;

  CurPos := Point(0, 0);
  GetCursorPos(CurPos);

  if FPropsPageControls[Index].ActivePageIndex = 0 then
  begin
    Preview := FPropsPreviews[Index];
    if not Assigned(Preview) or not Preview.Visible then
      Exit;
    LocalPos := Preview.ScreenToClient(CurPos);
    if (LocalPos.X >= 0) and (LocalPos.Y >= 0) and
       (LocalPos.X < Preview.ClientWidth) and
       (LocalPos.Y < Preview.ClientHeight) then
    begin
      Preview.HandleWheelInput(Shift, WheelDelta);
      Handled := True;
    end;
  end
  else if ssCtrl in Shift then
  begin
    Memo := PropsMemo(Index);
    if not Assigned(Memo) or not Memo.Visible then
      Exit;
    LocalPos := Memo.ScreenToClient(CurPos);
    if (LocalPos.X >= 0) and (LocalPos.Y >= 0) and
       (LocalPos.X < Memo.ClientWidth) and
       (LocalPos.Y < Memo.ClientHeight) then
    begin
      CurSize := Memo.Font.Size;
      if CurSize <= 0 then
        CurSize := 10;
      if WheelDelta > 0 then
        NewSize := Min(24, CurSize + 1)
      else
        NewSize := Max(7, CurSize - 1);
      if NewSize <> CurSize then
        Memo.Font.Size := NewSize;
      Handled := True;
    end;
  end;
end;

procedure TProjectExportForm.FormShow(Sender: TObject);
var
  ActiveIdx: Integer;
begin
  EnsurePropertiesViewers;
  if FLastAppliedSkinId <> Ord(CurrentSkin.Id) then
  begin
    ApplyDialogStyle(Self);
    FLastAppliedSkinId := Ord(CurrentSkin.Id);
  end;
  ApplyPropertiesViewerTheme;
  RefreshPropertiesPreview(0, True);
  RefreshPropertiesPreview(1, True);
  RefreshPropertiesPreview(2, True);
  if Destination2Available then
  begin
    LayoutDestinationTab(FDestTabs[0]);
    LayoutDestinationTab(FDestTabs[1]);
  end;
  if Assigned(ExportPageControl) then
  begin
    ActiveIdx := ExportPageControl.ActivePageIndex;
    if (ActiveIdx = 0) and Assigned(FDestPages) and (FDestPages.ActivePageIndex = 1) then
      ActiveIdx := 2;
    if (ActiveIdx >= 0) and (ActiveIdx <= 2) and
       Assigned(FPropsPageControls[ActiveIdx]) and
       (FPropsPageControls[ActiveIdx].ActivePageIndex = 0) and
       Assigned(FPropsPreviews[ActiveIdx]) and
       FPropsPreviews[ActiveIdx].CanFocus then
      FPropsPreviews[ActiveIdx].SetFocus;
  end;
end;

procedure TProjectExportForm.SetProject(Project: TProject);
var
  ContextMaxCharacters: Integer;
  ContextMode: TConcordanceContextMode;
  ContextModeValue: string;
  LegacyAbbreviation: string;
  Index: Integer;
begin
  FProject := Project;
  Caption := SExportTaggedDestinationTitle;
  if Assigned(BtnCancel) then
    BtnCancel.Caption := SUICancel;
  if Assigned(TaggedDestinationTab) then
    TaggedDestinationTab.Caption := SExportTaggedDestinationTab;
  if Assigned(InterlinearSourceTab) then
    InterlinearSourceTab.Caption := SExportInterlinearSourceTab;
  if Assigned(ConcordanceTab) then
    ConcordanceTab.Caption := SExportConcordanceTab;
  if Assigned(LblTaggedDestinationProperties) then
    LblTaggedDestinationProperties.Caption := SExportModuleProperties;
  if Assigned(LblInterlinearSourceProperties) then
    LblInterlinearSourceProperties.Caption := SExportModuleProperties;
  if Assigned(CbExportUnassociatedAsItalics) then
    CbExportUnassociatedAsItalics.Caption := SExportUnassociatedAddedWords;
  if Assigned(CbExportMorphology) then
    CbExportMorphology.Caption := SExportMorphologyCaption;
  if Assigned(CbExportComments) then
  begin
    CbExportComments.Caption := SExportCommentsCaption;
    CbExportComments.Visible := False;
    CbExportComments.Checked := False;
  end;
  if Assigned(CbMarkReusedStrongs) then
    CbMarkReusedStrongs.Caption := SExportMarkReusedStrongs;
  if Assigned(CbMarkUntranslatedStrongs) then
    CbMarkUntranslatedStrongs.Caption := SExportMarkUntranslatedStrongs;
  if Assigned(BtnExport) then
    BtnExport.Caption := SExportButtonCaption;
  if Assigned(EditAbbreviation) then
    EditAbbreviation.EditLabel.Caption := SConcordanceAbbreviationCaption;
  rgConcordanceType.Caption := SConcordanceTypeCaption;
  rgConcordanceType.Items.BeginUpdate;
  try
    rgConcordanceType.Items.Clear;
    rgConcordanceType.Items.Add(SConcordanceAnalyticalType);
    rgConcordanceType.Items.Add(SConcordanceSyntheticType);
  finally
    rgConcordanceType.Items.EndUpdate;
  end;
  rgConcordanceContext.Caption := SConcordanceReferenceTextCaption;
  rgConcordanceContext.Items.BeginUpdate;
  try
    rgConcordanceContext.Items.Clear;
    rgConcordanceContext.Items.Add(SConcordanceReferencesOnly);
    rgConcordanceContext.Items.Add(SConcordanceRelevantExcerpt);
    rgConcordanceContext.Items.Add(SConcordanceFullVerse);
  finally
    rgConcordanceContext.Items.EndUpdate;
  end;
  lblConcordanceMaxCharacters.Caption :=
    SConcordanceMaxExcerptCharacters;
  lblConcordanceOutput.Caption := SConcordanceOutputDescription;
  EnsureDestinationTabs;
  EnsurePropertiesViewers;
  MemoSourceFooter.Text := FProject.GetInfo('propriedades.origem');
  MemoDestinationFooter.Text := FProject.GetInfo('propriedades.destino');
  for Index := 0 to 2 do
  begin
    if Assigned(FPropsPreviewTabs[Index]) then
      FPropsPreviewTabs[Index].Caption := SExportPropsPreviewTab;
    if Assigned(FPropsRawTabs[Index]) then
      FPropsRawTabs[Index].Caption := SExportPropsRawTab;
    if Assigned(FPropsPreviews[Index]) then
      FPropsPreviews[Index].Hint := SExportPropsPreviewHint;
    if Assigned(FPropsPageControls[Index]) then
      FPropsPageControls[Index].ActivePageIndex := 0;
  end;
  ApplyPropertiesViewerTheme;
  RefreshPropertiesPreview(0, True);
  RefreshPropertiesPreview(1, True);
  LegacyAbbreviation := FProject.GetInfo('propriedades.abbrev');
  FAnalyticalAbbreviation := FProject.GetInfo(
    'opcoes.exportar.concordancia.analitica.abbrev');
  FSyntheticAbbreviation := FProject.GetInfo(
    'opcoes.exportar.concordancia.sintetica.abbrev');
  if FAnalyticalAbbreviation = '' then
    FAnalyticalAbbreviation := LegacyAbbreviation;
  if FSyntheticAbbreviation = '' then
    FSyntheticAbbreviation := LegacyAbbreviation;
  if FProject.GetInfo('opcoes.exportar.concordancia.detalhada') = '0' then
    rgConcordanceType.ItemIndex := 1
  else
    rgConcordanceType.ItemIndex := 0;
  FLastConcordanceType := rgConcordanceType.ItemIndex;
  if FLastConcordanceType = 1 then
    EditAbbreviation.Text := FSyntheticAbbreviation
  else
    EditAbbreviation.Text := FAnalyticalAbbreviation;
  UpdateConcordanceAbbreviationDefault;
  UpdateConcordanceDescription;
  ContextModeValue := Trim(FProject.GetInfo(SConcordanceContextModeKey));
  if SameText(ContextModeValue,
      SConcordanceContextRelevantExcerptValue) then
    ContextMode := ccmRelevantExcerpt
  else if SameText(ContextModeValue,
      SConcordanceContextFullVerseValue) then
    ContextMode := ccmFullVerse
  else if SameText(ContextModeValue,
      SConcordanceContextReferencesOnlyValue) then
    ContextMode := ccmReferencesOnly
  else if FProject.GetInfo('opcoes.exportar.concordancia.contexto') = '1' then
    ContextMode := ccmFullVerse
  else
    ContextMode := ccmReferencesOnly;
  SetSelectedConcordanceContextMode(ContextMode);
  ContextMaxCharacters := StrToIntDef(
    FProject.GetInfo(SConcordanceContextMaxCharactersKey),
    CONCORDANCE_CONTEXT_DEFAULT_CHARACTERS);
  if ContextMaxCharacters < CONCORDANCE_CONTEXT_MIN_CHARACTERS then
    ContextMaxCharacters := CONCORDANCE_CONTEXT_MIN_CHARACTERS
  else if ContextMaxCharacters > CONCORDANCE_CONTEXT_MAX_CHARACTERS then
    ContextMaxCharacters := CONCORDANCE_CONTEXT_MAX_CHARACTERS;
  seConcordanceMaxCharacters.Value := ContextMaxCharacters;
  CbExportComments.Checked := False;
  CbExportComments.Visible := False;
  CbExportMorphology.Checked := FProject.GetInfo('opcoes.exportar.morfologia') = '1';
  CbExportUnassociatedAsItalics.Checked := FProject.GetInfo('opcoes.exportar.na.como.italicos') = '1';
  CbMarkReusedStrongs.Checked := FProject.GetInfo('opcoes.exportar.strongs.reutilizados') = '1';
  CbMarkUntranslatedStrongs.Checked := FProject.GetInfo('opcoes.exportar.strongs.nao.traduzidos') = '1';
  if Destination2Available then
  begin
    LoadDestinationSettings(1);
    LoadDestinationSettings(2);
    for Index := 0 to 4 do
      if Assigned(FDestChecks[0, Index]) and Assigned(FDestChecks[1, Index]) then
        FDestChecks[1, Index].Caption := FDestChecks[0, Index].Caption;
    if Assigned(FLblDest2) and Assigned(LblTaggedDestinationProperties) then
      FLblDest2.Caption := LblTaggedDestinationProperties.Caption;
  end;
  if Assigned(FDestPages) then
  begin
    FDestChoice.Visible := Destination2Available;
    FDestTabs[1].TabVisible := Destination2Available;
    FDestPages.ShowTabs := Destination2Available;
    FDestChoice.Caption := SExportDestinationChoice;
    FDestChoice.Items[0] := SExportDestination1;
    FDestChoice.Items[1] := SExportDestination2;
    FDestChoice.Items[2] := SExportBothDestinations;
    FDestTabs[0].Caption := SExportDestination1;
    FDestTabs[1].Caption := SExportDestination2;
    FDestChoice.ItemIndex := StrToIntDef(FProject.GetInfo(SDestinationChoiceKey), 3) - 1;
    if (FDestChoice.ItemIndex < 0) or (FDestChoice.ItemIndex > 2) then
      FDestChoice.ItemIndex := 2;
    if not Destination2Available then
      FDestPages.ActivePageIndex := 0
    else if FDestChoice.ItemIndex = 1 then
      FDestPages.ActivePageIndex := 1
    else if (FDestChoice.ItemIndex = 2) and (FProject.ActiveDestination = 2) then
      FDestPages.ActivePageIndex := 1
    else
      FDestPages.ActivePageIndex := 0;
    RefreshPropertiesPreview(0, True);
    RefreshPropertiesPreview(2, True);
  end;
  FSelected.Clear;
  UpdateBooksSummary;
end;

function TProjectExportForm.Destination2Available: Boolean;
begin
  Result := Assigned(FProject) and FProject.Destination2Enabled and
    Assigned(FDestPages) and Assigned(FMemoDest2);
end;

function TProjectExportForm.DestinationMemo(Destination: Integer): TMemo;
begin
  if Destination = 2 then
    Result := FMemoDest2
  else
    Result := MemoDestinationFooter;
end;

function TProjectExportForm.PropsMemo(Index: Integer): TMemo;
begin
  case Index of
    0: Result := MemoDestinationFooter;
    1: Result := MemoSourceFooter;
    2: Result := FMemoDest2;
  else
    Result := nil;
  end;
end;

{ Fills the tab of destination N with its saved options and module
  properties. The destination being worked on keeps them in the Destination
  places; the other one in the Reference 1 places. }
procedure TProjectExportForm.LoadDestinationSettings(Destination: Integer);
var
  D: Integer;
  Memo: TMemo;

  function ReadExportOption(const ActiveKey: string): Boolean;
  var
    Raw: string;
  begin
    Raw := Trim(FProject.GetInfo(FProject.DestinationInfoKey(Destination, ActiveKey)));
    if (Raw = '') and (Destination = 2) then
      Raw := Trim(FProject.GetInfo(FProject.DestinationInfoKey(1, ActiveKey)));
    Result := Raw = '1';
  end;
begin
  D := Destination - 1;
  if not Assigned(FDestChecks[D, 0]) then
    Exit;
  Memo := DestinationMemo(Destination);
  if FProject.TextTypeForDestination(Destination) = tbDestino then
    Memo.Text := FProject.GetInfo('propriedades.destino')
  else
    Memo.Text := FProject.GetInfo('propriedades.referencia1');
  FDestChecks[D, 0].Checked := ReadExportOption('opcoes.exportar.na.como.italicos');
  FDestChecks[D, 1].Checked := ReadExportOption('opcoes.exportar.morfologia');
  FDestChecks[D, 2].Checked := False;
  FDestChecks[D, 2].Visible := False;
  FDestChecks[D, 3].Checked := ReadExportOption('opcoes.exportar.strongs.reutilizados');
  FDestChecks[D, 4].Checked := ReadExportOption('opcoes.exportar.strongs.nao.traduzidos');
end;

procedure TProjectExportForm.DestChoiceChange(Sender: TObject);
begin
  if not Assigned(FDestChoice) or not Assigned(FDestPages) then
    Exit;
  if FDestChoice.ItemIndex = 0 then
    FDestPages.ActivePageIndex := 0
  else if FDestChoice.ItemIndex = 1 then
    FDestPages.ActivePageIndex := 1;
  DestPagesChange(FDestPages);
end;

procedure TProjectExportForm.DestPagesChange(Sender: TObject);
var
  PageIdx, PropsIdx: Integer;
begin
  if not Assigned(FDestPages) then
    Exit;
  PageIdx := FDestPages.ActivePageIndex;
  if (PageIdx < 0) or (PageIdx > 1) then
    Exit;
  if Assigned(FDestTabs[PageIdx]) then
    LayoutDestinationTab(FDestTabs[PageIdx]);
  if PageIdx = 0 then
    PropsIdx := 0
  else
    PropsIdx := 2;
  RefreshPropertiesPreview(PropsIdx, True);
end;

{ Builds the Destination 1 / Destination 2 tabs inside the tagged
  destination page: the existing options move to the first tab and the
  second tab gets the same set. Only done on the real dialog, where the
  options sit on the tagged destination page. }
procedure TProjectExportForm.EnsureDestinationTabs;
var
  D, Index: Integer;
  Source, Copy: TCheckBox;
begin
  if Assigned(FDestPages) then
    Exit;
  if not Assigned(TaggedDestinationTab) or not Assigned(MemoDestinationFooter) or
     not Assigned(CbExportMorphology) or
     (CbExportMorphology.Parent <> TaggedDestinationTab) or
     (MemoDestinationFooter.Parent <> TaggedDestinationTab) then
    Exit;

  FDestChoice := TRadioGroup.Create(Self);
  FDestChoice.Parent := TaggedDestinationTab;
  FDestChoice.Align := alTop;
  FDestChoice.BorderSpacing.Around := UIScale(Self, 8);
  FDestChoice.Height := UIScale(Self, 52);
  FDestChoice.Columns := 3;
  FDestChoice.Caption := SExportDestinationChoice;
  FDestChoice.Items.Add(SExportDestination1);
  FDestChoice.Items.Add(SExportDestination2);
  FDestChoice.Items.Add(SExportBothDestinations);
  FDestChoice.ItemIndex := 2;
  FDestChoice.Visible := False;
  FDestChoice.OnSelectionChanged := @DestChoiceChange;

  FDestPages := TPageControl.Create(Self);
  FDestPages.Parent := TaggedDestinationTab;
  FDestPages.Align := alClient;
  FDestPages.BorderSpacing.Around := UIScale(Self, 4);
  FDestPages.ShowTabs := False;
  FDestPages.OnChange := @DestPagesChange;

  for D := 0 to 1 do
  begin
    FDestTabs[D] := TTabSheet.Create(FDestPages);
    FDestTabs[D].PageControl := FDestPages;
    FDestTabs[D].Tag := D;
    FDestTabs[D].OnResize := @LayoutDestinationTab;
  end;
  FDestTabs[0].Caption := SExportDestination1;
  FDestTabs[1].Caption := SExportDestination2;
  FDestTabs[1].TabVisible := False;

  FDestChecks[0, 0] := CbExportUnassociatedAsItalics;
  FDestChecks[0, 1] := CbExportMorphology;
  FDestChecks[0, 2] := CbExportComments;
  FDestChecks[0, 3] := CbMarkReusedStrongs;
  FDestChecks[0, 4] := CbMarkUntranslatedStrongs;
  for Index := 0 to 4 do
    if Assigned(FDestChecks[0, Index]) then
    begin
      FDestChecks[0, Index].Parent := FDestTabs[0];
      FDestChecks[0, Index].Anchors := [akLeft, akTop];
    end;
  LblTaggedDestinationProperties.Parent := FDestTabs[0];
  LblTaggedDestinationProperties.Anchors := [akLeft, akTop];
  MemoDestinationFooter.Parent := FDestTabs[0];

  for Index := 0 to 4 do
  begin
    Source := FDestChecks[0, Index];
    Copy := TCheckBox.Create(Self);
    Copy.Parent := FDestTabs[1];
    Copy.Anchors := [akLeft, akTop];
    if Assigned(Source) then
    begin
      Copy.Caption := Source.Caption;
      Copy.Visible := Source.Visible;
      Copy.SetBounds(Source.Left, Source.Top, Source.Width, Source.Height);
    end;
    FDestChecks[1, Index] := Copy;
  end;
  FDestChecks[1, 2].Visible := False;
  FLblDest2 := TLabel.Create(Self);
  FLblDest2.Parent := FDestTabs[1];
  FLblDest2.Caption := LblTaggedDestinationProperties.Caption;
  FLblDest2.SetBounds(LblTaggedDestinationProperties.Left,
    LblTaggedDestinationProperties.Top, LblTaggedDestinationProperties.Width,
    LblTaggedDestinationProperties.Height);
  FMemoDest2 := TMemo.Create(Self);
  FMemoDest2.Parent := FDestTabs[1];
  FMemoDest2.SetBounds(MemoDestinationFooter.Left, MemoDestinationFooter.Top,
    MemoDestinationFooter.Width, MemoDestinationFooter.Height);
  FMemoDest2.ScrollBars := ssAutoBoth;
  FMemoDest2.OnChange := MemoDestinationFooter.OnChange;
end;

{ Places one destination tab's controls: the two columns of options, then the
  module properties filling the rest. }
procedure TProjectExportForm.LayoutDestinationTab(Sender: TObject);
var
  Tab: TTabSheet;
  D, Margin, Gap, RowHeight, HalfX, Y, Index: Integer;
  Lbl: TLabel;
  Props: TPageControl;
begin
  if not (Sender is TTabSheet) then
    Exit;
  Tab := TTabSheet(Sender);
  D := Tab.Tag;
  if (D < 0) or (D > 1) or not Assigned(FDestChecks[D, 0]) then
    Exit;
  { nothing to place before the tab has a real size; children larger than
    the tab would make GTK grow the window, and the window would keep
    resizing }
  if (Tab.ClientWidth < UIScale(Self, 300)) or
     (Tab.ClientHeight < UIScale(Self, 200)) then
    Exit;
  Margin := UIScale(Self, 12);
  Gap := UIScale(Self, 6);
  RowHeight := UIScale(Self, 24);
  HalfX := Tab.ClientWidth div 2;
  Y := Margin;
  FDestChecks[D, 0].SetBounds(Margin, Y, HalfX - Margin - Gap, RowHeight);
  FDestChecks[D, 3].SetBounds(HalfX, Y, Tab.ClientWidth - HalfX - Margin, RowHeight);
  Inc(Y, RowHeight + Gap);
  FDestChecks[D, 1].SetBounds(Margin, Y, HalfX - Margin - Gap, RowHeight);
  FDestChecks[D, 4].SetBounds(HalfX, Y, Tab.ClientWidth - HalfX - Margin, RowHeight);
  Inc(Y, RowHeight + Gap);
  if FDestChecks[D, 2].Visible then
  begin
    FDestChecks[D, 2].SetBounds(Margin, Y, Tab.ClientWidth - 2 * Margin, RowHeight);
    Inc(Y, RowHeight + Gap);
  end;
  Inc(Y, Gap);
  if D = 0 then
    Lbl := LblTaggedDestinationProperties
  else
    Lbl := FLblDest2;
  if Assigned(Lbl) then
  begin
    Lbl.AutoSize := False;
    Lbl.SetBounds(Margin, Y, Tab.ClientWidth - 2 * Margin, UIScale(Self, 20));
    Inc(Y, UIScale(Self, 20) + Gap);
  end;
  if D = 0 then
    Index := 0
  else
    Index := 2;
  Props := FPropsPageControls[Index];
  if Assigned(Props) then
  begin
    Props.Anchors := [akLeft, akTop];
    Props.SetBounds(Margin, Y, Tab.ClientWidth - 2 * Margin,
      Max(UIScale(Self, 40), Tab.ClientHeight - Y - Margin));
  end;
end;

procedure TProjectExportForm.AfterConstruction;
begin
  inherited AfterConstruction;
  FLastAppliedSkinId := -1;
  FSelected := TStringList.Create;
  FSelected.Sorted := True;
  FSelected.Duplicates := dupIgnore;
  OnShow := @FormShow;
  OnMouseWheel := @FormMouseWheel;
  FExportingDestination := 1;
  EnsureDestinationTabs;
  EnsurePropertiesViewers;
  ApplyDialogStyle(Self);
  ApplyPropertiesViewerTheme;
end;


initialization
{$IFNDEF FPCUNIT}
  {$R FormProjectExport.lfm}
{$ENDIF}

end.
