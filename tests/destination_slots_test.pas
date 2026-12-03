{ SPDX-License-Identifier: AGPL-3.0-or-later
  Copyright (C) 2026 Edmund P. Valdez

  Destination 2: turning it on, switching the active destination and back,
  and turning it off, on a small project file. }
unit destination_slots_test;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, sqlite3conn, sqldb,
  destination_slots;

type
  TDestinationSlotsTests = class(TTestCase)
  private
    FFileName: string;
    procedure Exec(const SQL: string);
    function Value(const SQL: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EnableAddsColumnsAndKeepsReference1Text;
    procedure SwitchSwapsTextsLinksStatusAndSettings;
    procedure SwitchingTwiceRestoresEverything;
    procedure TurningOffNeedsDestination1Active;
    procedure SwitchRefusedWhenNotEnabled;
    procedure SwitchSwapsGitHubRepoAndBookCommitSettings;
  end;

implementation

procedure TDestinationSlotsTests.Exec(const SQL: string);
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
begin
  Connection := TSQLite3Connection.Create(nil);
  Transaction := TSQLTransaction.Create(nil);
  try
    Connection.DatabaseName := FFileName;
    Connection.Transaction := Transaction;
    Connection.Open;
    Transaction.StartTransaction;
    Connection.ExecuteDirect(SQL);
    Transaction.Commit;
  finally
    Connection.Close;
    Transaction.Free;
    Connection.Free;
  end;
end;

function TDestinationSlotsTests.Value(const SQL: string): string;
var
  Connection: TSQLite3Connection;
  Transaction: TSQLTransaction;
  Query: TSQLQuery;
begin
  Result := '';
  Connection := TSQLite3Connection.Create(nil);
  Transaction := TSQLTransaction.Create(nil);
  Query := TSQLQuery.Create(nil);
  try
    Connection.DatabaseName := FFileName;
    Connection.Transaction := Transaction;
    Connection.Open;
    Query.DataBase := Connection;
    Query.Transaction := Transaction;
    Query.SQL.Text := SQL;
    Query.Open;
    if not Query.EOF then
      Result := Query.Fields[0].AsString;
    Query.Close;
  finally
    Query.Free;
    Connection.Close;
    Transaction.Free;
    Connection.Free;
  end;
end;

procedure TDestinationSlotsTests.SetUp;
begin
  FFileName := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'dest2_' + IntToStr(GetProcessID) + '_' + IntToStr(Random(1000000)) + '.tbm';
  Exec('create table pares (pare_id text primary key, pare_ref text, ' +
    'pare_texto_origem text, pare_texto_destino text, pare_texto_consulta1 text, ' +
    'pare_texto_consulta2 text, pare_pares text, pare_situacao number, ' +
    'pare_comentarios text)');
  Exec('create table info (id text primary key, valor text)');
  Exec('insert into pares values (''1,1,1'', '''', ''Greek'', ''Dest one'', ' +
    '''Dest two'', ''Ref two'', ''<par a="0" b="0">'', 3, ''note'')');
  Exec('insert into info values (''propriedades.destino'', ''id=d1'')');
  Exec('insert into info values (''Propriedades.TextoConsulta1'', ''id=r1'')');
  Exec('insert into info values (''fonte1.nome'', ''Tahoma'')');
  Exec('insert into info values (''fonte2.nome'', ''Gentium'')');
  Exec('insert into info values (''opcoes.exportar.morfologia'', ''1'')');
  Exec('insert into info values (''github.repo_url'', ''https://github.com/SalitaNgDiyos/Dest1Repo'')');
  Exec('insert into info values (''github.book_commit_folder'', ''dest1'')');
  Exec('insert into info values (''github.has_uncommitted_changes'', ''1'')');
  Exec('insert into info values (''github.auto_commit_on_verse_change'', ''1'')');
  Exec('insert into info values (''association.memory.built_revision'', ''7'')');
end;

procedure TDestinationSlotsTests.TearDown;
begin
  DeleteFile(FFileName);
end;

procedure TDestinationSlotsTests.EnableAddsColumnsAndKeepsReference1Text;
var
  Err: string;
begin
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
  AssertEquals('1', Value('select valor from info where id = ''destination2.enabled'''));
  AssertEquals('1', Value('select valor from info where id = ''destination.active'''));
  AssertEquals('0', Value('select pare_situacao2 from pares'));
  AssertEquals('', Value('select coalesce(pare_pares2, '''') from pares'));
  AssertEquals('Dest two', Value('select pare_texto_consulta1 from pares'));
  { Reference 1's properties under the older name become Destination 2's }
  AssertEquals('id=r1', Value('select valor from info where id = ''propriedades.referencia1'''));
  { enabling twice is harmless }
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
end;

procedure TDestinationSlotsTests.SwitchSwapsTextsLinksStatusAndSettings;
var
  Err: string;
  NewActive: Integer;
begin
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertEquals(2, NewActive);
  AssertEquals('2', Value('select valor from info where id = ''destination.active'''));
  AssertEquals('Dest two', Value('select pare_texto_destino from pares'));
  AssertEquals('Dest one', Value('select pare_texto_consulta1 from pares'));
  AssertEquals('', Value('select coalesce(pare_pares, '''') from pares'));
  AssertEquals('<par a="0" b="0">', Value('select pare_pares2 from pares'));
  AssertEquals('0', Value('select pare_situacao from pares'));
  AssertEquals('3', Value('select pare_situacao2 from pares'));
  { untouched: source, Reference 2 and comments }
  AssertEquals('Greek', Value('select pare_texto_origem from pares'));
  AssertEquals('Ref two', Value('select pare_texto_consulta2 from pares'));
  AssertEquals('note', Value('select pare_comentarios from pares'));
  { settings follow their Bible }
  AssertEquals('id=r1', Value('select valor from info where id = ''propriedades.destino'''));
  AssertEquals('id=d1', Value('select valor from info where id = ''propriedades.referencia1'''));
  AssertEquals('Gentium', Value('select valor from info where id = ''fonte1.nome'''));
  AssertEquals('Tahoma', Value('select valor from info where id = ''fonte2.nome'''));
  AssertEquals('', Value('select coalesce(max(valor), '''') from info where id = ''opcoes.exportar.morfologia'''));
  AssertEquals('1', Value('select valor from info where id = ''opcoes.exportar.morfologia.inactive'''));
  { the word memory is rebuilt for the destination now worked on }
  AssertEquals('0', Value('select valor from info where id = ''association.memory.built_revision'''));
end;

procedure TDestinationSlotsTests.SwitchingTwiceRestoresEverything;
var
  Err: string;
  NewActive: Integer;
  Before, After: string;
const
  Snapshot = 'select group_concat(coalesce(pare_texto_destino,'''') || ''|'' || ' +
    'coalesce(pare_texto_consulta1,'''') || ''|'' || coalesce(pare_pares,'''') || ''|'' || ' +
    'coalesce(pare_pares2,'''') || ''|'' || pare_situacao || ''|'' || pare_situacao2) from pares';
  InfoSnapshot = 'select group_concat(id || ''='' || valor, '';'') from ' +
    '(select * from info where id not like ''association.memory.%'' order by id)';
begin
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
  Before := Value(Snapshot) + '#' + Value(InfoSnapshot);
  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertEquals(1, NewActive);
  After := Value(Snapshot) + '#' + Value(InfoSnapshot);
  AssertEquals(Before, After);
end;

procedure TDestinationSlotsTests.TurningOffNeedsDestination1Active;
var
  Err: string;
  NewActive: Integer;
begin
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertFalse('turning off while Destination 2 is active',
    SetDestination2InFile(FFileName, False, Err));
  AssertTrue(Err <> '');
  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertTrue(Err, SetDestination2InFile(FFileName, False, Err));
  AssertEquals('0', Value('select valor from info where id = ''destination2.enabled'''));
  { nothing is deleted }
  AssertEquals('Dest two', Value('select pare_texto_consulta1 from pares'));
end;

procedure TDestinationSlotsTests.SwitchRefusedWhenNotEnabled;
var
  Err: string;
  NewActive: Integer;
begin
  AssertFalse(SwitchActiveDestinationInFile(FFileName, NewActive, Err));
  AssertEquals('Dest one', Value('select pare_texto_destino from pares'));
end;

procedure TDestinationSlotsTests.SwitchSwapsGitHubRepoAndBookCommitSettings;
var
  Err: string;
  Active: Integer;
begin
  AssertTrue(Err, SetDestination2InFile(FFileName, True, Err));
  Exec('insert into info values (''github.repo_url.inactive'', ''https://github.com/SalitaNgDiyos/Dest2Repo'')');
  Exec('insert into info values (''github.book_commit_folder.inactive'', ''dest2'')');

  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, Active, Err));
  AssertEquals(2, Active);
  AssertEquals('https://github.com/SalitaNgDiyos/Dest2Repo',
    Value('select valor from info where id = ''github.repo_url'''));
  AssertEquals('dest2',
    Value('select valor from info where id = ''github.book_commit_folder'''));
  AssertEquals('1',
    Value('select valor from info where id = ''github.has_uncommitted_changes.inactive'''));
  AssertEquals('1',
    Value('select valor from info where id = ''github.auto_commit_on_verse_change.inactive'''));
  AssertEquals('https://github.com/SalitaNgDiyos/Dest1Repo',
    Value('select valor from info where id = ''github.repo_url.inactive'''));

  AssertTrue(Err, SwitchActiveDestinationInFile(FFileName, Active, Err));
  AssertEquals(1, Active);
  AssertEquals('https://github.com/SalitaNgDiyos/Dest1Repo',
    Value('select valor from info where id = ''github.repo_url'''));
  AssertEquals('dest1',
    Value('select valor from info where id = ''github.book_commit_folder'''));
end;

initialization
  Randomize;
  RegisterTest(TDestinationSlotsTests);
end.
