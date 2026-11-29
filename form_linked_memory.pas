{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }

unit form_linked_memory;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, LCLType,
  ui_style, SuggestionManager;

function RunLinkedMemoryDialog(AOwner: TComponent;
  const CurrentProjectFile: string; Paths: TStrings): Boolean;

implementation

resourcestring
  SLinkedMemoryTitle = 'Linked Association Memory';
  SLinkedMemoryIntro =
    'Attach other .tbm or .bib projects as live, read-only sources for ' +
    'translation memory and statistical suggestions. External files are never ' +
    'modified, and changes saved in those projects appear automatically.';
  SLinkedMemoryEmptyHint =
    'No linked projects yet. Click "Add project..." to link another .tbm or .bib file.';
  SLinkedMemoryAddBtn = '&Add project...';
  SLinkedMemoryRemoveBtn = '&Remove';
  SLinkedMemoryUpBtn = 'Move &Up';
  SLinkedMemoryDownBtn = 'Move &Down';
  SLinkedMemoryOpenFilter =
    'The Bible Maker / iBiblia project (*.tbm;*.bib)|*.tbm;*.bib|All files (*)|*';
  SLinkedMemorySelfSkip =
    'You cannot link the currently open project to itself.';
  SLinkedMemoryAlreadyAdded =
    'This project is already in the linked list:' + LineEnding + '%s';
  SLinkedMemoryInvalidFile =
    'Could not link "%s":' + LineEnding + '%s';
  SLinkedMemoryEntryOkFmt = '%s — %d pair(s)   (%s)';
  SLinkedMemoryEntryErrFmt = '%s — %s   (%s)';
  SLinkedMemoryCloseBtn = 'Close';

type
  TLinkedMemoryDialog = class(TForm)
  private
    FCurrentExpanded: string;
    FPaths: TStringList;
    FListBox: TListBox;
    FBtnAdd: TButton;
    FBtnRemove: TButton;
    FBtnUp: TButton;
    FBtnDown: TButton;
    FBtnOK: TButton;
    FBtnCancel: TButton;
    procedure RefreshList;
    procedure UpdateButtons;
    procedure AddClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure UpClick(Sender: TObject);
    procedure DownClick(Sender: TObject);
    procedure ListClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor CreateDialog(AOwner: TComponent;
      const CurrentProjectFile: string; InitialPaths: TStrings);
    destructor Destroy; override;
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

constructor TLinkedMemoryDialog.CreateDialog(AOwner: TComponent;
  const CurrentProjectFile: string; InitialPaths: TStrings);
var
  IntroLabel: TLabel;
  BtnLeft, BtnW, ListW, ListH: Integer;
  I: Integer;
  S: string;
begin
  inherited CreateNew(AOwner);
  BorderStyle := bsSizeable;
  Position := poOwnerFormCenter;
  Caption := SLinkedMemoryTitle;
  Width := 680;
  Height := 400;
  Constraints.MinWidth := 540;
  Constraints.MinHeight := 320;

  FPaths := TStringList.Create;
  if Trim(CurrentProjectFile) <> '' then
    FCurrentExpanded := ExpandFileName(CurrentProjectFile)
  else
    FCurrentExpanded := '';

  if Assigned(InitialPaths) then
    for I := 0 to InitialPaths.Count - 1 do
    begin
      S := Trim(InitialPaths[I]);
      if S <> '' then
        FPaths.Add(S);
    end;

  IntroLabel := TLabel.Create(Self);
  IntroLabel.Parent := Self;
  IntroLabel.AutoSize := False;
  IntroLabel.WordWrap := True;
  IntroLabel.ShowAccelChar := False;
  IntroLabel.Caption := SLinkedMemoryIntro;
  IntroLabel.SetBounds(16, 14, ClientWidth - 32, 44);
  IntroLabel.Anchors := [akLeft, akTop, akRight];

  BtnW := 136;
  BtnLeft := ClientWidth - 16 - BtnW;
  ListW := BtnLeft - 16 - 12;
  ListH := ClientHeight - 66 - 56;

  FListBox := TListBox.Create(Self);
  FListBox.Parent := Self;
  FListBox.SetBounds(16, 66, ListW, ListH);
  FListBox.Anchors := [akLeft, akTop, akRight, akBottom];
  FListBox.OnClick := @ListClick;
  FListBox.OnKeyDown := @ListKeyDown;

  FBtnAdd := TButton.Create(Self);
  FBtnAdd.Parent := Self;
  FBtnAdd.SetBounds(BtnLeft, 66, BtnW, 30);
  FBtnAdd.Anchors := [akTop, akRight];
  FBtnAdd.Caption := SLinkedMemoryAddBtn;
  FBtnAdd.OnClick := @AddClick;

  FBtnRemove := TButton.Create(Self);
  FBtnRemove.Parent := Self;
  FBtnRemove.SetBounds(BtnLeft, 104, BtnW, 30);
  FBtnRemove.Anchors := [akTop, akRight];
  FBtnRemove.Caption := SLinkedMemoryRemoveBtn;
  FBtnRemove.OnClick := @RemoveClick;

  FBtnUp := TButton.Create(Self);
  FBtnUp.Parent := Self;
  FBtnUp.SetBounds(BtnLeft, 150, BtnW, 30);
  FBtnUp.Anchors := [akTop, akRight];
  FBtnUp.Caption := SLinkedMemoryUpBtn;
  FBtnUp.OnClick := @UpClick;

  FBtnDown := TButton.Create(Self);
  FBtnDown.Parent := Self;
  FBtnDown.SetBounds(BtnLeft, 188, BtnW, 30);
  FBtnDown.Anchors := [akTop, akRight];
  FBtnDown.Caption := SLinkedMemoryDownBtn;
  FBtnDown.OnClick := @DownClick;

  FBtnOK := TButton.Create(Self);
  FBtnOK.Parent := Self;
  FBtnOK.SetBounds(ClientWidth - 16 - 196, ClientHeight - 44, 92, 30);
  FBtnOK.Anchors := [akRight, akBottom];
  FBtnOK.Caption := 'OK';
  FBtnOK.Default := True;
  FBtnOK.ModalResult := mrOK;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := Self;
  FBtnCancel.SetBounds(ClientWidth - 16 - 92, ClientHeight - 44, 92, 30);
  FBtnCancel.Anchors := [akRight, akBottom];
  FBtnCancel.Caption := SUICancel;
  FBtnCancel.Cancel := True;
  FBtnCancel.ModalResult := mrCancel;

  ApplyDialogStyle(Self);
  RefreshList;
end;

destructor TLinkedMemoryDialog.Destroy;
begin
  FPaths.Free;
  inherited Destroy;
end;

procedure TLinkedMemoryDialog.RefreshList;
var
  I, SavedIdx, PairCount: Integer;
  Path, NameOnly, ErrMsg: string;
begin
  SavedIdx := FListBox.ItemIndex;
  FListBox.Items.BeginUpdate;
  try
    FListBox.Items.Clear;
    if FPaths.Count = 0 then
    begin
      FListBox.Items.Add(SLinkedMemoryEmptyHint);
      FListBox.Enabled := False;
    end
    else
    begin
      FListBox.Enabled := True;
      for I := 0 to FPaths.Count - 1 do
      begin
        Path := FPaths[I];
        NameOnly := ExtractFileName(Path);
        if TSuggestionManager.InspectLinkedDatabase(Path, PairCount, ErrMsg) then
          FListBox.Items.Add(Format(SLinkedMemoryEntryOkFmt,
            [NameOnly, PairCount, Path]))
        else
          FListBox.Items.Add(Format(SLinkedMemoryEntryErrFmt,
            [NameOnly, ErrMsg, Path]));
      end;
      if (SavedIdx >= 0) and (SavedIdx < FPaths.Count) then
        FListBox.ItemIndex := SavedIdx
      else
        FListBox.ItemIndex := 0;
    end;
  finally
    FListBox.Items.EndUpdate;
  end;
  UpdateButtons;
end;

procedure TLinkedMemoryDialog.UpdateButtons;
var
  Idx: Integer;
begin
  Idx := FListBox.ItemIndex;
  if FPaths.Count = 0 then
    Idx := -1;
  FBtnRemove.Enabled := Idx >= 0;
  FBtnUp.Enabled := Idx > 0;
  FBtnDown.Enabled := (Idx >= 0) and (Idx < FPaths.Count - 1);
end;

procedure TLinkedMemoryDialog.ListClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TLinkedMemoryDialog.ListKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (FPaths.Count > 0) and (FListBox.ItemIndex >= 0) then
  begin
    RemoveClick(nil);
    Key := 0;
  end;
end;

procedure TLinkedMemoryDialog.AddClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  I, J, PairCount: Integer;
  Expanded, ErrMsg: string;
  Already: Boolean;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := SLinkedMemoryTitle;
    Dlg.Filter := SLinkedMemoryOpenFilter;
    Dlg.Options := [ofFileMustExist, ofEnableSizing, ofAllowMultiSelect];
    if not Dlg.Execute then
      Exit;

    for I := 0 to Dlg.Files.Count - 1 do
    begin
      Expanded := ExpandFileName(Dlg.Files[I]);
      if SamePath(Expanded, FCurrentExpanded) then
      begin
        MessageDlg(SLinkedMemoryTitle, SLinkedMemorySelfSkip,
          mtInformation, [mbOK], 0);
        Continue;
      end;

      Already := False;
      for J := 0 to FPaths.Count - 1 do
        if SamePath(ExpandFileName(FPaths[J]), Expanded) then
        begin
          Already := True;
          Break;
        end;
      if Already then
      begin
        MessageDlg(SLinkedMemoryTitle,
          Format(SLinkedMemoryAlreadyAdded, [Expanded]),
          mtInformation, [mbOK], 0);
        Continue;
      end;

      if not TSuggestionManager.InspectLinkedDatabase(
          Expanded, PairCount, ErrMsg) then
      begin
        MessageDlg(SLinkedMemoryTitle,
          Format(SLinkedMemoryInvalidFile, [ExtractFileName(Expanded), ErrMsg]),
          mtWarning, [mbOK], 0);
        Continue;
      end;

      FPaths.Add(Expanded);
    end;
    RefreshList;
    if FPaths.Count > 0 then
    begin
      FListBox.ItemIndex := FPaths.Count - 1;
      UpdateButtons;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TLinkedMemoryDialog.RemoveClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := FListBox.ItemIndex;
  if (Idx < 0) or (Idx >= FPaths.Count) then
    Exit;
  FPaths.Delete(Idx);
  RefreshList;
  if FPaths.Count > 0 then
  begin
    if Idx >= FPaths.Count then
      Idx := FPaths.Count - 1;
    FListBox.ItemIndex := Idx;
  end;
  UpdateButtons;
end;

procedure TLinkedMemoryDialog.UpClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := FListBox.ItemIndex;
  if Idx <= 0 then
    Exit;
  FPaths.Exchange(Idx, Idx - 1);
  RefreshList;
  FListBox.ItemIndex := Idx - 1;
  UpdateButtons;
end;

procedure TLinkedMemoryDialog.DownClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := FListBox.ItemIndex;
  if (Idx < 0) or (Idx >= FPaths.Count - 1) then
    Exit;
  FPaths.Exchange(Idx, Idx + 1);
  RefreshList;
  FListBox.ItemIndex := Idx + 1;
  UpdateButtons;
end;

function RunLinkedMemoryDialog(AOwner: TComponent;
  const CurrentProjectFile: string; Paths: TStrings): Boolean;
var
  Dlg: TLinkedMemoryDialog;
begin
  Result := False;
  if not Assigned(Paths) then
    Exit;
  Dlg := TLinkedMemoryDialog.CreateDialog(AOwner, CurrentProjectFile, Paths);
  try
    if Dlg.ShowModal = mrOK then
    begin
      Paths.Assign(Dlg.FPaths);
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
