unit project_persistence;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, Sqlite3DS, sqlite3conn, sqldb, db;

type
  EProjectPersistenceRecoveryRequired = class(Exception);

  TPairChangeEntry = record
    Key: string;
    Value: string;
    Active: Boolean;
  end;

  TPairChangeStore = class
  private
    FEntries: array of TPairChangeEntry;
    FSlotCount: Integer;
    FActiveCount: Integer;
    FIndex: TFPHashList;
    function AppendSlot(const Key, Value: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function TryGetValue(const Key: string; out Value: string): Boolean;
    procedure SetValue(const Key, Value: string);
    procedure Remove(const Key: string);
    function IsSlotActive(Slot: Integer): Boolean;
    function SlotKey(Slot: Integer): string;
    function SlotValue(Slot: Integer): string;
    property Count: Integer read FActiveCount;
    property SlotCount: Integer read FSlotCount;
  end;

  TProjectPersistence = class
  private
    FPairsTable: TSqlite3Dataset;
    FInfoTable: TSqlite3Dataset;
    FFileName: string;
    FPairOriginalValues: TPairChangeStore;
    FPairCurrentValues: TPairChangeStore;
    FStagedInfo: TStringList;
    FSilentStagedInfo: TStringList;
    FCommittedInfo: TStringList;
    FImmediateInfoPending: TStringList;
    FInfoTableNeedsRefresh: Boolean;
    FOnContentPendingChanged: TNotifyEvent;
    FLastContentPending: Boolean;
    FPairCommitMayBePartial: Boolean;
    FVerseContentRevision: QWord;
    procedure CloseTable(var Table: TSqlite3Dataset);
    procedure SetNamedValue(List: TStringList; const Name, Value: string);
    function PairChangeKey(const fieldName: string): string;
    procedure TrackPairChange(const fieldName, originalValue,
      newValue: string);
    procedure NotifyContentPendingChanged;
    procedure SetOnContentPendingChanged(const AValue: TNotifyEvent);
    function InfoKeyExists(const info: string): Boolean;
    function ReadCommittedInfo(const info: string): string;
    function IsDatabaseBusy(const MessageText: string): Boolean;
    procedure WriteInfoValues(const Values: TStrings);
    procedure RebuildPendingPairUpdates;
    procedure RestorePairBaselineAfterFailedCommit;
  public
    constructor Create;
    destructor Destroy; override;
    class function CreateTableDataset(const db, tableName, primaryKey: string): TSqlite3Dataset; static;
    class function CreateQueryObject(const db: string): TSQLQuery; static;
    class function UpdateConfigTable(table: TSqlite3Dataset; const name, value: string): Boolean; static;
    procedure Open(const AFileName: string);
    procedure Close;
    procedure WriteSnapshotTo(const NewFileName: string);
    function UpdatesPending: Boolean;
    function ContentUpdatesPending: Boolean;
    function LocateReference(const reference: string): Boolean;
    procedure Next;
    procedure Prior;
    procedure First;
    procedure Last;
    function EOF: Boolean;
    function BOF: Boolean;
    procedure BeginCurrentEdit;
    procedure PostCurrentEdit;
    procedure CancelCurrentEdit;
    function InsertInfo(const info, value: string): Boolean;
    function UpdateInfo(const info, value: string): Boolean;
    function StageInfo(const info, value: string): Boolean;
    function StageInfoSilently(const info, value: string): Boolean;
    function WriteInfoImmediate(const info, value: string): Boolean;
    procedure FlushImmediateInfo;
    function ReadInfo(const info: string): string;
    function EffectivePairFieldValue(const reference, fieldName,
      committedValue: string): string;
    function CurrentPairId: string;
    function CurrentPairs: string;
    function CurrentComments: string;
    function CurrentStatus: Integer;
    function CurrentText(fieldIndex: Integer): string;
    function CurrentFieldAsString(const fieldName: string): string;
    function CurrentFieldAsInteger(const fieldName: string): Integer;
    procedure SetCurrentText(fieldIndex: Integer; const value: string);
    procedure SetCurrentFieldAsString(const fieldName, value: string);
    procedure SetCurrentFieldAsInteger(const fieldName: string; value: Integer);
    procedure WriteCurrentPairs(const pairs: string);
    procedure WriteCurrentComments(const comments: string);
    procedure WriteCurrentStatus(status: Integer);
    procedure CommitPairs;
    procedure CommitInfo;
    procedure CommitCredentialReferences(const References: TStrings;
      RemoveLegacy: Boolean); virtual;
    procedure FinishCredentialCleanup; virtual;
    procedure Commit;
    procedure Rollback;
    procedure DescribePendingChanges(out Summary, Details: string);
    property PairsTable: TSqlite3Dataset read FPairsTable;
    property InfoTable: TSqlite3Dataset read FInfoTable;
    property FileName: string read FFileName;
    property VerseContentRevision: QWord read FVerseContentRevision;
    property OnContentPendingChanged: TNotifyEvent
      read FOnContentPendingChanged write SetOnContentPendingChanged;
  end;

implementation

uses
  performance_debug, ai_credential_store, sqlite3dyn, sqlite_database_copy,
  project_change_log;

procedure RequireNonSecretInfo(const Key: string);
begin
  if IsLegacyAICredentialKey(Key) then
    raise EAICredentialError.Create(
      'API keys must be stored through the local credential service.');
end;

constructor TPairChangeStore.Create;
begin
  inherited Create;
  FIndex := TFPHashList.Create;
  FSlotCount := 0;
  FActiveCount := 0;
end;

destructor TPairChangeStore.Destroy;
begin
  Clear;
  FIndex.Free;
  inherited Destroy;
end;

procedure TPairChangeStore.Clear;
begin
  SetLength(FEntries, 0);
  FSlotCount := 0;
  FActiveCount := 0;
  FIndex.Clear;
end;

function TPairChangeStore.AppendSlot(const Key, Value: string): Integer;
var
  NewCap: Integer;
begin
  if FSlotCount >= Length(FEntries) then
  begin
    if Length(FEntries) = 0 then
      NewCap := 16
    else
      NewCap := Length(FEntries) * 2;
    SetLength(FEntries, NewCap);
  end;
  Result := FSlotCount;
  Inc(FSlotCount);
  Inc(FActiveCount);
  FEntries[Result].Key := Key;
  FEntries[Result].Value := Value;
  FEntries[Result].Active := True;
end;

function TPairChangeStore.TryGetValue(const Key: string;
  out Value: string): Boolean;
var
  P: Pointer;
  Slot: Integer;
begin
  P := FIndex.Find(LowerCase(Key));
  if P = nil then
  begin
    Value := '';
    Exit(False);
  end;
  Slot := Integer(PtrUInt(P) - 1);
  Value := FEntries[Slot].Value;
  Result := True;
end;

procedure TPairChangeStore.SetValue(const Key, Value: string);
var
  NormKey: string;
  HashIdx, Slot: Integer;
begin
  NormKey := LowerCase(Key);
  HashIdx := FIndex.FindIndexOf(NormKey);
  if HashIdx >= 0 then
  begin
    Slot := Integer(PtrUInt(FIndex.Items[HashIdx]) - 1);
    FEntries[Slot].Value := Value;
  end
  else
  begin
    Slot := AppendSlot(Key, Value);
    FIndex.Add(NormKey, Pointer(PtrUInt(Slot + 1)));
  end;
end;

procedure TPairChangeStore.Remove(const Key: string);
var
  HashIdx, Slot: Integer;
begin
  HashIdx := FIndex.FindIndexOf(LowerCase(Key));
  if HashIdx < 0 then
    Exit;
  Slot := Integer(PtrUInt(FIndex.Items[HashIdx]) - 1);
  FEntries[Slot].Active := False;
  FEntries[Slot].Key := '';
  FEntries[Slot].Value := '';
  FIndex.Items[HashIdx] := nil;
  Dec(FActiveCount);
  if FActiveCount = 0 then
    Clear;
end;

function TPairChangeStore.IsSlotActive(Slot: Integer): Boolean;
begin
  Result := (Slot >= 0) and (Slot < FSlotCount) and FEntries[Slot].Active;
end;

function TPairChangeStore.SlotKey(Slot: Integer): string;
begin
  Result := FEntries[Slot].Key;
end;

function TPairChangeStore.SlotValue(Slot: Integer): string;
begin
  Result := FEntries[Slot].Value;
end;

constructor TProjectPersistence.Create;
begin
  inherited Create;
  FPairOriginalValues := TPairChangeStore.Create;
  FPairCurrentValues := TPairChangeStore.Create;
  FStagedInfo := TStringList.Create;
  FSilentStagedInfo := TStringList.Create;
  FCommittedInfo := TStringList.Create;
  FImmediateInfoPending := TStringList.Create;
  FInfoTableNeedsRefresh := False;
  FOnContentPendingChanged := nil;
  FLastContentPending := False;
  FPairCommitMayBePartial := False;
  FVerseContentRevision := 1;
end;

procedure TProjectPersistence.SetOnContentPendingChanged(
  const AValue: TNotifyEvent);
begin
  FOnContentPendingChanged := AValue;
  FLastContentPending := ContentUpdatesPending;
end;

procedure TProjectPersistence.NotifyContentPendingChanged;
var
  Pending: Boolean;
begin
  Pending := ContentUpdatesPending;
  if Pending = FLastContentPending then
    Exit;
  FLastContentPending := Pending;
  IBibliaPerfIncrement(ipcPendingChangeNotifications);
  if Assigned(FOnContentPendingChanged) then
    FOnContentPendingChanged(Self);
end;

procedure TProjectPersistence.SetNamedValue(List: TStringList;
  const Name, Value: string);
var
  Index: Integer;
begin
  Index := List.IndexOfName(Name);
  if Index < 0 then
    List.Add(Name + '=' + Value)
  else
    List.Strings[Index] := Name + '=' + Value;
end;

procedure TProjectPersistence.CloseTable(var Table: TSqlite3Dataset);
begin
  if not Assigned(Table) then
    Exit;

  if Table.Active then
    Table.Close;

  FreeAndNil(Table);
end;

destructor TProjectPersistence.Destroy;
begin
  Close;
  FImmediateInfoPending.Free;
  FCommittedInfo.Free;
  FSilentStagedInfo.Free;
  FStagedInfo.Free;
  FPairOriginalValues.Free;
  FPairCurrentValues.Free;
  inherited Destroy;
end;

class function TProjectPersistence.CreateTableDataset(const db, tableName,
  primaryKey: string): TSqlite3Dataset;
begin
  Result := TSqlite3Dataset.Create(nil);
  Result.FileName := db;
  Result.TableName := tableName;
  Result.PrimaryKey := primaryKey;
end;

class function TProjectPersistence.CreateQueryObject(const db: string): TSQLQuery;
begin
  Result := TSQLQuery.Create(nil);
  Result.DataBase := TSQLite3Connection.Create(nil);
  Result.DataBase.DatabaseName := db;
  Result.DataBase.Open;
  TSQLite3Connection(Result.DataBase).Transaction := TSQLTransaction.Create(nil);
  Result.Transaction := TSQLite3Connection(Result.DataBase).Transaction;
end;

class function TProjectPersistence.UpdateConfigTable(table: TSqlite3Dataset;
  const name, value: string): Boolean;
begin
  RequireNonSecretInfo(name);
  Result := table.Locate('name', name, []);

  if Result then
  begin
    table.Edit;
    table.Fields[1].AsString := value;
    table.Post;
  end;
end;

procedure TProjectPersistence.Open(const AFileName: string);
begin
  if SameText(FFileName, AFileName) and Assigned(FPairsTable) and Assigned(FInfoTable) then
    Exit;

  Close;

  FInfoTable := CreateTableDataset(AFileName, 'info', 'id');
  FInfoTable.Open;

  FPairsTable := CreateTableDataset(AFileName, 'pares', 'pare_id');
  FPairsTable.Open;

  FFileName := AFileName;
  FPairOriginalValues.Clear;
  FPairCurrentValues.Clear;
  FStagedInfo.Clear;
  FSilentStagedInfo.Clear;
  FCommittedInfo.Clear;
  FImmediateInfoPending.Clear;
  FInfoTableNeedsRefresh := False;
  FLastContentPending := False;
  FPairCommitMayBePartial := False;
  Inc(FVerseContentRevision);
end;

procedure TProjectPersistence.Close;
begin
  CloseTable(FPairsTable);
  CloseTable(FInfoTable);
  FPairOriginalValues.Clear;
  FPairCurrentValues.Clear;
  FStagedInfo.Clear;
  FSilentStagedInfo.Clear;
  FCommittedInfo.Clear;
  FImmediateInfoPending.Clear;
  FInfoTableNeedsRefresh := False;
  FLastContentPending := False;
  FPairCommitMayBePartial := False;
  FFileName := '';
  Inc(FVerseContentRevision);
end;

function TProjectPersistence.UpdatesPending: Boolean;
begin
  Result := ContentUpdatesPending;
end;

function TProjectPersistence.ContentUpdatesPending: Boolean;
begin
  Result := FPairCommitMayBePartial or (FPairOriginalValues.Count > 0) or
    (FStagedInfo.Count > 0);
end;

function TProjectPersistence.LocateReference(const reference: string): Boolean;
begin
  if not Assigned(FPairsTable) then
    raise Exception.Create('Project pairs table is not open');

  Result := FPairsTable.Locate('pare_id', reference, []);
end;

procedure TProjectPersistence.Next;
begin
  if Assigned(FPairsTable) then
    FPairsTable.Next;
end;

procedure TProjectPersistence.Prior;
begin
  if Assigned(FPairsTable) then
    FPairsTable.Prior;
end;

procedure TProjectPersistence.First;
begin
  if Assigned(FPairsTable) then
    FPairsTable.First;
end;

procedure TProjectPersistence.Last;
begin
  if Assigned(FPairsTable) then
    FPairsTable.Last;
end;

function TProjectPersistence.EOF: Boolean;
begin
  Result := not Assigned(FPairsTable) or FPairsTable.EOF;
end;

function TProjectPersistence.BOF: Boolean;
begin
  Result := not Assigned(FPairsTable) or FPairsTable.BOF;
end;

procedure TProjectPersistence.BeginCurrentEdit;
begin
  if not Assigned(FPairsTable) then
    raise Exception.Create('Project pairs table is not open');

  if not (FPairsTable.State in dsEditModes) then
    FPairsTable.Edit;
end;

procedure TProjectPersistence.PostCurrentEdit;
begin
  if not Assigned(FPairsTable) then
    raise Exception.Create('Project pairs table is not open');

  if FPairsTable.State in dsEditModes then
    FPairsTable.Post;
  NotifyContentPendingChanged;
end;

procedure TProjectPersistence.CancelCurrentEdit;
begin
  if Assigned(FPairsTable) and (FPairsTable.State in dsEditModes) then
    FPairsTable.Cancel;
end;

function TProjectPersistence.InsertInfo(const info, value: string): Boolean;
begin
  Result := not InfoKeyExists(info);
  if Result then
    StageInfo(info, value);
end;

function TProjectPersistence.UpdateInfo(const info, value: string): Boolean;
begin
  Result := InfoKeyExists(info);
  if Result then
    StageInfo(info, value);
end;

function TProjectPersistence.InfoKeyExists(const info: string): Boolean;
begin
  Result := (FStagedInfo.IndexOfName(info) >= 0) or
    (FSilentStagedInfo.IndexOfName(info) >= 0) or
    (FCommittedInfo.IndexOfName(info) >= 0);
  if not Result and Assigned(FInfoTable) then
    Result := FInfoTable.Locate('id', info, []);
end;

function TProjectPersistence.ReadCommittedInfo(const info: string): string;
var
  Index: Integer;
begin
  Result := '';
  Index := FCommittedInfo.IndexOfName(info);
  if Index >= 0 then
    Exit(FCommittedInfo.ValueFromIndex[Index]);

  if Assigned(FInfoTable) and FInfoTable.Locate('id', info, []) then
    Result := FInfoTable.Fields[1].AsString;
end;

function TProjectPersistence.IsDatabaseBusy(
  const MessageText: string): Boolean;
begin
  Result := (Pos('SQLITE_BUSY', UpperCase(MessageText)) > 0) or
    (Pos('DATABASE IS LOCKED', UpperCase(MessageText)) > 0);
end;

function TProjectPersistence.StageInfo(const info, value: string): Boolean;
var
  Index: Integer;
  CommittedValue: string;
begin
  RequireNonSecretInfo(info);
  if not Assigned(FInfoTable) then
    raise Exception.Create('Project info table is not open');

  CommittedValue := ReadCommittedInfo(info);
  Index := FStagedInfo.IndexOfName(info);
  if value = CommittedValue then
  begin
    Result := Index >= 0;
    if Result then
      FStagedInfo.Delete(Index);
    NotifyContentPendingChanged;
    Exit;
  end;

  Result := (Index < 0) or (FStagedInfo.ValueFromIndex[Index] <> value);
  if Result then
    SetNamedValue(FStagedInfo, info, value);
  NotifyContentPendingChanged;
end;

procedure TProjectPersistence.WriteInfoValues(const Values: TStrings);
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
  Index: Integer;
begin
  for Index := 0 to Values.Count - 1 do
    RequireNonSecretInfo(Values.Names[Index]);
  if Values.Count = 0 then
    Exit;
  if FFileName.IsEmpty then
    raise Exception.Create('Project persistence is not open');

  Connection := TSQLite3Connection.Create(nil);
  Transaction := TSQLTransaction.Create(Connection);
  Query := TSQLQuery.Create(nil);
  try
    try
      Connection.DatabaseName := FFileName;
      Connection.Transaction := Transaction;
      Query.DataBase := Connection;
      Query.Transaction := Transaction;
      Query.SQL.Text :=
        'insert or replace into info (id, valor) values (:id, :valor)';
      Connection.Open;
      Connection.ExecuteDirect('pragma busy_timeout = 250');
      if not Transaction.Active then
        Transaction.StartTransaction;
      Query.Prepare;
      for Index := 0 to Values.Count - 1 do
      begin
        Query.ParamByName('id').AsString := Values.Names[Index];
        Query.ParamByName('valor').AsString := Values.ValueFromIndex[Index];
        Query.ExecSQL;
      end;
      Transaction.Commit;
    except
      if Transaction.Active then
        Transaction.Rollback;
      raise;
    end;
  finally
    Query.Free;
    Connection.Free;
  end;
end;

function TProjectPersistence.WriteInfoImmediate(const info,
  value: string): Boolean;
var
  Values: TStringList;
  StagedIndex: Integer;
begin
  RequireNonSecretInfo(info);
  StagedIndex := FStagedInfo.IndexOfName(info);
  if StagedIndex >= 0 then
  begin
    FStagedInfo.Delete(StagedIndex);
    NotifyContentPendingChanged;
  end;
  StagedIndex := FSilentStagedInfo.IndexOfName(info);
  if StagedIndex >= 0 then
    FSilentStagedInfo.Delete(StagedIndex);

  Result := ReadCommittedInfo(info) <> value;
  if not Result then
    Exit;

  Values := TStringList.Create;
  try
    SetNamedValue(Values, info, value);
    try
      WriteInfoValues(Values);
      FInfoTableNeedsRefresh := True;
      StagedIndex := FImmediateInfoPending.IndexOfName(info);
      if StagedIndex >= 0 then
        FImmediateInfoPending.Delete(StagedIndex);
    except
      on E: Exception do
        if IsDatabaseBusy(E.Message) then
          SetNamedValue(FImmediateInfoPending, info, value)
        else
          raise;
    end;
    SetNamedValue(FCommittedInfo, info, value);
  finally
    Values.Free;
  end;
end;

procedure TProjectPersistence.FlushImmediateInfo;
begin
  if FImmediateInfoPending.Count = 0 then
    Exit;
  WriteInfoValues(FImmediateInfoPending);
  FImmediateInfoPending.Clear;
  FInfoTableNeedsRefresh := True;
end;

function TProjectPersistence.ReadInfo(const info: string): string;
var
  Index: Integer;
begin
  Index := FSilentStagedInfo.IndexOfName(info);
  if Index >= 0 then
    Exit(FSilentStagedInfo.ValueFromIndex[Index]);
  Index := FStagedInfo.IndexOfName(info);
  if Index >= 0 then
    Exit(FStagedInfo.ValueFromIndex[Index]);
  Result := ReadCommittedInfo(info);
end;

function TProjectPersistence.EffectivePairFieldValue(const reference,
  fieldName, committedValue: string): string;
begin
  if not FPairCurrentValues.TryGetValue(reference + #1 + fieldName, Result) then
    Result := committedValue;
end;

function TProjectPersistence.PairChangeKey(const fieldName: string): string;
begin
  Result := CurrentPairId + #1 + fieldName;
end;

procedure TProjectPersistence.TrackPairChange(const fieldName, originalValue,
  newValue: string);
var
  Key: string;
  BaselineValue: string;
begin
  Key := PairChangeKey(fieldName);
  if not FPairOriginalValues.TryGetValue(Key, BaselineValue) then
  begin
    BaselineValue := originalValue;
    FPairOriginalValues.SetValue(Key, BaselineValue);
  end;

  if newValue = BaselineValue then
  begin
    // Once ApplyUpdates has failed, some earlier batches may already be
    // durable. Keep the original value until retry or Rollback has reconciled
    // that possibly partial commit.
    if not FPairCommitMayBePartial then
    begin
      FPairOriginalValues.Remove(Key);
      FPairCurrentValues.Remove(Key);
    end
    else
      FPairCurrentValues.SetValue(Key, newValue);
  end
  else
    FPairCurrentValues.SetValue(Key, newValue);
end;

function TProjectPersistence.CurrentPairId: string;
begin
  if not Assigned(FPairsTable) then
    Exit('');

  Result := FPairsTable.FieldByName('pare_id').AsString;
end;

function TProjectPersistence.CurrentPairs: string;
begin
  if not Assigned(FPairsTable) then
    Exit('');

  Result := FPairsTable.FieldByName('pare_pares').AsString;
end;

function TProjectPersistence.CurrentComments: string;
begin
  if not Assigned(FPairsTable) then
    Exit('');

  Result := FPairsTable.FieldByName('pare_comentarios').AsString;
end;

function TProjectPersistence.CurrentStatus: Integer;
begin
  if not Assigned(FPairsTable) then
    Exit(0);

  Result := FPairsTable.FieldByName('pare_situacao').AsInteger;
end;

function TProjectPersistence.CurrentText(fieldIndex: Integer): string;
begin
  if not Assigned(FPairsTable) then
    Exit('');

  Result := FPairsTable.Fields[fieldIndex].AsString;
end;

function TProjectPersistence.CurrentFieldAsString(const fieldName: string): string;
begin
  if not Assigned(FPairsTable) then
    Exit('');

  Result := FPairsTable.FieldByName(fieldName).AsString;
end;

function TProjectPersistence.CurrentFieldAsInteger(const fieldName: string): Integer;
begin
  if not Assigned(FPairsTable) then
    Exit(0);

  Result := FPairsTable.FieldByName(fieldName).AsInteger;
end;

procedure TProjectPersistence.SetCurrentText(fieldIndex: Integer; const value: string);
var
  Field: TField;
  OriginalValue: string;
begin
  Field := FPairsTable.Fields[fieldIndex];
  OriginalValue := Field.AsString;
  if OriginalValue = value then
    Exit;
  BeginCurrentEdit;
  TrackPairChange(Field.FieldName, OriginalValue, value);
  Field.AsString := value;
  Inc(FVerseContentRevision);
end;

procedure TProjectPersistence.SetCurrentFieldAsString(const fieldName, value: string);
var
  Field: TField;
  OriginalValue: string;
begin
  Field := FPairsTable.FieldByName(fieldName);
  OriginalValue := Field.AsString;
  if OriginalValue = value then
    Exit;
  BeginCurrentEdit;
  TrackPairChange(fieldName, OriginalValue, value);
  Field.AsString := value;
  if (fieldName = 'pare_pares') or
     fieldName.StartsWith('pare_texto_') then
    Inc(FVerseContentRevision);
end;

procedure TProjectPersistence.SetCurrentFieldAsInteger(const fieldName: string; value: Integer);
var
  Field: TField;
  OriginalValue: string;
begin
  Field := FPairsTable.FieldByName(fieldName);
  if Field.AsInteger = value then
    Exit;
  OriginalValue := Field.AsString;
  BeginCurrentEdit;
  TrackPairChange(fieldName, OriginalValue, IntToStr(value));
  Field.AsInteger := value;
end;

procedure TProjectPersistence.WriteCurrentPairs(const pairs: string);
begin
  SetCurrentFieldAsString('pare_pares', pairs);
  PostCurrentEdit;
end;

procedure TProjectPersistence.WriteCurrentComments(const comments: string);
begin
  SetCurrentFieldAsString('pare_comentarios', comments);
  PostCurrentEdit;
end;

procedure TProjectPersistence.WriteCurrentStatus(status: Integer);
begin
  SetCurrentFieldAsInteger('pare_situacao', status);
  PostCurrentEdit;
end;

procedure ApplyPendingUpdates(Table: TSqlite3Dataset);
begin
  if not Assigned(Table) or not Table.UpdatesPending then
    Exit;

  // TSqlite3Dataset clears its internal update lists before it checks whether
  // the final COMMIT succeeded. Retrying ApplyUpdates after SQLITE_BUSY would
  // therefore report success while silently discarding the pending rows.
  Table.ApplyUpdates;
end;

function PairReferenceFromChangeKey(const ChangeKey: string): string;
var
  SeparatorIndex: Integer;
begin
  SeparatorIndex := Pos(#1, ChangeKey);
  if SeparatorIndex <= 0 then
    Exit('');
  Result := Copy(ChangeKey, 1, SeparatorIndex - 1);
end;

function PairFieldFromChangeKey(const ChangeKey: string): string;
var
  SeparatorIndex: Integer;
begin
  SeparatorIndex := Pos(#1, ChangeKey);
  if SeparatorIndex <= 0 then
    Exit('');
  Result := Copy(ChangeKey, SeparatorIndex + 1, MaxInt);
end;

procedure TProjectPersistence.WriteSnapshotTo(const NewFileName: string);
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
  Index: Integer;
  Reference, FieldName, SnapshotName: string;

  procedure OverlayInfo(const Values: TStrings);
  var ValueIndex: Integer;
  begin
    Query.SQL.Text :=
      'insert or replace into info (id, valor) values (:id, :value)';
    Query.Prepare;
    for ValueIndex := 0 to Values.Count - 1 do
    begin
      RequireNonSecretInfo(Values.Names[ValueIndex]);
      Query.ParamByName('id').AsString := Values.Names[ValueIndex];
      Query.ParamByName('value').AsString := Values.ValueFromIndex[ValueIndex];
      Query.ExecSQL;
    end;
    Query.UnPrepare;
  end;

begin
  if FFileName.IsEmpty or not Assigned(FPairsTable) or
    not Assigned(FInfoTable) then
    raise Exception.Create('Project persistence is not open');
  if Trim(NewFileName) = '' then
    raise Exception.Create('A snapshot file name is required');
  SnapshotName := ExpandFileName(NewFileName);
  // CopySQLiteDatabase exclusively creates the destination and owns cleanup
  // until it succeeds. Never delete a rejected existing path.
  CopySQLiteDatabase(FFileName, SnapshotName, False);
  try
    Connection := TSQLite3Connection.Create(nil);
    try
      Transaction := TSQLTransaction.Create(Connection);
      Query := TSQLQuery.Create(Connection);
      Connection.DatabaseName := SnapshotName;
      Connection.Transaction := Transaction;
      Query.DataBase := Connection;
      Query.Transaction := Transaction;
      Connection.Open;
      Transaction.StartTransaction;
      try
        for Index := 0 to FPairCurrentValues.SlotCount - 1 do
        begin
          if not FPairCurrentValues.IsSlotActive(Index) then
            Continue;
          Reference := PairReferenceFromChangeKey(FPairCurrentValues.SlotKey(Index));
          FieldName := PairFieldFromChangeKey(FPairCurrentValues.SlotKey(Index));
          if Reference.IsEmpty or FieldName.IsEmpty or
            not Assigned(FPairsTable.FindField(FieldName)) or
            SameText(FieldName, 'pare_id') then
            raise EProjectPersistenceRecoveryRequired.Create(
              'A tracked Verse Pair change cannot be copied.');
          Query.SQL.Text := 'update pares set "' +
            StringReplace(FieldName, '"', '""', [rfReplaceAll]) +
            '" = :value where pare_id = :reference';
          Query.ParamByName('value').AsString := FPairCurrentValues.SlotValue(Index);
          Query.ParamByName('reference').AsString := Reference;
          Query.ExecSQL;
          if Query.RowsAffected <> 1 then
            raise EProjectPersistenceRecoveryRequired.CreateFmt(
              'Verse Pair %s could not be copied.', [Reference]);
        end;
        // Match ReadInfo, including immediate values deferred by a busy writer.
        OverlayInfo(FImmediateInfoPending);
        OverlayInfo(FStagedInfo);
        OverlayInfo(FSilentStagedInfo);
        Transaction.Commit;
      except
        if Transaction.Active then Transaction.Rollback;
        raise;
      end;
    finally
      Connection.Free;
    end;
    ValidateSQLiteDatabase(SnapshotName);
  except
    DeleteSQLiteFiles(SnapshotName);
    raise;
  end;
end;
procedure TProjectPersistence.RebuildPendingPairUpdates;
var
  References: TStringList;
  ChangeKey: string;
  Reference: string;
  CurrentReference: string;
  ControlsWereDisabled: Boolean;
  BeforeScrollHandler: TDataSetNotifyEvent;
  AfterScrollHandler: TDataSetNotifyEvent;
  Index: Integer;
begin
  if FPairOriginalValues.Count = 0 then
    raise EProjectPersistenceRecoveryRequired.Create(
      'The failed pair commit cannot be reconstructed. Roll back and reload ' +
      'the project before making more changes.');

  References := TStringList.Create;
  try
    References.Sorted := True;
    References.Duplicates := dupIgnore;
    for Index := 0 to FPairOriginalValues.SlotCount - 1 do
    begin
      if not FPairOriginalValues.IsSlotActive(Index) then
        Continue;
      ChangeKey := FPairOriginalValues.SlotKey(Index);
      Reference := PairReferenceFromChangeKey(ChangeKey);
      if not Reference.IsEmpty then
        References.Add(Reference);
    end;

    CurrentReference := CurrentPairId;
    ControlsWereDisabled := FPairsTable.ControlsDisabled;
    BeforeScrollHandler := FPairsTable.BeforeScroll;
    AfterScrollHandler := FPairsTable.AfterScroll;
    if not ControlsWereDisabled then
      FPairsTable.DisableControls;
    FPairsTable.BeforeScroll := nil;
    FPairsTable.AfterScroll := nil;
    try
      try
        for Index := 0 to References.Count - 1 do
        begin
          if not FPairsTable.Locate('pare_id', References[Index], []) then
            raise EProjectPersistenceRecoveryRequired.CreateFmt(
              'Verse Pair %s could not be reloaded after a failed commit.',
              [References[Index]]);
          // InternalPost adds this record back to FUpdatedItems even when the
          // values are unchanged. ApplyUpdates may have cleared that list
          // before propagating SQLITE_BUSY.
          FPairsTable.Edit;
          FPairsTable.Post;
        end;
      finally
        if not CurrentReference.IsEmpty then
          FPairsTable.Locate('pare_id', CurrentReference, []);
      end;
    finally
      FPairsTable.BeforeScroll := BeforeScrollHandler;
      FPairsTable.AfterScroll := AfterScrollHandler;
      if not ControlsWereDisabled then
        FPairsTable.EnableControls;
    end;
  finally
    References.Free;
  end;
end;

procedure TProjectPersistence.RestorePairBaselineAfterFailedCommit;
var
  ChangeKey: string;
  Reference: string;
  FieldName: string;
  CurrentReference: string;
  ActiveReference: string;
  ControlsWereDisabled: Boolean;
  BeforeScrollHandler: TDataSetNotifyEvent;
  AfterScrollHandler: TDataSetNotifyEvent;
  Index: Integer;
begin
  if FPairOriginalValues.Count = 0 then
    raise EProjectPersistenceRecoveryRequired.Create(
      'The original Verse Pair values are unavailable after a failed commit.');

  CurrentReference := CurrentPairId;
  ControlsWereDisabled := FPairsTable.ControlsDisabled;
  BeforeScrollHandler := FPairsTable.BeforeScroll;
  AfterScrollHandler := FPairsTable.AfterScroll;
  if not ControlsWereDisabled then
    FPairsTable.DisableControls;
  FPairsTable.BeforeScroll := nil;
  FPairsTable.AfterScroll := nil;
  try
    if FPairsTable.State in dsEditModes then
      FPairsTable.Cancel;
    FPairsTable.ClearUpdates;
    FPairsTable.Close;
    FPairsTable.Open;

    ActiveReference := '';
    for Index := 0 to FPairOriginalValues.SlotCount - 1 do
    begin
      if not FPairOriginalValues.IsSlotActive(Index) then
        Continue;
      ChangeKey := FPairOriginalValues.SlotKey(Index);
      Reference := PairReferenceFromChangeKey(ChangeKey);
      FieldName := PairFieldFromChangeKey(ChangeKey);
      if Reference.IsEmpty or FieldName.IsEmpty then
        raise EProjectPersistenceRecoveryRequired.Create(
          'A tracked Verse Pair change is invalid and cannot be restored.');

      if Reference <> ActiveReference then
      begin
        if FPairsTable.State = dsEdit then
          FPairsTable.Post;
        if not FPairsTable.Locate('pare_id', Reference, []) then
          raise EProjectPersistenceRecoveryRequired.CreateFmt(
            'Verse Pair %s could not be restored after a failed commit.',
            [Reference]);
        FPairsTable.Edit;
        ActiveReference := Reference;
      end;
      FPairsTable.FieldByName(FieldName).AsString :=
        FPairOriginalValues.SlotValue(Index);
    end;
    if FPairsTable.State = dsEdit then
      FPairsTable.Post;

    ApplyPendingUpdates(FPairsTable);
  finally
    try
      if FPairsTable.State in dsEditModes then
        FPairsTable.Cancel;
      if not CurrentReference.IsEmpty and FPairsTable.Active then
        FPairsTable.Locate('pare_id', CurrentReference, []);
    finally
      FPairsTable.BeforeScroll := BeforeScrollHandler;
      FPairsTable.AfterScroll := AfterScrollHandler;
      if not ControlsWereDisabled then
        FPairsTable.EnableControls;
    end;
  end;
end;

procedure TProjectPersistence.CommitPairs;
begin
  if not FPairCommitMayBePartial and (FPairOriginalValues.Count = 0) then
  begin
    // TSqlite3Dataset can retain an update item after a field was changed and
    // then restored to its baseline. There is no logical change to publish;
    // discarding that no-op avoids entering recovery merely because another
    // SQLite writer is active.
    if Assigned(FPairsTable) and FPairsTable.UpdatesPending then
      FPairsTable.ClearUpdates;
    NotifyContentPendingChanged;
    Exit;
  end;

  if FPairCommitMayBePartial and not FPairsTable.UpdatesPending then
    RebuildPendingPairUpdates;

  try
    ApplyPendingUpdates(FPairsTable);
  except
    FPairCommitMayBePartial := True;
    try
      RebuildPendingPairUpdates;
    finally
      NotifyContentPendingChanged;
    end;
    raise;
  end;
  FPairCommitMayBePartial := False;
  FPairOriginalValues.Clear;
  FPairCurrentValues.Clear;
  NotifyContentPendingChanged;
end;

function TProjectPersistence.StageInfoSilently(const info,
  value: string): Boolean;
var
  Index: Integer;
  CommittedValue: string;
begin
  RequireNonSecretInfo(info);
  if not Assigned(FInfoTable) then
    raise Exception.Create('Project info table is not open');

  CommittedValue := ReadCommittedInfo(info);
  Index := FSilentStagedInfo.IndexOfName(info);
  if value = CommittedValue then
  begin
    Result := Index >= 0;
    if Result then
      FSilentStagedInfo.Delete(Index);
    Exit;
  end;

  Result := (Index < 0) or
    (FSilentStagedInfo.ValueFromIndex[Index] <> value);
  if Result then
    SetNamedValue(FSilentStagedInfo, info, value);
end;

procedure TProjectPersistence.CommitInfo;
var
  Index: Integer;
  HadContentUpdates: Boolean;
begin
  if (FStagedInfo.Count = 0) and (FSilentStagedInfo.Count = 0) then
    Exit;

  HadContentUpdates := FStagedInfo.Count > 0;

  { Immediate settings are written through a short-lived connection so they
    do not make project content dirty. TSqlite3Dataset keeps its original
    result set, however, and would try to append an already-created row when
    the same key is staged later (the navigation marker is the usual case).
    Refresh once before applying staged values; no staged row has been posted
    to the dataset yet, so this cannot discard pending project content. }
  if FInfoTableNeedsRefresh and Assigned(FInfoTable) and FInfoTable.Active then
  begin
    if FInfoTable.State in dsEditModes then
      FInfoTable.Cancel;
    FInfoTable.Close;
    FInfoTable.Open;
    FInfoTableNeedsRefresh := False;
  end;

  for Index := 0 to FStagedInfo.Count - 1 do
  begin
    if FInfoTable.Locate('id', FStagedInfo.Names[Index], []) then
      FInfoTable.Edit
    else
    begin
      FInfoTable.Append;
      FInfoTable.FieldByName('id').AsString := FStagedInfo.Names[Index];
    end;
    FInfoTable.FieldByName('valor').AsString :=
      FStagedInfo.ValueFromIndex[Index];
    FInfoTable.Post;
  end;
  for Index := 0 to FSilentStagedInfo.Count - 1 do
  begin
    if FInfoTable.Locate('id', FSilentStagedInfo.Names[Index], []) then
      FInfoTable.Edit
    else
    begin
      FInfoTable.Append;
      FInfoTable.FieldByName('id').AsString :=
        FSilentStagedInfo.Names[Index];
    end;
    FInfoTable.FieldByName('valor').AsString :=
      FSilentStagedInfo.ValueFromIndex[Index];
    FInfoTable.Post;
  end;
  ApplyPendingUpdates(FInfoTable);
  for Index := 0 to FStagedInfo.Count - 1 do
    SetNamedValue(FCommittedInfo, FStagedInfo.Names[Index],
      FStagedInfo.ValueFromIndex[Index]);
  for Index := 0 to FSilentStagedInfo.Count - 1 do
    SetNamedValue(FCommittedInfo, FSilentStagedInfo.Names[Index],
      FSilentStagedInfo.ValueFromIndex[Index]);
  FStagedInfo.Clear;
  FSilentStagedInfo.Clear;
  if HadContentUpdates then
    NotifyContentPendingChanged;
end;

procedure TProjectPersistence.CommitCredentialReferences(
  const References: TStrings; RemoveLegacy: Boolean);
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
  Index: Integer;
  Scope: TAICredentialScope;
  AllowedKey: Boolean;
begin
  if ContentUpdatesPending then
    raise EAICredentialError.Create(
      'Save project changes before migrating AI credentials.');
  if FFileName = '' then
    raise EAICredentialError.Create('The project is not open.');
  for Index := 0 to References.Count - 1 do
  begin
    AllowedKey := False;
    for Scope in TAICredentialScope do
      AllowedKey := AllowedKey or
        (References.Names[Index] = AICredentialReferenceKey(Scope));
    if not AllowedKey then
      raise EAICredentialError.Create('Only AI credential references may be saved here.');
  end;
  Connection := TSQLite3Connection.Create(nil);
  Transaction := TSQLTransaction.Create(Connection);
  Query := TSQLQuery.Create(Connection);
  try
    Connection.DatabaseName := FFileName;
    Connection.Transaction := Transaction;
    Query.DataBase := Connection;
    Query.Transaction := Transaction;
    Connection.Open;
    Connection.ExecuteDirect('pragma busy_timeout = 250');
    Connection.ExecuteDirect('pragma secure_delete = on');
    Query.SQL.Text := 'insert or replace into info (id, valor) values (:id, :value)';
    for Index := 0 to References.Count - 1 do
    begin
      Query.ParamByName('id').AsString := References.Names[Index];
      Query.ParamByName('value').AsString := References.ValueFromIndex[Index];
      Query.ExecSQL;
    end;
    if RemoveLegacy then
    begin
      Query.SQL.Text := 'delete from info where id = :id';
      for Scope in TAICredentialScope do
      begin
        Query.ParamByName('id').AsString := AICredentialKey(Scope);
        Query.ExecSQL;
      end;
      Query.ParamByName('id').AsString := AI_LEGACY_COMMON_CREDENTIAL_KEY;
      Query.ExecSQL;
      Connection.ExecuteDirect(
        'insert or replace into info (id, valor) values (' +
        '''ai.credentials.cleanup_pending'', ''1'')');
    end;
    Transaction.Commit;
    { Refresh only metadata; the live Verse and the pairs cursor are unchanged. }
    FCommittedInfo.Clear;
    FInfoTableNeedsRefresh := True;
    FInfoTable.Close;
    FInfoTable.Open;
    FInfoTableNeedsRefresh := False;
  finally
    if Transaction.Active then Transaction.Rollback;
    Connection.Free;
  end;
end;

procedure TProjectPersistence.FinishCredentialCleanup;
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
  Code: Integer;
  procedure ExecOutsideTransaction(const SQL: string);
  begin
    Code := sqlite3_exec(psqlite3(Connection.Handle), PChar(SQL), nil, nil, nil);
    if Code <> SQLITE_OK then
      raise EAICredentialError.CreateFmt(
        'Credential cleanup is pending (SQLite error %d).', [Code]);
  end;
begin
  if ReadInfo(AI_CREDENTIAL_CLEANUP_PENDING_KEY) <> '1' then Exit;
  if ContentUpdatesPending then
    raise EAICredentialError.Create('Credential cleanup requires saved project changes.');
  Connection := TSQLite3Connection.Create(nil);
  Transaction := TSQLTransaction.Create(Connection);
  try
    Connection.DatabaseName := FFileName;
    Connection.Transaction := Transaction;
    Connection.Open;
    sqlite3_busy_timeout(psqlite3(Connection.Handle), 250);
    { SQLDB ExecuteDirect starts a transaction; VACUUM must run outside one. }
    ExecOutsideTransaction('pragma secure_delete = on');
    ExecOutsideTransaction('vacuum');
    if not Assigned(sqlite3_wal_checkpoint_v2) then
      raise EAICredentialError.Create('SQLite does not support credential WAL cleanup.');
    Code := sqlite3_wal_checkpoint_v2(psqlite3(Connection.Handle), nil,
      SQLITE_CHECKPOINT_TRUNCATE, nil, nil);
    if Code <> SQLITE_OK then
      raise EAICredentialError.CreateFmt(
        'Credential WAL cleanup is pending (SQLite error %d).', [Code]);
    ExecOutsideTransaction(
      'delete from info where id = ''ai.credentials.cleanup_pending''');
    FCommittedInfo.Clear;
    FInfoTableNeedsRefresh := True;
    FInfoTable.Close;
    FInfoTable.Open;
    FInfoTableNeedsRefresh := False;
  finally
    Connection.Free;
  end;
end;

procedure TProjectPersistence.DescribePendingChanges(out Summary, Details: string);
const
  MAX_DETAILED_FIELD_DIFFS = 25;
  MAX_VALUE_PREVIEW_CHARS = 2000;
var
  VerseIds: TStringList;
  VerseFields: TStringList;
  VerseIndexMap: TFPHashList;
  InfoLabels: TStringList;
  DetailLines: TStringList;
  I, SepPos, VerseIdx, LimitCount, DetailedCount: Integer;
  RawIdxPtr: Pointer;
  Key, PareId, FieldName, FriendlyField, ExistingFields, RefPreview,
  InfoKey, InfoLabel, VersePart, InfoPart, OldVal, NewVal: string;

  function FormatLogValue(const S: string): string;
  begin
    if S = '' then
      Exit('(empty)');
    if Length(S) > MAX_VALUE_PREVIEW_CHARS then
      Result := Copy(S, 1, MAX_VALUE_PREVIEW_CHARS) +
        Format(' ... [truncated, %d chars total]', [Length(S)])
    else
      Result := S;
  end;

begin
  Summary := '';
  Details := '';
  VerseIds := TStringList.Create;
  VerseFields := TStringList.Create;
  VerseIndexMap := TFPHashList.Create;
  InfoLabels := TStringList.Create;
  DetailLines := TStringList.Create;
  try
    for I := 0 to FPairOriginalValues.SlotCount - 1 do
    begin
      if not FPairOriginalValues.IsSlotActive(I) then
        Continue;
      Key := FPairOriginalValues.SlotKey(I);
      SepPos := Pos(#1, Key);
      if SepPos <= 0 then
        Continue;
      PareId := Copy(Key, 1, SepPos - 1);
      FieldName := Copy(Key, SepPos + 1, MaxInt);
      FriendlyField := FriendlyPairFieldName(FieldName);

      RawIdxPtr := VerseIndexMap.Find(PareId);
      if RawIdxPtr = nil then
      begin
        VerseIdx := VerseIds.Add(PareId);
        VerseFields.Add(FriendlyField);
        VerseIndexMap.Add(PareId, Pointer(PtrUInt(VerseIdx + 1)));
      end
      else
      begin
        VerseIdx := Integer(PtrUInt(RawIdxPtr) - 1);
        ExistingFields := VerseFields[VerseIdx];
        if Pos(FriendlyField, ExistingFields) = 0 then
          VerseFields[VerseIdx] := ExistingFields + ', ' + FriendlyField;
      end;
    end;

    for I := 0 to FStagedInfo.Count - 1 do
    begin
      InfoLabel := FriendlyProjectInfoName(FStagedInfo.Names[I]);
      if (InfoLabel <> '') and (InfoLabels.IndexOf(InfoLabel) < 0) then
        InfoLabels.Add(InfoLabel);
    end;

    if (VerseIds.Count = 0) and (InfoLabels.Count = 0) then
      Exit;

    VersePart := '';
    if VerseIds.Count = 1 then
      VersePart := Format('Saved %s (%s)', [
        FormatReadableVerseRef(VerseIds[0]),
        VerseFields[0]
      ])
    else if VerseIds.Count > 1 then
    begin
      RefPreview := '';
      LimitCount := VerseIds.Count;
      if LimitCount > 3 then
        LimitCount := 3;
      for I := 0 to LimitCount - 1 do
      begin
        if I > 0 then
          RefPreview := RefPreview + ', ';
        RefPreview := RefPreview + FormatReadableVerseRef(VerseIds[I]);
      end;
      if VerseIds.Count > 3 then
        RefPreview := RefPreview + Format(' and %d more', [VerseIds.Count - 3]);
      VersePart := Format('Saved %d verses (%s)', [VerseIds.Count, RefPreview]);
    end;

    InfoPart := '';
    if InfoLabels.Count > 0 then
    begin
      RefPreview := '';
      for I := 0 to InfoLabels.Count - 1 do
      begin
        if I > 0 then
          RefPreview := RefPreview + ', ';
        RefPreview := RefPreview + InfoLabels[I];
      end;
      if VerseIds.Count = 0 then
        InfoPart := 'Updated ' + RefPreview
      else
        InfoPart := 'settings: ' + RefPreview;
    end;

    if (VersePart <> '') and (InfoPart <> '') then
      Summary := VersePart + '; ' + InfoPart
    else if VersePart <> '' then
      Summary := VersePart
    else
      Summary := InfoPart;

    if VerseIds.Count > 0 then
    begin
      DetailLines.Add(Format('Verses modified (%d):', [VerseIds.Count]));
      DetailedCount := 0;
      for I := 0 to FPairOriginalValues.SlotCount - 1 do
      begin
        if not FPairOriginalValues.IsSlotActive(I) then
          Continue;
        Key := FPairOriginalValues.SlotKey(I);
        SepPos := Pos(#1, Key);
        if SepPos <= 0 then
          Continue;
        PareId := Copy(Key, 1, SepPos - 1);
        FieldName := Copy(Key, SepPos + 1, MaxInt);
        FriendlyField := FriendlyPairFieldName(FieldName);
        OldVal := FPairOriginalValues.SlotValue(I);
        if not FPairCurrentValues.TryGetValue(Key, NewVal) then
          NewVal := '';

        if DetailedCount < MAX_DETAILED_FIELD_DIFFS then
        begin
          if FieldName = 'pare_pares' then
            DetailLines.Add(Format('  - %s (Associations updated)', [
              FormatReadableVerseRef(PareId)
            ]))
          else
          begin
            DetailLines.Add(Format('  - %s (%s):', [
              FormatReadableVerseRef(PareId),
              FriendlyField
            ]));
            DetailLines.Add('      Before: ' + FormatLogValue(OldVal));
            DetailLines.Add('      After:  ' + FormatLogValue(NewVal));
          end;
          Inc(DetailedCount);
        end
        else
        begin
          DetailLines.Add(Format('  ... and %d more field change(s)', [
            FPairOriginalValues.Count - DetailedCount
          ]));
          Break;
        end;
      end;
    end;

    if FStagedInfo.Count > 0 then
    begin
      if DetailLines.Count > 0 then
        DetailLines.Add('');
      DetailLines.Add('Project settings modified:');
      for I := 0 to FStagedInfo.Count - 1 do
      begin
        InfoKey := FStagedInfo.Names[I];
        InfoLabel := FriendlyProjectInfoName(InfoKey);
        if InfoLabel = '' then
          Continue;
        OldVal := ReadCommittedInfo(InfoKey);
        NewVal := FStagedInfo.ValueFromIndex[I];
        DetailLines.Add('  - ' + InfoLabel + ':');
        DetailLines.Add('      Before: ' + FormatLogValue(OldVal));
        DetailLines.Add('      After:  ' + FormatLogValue(NewVal));
      end;
    end;

    Details := TrimRight(DetailLines.Text);
  finally
    DetailLines.Free;
    InfoLabels.Free;
    VerseIndexMap.Free;
    VerseFields.Free;
    VerseIds.Free;
  end;
end;

procedure TProjectPersistence.Commit;
begin
  CommitPairs;
  CommitInfo;
end;

procedure TProjectPersistence.Rollback;
var
  CurrentReference: string;
  ContentChanged: Boolean;
begin
  ContentChanged := FPairCurrentValues.Count > 0;
  CurrentReference := CurrentPairId;
  if Assigned(FPairsTable) then
  begin
    if FPairCommitMayBePartial then
      RestorePairBaselineAfterFailedCommit
    else
    begin
      if FPairsTable.State in dsEditModes then
        FPairsTable.Cancel;
      FPairsTable.ClearUpdates;
      if FPairsTable.Active then
      begin
        FPairsTable.Close;
        FPairsTable.Open;
      end;
    end;
  end;
  FPairCommitMayBePartial := False;
  FPairOriginalValues.Clear;
  FPairCurrentValues.Clear;
  FStagedInfo.Clear;
  FSilentStagedInfo.Clear;
  if Assigned(FInfoTable) and
    ((FInfoTable.State in dsEditModes) or FInfoTable.UpdatesPending) then
  begin
    if FInfoTable.State in dsEditModes then
      FInfoTable.Cancel;
    FInfoTable.ClearUpdates;
    if FInfoTable.Active then
    begin
      FInfoTable.Close;
      FInfoTable.Open;
    end;
  end;
  if not CurrentReference.IsEmpty then
    LocateReference(CurrentReference);
  if ContentChanged then
    Inc(FVerseContentRevision);
  NotifyContentPendingChanged;
end;

end.
