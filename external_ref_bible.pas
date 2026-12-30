unit external_ref_bible;

{ Lightweight external reference Bible reader for the Reference 2 panel's
  extra slots (Reference 3 and Reference 4). Reads any Bible file that
  TBibleImportSource supports (theWord .ont/.ot/.nt, e-Sword .bblx/.bbli/.bbl,
  USFM, USFX, MySword, SWORD .conf/.zip, and plain documents) without modifying
  the open .tbm/.bib project database. No UI code here. }

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, bible_import_source;

type
  { TExternalRefBible }

  TExternalRefBible = class
  private
    FFilePath: string;
    FTitle: string;
    FLastError: string;
    FSource: TBibleImportSource;
    FTempFolder: string;
    procedure CleanupTemp;
    function ExtractFriendlyTitle(const AFilePath: string): string;
    function LoadArchiveBible(const ArchivePath: string;
      out ErrorMsg: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function LoadFromFile(const AFilePath: string; out ErrorMsg: string): Boolean;
    function TryGetPlainVerse(const RefID, FallbackRefID: string;
      out PlainText: string): Boolean;
    function Loaded: Boolean;
    property FilePath: string read FFilePath;
    property Title: string read FTitle;
    property LastError: string read FLastError;
  end;

{ Converts theWord ONT verse markup to clean plain text (strips Strong's/morph
  tags, <RF>...<Rf> footnotes, and <TS>...<Ts> headings, collapses whitespace). }
function StripONTToPlainText(const RawText: string): string;

{ File open dialog filter covering all Bible formats supported here. }
function ExternalRefBibleDialogFilter: string;

implementation

uses
  StrUtils, LazUTF8, onttokenizer, rf_note_scanner,
  esword_usfm, module_conversion, bible_archive, bible_document_reader;

function IsSupportedExtractedBible(const FileName: string): Boolean;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(FileName));
  Result := (Ext = '.ont') or (Ext = '.ot') or (Ext = '.nt') or
    IsConvertibleBibleFile(FileName);
end;

function ExternalRefBibleDialogFilter: string;
begin
  Result :=
    'Bible files (*.ont, *.ot, *.nt, *.bblx, *.bbli, *.bbl, *.mybible, *.usfm, *.sfm, *.usfx, *.xml, *.zip)|' +
    '*.ont;*.ot;*.nt;*.bblx;*.bbli;*.bbl;*.mybible;*.usfm;*.sfm;*.usfx;*.xml;*.conf;*.zip|' +
    'theWord Bibles (*.ont, *.ot, *.nt)|*.ont;*.ot;*.nt|' +
    'e-Sword Bibles (*.bblx, *.bbli, *.bbl)|*.bblx;*.bbli;*.bbl|' +
    'USFM / USFX Bibles (*.usfm, *.sfm, *.usfx, *.xml, *.zip)|*.usfm;*.sfm;*.usfx;*.xml;*.zip|' +
    'All files (*.*)|*.*';
end;

function StripONTToPlainText(const RawText: string): string;
var
  Tokenizer: TONTTokenizer;
  Tok: TSyntagmToken;
  RFBody, RFClosingTag: string;
  OutText: string;
  TagLower: string;
  I: Integer;
  PrevSpace: Boolean;
  Ch: Char;
begin
  Result := '';
  if Trim(RawText) = '' then
    Exit;

  OutText := '';
  Tokenizer := TTokenizerFactory.CreateTokenizer(TTokenizerFactory.LEGACY_VERSION, RawText);
  try
    while Tokenizer.ReadSyntagm(Tok) <> skNull do
    begin
      if Tok.Kind = skTag then
      begin
        if IsRFOpeningTag(Tok.Value) then
        begin
          ReadRFNoteBody(Tokenizer, RFBody, RFClosingTag);
          Continue;
        end
        else if AnsiStartsStr('<TS', Tok.Value) or AnsiStartsStr('<ts', Tok.Value) then
        begin
          Tokenizer.ReadToTag(Tok, '<Ts>');
          Continue;
        end
        else
        begin
          TagLower := LowerCase(Tok.Value);
          if (TagLower = '<cm>') or (TagLower = '<cl>') or (TagLower = '<ci>') then
            OutText := OutText + ' ';
        end;
        Continue;
      end;
      if Tok.Kind in [skWhitespace, skSyntagm, skPunctuation] then
        OutText := OutText + Tok.Value;
    end;
  finally
    Tokenizer.Free;
  end;

  { Collapse runs of whitespace to single spaces }
  Result := '';
  PrevSpace := True;
  for I := 1 to Length(OutText) do
  begin
    Ch := OutText[I];
    if Ch in [' ', #9, #10, #13] then
    begin
      if not PrevSpace then
      begin
        Result := Result + ' ';
        PrevSpace := True;
      end;
    end
    else
    begin
      Result := Result + Ch;
      PrevSpace := False;
    end;
  end;
  Result := Trim(Result);
end;

{ TExternalRefBible }

constructor TExternalRefBible.Create;
begin
  inherited Create;
  FSource := nil;
  FTempFolder := '';
end;

destructor TExternalRefBible.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TExternalRefBible.CleanupTemp;
begin
  if (FTempFolder <> '') and DirectoryExists(FTempFolder) then
    RemoveArchiveFolder(FTempFolder);
  FTempFolder := '';
end;

procedure TExternalRefBible.Clear;
begin
  FreeAndNil(FSource);
  CleanupTemp;
  FFilePath := '';
  FTitle := '';
  FLastError := '';
end;

function TExternalRefBible.Loaded: Boolean;
begin
  Result := Assigned(FSource) and (FSource.VerseCount > 0);
end;

function TExternalRefBible.ExtractFriendlyTitle(const AFilePath: string): string;
var
  Ext, Line, ShortTitle, TitleProp: string;
  FS: TFileStream;
  TailSize, ReadSize: Int64;
  Buf: RawByteString;
  Lines: TStringList;
  I: Integer;
begin
  Result := ChangeFileExt(ExtractFileName(AFilePath), '');
  Ext := LowerCase(ExtractFileExt(AFilePath));
  if ((Ext = '.ont') or (Ext = '.ot') or (Ext = '.nt')) and FileExists(AFilePath) then
  begin
    ShortTitle := '';
    TitleProp := '';
    try
      FS := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
      try
        TailSize := 16384;
        if FS.Size > TailSize then
          FS.Seek(-TailSize, soEnd)
        else
          TailSize := FS.Size;
        SetLength(Buf, TailSize);
        if TailSize > 0 then
        begin
          ReadSize := FS.Read(Buf[1], TailSize);
          SetLength(Buf, ReadSize);
        end;
      finally
        FS.Free;
      end;
      Lines := TStringList.Create;
      try
        Lines.Text := string(Buf);
        for I := 0 to Lines.Count - 1 do
        begin
          Line := Trim(Lines[I]);
          if AnsiStartsText('short.title=', Line) then
            ShortTitle := Trim(Copy(Line, Length('short.title=') + 1, MaxInt))
          else if AnsiStartsText('title=', Line) then
            TitleProp := Trim(Copy(Line, Length('title=') + 1, MaxInt));
        end;
      finally
        Lines.Free;
      end;
      if ShortTitle <> '' then
        Result := ShortTitle
      else if TitleProp <> '' then
        Result := TitleProp;
    except
      { fall back to filename }
    end;
  end;
  if Trim(Result) = '' then
    Result := ExtractFileName(AFilePath);
end;

function TExternalRefBible.LoadArchiveBible(const ArchivePath: string;
  out ErrorMsg: string): Boolean;
var
  Files: TStringList;
  TmpDir, Picked: string;
  Src: TBibleImportSource;
begin
  Result := False;
  ErrorMsg := '';
  { USFM zip archives are handled directly by TESwordModule / TBibleImportSource }
  if TESwordModule.IsUSFMZipFileName(ArchivePath) then
  begin
    Src := TBibleImportSource.Create;
    if Src.LoadFromFile(ArchivePath, ErrorMsg) then
    begin
      FSource := Src;
      Exit(True);
    end;
    Src.Free;
  end;

  TmpDir := NewArchiveTempFolder('tbm_extref_');
  if not ExtractArchive(ArchivePath, TmpDir, ErrorMsg) then
  begin
    RemoveArchiveFolder(TmpDir);
    Exit(False);
  end;
  FTempFolder := TmpDir;

  Files := TStringList.Create;
  try
    FindArchiveFiles(TmpDir, @IsSupportedExtractedBible, Files);
    if Files.Count = 0 then
    begin
      ErrorMsg := SNoVersesInFile;
      Exit(False);
    end;
    Picked := Files[0];
    Src := TBibleImportSource.Create;
    if Src.LoadFromFile(Picked, ErrorMsg) then
    begin
      FSource := Src;
      FTitle := ExtractFriendlyTitle(Picked);
      Exit(True);
    end;
    Src.Free;
  finally
    Files.Free;
  end;
end;

function TExternalRefBible.LoadFromFile(const AFilePath: string;
  out ErrorMsg: string): Boolean;
var
  Src: TBibleImportSource;
begin
  Clear;
  ErrorMsg := '';
  if Trim(AFilePath) = '' then
  begin
    ErrorMsg := 'No Bible file selected.';
    FLastError := ErrorMsg;
    Exit(False);
  end;
  if not FileExists(AFilePath) then
  begin
    ErrorMsg := 'File not found: ' + AFilePath;
    FLastError := ErrorMsg;
    Exit(False);
  end;

  FFilePath := AFilePath;
  FTitle := ExtractFriendlyTitle(AFilePath);

  if IsArchiveFile(AFilePath) then
  begin
    Result := LoadArchiveBible(AFilePath, ErrorMsg);
    if not Result then
      FLastError := ErrorMsg;
    Exit;
  end;

  Src := TBibleImportSource.Create;
  try
    if not Src.LoadFromFile(AFilePath, ErrorMsg) then
    begin
      FLastError := ErrorMsg;
      Src.Free;
      Exit(False);
    end;
    if Src.IsPlainDocument then
      Src.ApplyBookMapping;
    FSource := Src;
    Result := FSource.VerseCount > 0;
    if not Result then
    begin
      ErrorMsg := SNoVersesInFile;
      FLastError := ErrorMsg;
      FreeAndNil(FSource);
    end;
  except
    on E: Exception do
    begin
      ErrorMsg := E.Message;
      FLastError := ErrorMsg;
      Src.Free;
      Result := False;
    end;
  end;
end;

function TExternalRefBible.TryGetPlainVerse(const RefID, FallbackRefID: string;
  out PlainText: string): Boolean;
var
  Raw: string;
begin
  PlainText := '';
  Result := False;
  if not Assigned(FSource) then
    Exit;
  if (RefID <> '') and FSource.TryGetText(RefID, Raw) then
  begin
    PlainText := StripONTToPlainText(Raw);
    Exit(True);
  end;
  if (FallbackRefID <> '') and (FallbackRefID <> RefID) and
     FSource.TryGetText(FallbackRefID, Raw) then
  begin
    PlainText := StripONTToPlainText(Raw);
    Exit(True);
  end;
end;

end.
