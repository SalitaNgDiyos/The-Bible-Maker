{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }

unit project_link_importer_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, sqlite3conn, sqldb,
  destination_slots, project_link_importer, project_persistence,
  verse_render_buffer;

type
  TProjectLinkImporterTests = class(TTestCase)
  private
    FTempDir: string;
    FSourceFile: string;
    FTargetFile: string;
    FOutputFile: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure CopiesAndRemapsLinksIntoDestination2;
    procedure RespectsRangeAndOverwriteInOpenProject;
  end;

implementation

procedure CreateTestProject(const FileName: string; Dest2Enabled: Boolean;
  ActiveDest: Integer);
var
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
begin
  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  try
    Conn.DatabaseName := FileName;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;
    Conn.ExecuteDirect('create table info (id text primary key, valor text)');
    if Dest2Enabled then
      Conn.ExecuteDirect(
        'create table pares (pare_id text primary key, pare_ref text, ' +
        'pare_texto_origem text, pare_texto_destino text, ' +
        'pare_texto_consulta1 text, pare_texto_consulta2 text, ' +
        'pare_pares text, pare_situacao number, pare_comentarios text, ' +
        'pare_pares2 text, pare_situacao2 number)')
    else
      Conn.ExecuteDirect(
        'create table pares (pare_id text primary key, pare_ref text, ' +
        'pare_texto_origem text, pare_texto_destino text, ' +
        'pare_texto_consulta1 text, pare_texto_consulta2 text, ' +
        'pare_pares text, pare_situacao number, pare_comentarios text)');

    Conn.ExecuteDirect('insert into info values (''tokenizer_version'', ''2'')');
    if Dest2Enabled then
    begin
      Conn.ExecuteDirect('insert into info values (''destination2.enabled'', ''1'')');
      Conn.ExecuteDirect(Format('insert into info values (''destination.active'', ''%d'')', [ActiveDest]));
    end;
    Trans.Commit;
  finally
    Trans.Free;
    Conn.Free;
  end;
end;

procedure TProjectLinkImporterTests.SetUp;
begin
  inherited SetUp;
  FTempDir := GetTempDir + 'tbm_link_import_' + IntToStr(GetTickCount64) + DirectorySeparator;
  ForceDirectories(FTempDir);
  FSourceFile := FTempDir + 'source.bib';
  FTargetFile := FTempDir + 'target.tbm';
  FOutputFile := FTempDir + 'output.tbm';
end;

procedure TProjectLinkImporterTests.TearDown;
begin
  if FileExists(FSourceFile) then DeleteFile(FSourceFile);
  if FileExists(FTargetFile) then DeleteFile(FTargetFile);
  if FileExists(FOutputFile) then DeleteFile(FOutputFile);
  RemoveDir(FTempDir);
  inherited TearDown;
end;

procedure TProjectLinkImporterTests.CopiesAndRemapsLinksIntoDestination2;
var
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  Q: TSQLQuery;
  Info: TLinkImportSourceInfo;
  Opts: TLinkImportOptions;
  Res: TLinkImportResult;
  ErrMsg, LongSrcOrig, LongDstOrig, LongPairs: string;
  RenderBuf: TVerseRenderBuffer;
  I: Integer;
begin
  CreateTestProject(FSourceFile, False, 1);
  CreateTestProject(FTargetFile, True, 2);

  { Build a source verse longer than 1020 bytes to ensure TEXT columns are never truncated. }
  LongSrcOrig := '<wt>Καὶ<WG2532><WTCONJ><font size=+1 color="CC3300"><sup>And</sup></font> ' +
    '<wt>ἐποίησεν<WG4160><WTV-AAI-3S><font size=+1 color="CC3300"><sup>made</sup></font> ';
  LongDstOrig := 'Καὶ<WG2532><WTCONJ l="καί"> ἐποίησεν<WG4160><WTV-AAI-3S l="ποιέω"> ';
  for I := 1 to 18 do
  begin
    LongSrcOrig := LongSrcOrig + '<wt>ὁ<WG3588><WTT-NSM><font size=+1 color="CC3300"><sup>the</sup></font> ';
    LongDstOrig := LongDstOrig + 'ὁ<WG3588><WTT-NSM l="ὁ"> ';
  end;
  LongSrcOrig := LongSrcOrig + '<wt>Θεὸς<WG2316><WTN-NSM><font size=+1 color="CC3300"><sup>God</sup></font>';
  LongDstOrig := LongDstOrig + 'Θεὸς<WG2316><WTN-NSM l="θεός">';

  RenderBuf := TVerseRenderBuffer.Create;
  try
    RenderBuf.SetTokenizerVersion(2);
    RenderBuf.LoadTexts(LongSrcOrig, 'At nilikha ng Diyos');
    for I := 0 to RenderBuf.SourceVerse.Syntagms.Count - 1 do
      if RenderBuf.SourceVerse.Syntagms[I].Text = 'Καὶ' then
      begin
        RenderBuf.SourceVerse.Syntagms[I].AddToSelection;
        Break;
      end;
    RenderBuf.DestinationVerse.Syntagms[0].AddToSelection;
    RenderBuf.SourceVerse.AssociateSyntagms;
    RenderBuf.SourceVerse.ClearSelection;
    RenderBuf.DestinationVerse.ClearSelection;
    for I := RenderBuf.SourceVerse.Syntagms.Count - 1 downto 0 do
      if RenderBuf.SourceVerse.Syntagms[I].Text = 'Θεὸς' then
      begin
        RenderBuf.SourceVerse.Syntagms[I].AddToSelection;
        Break;
      end;
    RenderBuf.DestinationVerse.Syntagms[RenderBuf.DestinationVerse.Syntagms.Count - 1].AddToSelection;
    RenderBuf.SourceVerse.AssociateSyntagms;
    LongPairs := RenderBuf.SourceVerse.Pairs;
    AssertEquals('test fixture must create 2 links: ' + LongPairs,
      2, CountParTags(LongPairs));
  finally
    RenderBuf.Free;
  end;

  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  try
    Conn.DatabaseName := FSourceFile;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;
    Q := TSQLQuery.Create(nil);
    try
      Q.DataBase := Conn;
      Q.Transaction := Trans;
      Q.SQL.Text :=
        'insert into pares (pare_id, pare_ref, pare_texto_origem, pare_texto_destino, ' +
        'pare_texto_consulta1, pare_texto_consulta2, pare_pares, pare_situacao, pare_comentarios) ' +
        'values (''1,1,21'', '''', :orig, ''At nilikha ng Diyos'', '''', '''', :pares, 3, '''')';
      Q.Params.ParamByName('orig').AsUTF8String := LongSrcOrig;
      Q.Params.ParamByName('pares').AsUTF8String := LongPairs;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    Conn.ExecuteDirect(
      'insert into pares (pare_id, pare_ref, pare_texto_origem, pare_texto_destino, ' +
      'pare_texto_consulta1, pare_texto_consulta2, pare_pares, pare_situacao, pare_comentarios) values (' +
      '''1,3,8'', '''', ' +
      '''καὶ<WG2532> ἄρτος<WG740>'', ' +
      '''At tinapay '', '''', '''', ' +
      '''<par a="0" b="0"><par a="2" b="2">'', 3, '''')');
    Trans.Commit;
  finally
    Trans.Free;
    Conn.Free;
  end;

  { Target has Destination 2 active: pare_texto_destino/pare_pares holds Dest 2,
    pare_texto_consulta1/pare_pares2 holds Dest 1 (English). }
  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  try
    Conn.DatabaseName := FTargetFile;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;
    Conn.ExecuteDirect(
      'insert into pares values (' +
      '''1,1,20'', '''', ''Καὶ<WG2532>'', ''Untouched 20'', ''Eng 20'', '''', ' +
      '''<par a="0" b="0">'', 3, '''', ''<par a="0" b="0">'', 3)');
    Q := TSQLQuery.Create(nil);
    try
      Q.DataBase := Conn;
      Q.Transaction := Trans;
      Q.SQL.Text :=
        'insert into pares values (' +
        '''1,1,21'', '''', :orig, ' +
        '''At nilikha ng Diyos'', ''And God made'', '''', ' +
        ''''', 0, '''', ''<par a="0" b="0">'', 3)';
      Q.Params.ParamByName('orig').AsUTF8String := LongDstOrig;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    Conn.ExecuteDirect(
      'insert into pares values (' +
      '''1,3,8'', '''', ' +
      '''καὶ<WG2532> ἄρτος<WG740>'', ' +
      '''At tinapay'', ''And bread'', '''', ' +
      ''''', 0, '''', ''<par a="0" b="0">'', 3)');
    Trans.Commit;
  finally
    Trans.Free;
    Conn.Free;
  end;

  AssertTrue(InspectLinkImportSource(FSourceFile, Info, ErrMsg));
  AssertFalse(Info.HasDestination2);
  AssertEquals(2, Info.Dest1LinkedCount);

  Opts := Default(TLinkImportOptions);
  Opts.SourceProjectFile := FSourceFile;
  Opts.SourceSlot := 1;
  Opts.TargetSlot := 2;
  Opts.CopyDestinationText := False;
  Opts.CopyStatus := True;
  Opts.OverwriteExistingLinks := True;
  Opts.StartRef := '1,1,21';
  Opts.EndRef := '1,8,12';

  AssertTrue('CopyProjectLinksToFile: ' + Res.ErrorMessage,
    CopyProjectLinksToFile(FTargetFile, FOutputFile, Opts, Res));
  AssertEquals('TotalInRange', 2, Res.TotalInRange);
  AssertEquals('CopiedCount', 2, Res.CopiedCount);
  AssertEquals('ExactCount (review=' + Res.ReviewRefs + ', failed=' + Res.FailedRefs + ')',
    2, Res.ExactCount);
  AssertEquals('ReviewCount', 0, Res.ReviewCount);
  AssertEquals('FailedCount', 0, Res.FailedCount);

  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  Q := TSQLQuery.Create(nil);
  try
    Conn.DatabaseName := FOutputFile;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Q.DataBase := Conn;
    Q.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;

    Q.SQL.Text := 'select pare_pares, pare_situacao, pare_texto_destino, ' +
      'pare_texto_consulta1, pare_pares2, pare_situacao2 from pares where pare_id = ''1,1,21''';
    Q.Open;
    AssertEquals(2, CountParTags(Q.Fields[0].AsUTF8String));
    AssertEquals(3, Q.Fields[1].AsInteger);
    AssertEquals('At nilikha ng Diyos', Q.Fields[2].AsUTF8String);
    AssertEquals('And God made', Q.Fields[3].AsUTF8String);
    AssertEquals('<par a="0" b="0">', Q.Fields[4].AsUTF8String);
    AssertEquals(3, Q.Fields[5].AsInteger);
    Q.Close;

    Q.SQL.Text := 'select pare_pares, pare_texto_destino from pares where pare_id = ''1,3,8''';
    Q.Open;
    AssertTrue(Pos('<par a="2" b="2">', Q.Fields[0].AsUTF8String) > 0);
    { Kept target Destination 2 text without trailing space from source. }
    AssertEquals('At tinapay', Q.Fields[1].AsUTF8String);
    Q.Close;

    Q.SQL.Text := 'select pare_texto_destino from pares where pare_id = ''1,1,20''';
    Q.Open;
    AssertEquals('Untouched 20', Q.Fields[0].AsUTF8String);
    Q.Close;
    Trans.Rollback;
  finally
    Q.Free;
    Trans.Free;
    Conn.Free;
  end;
end;

procedure TProjectLinkImporterTests.RespectsRangeAndOverwriteInOpenProject;
var
  Conn: TSQLite3Connection;
  Trans: TSQLTransaction;
  Persistence: TProjectPersistence;
  Opts: TLinkImportOptions;
  Res: TLinkImportResult;
begin
  CreateTestProject(FSourceFile, False, 1);
  CreateTestProject(FTargetFile, True, 1);

  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  try
    Conn.DatabaseName := FSourceFile;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;
    Conn.ExecuteDirect(
      'insert into pares values (''1,1,21'', '''', ''alfa<WG1>'', ''uno'', '''', '''', ''<par a="0" b="0">'', 3, '''')');
    Conn.ExecuteDirect(
      'insert into pares values (''1,1,22'', '''', ''beta<WG2>'', ''dos'', '''', '''', ''<par a="0" b="0">'', 3, '''')');
    Trans.Commit;
  finally
    Trans.Free;
    Conn.Free;
  end;

  { Target has Destination 1 active, so Destination 2 lives in pare_texto_consulta1/pare_pares2/pare_situacao2. }
  Conn := TSQLite3Connection.Create(nil);
  Trans := TSQLTransaction.Create(Conn);
  try
    Conn.DatabaseName := FTargetFile;
    Conn.CharSet := 'UTF8';
    Conn.Transaction := Trans;
    Conn.Open;
    Trans.StartTransaction;
    Conn.ExecuteDirect(
      'insert into pares values (''1,1,21'', '''', ''alfa<WG1>'', ''dest1'', ''uno'', '''', '''', 0, '''', ''<par a="0" b="0">'', 2)');
    Conn.ExecuteDirect(
      'insert into pares values (''1,1,22'', '''', ''beta<WG2>'', ''dest1b'', ''dos'', '''', '''', 0, '''', '''', 0)');
    Trans.Commit;
  finally
    Trans.Free;
    Conn.Free;
  end;

  Persistence := TProjectPersistence.Create;
  try
    Persistence.Open(FTargetFile);
    Opts := Default(TLinkImportOptions);
    Opts.SourceProjectFile := FSourceFile;
    Opts.SourceSlot := 1;
    Opts.TargetSlot := 2;
    Opts.CopyDestinationText := False;
    Opts.CopyStatus := True;
    Opts.OverwriteExistingLinks := False;
    Opts.StartRef := '1,1,21';
    Opts.EndRef := '1,1,22';

    AssertTrue(ImportProjectLinksIntoOpenProject(
      Persistence, 1, True, 2, Opts, nil, Res));
    AssertEquals(1, Res.SkippedExistingTarget);
    AssertEquals(1, Res.CopiedCount);
    Persistence.Commit;

    AssertTrue(Persistence.LocateReference('1,1,21'));
    AssertEquals(2, Persistence.CurrentFieldAsInteger('pare_situacao2'));
    AssertTrue(Persistence.LocateReference('1,1,22'));
    AssertEquals('<par a="0" b="0">', Persistence.CurrentFieldAsString('pare_pares2'));
    AssertEquals(3, Persistence.CurrentFieldAsInteger('pare_situacao2'));
  finally
    Persistence.Free;
  end;
end;

initialization
  RegisterTest(TProjectLinkImporterTests);

end.
