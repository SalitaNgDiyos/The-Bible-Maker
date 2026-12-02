{ SPDX-License-Identifier: AGPL-3.0-or-later }
{ Copyright (C) 2026 Edmund P. Valdez }
unit project_backup_test;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BibleScope,
  project_database_bootstrap, project_backup;

type
  TProjectBackupTests = class(TTestCase)
  private
    FDir: string;
    procedure RoundTrip(const ProjectName: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure BackupOfPlainNamedProjectRestores;
    procedure BackupOfProjectNamedWithPlusAndUnderscoreRestores;
    procedure BackupOfProjectNamedWithSpacesAndDotsRestores;
    procedure MissingBackupFileIsReportedAsMissing;
    procedure ManualBackupsAreNeverRotatedAway;
  end;

implementation

procedure TProjectBackupTests.SetUp;
begin
  inherited SetUp;
  FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('ibiblia_backup_%x_%x', [PtrUInt(Self), GetTickCount64]);
  ForceDirectories(FDir + PathDelim + 'b');
end;

procedure TProjectBackupTests.TearDown;
var
  SR: TSearchRec;
begin
  if FindFirst(FDir + PathDelim + 'b' + PathDelim + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      DeleteFile(FDir + PathDelim + 'b' + PathDelim + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  if FindFirst(FDir + PathDelim + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      DeleteFile(FDir + PathDelim + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(FDir + PathDelim + 'b');
  RemoveDir(FDir);
  inherited TearDown;
end;

procedure TProjectBackupTests.RoundTrip(const ProjectName: string);
var
  Project, Zip, Back: string;
begin
  Project := FDir + PathDelim + ProjectName + '.tbm';
  TProjectDatabaseBootstrap.CreateProjectDatabaseFixture(Project, etNT, 3);
  Zip := CreateProjectBackup(Project, FDir + PathDelim + 'b', 'test', True);
  AssertTrue('backup file exists: ' + Zip, FileExists(Zip));
  AssertTrue('backup is recognised as a project: ' + Zip, IsZippedProject(Zip));
  Back := FDir + PathDelim + 'restored.tbm';
  ExtractZippedProject(Zip, Back);
  AssertTrue('restored project exists', FileExists(Back));
end;

procedure TProjectBackupTests.BackupOfPlainNamedProjectRestores;
begin
  RoundTrip('Plain');
end;

procedure TProjectBackupTests.BackupOfProjectNamedWithPlusAndUnderscoreRestores;
begin
  RoundTrip('BrentonLXX+Tagalog_LXX-Verses');
end;

procedure TProjectBackupTests.BackupOfProjectNamedWithSpacesAndDotsRestores;
begin
  RoundTrip('My Bible v1.2 (draft)');
end;

procedure TProjectBackupTests.MissingBackupFileIsReportedAsMissing;
var
  Msg: string;
begin
  Msg := '';
  try
    ExtractZippedProject(FDir + PathDelim + 'gone.tbm.zip', FDir + PathDelim + 'x.tbm');
  except
    on E: Exception do
      Msg := E.Message;
  end;
  AssertTrue('says the file no longer exists: ' + Msg, Pos('no longer exists', Msg) > 0);
end;

procedure TProjectBackupTests.ManualBackupsAreNeverRotatedAway;
var
  Project, Manual: string;
  I: Integer;
begin
  Project := FDir + PathDelim + 'Rot.tbm';
  TProjectDatabaseBootstrap.CreateProjectDatabaseFixture(Project, etNT, 3);
  Manual := CreateProjectBackup(Project, FDir + PathDelim + 'b', 'safety', False);
  for I := 1 to AUTO_BACKUPS_KEPT + 2 do
  begin
    Sleep(1100);
    CreateProjectBackup(Project, FDir + PathDelim + 'b', 'auto', True);
  end;
  AssertTrue('manual backup still there', FileExists(Manual));
end;

initialization
  RegisterTest(TProjectBackupTests);

end.
