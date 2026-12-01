// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright (C) 2026 Edmund P. Valdez

unit project_lxx_converter;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, BibleScope;

{ Saves a copy of a KJV project laid out in an LXX versification profile
  (Rahlfs, Swete, Brenton ...): every verse of the profile in its order,
  filled from the KJV verse it matches. }
function ConvertProjectToLXX(
  const SourceFileName, DestinationFileName: string;
  Versification: TBibleVersification;
  out TotalRahlfsVerses, MatchedVerses, PreservedNTVerses, JoinedVerses: Integer;
  out ErrorMessage: string): Boolean;
function ConvertProjectToLXXRahlfs(
  const SourceFileName, DestinationFileName: string;
  out TotalRahlfsVerses, MatchedVerses, PreservedNTVerses, JoinedVerses: Integer;
  out ErrorMessage: string): Boolean;

implementation

uses
  Contnrs, DB, sqlite3conn, sqldb, LazUTF8, bible_versification,
  lxx_rahlfs_versification, sqlite_database_copy;

resourcestring
  SConverterSourceMissing = 'Source project file does not exist: %s';
  SConverterSameFile = 'The converted copy must use a different file name from the original project.';
  SConverterMissingColumns = 'The project database is missing pare_id or pare_ref columns.';
  SConverterRenameFailed = 'Could not finalize the converted project file: %s';

function ConvertProjectToLXXRahlfs(
  const SourceFileName, DestinationFileName: string;
  out TotalRahlfsVerses, MatchedVerses, PreservedNTVerses, JoinedVerses: Integer;
  out ErrorMessage: string): Boolean;
begin
  Result := ConvertProjectToLXX(SourceFileName, DestinationFileName, bvLXXRahlfs,
    TotalRahlfsVerses, MatchedVerses, PreservedNTVerses, JoinedVerses,
    ErrorMessage);
end;

function ConvertProjectToLXX(
  const SourceFileName, DestinationFileName: string;
  Versification: TBibleVersification;
  out TotalRahlfsVerses, MatchedVerses, PreservedNTVerses, JoinedVerses: Integer;
  out ErrorMessage: string): Boolean;
type
  TRowCells = array of string;
var
  StagingFile: string;
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  Qry, InsertQry: TSQLQuery;
  ColNames: array of string;
  ColIsInt: array of Boolean;
  IdxId, IdxRef, ColCount, I, BookID, RowCount: Integer;
  OldRows: array of TRowCells;
  OldRowsById: TFPHashList;
  NTRowIndexes, ExtraRowIndexes: array of Integer;
  Pid, RahlfsID, KjvID, ColListSql, ParamListSql, ColType: string;
  Parts: TStringArray;
  Enum: TBibleReferenceEnumerator;
  OldMarker, NewMarker: string;
  RawPtr: Pointer;
  SourceIdx: PtrUInt;
  MatchedRow: TRowCells;
  NewRows: array of TRowCells;
  NewIds, NewKjv: array of string;
  NewPart: array of Boolean;
  OldTarget: array of Integer;     // old row -> new row that holds it, -1
  MainOf: TFPHashList;             // KJV reference -> 1 + new row of its main verse
  N, J, B, C, V, LastTarget: Integer;
  IsText: array of Boolean;

  procedure ClearTableIfExists(const TableName: string);
  var
    HasTable: Boolean;
  begin
    Qry.Close;
    Qry.SQL.Text := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = :name';
    Qry.Params.ParamByName('name').AsUTF8String := TableName;
    Qry.Open;
    HasTable := not Qry.EOF;
    Qry.Close;
    if HasTable then
      Conn.ExecuteDirect('DELETE FROM ' + TableName);
  end;

  procedure BindRowAndExec(const Cells: TRowCells);
  var
    ColIdx: Integer;
  begin
    for ColIdx := 0 to ColCount - 1 do
    begin
      if ColIsInt[ColIdx] then
        InsertQry.Params[ColIdx].AsInteger := StrToIntDef(Cells[ColIdx], 0)
      else
        InsertQry.Params[ColIdx].AsUTF8String := Cells[ColIdx];
    end;
    InsertQry.ExecSQL;
  end;

  procedure BindEmptyRahlfsAndExec(const ARahlfsID, AKjvID: string);
  var
    ColIdx: Integer;
  begin
    for ColIdx := 0 to ColCount - 1 do
    begin
      if ColIdx = IdxId then
        InsertQry.Params[ColIdx].AsUTF8String := ARahlfsID
      else if ColIdx = IdxRef then
        InsertQry.Params[ColIdx].AsUTF8String := AKjvID
      else if ColIsInt[ColIdx] then
        InsertQry.Params[ColIdx].AsInteger := 0
      else
        InsertQry.Params[ColIdx].AsUTF8String := '';
    end;
    InsertQry.ExecSQL;
  end;

begin
  TotalRahlfsVerses := 0;
  MatchedVerses := 0;
  PreservedNTVerses := 0;
  ErrorMessage := '';
  Result := False;

  if not FileExists(SourceFileName) then
  begin
    ErrorMessage := Format(SConverterSourceMissing, [SourceFileName]);
    Exit;
  end;
  if SamePhysicalFile(SourceFileName, DestinationFileName) then
  begin
    ErrorMessage := SConverterSameFile;
    Exit;
  end;

  StagingFile := DestinationFileName + '.converting-lxx';
  Conn := nil;
  Trans := nil;
  Qry := nil;
  InsertQry := nil;
  OldRowsById := nil;
  Enum := nil;

  JoinedVerses := 0;
  MainOf := nil;
  DeleteSQLiteFiles(StagingFile);
  try
    try
      CopySQLiteDatabase(SourceFileName, StagingFile, False);

      Conn := TSQLite3Connection.Create(nil);
      Trans := TSQLTransaction.Create(nil);
      Qry := TSQLQuery.Create(nil);
      InsertQry := TSQLQuery.Create(nil);
      OldRowsById := TFPHashList.Create;

      Conn.Transaction := Trans;
      Conn.DatabaseName := StagingFile;
      Conn.CharSet := 'UTF8';
      Conn.Open;
      Qry.DataBase := Conn;
      Qry.Transaction := Trans;
      InsertQry.DataBase := Conn;
      InsertQry.Transaction := Trans;

      Trans.StartTransaction;

      { Inspect pares schema dynamically to preserve Destination 2 and any extra columns. }
      Qry.SQL.Text := 'PRAGMA table_info(pares)';
      Qry.Open;
      ColCount := 0;
      IdxId := -1;
      IdxRef := -1;
      while not Qry.EOF do
      begin
        SetLength(ColNames, ColCount + 1);
        SetLength(ColIsInt, ColCount + 1);
        ColNames[ColCount] := Qry.FieldByName('name').AsString;
        ColType := UpperCase(Qry.FieldByName('type').AsString);
        ColIsInt[ColCount] := (Pos('situacao', LowerCase(ColNames[ColCount])) > 0) or
          (Pos('INT', ColType) > 0) or (Pos('NUMBER', ColType) > 0);
        if SameText(ColNames[ColCount], 'pare_id') then
          IdxId := ColCount
        else if SameText(ColNames[ColCount], 'pare_ref') then
          IdxRef := ColCount;
        Inc(ColCount);
        Qry.Next;
      end;
      Qry.Close;

      if (IdxId < 0) or (IdxRef < 0) then
        raise Exception.Create(SConverterMissingColumns);

      { Load all existing rows in memory before rewriting pares. }
      Qry.SQL.Text := 'SELECT * FROM pares';
      Qry.Open;
      RowCount := 0;
      while not Qry.EOF do
      begin
        SetLength(OldRows, RowCount + 1);
        SetLength(OldRows[RowCount], ColCount);
        for I := 0 to ColCount - 1 do
          if Qry.Fields[I].IsNull then
            OldRows[RowCount][I] := ''
          else
            OldRows[RowCount][I] := Qry.Fields[I].AsUTF8String;

        Pid := OldRows[RowCount][IdxId];
        Parts := Pid.Split(',');
        if (Length(Parts) = 3) and TryStrToInt(Parts[0], BookID) then
        begin
          if (BookID >= 40) and (BookID <= 66) then
          begin
            SetLength(NTRowIndexes, Length(NTRowIndexes) + 1);
            NTRowIndexes[High(NTRowIndexes)] := RowCount;
          end
          else if (BookID >= 67) and not IsProfileOTBook(Versification, BookID) and
                  not ProfileHasKJVReferencesIn(Versification, BookID) then
          begin
            SetLength(ExtraRowIndexes, Length(ExtraRowIndexes) + 1);
            ExtraRowIndexes[High(ExtraRowIndexes)] := RowCount;
          end
          else
            OldRowsById.Add(Pid, Pointer(PtrUInt(RowCount + 1)));
        end
        else
          OldRowsById.Add(Pid, Pointer(PtrUInt(RowCount + 1)));

        Inc(RowCount);
        Qry.Next;
      end;
      Qry.Close;

      ColListSql := '';
      ParamListSql := '';
      for I := 0 to ColCount - 1 do
      begin
        if I > 0 then
        begin
          ColListSql := ColListSql + ', ';
          ParamListSql := ParamListSql + ', ';
        end;
        ColListSql := ColListSql + ColNames[I];
        ParamListSql := ParamListSql + ':p' + IntToStr(I);
      end;

      { Which columns hold text a reader would miss if it were dropped }
      SetLength(IsText, ColCount);
      for I := 0 to ColCount - 1 do
        IsText[I] := (Pos('pare_texto', LowerCase(ColNames[I])) = 1) or
          SameText(ColNames[I], 'pare_comentarios');

      { The Rahlfs verses, in order, with their KJV references. A KJV verse
        goes to one Rahlfs verse only: its main verse (not a title, an added
        or a repeated text). Nothing is copied into two verses. }
      Enum := TBibleReferenceEnumerator.Create(etOT, Versification);
      MainOf := TFPHashList.Create;
      N := 0;
      while Enum.MoveNext do
      begin
        SetLength(NewIds, N + 1);
        SetLength(NewKjv, N + 1);
        SetLength(NewPart, N + 1);
        NewIds[N] := Enum.ReferenceID;
        NewKjv[N] := Enum.KJVReferenceID;
        B := 0; C := 0; V := 0;
        Parts := NewIds[N].Split(',');
        if Length(Parts) = 3 then
        begin
          B := StrToIntDef(Parts[0], 0);
          C := StrToIntDef(Parts[1], 0);
          V := StrToIntDef(Parts[2], 0);
        end;
        NewPart[N] := ProfileKJVReferenceIsPart(Versification, B, C, V);
        Inc(N);
      end;
      { main verse of each KJV reference: the first that is not a part, else
        the first }
      for J := 0 to N - 1 do
        if (NewKjv[J] <> '') and not NewPart[J] and
           (MainOf.Find(NewKjv[J]) = nil) then
          MainOf.Add(NewKjv[J], Pointer(PtrUInt(J + 1)));
      for J := 0 to N - 1 do
        if (NewKjv[J] <> '') and (MainOf.Find(NewKjv[J]) = nil) then
          MainOf.Add(NewKjv[J], Pointer(PtrUInt(J + 1)));

      SetLength(NewRows, N);
      SetLength(OldTarget, RowCount);
      for I := 0 to RowCount - 1 do
        OldTarget[I] := -1;
      for J := 0 to N - 1 do
      begin
        SetLength(NewRows[J], ColCount);
        for I := 0 to ColCount - 1 do
          if ColIsInt[I] then
            NewRows[J][I] := '0'
          else
            NewRows[J][I] := '';
        RawPtr := nil;
        if (NewKjv[J] <> '') and (PtrUInt(MainOf.Find(NewKjv[J])) = PtrUInt(J + 1)) then
          RawPtr := OldRowsById.Find(NewKjv[J]);
        if RawPtr <> nil then
        begin
          SourceIdx := PtrUInt(RawPtr) - 1;
          if OldTarget[SourceIdx] < 0 then
          begin
            NewRows[J] := Copy(OldRows[SourceIdx]);
            OldTarget[SourceIdx] := J;
            Inc(MatchedVerses);
          end;
        end;
        NewRows[J][IdxId] := NewIds[J];
        NewRows[J][IdxRef] := NewKjv[J];
      end;

      { An Old Testament or Deuterocanon verse of the old project that the LXX
        numbering has no place for is not dropped: its text joins the end of
        the verse that took the verse before it (that verse's links stay
        valid), and the whole old row is kept in pares_kjv_unplaced. }
      Conn.ExecuteDirect('DROP TABLE IF EXISTS pares_kjv_unplaced');
      Conn.ExecuteDirect('CREATE TABLE pares_kjv_unplaced AS SELECT * FROM pares WHERE 0');
      LastTarget := -1;
      for I := 0 to RowCount - 1 do
      begin
        Pid := OldRows[I][IdxId];
        if OldRowsById.Find(Pid) = nil then
          Continue;                          // New Testament and other books
        if OldTarget[I] >= 0 then
        begin
          LastTarget := OldTarget[I];
          Continue;
        end;
        MatchedRow := OldRows[I];
        Parts := Pid.Split(',');
        if (Length(Parts) = 3) and (StrToIntDef(Parts[0], 0) >= 67) and
           not IsProfileOTBook(Versification, StrToIntDef(Parts[0], 0)) then
        begin
          { a KJV Apocrypha book the profile keeps inside another book
            (Additions to Esther ...): a verse it has no place for stays a
            row of its own, as before }
          SetLength(ExtraRowIndexes, Length(ExtraRowIndexes) + 1);
          ExtraRowIndexes[High(ExtraRowIndexes)] := I;
          Continue;
        end;
        B := 0;
        for J := 0 to ColCount - 1 do
          if IsText[J] and (Trim(MatchedRow[J]) <> '') then
            B := 1;
        if B = 0 then
          Continue;                          // an empty verse: nothing to keep
        InsertQry.SQL.Text := 'INSERT INTO pares_kjv_unplaced (' + ColListSql +
          ') VALUES (' + ParamListSql + ')';
        BindRowAndExec(MatchedRow);
        if LastTarget >= 0 then
        begin
          for J := 0 to ColCount - 1 do
            if IsText[J] and (Trim(MatchedRow[J]) <> '') then
            begin
              if Trim(NewRows[LastTarget][J]) = '' then
                NewRows[LastTarget][J] := MatchedRow[J]
              else
                NewRows[LastTarget][J] := TrimRight(NewRows[LastTarget][J]) +
                  ' ' + Trim(MatchedRow[J]);
            end;
          Inc(JoinedVerses);
        end;
      end;

      Conn.ExecuteDirect('DELETE FROM pares');

      InsertQry.SQL.Text := 'INSERT INTO pares (' + ColListSql +
        ') VALUES (' + ParamListSql + ')';
      InsertQry.Prepare;
      for J := 0 to N - 1 do
        BindRowAndExec(NewRows[J]);
      TotalRahlfsVerses := N;

      for I := 0 to High(ExtraRowIndexes) do
        BindRowAndExec(OldRows[ExtraRowIndexes[I]]);

      for I := 0 to High(NTRowIndexes) do
        BindRowAndExec(OldRows[NTRowIndexes[I]]);
      PreservedNTVerses := Length(NTRowIndexes);

      Conn.ExecuteDirect(
        'INSERT OR REPLACE INTO info (id, valor) VALUES (''project.versification'', ' +
        QuotedStr(VersificationToConfig(Versification)) + ')');

      { Clear stale KJV association memory so OpenProject rebuilds it from the
        new Rahlfs verse IDs without orphaned amo_reference rows. }
      ClearTableIfExists('association_memory_occurrences');
      ClearTableIfExists('traducoes');
      ClearTableIfExists('sintagmas_locucoes_origem');
      ClearTableIfExists('sintagmas_locucoes_destino');
      ClearTableIfExists('locucoes_origem');
      ClearTableIfExists('locucoes_destino');

      Conn.ExecuteDirect(
        'INSERT OR REPLACE INTO info (id, valor) VALUES (''association.memory.built_revision'', ''0'')');
      Conn.ExecuteDirect(
        'INSERT OR REPLACE INTO info (id, valor) VALUES (''tree.order'', '''')');

      { Remap saved bookmark (marcador) if its old KJV pare_id moved or disappeared. }
      Qry.Close;
      Qry.SQL.Text := 'SELECT valor FROM info WHERE id = ''marcador''';
      Qry.Open;
      if not Qry.EOF then
        OldMarker := Trim(Qry.Fields[0].AsUTF8String)
      else
        OldMarker := '';
      Qry.Close;

      if OldMarker <> '' then
      begin
        Qry.SQL.Text := 'SELECT 1 FROM pares WHERE pare_id = :id';
        Qry.Params.ParamByName('id').AsUTF8String := OldMarker;
        Qry.Open;
        if Qry.EOF then
        begin
          Qry.Close;
          Qry.SQL.Text := 'SELECT pare_id FROM pares WHERE pare_ref = :ref LIMIT 1';
          Qry.Params.ParamByName('ref').AsUTF8String := OldMarker;
          Qry.Open;
          if not Qry.EOF then
            NewMarker := Qry.Fields[0].AsUTF8String
          else
            NewMarker := '1,1,1';
          Qry.Close;
          Qry.SQL.Text := 'INSERT OR REPLACE INTO info (id, valor) VALUES (''marcador'', :val)';
          Qry.Params.ParamByName('val').AsUTF8String := NewMarker;
          Qry.ExecSQL;
        end
        else
          Qry.Close;
      end;

      Trans.Commit;
      Conn.Close;

      ValidateSQLiteDatabase(StagingFile);

      DeleteSQLiteFiles(DestinationFileName);
      if not RenameFile(StagingFile, DestinationFileName) then
        raise Exception.CreateFmt(SConverterRenameFailed, [DestinationFileName]);

      Result := True;
    except
      on E: Exception do
      begin
        ErrorMessage := E.Message;
        if Assigned(Trans) and Trans.Active then
          try
            Trans.Rollback;
          except
          end;
        if Assigned(Conn) and Conn.Connected then
          try
            Conn.Close;
          except
          end;
        DeleteSQLiteFiles(StagingFile);
      end;
    end;
  finally
    Enum.Free;
    MainOf.Free;
    OldRowsById.Free;
    InsertQry.Free;
    Qry.Free;
    if Assigned(Conn) then
      Conn.Transaction := nil;
    Trans.Free;
    Conn.Free;
  end;
end;

end.
