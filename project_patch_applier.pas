unit project_patch_applier;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, LazLogger, patchfile, project_persistence;

type
  TPatchIndexArray = array of Integer;
  TPatchSelectionMode = (psmAll, psmSelected);
  TOnMissingPatchReference = function(const Reference: string): Boolean of object;

  TProjectPatchApplier = class
  private
    FPersistence: TProjectPersistence;
    procedure EnsurePersistenceAttached;
    function ShouldApplyIndex(SelectionMode: TPatchSelectionMode;
      const Indexes: TPatchIndexArray; Index: Integer): Boolean;
    function LocatePatchReference(const Reference: string): Boolean;
  public
    constructor Create(APersistence: TProjectPersistence = nil);
    procedure Attach(APersistence: TProjectPersistence);
    class function IsWordCorrectionPatch(const Comments: string;
      out TargetWords, NewWords: string): Boolean; static;
    class function ApplyWordCorrectionText(const ExistingText, TargetWords,
      NewWords: string): string; static;
    class function MergeCorrectionComments(const ExistingComments,
      PatchComments: string): string; static;
    procedure ApplyPatchEntry(Patch: TPatchFile; Index: Integer);
    function ApplyPatch(Patch: TPatchFile; SelectionMode: TPatchSelectionMode;
      const Indexes: TPatchIndexArray;
      OnMissingReference: TOnMissingPatchReference = nil): Integer;
    { InactiveDestinationFieldIndex (Destination 2): clearing that text or
      the source also clears the idle destination's links and status }
    procedure ClearTextFieldForAll(TextFieldIndex, SourceTextFieldIndex,
      DestinationTextFieldIndex: Integer; ResetStatus: Boolean;
      InactiveDestinationFieldIndex: Integer = -1);
  end;

implementation

constructor TProjectPatchApplier.Create(APersistence: TProjectPersistence);
begin
  inherited Create;
  Attach(APersistence);
end;

procedure TProjectPatchApplier.Attach(APersistence: TProjectPersistence);
begin
  FPersistence := APersistence;
end;

procedure TProjectPatchApplier.EnsurePersistenceAttached;
begin
  if not Assigned(FPersistence) then
    raise Exception.Create('Project patch applier persistence is not attached');
end;

function TProjectPatchApplier.ShouldApplyIndex(SelectionMode: TPatchSelectionMode;
  const Indexes: TPatchIndexArray; Index: Integer): Boolean;
var
  SelectedIndex: Integer;
begin
  if SelectionMode = psmAll then
    Exit(True);

  for SelectedIndex in Indexes do
    if SelectedIndex = Index then
      Exit(True);

  Result := False;
end;

function TProjectPatchApplier.LocatePatchReference(const Reference: string): Boolean;
begin
  EnsurePersistenceAttached;

  Result := (FPersistence.CurrentPairId = Reference) or FPersistence.LocateReference(Reference);
  if Result then
    Result := FPersistence.CurrentPairId = Reference;
end;

class function TProjectPatchApplier.IsWordCorrectionPatch(const Comments: string;
  out TargetWords, NewWords: string): Boolean;
const
  TargetPrefix = 'Target word(s):';
  NewPrefix = 'New word(s):';
var
  Lines: TStringList;
  I: Integer;
  Line, Trimmed: string;
begin
  TargetWords := '';
  NewWords := '';
  if Comments = '' then
    Exit(False);

  Lines := TStringList.Create;
  try
    Lines.Text := StringReplace(
      StringReplace(
        StringReplace(Comments, '<crlf/>', #10, [rfReplaceAll]),
        '<lf/>', #10, [rfReplaceAll]),
      #13#10, #10, [rfReplaceAll]);
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (TargetWords = '') and (Copy(Line, 1, Length(TargetPrefix)) = TargetPrefix) then
      begin
        Trimmed := Trim(Copy(Line, Length(TargetPrefix) + 1, MaxInt));
        if Trimmed <> '' then
          TargetWords := Trimmed;
      end
      else if (NewWords = '') and (Copy(Line, 1, Length(NewPrefix)) = NewPrefix) then
      begin
        Trimmed := Trim(Copy(Line, Length(NewPrefix) + 1, MaxInt));
        if Trimmed <> '' then
          NewWords := Trimmed;
      end;
    end;
  finally
    Lines.Free;
  end;

  Result := (TargetWords <> '') and (NewWords <> '');
end;

class function TProjectPatchApplier.ApplyWordCorrectionText(const ExistingText,
  TargetWords, NewWords: string): string;
var
  PosIdx: Integer;
begin
  if (ExistingText = '') or (TargetWords = '') then
    Exit(ExistingText);

  PosIdx := Pos(TargetWords, ExistingText);
  if PosIdx > 0 then
    Exit(Copy(ExistingText, 1, PosIdx - 1) + NewWords +
      Copy(ExistingText, PosIdx + Length(TargetWords), MaxInt));

  PosIdx := Pos(AnsiLowerCase(TargetWords), AnsiLowerCase(ExistingText));
  if PosIdx > 0 then
    Exit(Copy(ExistingText, 1, PosIdx - 1) + NewWords +
      Copy(ExistingText, PosIdx + Length(TargetWords), MaxInt));

  Result := ExistingText;
end;

class function TProjectPatchApplier.MergeCorrectionComments(
  const ExistingComments, PatchComments: string): string;
var
  NormalizedPatch: string;
begin
  NormalizedPatch := StringReplace(
    StringReplace(PatchComments, '<crlf/>', sLineBreak, [rfReplaceAll]),
    '<lf/>', sLineBreak, [rfReplaceAll]);
  if Trim(NormalizedPatch) = '' then
    Exit(ExistingComments);
  if Trim(ExistingComments) = '' then
    Exit(NormalizedPatch);
  if Pos(NormalizedPatch, ExistingComments) > 0 then
    Exit(ExistingComments);
  Result := ExistingComments + sLineBreak + '---' + sLineBreak + NormalizedPatch;
end;

procedure TProjectPatchApplier.ApplyPatchEntry(Patch: TPatchFile; Index: Integer);
var
  TargetWords, NewWords: string;
  ExistingDst, ExistingComments: string;
begin
  EnsurePersistenceAttached;

  if IsWordCorrectionPatch(Patch.Comments[Index], TargetWords, NewWords) then
  begin
    ExistingDst := FPersistence.CurrentFieldAsString('pare_texto_destino');
    ExistingComments := FPersistence.CurrentFieldAsString('pare_comentarios');
    FPersistence.BeginCurrentEdit;
    FPersistence.SetCurrentFieldAsString('pare_texto_destino',
      ApplyWordCorrectionText(ExistingDst, TargetWords, NewWords));
    FPersistence.SetCurrentFieldAsString('pare_comentarios',
      MergeCorrectionComments(ExistingComments, Patch.Comments[Index]));
    FPersistence.PostCurrentEdit;
  end
  else
  begin
    FPersistence.BeginCurrentEdit;
    FPersistence.SetCurrentFieldAsString('pare_texto_origem', Patch.SourceText[Index]);
    FPersistence.SetCurrentFieldAsString('pare_texto_destino', Patch.DestinationText[Index]);
    FPersistence.SetCurrentFieldAsString('pare_pares', Patch.Pairs[Index]);
    FPersistence.SetCurrentFieldAsString('pare_comentarios', Patch.Comments[Index]);
    FPersistence.SetCurrentFieldAsString('pare_situacao', Patch.Status[Index]);
    FPersistence.PostCurrentEdit;
  end;

  DebugLn('%s comments: "%s" situacao: %s', [
    FPersistence.CurrentPairId,
    FPersistence.CurrentComments,
    FPersistence.CurrentFieldAsString('pare_situacao')
  ]);
end;

function TProjectPatchApplier.ApplyPatch(Patch: TPatchFile;
  SelectionMode: TPatchSelectionMode; const Indexes: TPatchIndexArray;
  OnMissingReference: TOnMissingPatchReference): Integer;
var
  PatchIndex: Integer;
  IgnoreMissingWarnings: Boolean;
begin
  Result := 0;
  IgnoreMissingWarnings := False;
  if not Assigned(Patch) then
    Exit;

  for PatchIndex := 0 to Patch.Reference.Count - 1 do
  begin
    if not ShouldApplyIndex(SelectionMode, Indexes, PatchIndex) then
      Continue;

    if not LocatePatchReference(Patch.Reference[PatchIndex]) then
    begin
      if IgnoreMissingWarnings then
        Continue;

      if Assigned(OnMissingReference) then
        IgnoreMissingWarnings := OnMissingReference(Patch.Reference[PatchIndex]);
      Continue;
    end;

    ApplyPatchEntry(Patch, PatchIndex);
    Inc(Result);
  end;
end;

procedure TProjectPatchApplier.ClearTextFieldForAll(TextFieldIndex,
  SourceTextFieldIndex, DestinationTextFieldIndex: Integer; ResetStatus: Boolean;
  InactiveDestinationFieldIndex: Integer);
var
  ClearsAssociations, ClearsIdleLinks: Boolean;
begin
  EnsurePersistenceAttached;

  ClearsAssociations := (TextFieldIndex = SourceTextFieldIndex) or
                        (TextFieldIndex = DestinationTextFieldIndex);
  ClearsIdleLinks := (InactiveDestinationFieldIndex >= 0) and
    ((TextFieldIndex = SourceTextFieldIndex) or
     (TextFieldIndex = InactiveDestinationFieldIndex));

  FPersistence.First;
  while not FPersistence.EOF do
  begin
    FPersistence.BeginCurrentEdit;
    FPersistence.SetCurrentText(TextFieldIndex, '');
    if ClearsAssociations then
    begin
      FPersistence.SetCurrentFieldAsString('pare_pares', '');
      if ResetStatus then
        FPersistence.SetCurrentFieldAsInteger('pare_situacao', 0);
    end;
    if ClearsIdleLinks then
    begin
      FPersistence.SetCurrentFieldAsString('pare_pares2', '');
      if ResetStatus then
        FPersistence.SetCurrentFieldAsInteger('pare_situacao2', 0);
    end;
    FPersistence.PostCurrentEdit;
    FPersistence.Next;
  end;
end;

end.
