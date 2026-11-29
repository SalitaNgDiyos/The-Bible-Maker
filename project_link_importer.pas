{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }

unit project_link_importer;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Contnrs, ComCtrls, db, sqldb, sqlite3conn,
  LazUTF8, BibleScope, bible_versification, lxx_rahlfs_versification,
  destination_slots, verse_render_buffer, project_persistence,
  sqlite_database_copy, UnitPleaseWait;

type
  TLinkImportSourceInfo = record
    HasDestination2: Boolean;
    ActiveDestination: Integer;
    TokenizerVersion: Integer;
    Versification: TBibleVersification;
    Dest1Title: string;
    Dest2Title: string;
    Dest1LinkedCount: Integer;
    Dest2LinkedCount: Integer;
  end;

  TLinkImportOptions = record
    SourceProjectFile: string;
    SourceSlot: Integer;
    TargetSlot: Integer;
    CopyDestinationText: Boolean;
    CopyStatus: Boolean;
    OverwriteExistingLinks: Boolean;
    StartRef: string;
    EndRef: string;
  end;

  TLinkImportResult = record
    TotalInRange: Integer;
    CopiedCount: Integer;
    ExactCount: Integer;
    ReviewCount: Integer;
    SkippedEmptySource: Integer;
    SkippedExistingTarget: Integer;
    SkippedNoMatch: Integer;
    FailedCount: Integer;
    ReviewRefs: string;
    FailedRefs: string;
    ErrorMessage: string;
  end;

procedure ResolveSlotColumns(ActiveDest, Slot: Integer;
  out TextCol, PairsCol, StatusCol: string);

function TryParseRefId(const RefID: string;
  out Book, Chapter, VerseNum: Integer; out Suffix: string): Boolean;
function CompareRefIds(const A, B: string): Integer;
function IsRefInRange(const RefID, StartRef, EndRef: string): Boolean;
function CountParTags(const PairsXML: string): Integer;

function InspectLinkImportSource(const SourceFile: string;
  out Info: TLinkImportSourceInfo; out ErrorMessage: string): Boolean;

function RemapVerseAssociations(Buffer: TVerseRenderBuffer;
  SrcTokVer, DstTokVer: Integer;
  const SrcOrig, SrcDest, SrcPairs, DstOrig, DstDest: string;
  CopyDestText: Boolean; out RemappedPairs: string;
  out NeedsReview: Boolean; out ErrorMessage: string): Boolean;

function CopyProjectLinksToFile(const TargetFile, OutputFile: string;
  const Options: TLinkImportOptions; out Res: TLinkImportResult): Boolean;

function ImportProjectLinksIntoOpenProject(
  Persistence: TProjectPersistence;
  TargetActiveDest: Integer; TargetDest2Enabled: Boolean;
  TargetTokVer: Integer; const Options: TLinkImportOptions;
  ProgressBar: TProgressBar; out Res: TLinkImportResult): Boolean;

implementation

const
  STATUS_NEEDS_REVIEW = 2;

type
  TSQLite3ConnectionAccess = class(TSQLite3Connection);

  PSourceVerseRow = ^TSourceVerseRow;
  TSourceVerseRow = record
    RefId: string;
    AltRef: string;
    OrigText: string;
    DestText: string;
    PairsXML: string;
    Status: Integer;
  end;

  TSourceRowList = class
  private
    FRows: array of PSourceVerseRow;
    FByRefId: TFPHashList;
    FByAltRef: TFPHashList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const RefId, AltRef, OrigText, DestText, PairsXML: string;
      Status: Integer);
    function FindMatch(const RefId, AltRef: string): PSourceVerseRow;
  end;

procedure ResolveSlotColumns(ActiveDest, Slot: Integer;
  out TextCol, PairsCol, StatusCol: string);
var
  EffectiveActive: Integer;
begin
  if (ActiveDest <> 1) and (ActiveDest <> 2) then
    EffectiveActive := 1
  else
    EffectiveActive := ActiveDest;

  if Slot = EffectiveActive then
  begin
    TextCol := 'pare_texto_destino';
    PairsCol := 'pare_pares';
    StatusCol := 'pare_situacao';
  end
  else
  begin
    TextCol := 'pare_texto_consulta1';
    PairsCol := DEST_INACTIVE_PAIRS_FIELD;
    StatusCol := DEST_INACTIVE_STATUS_FIELD;
  end;
end;

function SplitVerseAndSuffix(const Token: string; out Num: Integer;
  out Suffix: string): Boolean;
var
  I: Integer;
  Digits: string;
begin
  Result := False;
  Num := 0;
  Suffix := '';
  if Token = '' then
    Exit;
  I := 1;
  while (I <= Length(Token)) and (Token[I] in ['0'..'9']) do
    Inc(I);
  if I = 1 then
    Exit;
  Digits := Copy(Token, 1, I - 1);
  if not TryStrToInt(Digits, Num) then
    Exit;
  Suffix := LowerCase(Copy(Token, I, MaxInt));
  Result := True;
end;

function TryParseRefId(const RefID: string;
  out Book, Chapter, VerseNum: Integer; out Suffix: string): Boolean;
var
  P1, P2: Integer;
  SBook, SChap, SVerse: string;
begin
  Result := False;
  Book := 0;
  Chapter := 0;
  VerseNum := 0;
  Suffix := '';
  P1 := Pos(',', RefID);
  if P1 <= 1 then
    Exit;
  P2 := PosEx(',', RefID, P1 + 1);
  if P2 <= P1 + 1 then
    Exit;
  SBook := Trim(Copy(RefID, 1, P1 - 1));
  SChap := Trim(Copy(RefID, P1 + 1, P2 - P1 - 1));
  SVerse := Trim(Copy(RefID, P2 + 1, MaxInt));
  if not TryStrToInt(SBook, Book) then
    Exit;
  if not TryStrToInt(SChap, Chapter) then
    Exit;
  if not SplitVerseAndSuffix(SVerse, VerseNum, Suffix) then
    Exit;
  Result := True;
end;

function CompareRefIds(const A, B: string): Integer;
var
  AB, AC, AV, BB, BC, BV: Integer;
  ASuf, BSuf: string;
begin
  if not TryParseRefId(A, AB, AC, AV, ASuf) or
     not TryParseRefId(B, BB, BC, BV, BSuf) then
    Exit(CompareStr(A, B));

  if AB <> BB then
  begin
    if AB < BB then Exit(-1) else Exit(1);
  end;
  if AC <> BC then
  begin
    if AC < BC then Exit(-1) else Exit(1);
  end;
  if AV <> BV then
  begin
    if AV < BV then Exit(-1) else Exit(1);
  end;
  Result := CompareStr(ASuf, BSuf);
end;

function IsRefInRange(const RefID, StartRef, EndRef: string): Boolean;
var
  B, C, V: Integer;
  Suf: string;
begin
  if not TryParseRefId(RefID, B, C, V, Suf) then
    Exit(False);
  if (Trim(StartRef) <> '') and (CompareRefIds(RefID, Trim(StartRef)) < 0) then
    Exit(False);
  if (Trim(EndRef) <> '') and (CompareRefIds(RefID, Trim(EndRef)) > 0) then
    Exit(False);
  Result := True;
end;

function CountParTags(const PairsXML: string): Integer;
var
  Lower: string;
  Idx: Integer;
begin
  Result := 0;
  if PairsXML = '' then
    Exit;
  Lower := LowerCase(PairsXML);
  Idx := Pos('<par ', Lower);
  while Idx > 0 do
  begin
    Inc(Result);
    Idx := PosEx('<par ', Lower, Idx + 5);
  end;
end;

{ TSourceRowList }

constructor TSourceRowList.Create;
begin
  inherited Create;
  FByRefId := TFPHashList.Create;
  FByAltRef := TFPHashList.Create;
end;

destructor TSourceRowList.Destroy;
var
  I: Integer;
begin
  FByAltRef.Free;
  FByRefId.Free;
  for I := 0 to High(FRows) do
    Dispose(FRows[I]);
  SetLength(FRows, 0);
  inherited Destroy;
end;

procedure TSourceRowList.Add(const RefId, AltRef, OrigText, DestText,
  PairsXML: string; Status: Integer);
var
  Idx: Integer;
  Item: PSourceVerseRow;
begin
  New(Item);
  Item^.RefId := RefId;
  Item^.AltRef := AltRef;
  Item^.OrigText := OrigText;
  Item^.DestText := DestText;
  Item^.PairsXML := PairsXML;
  Item^.Status := Status;
  Idx := Length(FRows);
  SetLength(FRows, Idx + 1);
  FRows[Idx] := Item;
  if RefId <> '' then
    FByRefId.Add(RefId, Item);
  if (AltRef <> '') and (FByAltRef.Find(AltRef) = nil) then
    FByAltRef.Add(AltRef, Item);
end;

function TSourceRowList.FindMatch(const RefId, AltRef: string): PSourceVerseRow;
begin
  Result := nil;
  if RefId <> '' then
    Result := PSourceVerseRow(FByRefId.Find(RefId));
  if (Result = nil) and (AltRef <> '') then
    Result := PSourceVerseRow(FByRefId.Find(AltRef));
  if (Result = nil) and (RefId <> '') then
    Result := PSourceVerseRow(FByAltRef.Find(RefId));
  if (Result = nil) and (AltRef <> '') then
    Result := PSourceVerseRow(FByAltRef.Find(AltRef));
end;

function OpenReadOnlyProjectConnection(const FileName: string;
  out Conn: TSQLite3Connection; out Trans: TSQLTransaction;
  out ErrorMessage: string): Boolean;
begin
  Result := False;
  ErrorMessage := '';
  Conn := nil;
  Trans := nil;
  if not FileExists(FileName) then
  begin
    ErrorMessage := 'Project file not found: ' + FileName;
    Exit;
  end;
  Trans := TSQLTransaction.Create(nil);
  Conn := TSQLite3Connection.Create(nil);
  try
    Conn.DatabaseName := FileName;
    Conn.CharSet := 'UTF8';
    Conn.OpenFlags := [sofReadOnly];
    Conn.Transaction := Trans;
    Conn.Open;
    TSQLite3ConnectionAccess(Conn).execsql('pragma query_only = on');
    TSQLite3ConnectionAccess(Conn).execsql('pragma busy_timeout = 500');
    Result := True;
  except
    on E: Exception do
    begin
      ErrorMessage := E.Message;
      try
        if Assigned(Trans) and Trans.Active then Trans.Rollback;
      except
      end;
      try
        if Assigned(Conn) and Conn.Connected then Conn.Close;
      except
      end;
      FreeAndNil(Conn);
      FreeAndNil(Trans);
    end;
  end;
end;

function ReadInfoValueFromQuery(Q: TSQLQuery; const Key: string;
  const DefaultVal: string = ''): string;
begin
  Result := DefaultVal;
  Q.Close;
  Q.SQL.Text := 'select valor from info where id = :id';
  Q.Params.ParamByName('id').AsString := Key;
  Q.Open;
  if not Q.EOF then
    Result := Q.Fields[0].AsUTF8String;
  Q.Close;
end;

function TableHasColumn(Q: TSQLQuery; const TableName, ColName: string): Boolean;
begin
  Result := False;
  Q.Close;
  Q.SQL.Text := 'pragma table_info(' + TableName + ')';
  Q.Open;
  while not Q.EOF do
  begin
    if SameText(Q.FieldByName('name').AsUTF8String, ColName) then
    begin
      Result := True;
      Break;
    end;
    Q.Next;
  end;
  Q.Close;
end;

function ExtractShortTitleFromProps(const PropsText: string): string;
var
  Lines: TStringList;
  I: Integer;
  Line: string;
begin
  Result := '';
  if Trim(PropsText) = '' then
    Exit;
  Lines := TStringList.Create;
  try
    Lines.Text := PropsText;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if AnsiStartsText('short.title=', Line) then
      begin
        Result := Trim(Copy(Line, Length('short.title=') + 1, MaxInt));
        Exit;
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function InspectLinkImportSource(const SourceFile: string;
  out Info: TLinkImportSourceInfo; out ErrorMessage: string): Boolean;
var
  Expanded: string;
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  Q: TSQLQuery;
  CountActive, CountInactive: Integer;
  TitleA, TitleB: string;
begin
  Result := False;
  Info := Default(TLinkImportSourceInfo);
  Info.ActiveDestination := 1;
  Info.TokenizerVersion := 1;
  ErrorMessage := '';

  Expanded := Trim(SourceFile);
  if Expanded = '' then
  begin
    ErrorMessage := 'No project file selected.';
    Exit;
  end;
  Expanded := ExpandFileName(Expanded);
  if not OpenReadOnlyProjectConnection(Expanded, Conn, Trans, ErrorMessage) then
    Exit;

  Q := TSQLQuery.Create(nil);
  try
    try
      Q.DataBase := Conn;
      Q.Transaction := Trans;
      Q.SQL.Text :=
        'select count(*) from sqlite_master where type = ''table'' ' +
        'and name in (''pares'', ''info'')';
      Q.Open;
      if Q.EOF or (Q.Fields[0].AsInteger < 2) then
      begin
        ErrorMessage := 'This file is not a valid TBM / iBiblia project.';
        Exit;
      end;
      Q.Close;

      Info.HasDestination2 :=
        (ReadInfoValueFromQuery(Q, DEST2_ENABLED_KEY, '0') = '1') and
        TableHasColumn(Q, 'pares', DEST_INACTIVE_PAIRS_FIELD);
      Info.ActiveDestination :=
        StrToIntDef(ReadInfoValueFromQuery(Q, DEST_ACTIVE_KEY, '1'), 1);
      if not Info.HasDestination2 or
         ((Info.ActiveDestination <> 1) and (Info.ActiveDestination <> 2)) then
        Info.ActiveDestination := 1;
      Info.TokenizerVersion :=
        StrToIntDef(ReadInfoValueFromQuery(Q, 'tokenizer_version', '1'), 1);
      Info.Versification :=
        VersificationFromConfig(ReadInfoValueFromQuery(Q, PROJECT_VERSIFICATION_CONFIG_KEY));

      TitleA := ExtractShortTitleFromProps(
        ReadInfoValueFromQuery(Q, 'propriedades.destino'));
      if TitleA = '' then
        TitleA := Trim(ReadInfoValueFromQuery(Q, 'description.text1'));
      TitleB := ExtractShortTitleFromProps(
        ReadInfoValueFromQuery(Q, 'propriedades.referencia1'));
      if TitleB = '' then
        TitleB := Trim(ReadInfoValueFromQuery(Q, 'description.text2'));

      Q.SQL.Text :=
        'select count(*) from pares where trim(coalesce(pare_pares, '''')) <> ''''';
      Q.Open;
      CountActive := Q.Fields[0].AsInteger;
      Q.Close;

      CountInactive := 0;
      if TableHasColumn(Q, 'pares', DEST_INACTIVE_PAIRS_FIELD) then
      begin
        Q.SQL.Text := 'select count(*) from pares where trim(coalesce(' +
          DEST_INACTIVE_PAIRS_FIELD + ', '''')) <> ''''';
        Q.Open;
        CountInactive := Q.Fields[0].AsInteger;
        Q.Close;
      end;

      if Info.ActiveDestination = 2 then
      begin
        Info.Dest1Title := TitleB;
        Info.Dest2Title := TitleA;
        Info.Dest1LinkedCount := CountInactive;
        Info.Dest2LinkedCount := CountActive;
      end
      else
      begin
        Info.Dest1Title := TitleA;
        Info.Dest2Title := TitleB;
        Info.Dest1LinkedCount := CountActive;
        Info.Dest2LinkedCount := CountInactive;
      end;
      Result := True;
    except
      on E: Exception do
        ErrorMessage := E.Message;
    end;
  finally
    try
      if Trans.Active then Trans.Rollback;
    except
    end;
    try
      if Conn.Connected then Conn.Close;
    except
    end;
    Q.Free;
    Conn.Transaction := nil;
    Conn.Free;
    Trans.Free;
  end;
end;

function RemapVerseAssociations(Buffer: TVerseRenderBuffer;
  SrcTokVer, DstTokVer: Integer;
  const SrcOrig, SrcDest, SrcPairs, DstOrig, DstDest: string;
  CopyDestText: Boolean; out RemappedPairs: string;
  out NeedsReview: Boolean; out ErrorMessage: string): Boolean;
var
  OldCount, NewCount: Integer;
  FinalDest: string;
begin
  Result := False;
  RemappedPairs := '';
  NeedsReview := False;
  ErrorMessage := '';

  OldCount := CountParTags(SrcPairs);
  if (OldCount = 0) and (Trim(SrcPairs) = '') then
  begin
    Result := True;
    Exit;
  end;

  try
    Buffer.SetTokenizerVersion(SrcTokVer);
    Buffer.LoadPair(SrcOrig, SrcDest, SrcPairs);

    if SrcTokVer <> DstTokVer then
    begin
      Buffer.SetTokenizerVersion(DstTokVer);
      Buffer.DestinationVerse.RetokenizePreservingAssociations;
      Buffer.SourceVerse.RetokenizePreservingAssociations;
    end;

    if SrcOrig <> DstOrig then
      Buffer.SourceVerse.ChangeText(DstOrig);

    if CopyDestText then
      FinalDest := SrcDest
    else
    begin
      FinalDest := DstDest;
      if SrcDest <> DstDest then
        Buffer.DestinationVerse.ChangeText(DstDest);
    end;

    RemappedPairs := Buffer.SourceVerse.Pairs;
    { Round-trip validate against the exact destination texts so broken index
      references are caught before saving. }
    Buffer.SetTokenizerVersion(DstTokVer);
    Buffer.LoadPair(DstOrig, FinalDest, RemappedPairs);

    NewCount := CountParTags(RemappedPairs);
    NeedsReview := (NewCount <> OldCount) or ((OldCount > 0) and (NewCount = 0));
    Result := True;
  except
    on E: Exception do
    begin
      RemappedPairs := '';
      NeedsReview := True;
      ErrorMessage := E.Message;
    end;
  end;
end;

function SafeFieldUTF8(F: TField): string;
begin
  if (F = nil) or F.IsNull then
    Result := ''
  else
    Result := F.AsUTF8String;
end;

function SafeFieldInt(F: TField; DefaultVal: Integer = 0): Integer;
begin
  if (F = nil) or F.IsNull then
    Result := DefaultVal
  else
    Result := F.AsInteger;
end;

function LoadSourceRows(const Options: TLinkImportOptions;
  out SourceInfo: TLinkImportSourceInfo; out Rows: TSourceRowList;
  out ErrorMessage: string): Boolean;
var
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  Q: TSQLQuery;
  TextCol, PairsCol, StatusCol, SelectSQL, AltRefVal: string;
  HasAltRef: Boolean;
begin
  Result := False;
  Rows := nil;
  if not InspectLinkImportSource(Options.SourceProjectFile, SourceInfo, ErrorMessage) then
    Exit;
  if (Options.SourceSlot = 2) and not SourceInfo.HasDestination2 then
  begin
    ErrorMessage := 'The source project does not have Destination 2 enabled.';
    Exit;
  end;

  ResolveSlotColumns(SourceInfo.ActiveDestination, Options.SourceSlot,
    TextCol, PairsCol, StatusCol);

  if not OpenReadOnlyProjectConnection(ExpandFileName(Options.SourceProjectFile),
       Conn, Trans, ErrorMessage) then
    Exit;

  Rows := TSourceRowList.Create;
  Q := TSQLQuery.Create(nil);
  try
    try
      Q.DataBase := Conn;
      Q.Transaction := Trans;
      HasAltRef := TableHasColumn(Q, 'pares', 'pare_ref');
      { Select bare TEXT columns (never wrap in coalesce) so FPC maps them to
        ftMemo instead of fixed-width ftString and avoids 1020-byte truncation. }
      SelectSQL := 'select pare_id, pare_texto_origem, ' +
        TextCol + ', ' + PairsCol + ', ' + StatusCol;
      if HasAltRef then
        SelectSQL := SelectSQL + ', pare_ref';
      SelectSQL := SelectSQL + ' from pares ' +
        'where trim(coalesce(' + PairsCol + ', '''')) <> ''''';
      Q.SQL.Text := SelectSQL;
      Q.Open;
      while not Q.EOF do
      begin
        if HasAltRef then
          AltRefVal := Trim(SafeFieldUTF8(Q.Fields[5]))
        else
          AltRefVal := '';
        Rows.Add(
          Trim(SafeFieldUTF8(Q.Fields[0])),
          AltRefVal,
          SafeFieldUTF8(Q.Fields[1]),
          SafeFieldUTF8(Q.Fields[2]),
          SafeFieldUTF8(Q.Fields[3]),
          SafeFieldInt(Q.Fields[4], 0));
        Q.Next;
      end;
      Q.Close;
      Result := True;
    except
      on E: Exception do
      begin
        ErrorMessage := E.Message;
        FreeAndNil(Rows);
      end;
    end;
  finally
    try
      if Trans.Active then Trans.Rollback;
    except
    end;
    try
      if Conn.Connected then Conn.Close;
    except
    end;
    Q.Free;
    Conn.Transaction := nil;
    Conn.Free;
    Trans.Free;
  end;
end;

procedure AppendRefListItem(var ListText: string; const RefId: string;
  var Count: Integer);
begin
  Inc(Count);
  if Count <= 12 then
  begin
    if ListText <> '' then
      ListText := ListText + ', ';
    ListText := ListText + RefId;
  end;
end;

function CopyProjectLinksToFile(const TargetFile, OutputFile: string;
  const Options: TLinkImportOptions; out Res: TLinkImportResult): Boolean;
var
  SrcInfo: TLinkImportSourceInfo;
  SrcRows: TSourceRowList;
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  SelQ, UpdQ, InfoQ: TSQLQuery;
  TargetDest2Enabled, HasAltRef, NeedsReview: Boolean;
  TargetActiveDest, TargetTokVer, FinalStatus: Integer;
  TargetTextCol, TargetPairsCol, TargetStatusCol: string;
  RefId, AltRef, DstOrig, DstDest, DstPairs, RemappedPairs, ErrMsg: string;
  SrcRow: PSourceVerseRow;
  Buffer: TVerseRenderBuffer;
begin
  Result := False;
  Res := Default(TLinkImportResult);

  if SamePhysicalFile(TargetFile, OutputFile) or
     SamePhysicalFile(Options.SourceProjectFile, OutputFile) then
  begin
    Res.ErrorMessage := 'Output file must differ from the source and target files.';
    Exit;
  end;

  if not LoadSourceRows(Options, SrcInfo, SrcRows, Res.ErrorMessage) then
    Exit;

  Buffer := nil;
  Conn := nil;
  Trans := nil;
  SelQ := nil;
  UpdQ := nil;
  InfoQ := nil;
  try
    CopySQLiteDatabase(TargetFile, OutputFile, False);
    try
      Conn := TSQLite3Connection.Create(nil);
      Trans := TSQLTransaction.Create(nil);
      Conn.DatabaseName := OutputFile;
      Conn.CharSet := 'UTF8';
      Conn.Transaction := Trans;
      Conn.Open;
      Trans.StartTransaction;

      InfoQ := TSQLQuery.Create(nil);
      InfoQ.DataBase := Conn;
      InfoQ.Transaction := Trans;
      TargetDest2Enabled :=
        (ReadInfoValueFromQuery(InfoQ, DEST2_ENABLED_KEY, '0') = '1') and
        TableHasColumn(InfoQ, 'pares', DEST_INACTIVE_PAIRS_FIELD);
      TargetActiveDest :=
        StrToIntDef(ReadInfoValueFromQuery(InfoQ, DEST_ACTIVE_KEY, '1'), 1);
      if not TargetDest2Enabled or
         ((TargetActiveDest <> 1) and (TargetActiveDest <> 2)) then
        TargetActiveDest := 1;
      TargetTokVer :=
        StrToIntDef(ReadInfoValueFromQuery(InfoQ, 'tokenizer_version', '1'), 1);

      if (Options.TargetSlot = 2) and not TargetDest2Enabled then
      begin
        Res.ErrorMessage := 'Target project does not have Destination 2 enabled.';
        Trans.Rollback;
        Exit(False);
      end;

      ResolveSlotColumns(TargetActiveDest, Options.TargetSlot,
        TargetTextCol, TargetPairsCol, TargetStatusCol);

      SelQ := TSQLQuery.Create(nil);
      SelQ.DataBase := Conn;
      SelQ.Transaction := Trans;
      HasAltRef := TableHasColumn(SelQ, 'pares', 'pare_ref');
      { Bare TEXT columns avoid FPC ftString 1020-byte truncation. }
      SelQ.SQL.Text := 'select pare_id, pare_texto_origem, ' +
        TargetTextCol + ', ' + TargetPairsCol +
        IfThen(HasAltRef, ', pare_ref', '') +
        ' from pares order by rowid';

      UpdQ := TSQLQuery.Create(nil);
      UpdQ.DataBase := Conn;
      UpdQ.Transaction := Trans;
      UpdQ.SQL.Text := 'update pares set ' + TargetPairsCol + ' = :pairs' +
        IfThen(Options.CopyDestinationText, ', ' + TargetTextCol + ' = :dest', '') +
        IfThen(Options.CopyStatus, ', ' + TargetStatusCol + ' = :status', '') +
        ' where pare_id = :id';
      UpdQ.Prepare;

      Buffer := TVerseRenderBuffer.Create;
      SelQ.Open;
      while not SelQ.EOF do
      begin
        RefId := Trim(SafeFieldUTF8(SelQ.Fields[0]));
        if IsRefInRange(RefId, Options.StartRef, Options.EndRef) then
        begin
          Inc(Res.TotalInRange);
          DstOrig := SafeFieldUTF8(SelQ.Fields[1]);
          DstDest := SafeFieldUTF8(SelQ.Fields[2]);
          DstPairs := SafeFieldUTF8(SelQ.Fields[3]);
          if HasAltRef then
            AltRef := Trim(SafeFieldUTF8(SelQ.Fields[4]))
          else
            AltRef := '';

          if not Options.OverwriteExistingLinks and (Trim(DstPairs) <> '') then
            Inc(Res.SkippedExistingTarget)
          else
          begin
            SrcRow := SrcRows.FindMatch(RefId, AltRef);
            if SrcRow = nil then
              Inc(Res.SkippedNoMatch)
            else if Trim(SrcRow^.PairsXML) = '' then
              Inc(Res.SkippedEmptySource)
            else if RemapVerseAssociations(Buffer,
                SrcInfo.TokenizerVersion, TargetTokVer,
                SrcRow^.OrigText, SrcRow^.DestText, SrcRow^.PairsXML,
                DstOrig, DstDest, Options.CopyDestinationText,
                RemappedPairs, NeedsReview, ErrMsg) then
            begin
              UpdQ.Params.ParamByName('pairs').AsUTF8String := RemappedPairs;
              if Options.CopyDestinationText then
                UpdQ.Params.ParamByName('dest').AsUTF8String := SrcRow^.DestText;
              if Options.CopyStatus then
              begin
                if NeedsReview then
                  FinalStatus := STATUS_NEEDS_REVIEW
                else
                  FinalStatus := SrcRow^.Status;
                UpdQ.Params.ParamByName('status').AsInteger := FinalStatus;
              end;
              UpdQ.Params.ParamByName('id').AsUTF8String := RefId;
              UpdQ.ExecSQL;

              Inc(Res.CopiedCount);
              if NeedsReview then
                AppendRefListItem(Res.ReviewRefs, RefId, Res.ReviewCount)
              else
                Inc(Res.ExactCount);
            end
            else
              AppendRefListItem(Res.FailedRefs, RefId, Res.FailedCount);
          end;
        end;
        SelQ.Next;
      end;
      SelQ.Close;

      if (Res.CopiedCount > 0) and (Options.TargetSlot = TargetActiveDest) then
      begin
        InfoQ.Close;
        InfoQ.SQL.Text :=
          'insert or replace into info (id, valor) values (''association.memory.built_revision'', ''0'')';
        InfoQ.ExecSQL;
      end;

      Trans.Commit;
      Result := True;
    except
      on E: Exception do
      begin
        Res.ErrorMessage := E.Message;
        if Assigned(Trans) and Trans.Active then
          Trans.Rollback;
        DeleteSQLiteFiles(OutputFile);
      end;
    end;
  finally
    Buffer.Free;
    UpdQ.Free;
    SelQ.Free;
    InfoQ.Free;
    if Assigned(Conn) then
    begin
      if Conn.Connected then Conn.Close;
      Conn.Transaction := nil;
      Conn.Free;
    end;
    Trans.Free;
    SrcRows.Free;
  end;
end;

function ImportProjectLinksIntoOpenProject(
  Persistence: TProjectPersistence;
  TargetActiveDest: Integer; TargetDest2Enabled: Boolean;
  TargetTokVer: Integer; const Options: TLinkImportOptions;
  ProgressBar: TProgressBar; out Res: TLinkImportResult): Boolean;
var
  SrcInfo: TLinkImportSourceInfo;
  SrcRows: TSourceRowList;
  Buffer: TVerseRenderBuffer;
  TargetTextCol, TargetPairsCol, TargetStatusCol: string;
  HasAltRef, NeedsReview: Boolean;
  RefId, AltRef, DstOrig, DstDest, DstPairs, RemappedPairs, ErrMsg: string;
  SrcRow: PSourceVerseRow;
  SavedRef: string;
  ControlsWereDisabled: Boolean;
  BeforeScrollHandler, AfterScrollHandler: TDataSetNotifyEvent;
  FinalStatus, RowStep: Integer;
  LastPulse: QWord;
begin
  Result := False;
  Res := Default(TLinkImportResult);

  if not Assigned(Persistence) or not Assigned(Persistence.PairsTable) then
  begin
    Res.ErrorMessage := 'No open project is available.';
    Exit;
  end;
  if (Options.TargetSlot = 2) and not TargetDest2Enabled then
  begin
    Res.ErrorMessage := 'Destination 2 is not enabled in the current project.';
    Exit;
  end;
  if not LoadSourceRows(Options, SrcInfo, SrcRows, Res.ErrorMessage) then
    Exit;

  ResolveSlotColumns(TargetActiveDest, Options.TargetSlot,
    TargetTextCol, TargetPairsCol, TargetStatusCol);
  HasAltRef := Assigned(Persistence.PairsTable.FindField('pare_ref'));

  Buffer := TVerseRenderBuffer.Create;
  SavedRef := Persistence.CurrentPairId;
  ControlsWereDisabled := Persistence.PairsTable.ControlsDisabled;
  BeforeScrollHandler := Persistence.PairsTable.BeforeScroll;
  AfterScrollHandler := Persistence.PairsTable.AfterScroll;
  if not ControlsWereDisabled then
    Persistence.PairsTable.DisableControls;
  Persistence.PairsTable.BeforeScroll := nil;
  Persistence.PairsTable.AfterScroll := nil;
  try
    if Assigned(ProgressBar) then
    begin
      ProgressBar.Style := pbstNormal;
      ProgressBar.Min := 0;
      ProgressBar.Max := Persistence.PairsTable.RecordCount;
      ProgressBar.Position := 0;
      ProgressBar.Visible := True;
    end;
    LastPulse := GetTickCount64;
    RowStep := 0;

    Persistence.First;
    while not Persistence.EOF do
    begin
      Inc(RowStep);
      RefId := Trim(Persistence.CurrentPairId);
      if IsRefInRange(RefId, Options.StartRef, Options.EndRef) then
      begin
        Inc(Res.TotalInRange);
        if HasAltRef then
          AltRef := Trim(Persistence.CurrentFieldAsString('pare_ref'))
        else
          AltRef := '';
        DstOrig := Persistence.CurrentFieldAsString('pare_texto_origem');
        DstDest := Persistence.CurrentFieldAsString(TargetTextCol);
        DstPairs := Persistence.CurrentFieldAsString(TargetPairsCol);

        if not Options.OverwriteExistingLinks and (Trim(DstPairs) <> '') then
          Inc(Res.SkippedExistingTarget)
        else
        begin
          SrcRow := SrcRows.FindMatch(RefId, AltRef);
          if SrcRow = nil then
            Inc(Res.SkippedNoMatch)
          else if Trim(SrcRow^.PairsXML) = '' then
            Inc(Res.SkippedEmptySource)
          else if RemapVerseAssociations(Buffer,
              SrcInfo.TokenizerVersion, TargetTokVer,
              SrcRow^.OrigText, SrcRow^.DestText, SrcRow^.PairsXML,
              DstOrig, DstDest, Options.CopyDestinationText,
              RemappedPairs, NeedsReview, ErrMsg) then
          begin
            if Options.CopyDestinationText then
              Persistence.SetCurrentFieldAsString(TargetTextCol, SrcRow^.DestText);
            Persistence.SetCurrentFieldAsString(TargetPairsCol, RemappedPairs);
            if Options.CopyStatus then
            begin
              if NeedsReview then
                FinalStatus := STATUS_NEEDS_REVIEW
              else
                FinalStatus := SrcRow^.Status;
              Persistence.SetCurrentFieldAsInteger(TargetStatusCol, FinalStatus);
            end;
            Persistence.PostCurrentEdit;

            Inc(Res.CopiedCount);
            if NeedsReview then
              AppendRefListItem(Res.ReviewRefs, RefId, Res.ReviewCount)
            else
              Inc(Res.ExactCount);
          end
          else
            AppendRefListItem(Res.FailedRefs, RefId, Res.FailedCount);
        end;
      end;

      if Assigned(ProgressBar) and
         ((RowStep mod 25 = 0) or (GetTickCount64 - LastPulse >= 75)) then
      begin
        ProgressBar.Position := RowStep;
        TFormPleaseWait.PumpProgressPaintMessages(ProgressBar);
        LastPulse := GetTickCount64;
      end;
      Persistence.Next;
    end;
    Result := True;
  finally
    if not SavedRef.IsEmpty then
      Persistence.LocateReference(SavedRef);
    Persistence.PairsTable.BeforeScroll := BeforeScrollHandler;
    Persistence.PairsTable.AfterScroll := AfterScrollHandler;
    if not ControlsWereDisabled then
      Persistence.PairsTable.EnableControls;
    Buffer.Free;
    SrcRows.Free;
  end;
end;

end.
