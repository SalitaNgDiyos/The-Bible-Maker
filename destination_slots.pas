{ SPDX-License-Identifier: AGPL-3.0-or-later
  Copyright (C) 2026 Edmund P. Valdez

  Destination 2: the Reference 1 Bible used as a second destination text.

  A project keeps two destination "slots". The active slot is the one the
  program works on, stored where the Destination always was
  (pare_texto_destino, pare_pares, pare_situacao and the destination
  settings). The other slot sits in the Reference 1 places
  (pare_texto_consulta1, pare_pares2, pare_situacao2 and the Reference 1
  settings). Switching the destination you work on swaps the two slots in
  one transaction, while the project is closed, so every Destination
  feature works on either Bible without knowing about slots. }
unit destination_slots;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

const
  DEST2_ENABLED_KEY = 'destination2.enabled';
  DEST_ACTIVE_KEY = 'destination.active';
  DEST_INACTIVE_SUFFIX = '.inactive';
  DEST_INACTIVE_PAIRS_FIELD = 'pare_pares2';
  DEST_INACTIVE_STATUS_FIELD = 'pare_situacao2';

  { the destination export options; the inactive slot keeps its own copy
    under the same key plus DEST_INACTIVE_SUFFIX }
  DEST_EXPORT_OPTION_KEYS: array[0..5] of string = (
    'opcoes.exportar.comentarios',
    'opcoes.exportar.morfologia',
    'opcoes.exportar.na.como.italicos',
    'opcoes.exportar.strongs.reutilizados',
    'opcoes.exportar.strongs.nao.traduzidos',
    'export.dest.tagged');

  { per-destination GitHub publishing and book code commit settings;
    the inactive destination keeps its own copy under key + DEST_INACTIVE_SUFFIX }
  DEST_GITHUB_OPTION_KEYS: array[0..23] of string = (
    'github.repo_url',
    'github.text_kind',
    'github.base_filename',
    'github.fmt.theword',
    'github.fmt.usfm_zip',
    'github.fmt.esword_bbli',
    'github.sync_readme_about',
    'github.update_release',
    'github.release_tag',
    'github.commit_branch_enabled',
    'github.branch_name',
    'github.branch_folder',
    'github.book_commit_branch',
    'github.book_commit_folder',
    'github.last_book_commit_at',
    'github.timotheos.enabled',
    'github.timotheos.repo_url',
    'github.timotheos.branch',
    'github.timotheos.file_path',
    'github.timotheos.skip_ci',
    'github.last_published_at',
    'github.last_publish_summary',
    'github.has_uncommitted_changes',
    'github.auto_commit_on_verse_change');

{ The settings that belong to a destination slot: each pair is
  (active slot key, inactive slot key). }
procedure GetDestinationSlotKeyPairs(Pairs: TStrings);

{ Turns Destination 2 on or off in a closed project file. Turning it on adds
  the columns that hold the second destination's associations and status.
  Turning it off is only allowed while Destination 1 is active; nothing is
  deleted, so turning it on again brings Destination 2 back. }
function SetDestination2InFile(const FileName: string; Enable: Boolean;
  out ErrorMessage: string): Boolean;

{ Swaps the two destination slots in a closed project file and records which
  destination is now active. The association memory is marked out of date,
  so it is rebuilt from the newly active destination when the project opens. }
function SwitchActiveDestinationInFile(const FileName: string;
  out NewActive: Integer; out ErrorMessage: string): Boolean;

implementation

uses
  sqlite3conn, sqldb, db;

resourcestring
  SDest2NotEnabled = 'Destination 2 is not turned on in this project.';
  SDest2SwitchBackFirst = 'Switch back to Destination 1 before turning Destination 2 off.';

procedure GetDestinationSlotKeyPairs(Pairs: TStrings);
var
  Index: Integer;
begin
  Pairs.Clear;
  Pairs.Add('propriedades.destino=propriedades.referencia1');
  Pairs.Add('Propriedades.TextoDestino=Propriedades.TextoConsulta1');
  Pairs.Add('short.title.destino=short.title.referencia1');
  Pairs.Add('description.text1=description.text2');
  Pairs.Add('direction.text1=direction.text2');
  Pairs.Add('dicstrong1=dicstrong2');
  Pairs.Add('dicmorfo1=dicmorfo2');
  Pairs.Add('usedefaultdict1=usedefaultdict2');
  Pairs.Add('moduletype.1=moduletype.2');
  Pairs.Add('modulepath.1=modulepath.2');
  Pairs.Add('propriedades.1=propriedades.2');
  Pairs.Add('moduletype.destino=moduletype.referencia1');
  Pairs.Add('modulepath.destino=modulepath.referencia1');
  Pairs.Add('fonte1.nome=fonte2.nome');
  Pairs.Add('fonte1.tamanho=fonte2.tamanho');
  Pairs.Add('fonte1.bold=fonte2.bold');
  for Index := Low(DEST_EXPORT_OPTION_KEYS) to High(DEST_EXPORT_OPTION_KEYS) do
    Pairs.Add(DEST_EXPORT_OPTION_KEYS[Index] + '=' +
      DEST_EXPORT_OPTION_KEYS[Index] + DEST_INACTIVE_SUFFIX);
  for Index := Low(DEST_GITHUB_OPTION_KEYS) to High(DEST_GITHUB_OPTION_KEYS) do
    Pairs.Add(DEST_GITHUB_OPTION_KEYS[Index] + '=' +
      DEST_GITHUB_OPTION_KEYS[Index] + DEST_INACTIVE_SUFFIX);
end;

function QuoteSQL(const Value: string): string;
begin
  Result := '''' + StringReplace(Value, '''', '''''', [rfReplaceAll]) + '''';
end;

type
  TSlotDatabase = class
  private
    FConnection: TSQLite3Connection;
    FTransaction: TSQLTransaction;
  public
    constructor Create(const FileName: string);
    destructor Destroy; override;
    procedure Exec(const SQL: string);
    function ReadInfo(const Key: string): string;
    procedure WriteInfo(const Key, Value: string);
    function HasColumn(const Column: string): Boolean;
    procedure Commit;
  end;

constructor TSlotDatabase.Create(const FileName: string);
begin
  inherited Create;
  if not FileExists(FileName) then
    raise Exception.CreateFmt('Project file not found: %s', [FileName]);
  FConnection := TSQLite3Connection.Create(nil);
  FTransaction := TSQLTransaction.Create(nil);
  FConnection.DatabaseName := FileName;
  FConnection.Transaction := FTransaction;
  FTransaction.DataBase := FConnection;
  FConnection.Open;
  FTransaction.StartTransaction;
end;

destructor TSlotDatabase.Destroy;
begin
  if Assigned(FTransaction) and FTransaction.Active then
    FTransaction.Rollback;
  if Assigned(FConnection) then
    FConnection.Close;
  FTransaction.Free;
  FConnection.Free;
  inherited Destroy;
end;

procedure TSlotDatabase.Exec(const SQL: string);
begin
  FConnection.ExecuteDirect(SQL);
end;

function TSlotDatabase.ReadInfo(const Key: string): string;
var
  Query: TSQLQuery;
begin
  Result := '';
  Query := TSQLQuery.Create(nil);
  try
    Query.DataBase := FConnection;
    Query.Transaction := FTransaction;
    Query.SQL.Text := 'select valor from info where id = :k';
    Query.Params.ParamByName('k').AsString := Key;
    Query.Open;
    if not Query.EOF then
      Result := Query.Fields[0].AsString;
    Query.Close;
  finally
    Query.Free;
  end;
end;

procedure TSlotDatabase.WriteInfo(const Key, Value: string);
begin
  Exec('insert or replace into info (id, valor) values (' + QuoteSQL(Key) +
    ', ' + QuoteSQL(Value) + ')');
end;

function TSlotDatabase.HasColumn(const Column: string): Boolean;
var
  Query: TSQLQuery;
begin
  Result := False;
  Query := TSQLQuery.Create(nil);
  try
    Query.DataBase := FConnection;
    Query.Transaction := FTransaction;
    Query.SQL.Text := 'pragma table_info(pares)';
    Query.Open;
    while not Query.EOF do
    begin
      if SameText(Query.FieldByName('name').AsString, Column) then
        Exit(True);
      Query.Next;
    end;
    Query.Close;
  finally
    Query.Free;
  end;
end;

procedure TSlotDatabase.Commit;
begin
  FTransaction.Commit;
end;

function ActiveFromValue(const Value: string): Integer;
begin
  if Trim(Value) = '2' then
    Result := 2
  else
    Result := 1;
end;

function SetDestination2InFile(const FileName: string; Enable: Boolean;
  out ErrorMessage: string): Boolean;
var
  Database: TSlotDatabase;
  Props: string;
begin
  Result := False;
  ErrorMessage := '';
  try
    Database := TSlotDatabase.Create(FileName);
    try
      if Enable then
      begin
        if not Database.HasColumn(DEST_INACTIVE_PAIRS_FIELD) then
          Database.Exec('alter table pares add column ' +
            DEST_INACTIVE_PAIRS_FIELD + ' text');
        if not Database.HasColumn(DEST_INACTIVE_STATUS_FIELD) then
          Database.Exec('alter table pares add column ' +
            DEST_INACTIVE_STATUS_FIELD + ' number');
        Database.Exec('update pares set ' + DEST_INACTIVE_STATUS_FIELD +
          ' = 0 where ' + DEST_INACTIVE_STATUS_FIELD + ' is null');
        { start Destination 2's module properties from what the Reference 1
          Bible already had, also under the older setting names }
        if Trim(Database.ReadInfo('propriedades.referencia1')) = '' then
        begin
          Props := Database.ReadInfo('Propriedades.TextoConsulta1');
          if Trim(Props) = '' then
            Props := Database.ReadInfo('propriedades.consulta1');
          if Trim(Props) = '' then
            Props := Database.ReadInfo('propriedades.2');
          if Trim(Props) <> '' then
            Database.WriteInfo('propriedades.referencia1', Props);
        end;
        Database.WriteInfo(DEST2_ENABLED_KEY, '1');
        if Database.ReadInfo(DEST_ACTIVE_KEY) = '' then
          Database.WriteInfo(DEST_ACTIVE_KEY, '1');
      end
      else
      begin
        if ActiveFromValue(Database.ReadInfo(DEST_ACTIVE_KEY)) = 2 then
        begin
          ErrorMessage := SDest2SwitchBackFirst;
          Exit;
        end;
        Database.WriteInfo(DEST2_ENABLED_KEY, '0');
      end;
      Database.Commit;
      Result := True;
    finally
      Database.Free;
    end;
  except
    on E: Exception do
    begin
      ErrorMessage := E.Message;
      Result := False;
    end;
  end;
end;

function SwitchActiveDestinationInFile(const FileName: string;
  out NewActive: Integer; out ErrorMessage: string): Boolean;
const
  TempKey = '__destination_slot_swap__';
var
  Database: TSlotDatabase;
  Pairs: TStringList;
  Index: Integer;
  ActiveKey, InactiveKey: string;
begin
  Result := False;
  ErrorMessage := '';
  NewActive := 1;
  try
    Database := TSlotDatabase.Create(FileName);
    Pairs := TStringList.Create;
    try
      if (Database.ReadInfo(DEST2_ENABLED_KEY) <> '1') or
         (not Database.HasColumn(DEST_INACTIVE_PAIRS_FIELD)) or
         (not Database.HasColumn(DEST_INACTIVE_STATUS_FIELD)) then
      begin
        ErrorMessage := SDest2NotEnabled;
        Exit;
      end;

      { SQLite evaluates every right-hand side from the row as it was before
        the update, so this swaps the two slots column by column. }
      Database.Exec('update pares set ' +
        'pare_texto_destino = pare_texto_consulta1, ' +
        'pare_texto_consulta1 = pare_texto_destino, ' +
        'pare_pares = ' + DEST_INACTIVE_PAIRS_FIELD + ', ' +
        DEST_INACTIVE_PAIRS_FIELD + ' = pare_pares, ' +
        'pare_situacao = coalesce(' + DEST_INACTIVE_STATUS_FIELD + ', 0), ' +
        DEST_INACTIVE_STATUS_FIELD + ' = coalesce(pare_situacao, 0)');

      GetDestinationSlotKeyPairs(Pairs);
      for Index := 0 to Pairs.Count - 1 do
      begin
        ActiveKey := Pairs.Names[Index];
        InactiveKey := Pairs.ValueFromIndex[Index];
        Database.Exec('update info set id = ' + QuoteSQL(TempKey) +
          ' where id = ' + QuoteSQL(ActiveKey));
        Database.Exec('update info set id = ' + QuoteSQL(ActiveKey) +
          ' where id = ' + QuoteSQL(InactiveKey));
        Database.Exec('update info set id = ' + QuoteSQL(InactiveKey) +
          ' where id = ' + QuoteSQL(TempKey));
      end;

      { the association memory is built from the active destination's links;
        a revision mismatch makes the program rebuild it on open }
      Database.WriteInfo('association.memory.built_revision', '0');

      if ActiveFromValue(Database.ReadInfo(DEST_ACTIVE_KEY)) = 2 then
        NewActive := 1
      else
        NewActive := 2;
      Database.WriteInfo(DEST_ACTIVE_KEY, IntToStr(NewActive));
      Database.Commit;
      Result := True;
    finally
      Pairs.Free;
      Database.Free;
    end;
  except
    on E: Exception do
    begin
      ErrorMessage := E.Message;
      Result := False;
    end;
  end;
end;

end.
