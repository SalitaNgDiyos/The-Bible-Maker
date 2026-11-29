{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }

unit form_import_links;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls,
  ui_style, BibleScope, bible_versification, verse_lookup,
  project_link_importer;

function RunImportLinksDialog(AOwner: TComponent;
  const CurrentProjectFile: string;
  TargetScope: TEscopoTexto; TargetVersification: TBibleVersification;
  TargetDest2Enabled: Boolean; TargetActiveDest: Integer;
  CurrentBookID, CurrentChapter: Integer;
  out Options: TLinkImportOptions): Boolean;

implementation

resourcestring
  SImportLinksTitle = 'Copy Links From Another Project';
  SImportLinksIntro =
    'Copy word links and remap them to match the current project''s word ' +
    'tags without changing its Source text or other destination.';
  SImportLinksSourceLbl = '&Source project (.tbm or .bib):';
  SImportLinksBrowseBtn = '&Browse...';
  SImportLinksOpenFilter =
    'The Bible Maker / iBiblia project (*.tbm;*.bib)|*.tbm;*.bib|All files (*)|*';
  SImportLinksSelfError =
    'Please choose a different project file (not the currently open project).';
  SImportLinksNoSource = 'Select a source .tbm or .bib project first.';
  SImportLinksFromSlotLbl = 'Copy &from:';
  SImportLinksIntoSlotLbl = 'Copy &into:';
  SImportLinksRangeAll = '&Whole project';
  SImportLinksRangeCustom = '&Verse range:';
  SImportLinksRangeStartLbl = 'From:';
  SImportLinksRangeEndLbl = 'To:';
  SImportLinksRangeInvalidFmt = 'Could not understand the %s verse ("%s"). Try e.g. Genesis 1:21.';
  SImportLinksRangeOrderErr = 'The starting verse comes after the ending verse.';
  SImportLinksOnlyCheck = 'Copy &links only (keep existing text in target and remap links)';
  SImportLinksStatusCheck = 'Copy verse &status (Exact matches keep source status; changed verses marked Needs review)';
  SImportLinksOverwriteCheck = '&Overwrite verses that already have links in the target slot';
  SImportLinksDest1 = 'Destination 1';
  SImportLinksDest2 = 'Destination 2';
  SImportLinksDestFmt = '%s (%s — %d linked)';
  SImportLinksDestEmptyFmt = '%s (%d linked)';

type
  TImportLinksDialog = class(TForm)
  private
    FCurrentExpanded: string;
    FTargetScope: TEscopoTexto;
    FTargetVersif: TBibleVersification;
    FTargetDest2: Boolean;
    FCurrentBook: Integer;
    FCurrentChap: Integer;
    FSourceInfo: TLinkImportSourceInfo;
    FSourceValid: Boolean;
    FSourceEdit: TEdit;
    FBrowseBtn: TButton;
    FSourceStatusLbl: TLabel;
    FFromCombo: TComboBox;
    FIntoCombo: TComboBox;
    FRbAll: TRadioButton;
    FRbRange: TRadioButton;
    FStartEdit: TEdit;
    FEndEdit: TEdit;
    FLinksOnlyChk: TCheckBox;
    FCopyStatusChk: TCheckBox;
    FOverwriteChk: TCheckBox;
    FBtnOK: TButton;
    FBtnCancel: TButton;
    procedure InspectCurrentSource;
    procedure UpdateRangeControls;
    procedure BrowseClick(Sender: TObject);
    procedure RangeRadioChange(Sender: TObject);
    procedure OKClick(Sender: TObject);
    function ResolveRefInput(const InputText, FieldLabel: string;
      out RefId: string): Boolean;
  public
    Options: TLinkImportOptions;
    constructor CreateDialog(AOwner: TComponent;
      const CurrentProjectFile: string;
      TargetScope: TEscopoTexto; TargetVersification: TBibleVersification;
      TargetDest2Enabled: Boolean; TargetActiveDest: Integer;
      CurrentBookID, CurrentChapter: Integer);
  end;

function SamePath(const A, B: string): Boolean;
begin
  if (A = '') or (B = '') then
    Exit(False);
  {$IFDEF WINDOWS}
  Result := SameText(A, B);
  {$ELSE}
  Result := A = B;
  {$ENDIF}
end;

function FormatSlotLabel(const Base, Title: string; Count: Integer): string;
begin
  if Trim(Title) <> '' then
    Result := Format(SImportLinksDestFmt, [Base, Title, Count])
  else
    Result := Format(SImportLinksDestEmptyFmt, [Base, Count]);
end;

constructor TImportLinksDialog.CreateDialog(AOwner: TComponent;
  const CurrentProjectFile: string;
  TargetScope: TEscopoTexto; TargetVersification: TBibleVersification;
  TargetDest2Enabled: Boolean; TargetActiveDest: Integer;
  CurrentBookID, CurrentChapter: Integer);
var
  IntroLbl, SourceLbl, FromLbl, IntoLbl, StartLbl, EndLbl: TLabel;
  Y: Integer;
begin
  inherited CreateNew(AOwner);
  BorderStyle := bsSizeable;
  Position := poOwnerFormCenter;
  Caption := SImportLinksTitle;
  Width := 620;
  Height := 450;
  Constraints.MinWidth := 520;
  Constraints.MinHeight := 410;

  if Trim(CurrentProjectFile) <> '' then
    FCurrentExpanded := ExpandFileName(CurrentProjectFile)
  else
    FCurrentExpanded := '';
  FTargetScope := TargetScope;
  FTargetVersif := TargetVersification;
  FTargetDest2 := TargetDest2Enabled;
  FCurrentBook := CurrentBookID;
  FCurrentChap := CurrentChapter;
  FSourceValid := False;
  Options := Default(TLinkImportOptions);

  IntroLbl := TLabel.Create(Self);
  IntroLbl.Parent := Self;
  IntroLbl.AutoSize := False;
  IntroLbl.WordWrap := True;
  IntroLbl.ShowAccelChar := False;
  IntroLbl.Caption := SImportLinksIntro;
  IntroLbl.SetBounds(16, 14, ClientWidth - 32, 36);
  IntroLbl.Anchors := [akLeft, akTop, akRight];

  Y := 60;
  SourceLbl := TLabel.Create(Self);
  SourceLbl.Parent := Self;
  SourceLbl.Caption := SImportLinksSourceLbl;
  SourceLbl.SetBounds(16, Y, ClientWidth - 32, 18);

  Y := Y + 22;
  FSourceEdit := TEdit.Create(Self);
  FSourceEdit.Parent := Self;
  FSourceEdit.ReadOnly := True;
  FSourceEdit.SetBounds(16, Y, ClientWidth - 140, 26);
  FSourceEdit.Anchors := [akLeft, akTop, akRight];
  SourceLbl.FocusControl := FSourceEdit;

  FBrowseBtn := TButton.Create(Self);
  FBrowseBtn.Parent := Self;
  FBrowseBtn.Caption := SImportLinksBrowseBtn;
  FBrowseBtn.SetBounds(ClientWidth - 116, Y - 1, 100, 28);
  FBrowseBtn.Anchors := [akTop, akRight];
  FBrowseBtn.OnClick := @BrowseClick;

  Y := Y + 30;
  FSourceStatusLbl := TLabel.Create(Self);
  FSourceStatusLbl.Parent := Self;
  FSourceStatusLbl.Caption := SImportLinksNoSource;
  FSourceStatusLbl.SetBounds(16, Y, ClientWidth - 32, 18);
  FSourceStatusLbl.Anchors := [akLeft, akTop, akRight];

  Y := Y + 28;
  FromLbl := TLabel.Create(Self);
  FromLbl.Parent := Self;
  FromLbl.Caption := SImportLinksFromSlotLbl;
  FromLbl.SetBounds(16, Y + 4, 96, 18);

  FFromCombo := TComboBox.Create(Self);
  FFromCombo.Parent := Self;
  FFromCombo.Style := csDropDownList;
  FFromCombo.SetBounds(118, Y, ClientWidth - 134, 25);
  FFromCombo.Anchors := [akLeft, akTop, akRight];
  FFromCombo.Items.Add(SImportLinksDest1);
  FFromCombo.ItemIndex := 0;
  FFromCombo.Enabled := False;
  FromLbl.FocusControl := FFromCombo;

  Y := Y + 34;
  IntoLbl := TLabel.Create(Self);
  IntoLbl.Parent := Self;
  IntoLbl.Caption := SImportLinksIntoSlotLbl;
  IntoLbl.SetBounds(16, Y + 4, 96, 18);

  FIntoCombo := TComboBox.Create(Self);
  FIntoCombo.Parent := Self;
  FIntoCombo.Style := csDropDownList;
  FIntoCombo.SetBounds(118, Y, ClientWidth - 134, 25);
  FIntoCombo.Anchors := [akLeft, akTop, akRight];
  FIntoCombo.Items.Add(SImportLinksDest1);
  if TargetDest2Enabled then
  begin
    FIntoCombo.Items.Add(SImportLinksDest2);
    if TargetActiveDest = 2 then
      FIntoCombo.ItemIndex := 1
    else
      FIntoCombo.ItemIndex := 0;
  end
  else
    FIntoCombo.ItemIndex := 0;
  IntoLbl.FocusControl := FIntoCombo;

  Y := Y + 38;
  FRbAll := TRadioButton.Create(Self);
  FRbAll.Parent := Self;
  FRbAll.Caption := SImportLinksRangeAll;
  FRbAll.Checked := True;
  FRbAll.SetBounds(16, Y, 150, 22);
  FRbAll.OnChange := @RangeRadioChange;

  FRbRange := TRadioButton.Create(Self);
  FRbRange.Parent := Self;
  FRbRange.Caption := SImportLinksRangeCustom;
  FRbRange.SetBounds(176, Y, 150, 22);
  FRbRange.OnChange := @RangeRadioChange;

  Y := Y + 28;
  StartLbl := TLabel.Create(Self);
  StartLbl.Parent := Self;
  StartLbl.Caption := SImportLinksRangeStartLbl;
  StartLbl.SetBounds(32, Y + 4, 48, 18);

  FStartEdit := TEdit.Create(Self);
  FStartEdit.Parent := Self;
  FStartEdit.SetBounds(84, Y, 180, 25);
  FStartEdit.TextHint := 'Genesis 1:21';

  EndLbl := TLabel.Create(Self);
  EndLbl.Parent := Self;
  EndLbl.Caption := SImportLinksRangeEndLbl;
  EndLbl.SetBounds(282, Y + 4, 32, 18);

  FEndEdit := TEdit.Create(Self);
  FEndEdit.Parent := Self;
  FEndEdit.SetBounds(318, Y, 180, 25);
  FEndEdit.TextHint := 'Genesis 8:12';

  Y := Y + 36;
  FLinksOnlyChk := TCheckBox.Create(Self);
  FLinksOnlyChk.Parent := Self;
  FLinksOnlyChk.Caption := SImportLinksOnlyCheck;
  FLinksOnlyChk.Checked := True;
  FLinksOnlyChk.SetBounds(16, Y, ClientWidth - 32, 22);
  FLinksOnlyChk.Anchors := [akLeft, akTop, akRight];

  Y := Y + 26;
  FCopyStatusChk := TCheckBox.Create(Self);
  FCopyStatusChk.Parent := Self;
  FCopyStatusChk.Caption := SImportLinksStatusCheck;
  FCopyStatusChk.Checked := True;
  FCopyStatusChk.SetBounds(16, Y, ClientWidth - 32, 22);
  FCopyStatusChk.Anchors := [akLeft, akTop, akRight];

  Y := Y + 26;
  FOverwriteChk := TCheckBox.Create(Self);
  FOverwriteChk.Parent := Self;
  FOverwriteChk.Caption := SImportLinksOverwriteCheck;
  FOverwriteChk.Checked := False;
  FOverwriteChk.SetBounds(16, Y, ClientWidth - 32, 22);
  FOverwriteChk.Anchors := [akLeft, akTop, akRight];

  FBtnOK := TButton.Create(Self);
  FBtnOK.Parent := Self;
  FBtnOK.SetBounds(ClientWidth - 16 - 196, ClientHeight - 44, 92, 30);
  FBtnOK.Anchors := [akRight, akBottom];
  FBtnOK.Caption := 'OK';
  FBtnOK.Default := True;
  FBtnOK.Enabled := False;
  FBtnOK.OnClick := @OKClick;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := Self;
  FBtnCancel.SetBounds(ClientWidth - 16 - 92, ClientHeight - 44, 92, 30);
  FBtnCancel.Anchors := [akRight, akBottom];
  FBtnCancel.Caption := SUICancel;
  FBtnCancel.Cancel := True;
  FBtnCancel.ModalResult := mrCancel;

  ApplyDialogStyle(Self);
  UpdateRangeControls;
end;

procedure TImportLinksDialog.UpdateRangeControls;
var
  En: Boolean;
begin
  En := FRbRange.Checked;
  FStartEdit.Enabled := En;
  FEndEdit.Enabled := En;
end;

procedure TImportLinksDialog.RangeRadioChange(Sender: TObject);
begin
  UpdateRangeControls;
end;

procedure TImportLinksDialog.InspectCurrentSource;
var
  ErrMsg: string;
begin
  FSourceValid := False;
  FFromCombo.Items.Clear;
  FFromCombo.Enabled := False;
  FBtnOK.Enabled := False;

  if Trim(FSourceEdit.Text) = '' then
  begin
    FSourceStatusLbl.Caption := SImportLinksNoSource;
    Exit;
  end;

  if not InspectLinkImportSource(FSourceEdit.Text, FSourceInfo, ErrMsg) then
  begin
    FSourceStatusLbl.Caption := ErrMsg;
    Exit;
  end;

  FFromCombo.Items.Add(FormatSlotLabel(
    SImportLinksDest1, FSourceInfo.Dest1Title, FSourceInfo.Dest1LinkedCount));
  if FSourceInfo.HasDestination2 then
    FFromCombo.Items.Add(FormatSlotLabel(
      SImportLinksDest2, FSourceInfo.Dest2Title, FSourceInfo.Dest2LinkedCount));
  FFromCombo.ItemIndex := 0;
  FFromCombo.Enabled := True;
  FSourceValid := True;
  FBtnOK.Enabled := True;

  if FSourceInfo.HasDestination2 then
    FSourceStatusLbl.Caption := Format('Ready (%d linked in Dest 1, %d in Dest 2)',
      [FSourceInfo.Dest1LinkedCount, FSourceInfo.Dest2LinkedCount])
  else
    FSourceStatusLbl.Caption := Format('Ready (%d linked verse(s) in Destination 1)',
      [FSourceInfo.Dest1LinkedCount]);
end;

procedure TImportLinksDialog.BrowseClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  Expanded: string;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := SImportLinksTitle;
    Dlg.Filter := SImportLinksOpenFilter;
    Dlg.Options := [ofFileMustExist, ofEnableSizing];
    if not Dlg.Execute then
      Exit;
    Expanded := ExpandFileName(Dlg.FileName);
    if SamePath(Expanded, FCurrentExpanded) then
    begin
      MessageDlg(SImportLinksTitle, SImportLinksSelfError,
        mtInformation, [mbOK], 0);
      Exit;
    end;
    FSourceEdit.Text := Expanded;
    InspectCurrentSource;
  finally
    Dlg.Free;
  end;
end;

function TImportLinksDialog.ResolveRefInput(const InputText, FieldLabel: string;
  out RefId: string): Boolean;
var
  B, C, V: Integer;
  Suf: string;
  Trimmed: string;
begin
  Result := False;
  RefId := '';
  Trimmed := Trim(InputText);
  if Trimmed = '' then
  begin
    Result := True;
    Exit;
  end;
  if TryParseRefId(Trimmed, B, C, V, Suf) then
  begin
    RefId := Trimmed;
    Exit(True);
  end;
  if ParseVerseLookup(Trimmed, FTargetScope, FCurrentBook, FCurrentChap,
       B, C, V, FTargetVersif) = vlsOk then
  begin
    RefId := Format('%d,%d,%d', [B, C, V]);
    Exit(True);
  end;
  MessageDlg(SImportLinksTitle,
    Format(SImportLinksRangeInvalidFmt, [FieldLabel, Trimmed]),
    mtWarning, [mbOK], 0);
end;

procedure TImportLinksDialog.OKClick(Sender: TObject);
var
  StartID, EndID: string;
begin
  if not FSourceValid then
    Exit;

  StartID := '';
  EndID := '';
  if FRbRange.Checked then
  begin
    if not ResolveRefInput(FStartEdit.Text, 'starting', StartID) then
      Exit;
    if not ResolveRefInput(FEndEdit.Text, 'ending', EndID) then
      Exit;
    if (StartID <> '') and (EndID <> '') and
       (CompareRefIds(StartID, EndID) > 0) then
    begin
      MessageDlg(SImportLinksTitle, SImportLinksRangeOrderErr,
        mtWarning, [mbOK], 0);
      Exit;
    end;
  end;

  Options.SourceProjectFile := ExpandFileName(FSourceEdit.Text);
  Options.SourceSlot := FFromCombo.ItemIndex + 1;
  Options.TargetSlot := FIntoCombo.ItemIndex + 1;
  Options.CopyDestinationText := not FLinksOnlyChk.Checked;
  Options.CopyStatus := FCopyStatusChk.Checked;
  Options.OverwriteExistingLinks := FOverwriteChk.Checked;
  Options.StartRef := StartID;
  Options.EndRef := EndID;
  ModalResult := mrOK;
end;

function RunImportLinksDialog(AOwner: TComponent;
  const CurrentProjectFile: string;
  TargetScope: TEscopoTexto; TargetVersification: TBibleVersification;
  TargetDest2Enabled: Boolean; TargetActiveDest: Integer;
  CurrentBookID, CurrentChapter: Integer;
  out Options: TLinkImportOptions): Boolean;
var
  Dlg: TImportLinksDialog;
begin
  Result := False;
  Options := Default(TLinkImportOptions);
  Dlg := TImportLinksDialog.CreateDialog(AOwner, CurrentProjectFile,
    TargetScope, TargetVersification, TargetDest2Enabled, TargetActiveDest,
    CurrentBookID, CurrentChapter);
  try
    if Dlg.ShowModal = mrOK then
    begin
      Options := Dlg.Options;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
