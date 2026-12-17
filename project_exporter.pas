unit project_exporter;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Math, Forms, ComCtrls, LCLIntf, fgl, Contnrs, PCRE,
  BibleScope, MySwordModule, esword_usfm, TheWordDictionary, ConcordanceExport,
  ai_batch_work_item, syntagm, Verse, project_verse_repository, verse_render_buffer,
  SuggestionManager, ONTTokenizer, text_direction, rf_note_scanner,
  association_highlight_projection, export_file_staging;

type
  TRegexList = specialize TFPGList<IRegex>;

  TExportStatus = (esFailed, esSuccess, esWarnings);
  TExportResult = record
    Status: TExportStatus;
    OutputFileName: string;
    ProcessedVerseCount: Integer;
    WarningCount: Integer;
    ErrorReportFileName: string;
    ErrorMessage: string;
  end;

  TExportSessionProc = procedure of object;
  TExportReferenceFunc = function: string of object;

  TConcordanceExportPhase = (
    cepReadingAssociations,
    cepFormattingEntries,
    cepWritingModule,
    cepFinalizing
  );

  TConcordanceExportProgressEvent = procedure(
    Phase: TConcordanceExportPhase; Current, Total: Integer) of object;

  TDestinationTextExportOptions = record
    ExportMorphology: Boolean;
    ExportNAAsItalics: Boolean;
    MarkReusedStrongs: Boolean;
    MarkUntranslatedStrongs: Boolean;
    ExportComments: Boolean;
    Properties: string;
    Direction: TTextDirection;
    ErrorDialogTitle: string;
    CorruptedDataMessage: string;
    ExportToFileErrorMessage: string;
    ErrorReportFileName: string;
    ErrorReportCreatedMessage: string;
  end;

  TInterlinearTextExportOptions = record
    Properties: string;
    Direction: TTextDirection;
    ErrorDialogTitle: string;
    CorruptedDataMessage: string;
    ExportToFileErrorMessage: string;
    VerseRuleReplaceErrorMessage: string;
    ErrorReportFileName: string;
    ErrorReportCreatedMessage: string;
  end;

  TConcordanceExportOptions = record
    Detailed: Boolean;
    Mode: TConcordanceExportMode;
    ContextMode: TConcordanceContextMode;
    ContextMaxCharacters: Integer;
    UseIndexedOccurrences: Boolean;
    Abbreviation: string;
    LanguageId: string;
    AnalyticalCaption: string;
    SyntheticCaption: string;
    ErrorDialogTitle: string;
    CorruptedDataMessage: string;
    ErrorReportFileName: string;
    ErrorReportCreatedMessage: string;
  end;

  TProjectExporter = class
  private
    FScope: TEscopoTexto;
    FVersification: TBibleVersification;
    FVerseRepository: TProjectVerseRepository;
    FVerseRenderBuffer: TVerseRenderBuffer;
    FActiveConcordance: TConcordance;
    FIndexedIncludeVerseContext: Boolean;
    FIndexedProcessed: Integer;
    FIndexedVerseCount: Integer;
    FIndexedTotal: Integer;
    FIndexedProgressEvent: TConcordanceExportProgressEvent;
    FLastIndexedReference: string;
    FLastIndexedContext: string;
    FSelection: TStringList;
    FTreeReferences: TStringList;
    FReferenceOrderMap: TFPHashList;
    function IsSelected(const ReferenceID: string): Boolean;
    function FirstFilledLine(Lines: TStringList): Integer;
    procedure RequireDependencies;
    class procedure ConfigureProgressBar(ProgressBar: TProgressBar;
      MaxValue: Integer); static;
    class procedure AdvanceProgressBar(ProgressBar: TProgressBar;
      ProcessMessagesEvery: Integer); static;
    class function CurrentReference(GetReference: TExportReferenceFunc): string; static;
    class function FormatCorruptionMessage(const BaseMessage, Reference,
      Details: string): string; static;
    class function StrongBelongsToScope(const Strong: string;
      Scope: TEscopoTexto): Boolean; static;
    class procedure CompleteExport(var ExportResult: TExportResult;
      Errors: TStringList; const FileName: string); static;

    class function IsApocryphaReference(const ReferenceID: string): Boolean; static;
  private
    FLXXLastLine: Integer;         // the KJV line the last LXX row went to
    FLXXLastBook: Integer;
    FLXXPending: string;           // Rahlfs-only text waiting for its book's first line
    FLXXPendingBook: Integer;
    procedure FlushLXXPending(Lines: TStringList);
    function BuildKJVLineIndexMap(Lines: TStringList): TFPHashList;
    procedure AppendLineForExport(Lines, ApocLines, ApocRefs: TStringList;
      KjvMap: TFPHashList; const RefID, KjvRefID, RenderedLine: string);
    procedure AddIndexedConcordanceOccurrence(
      const Data: TConcordanceOccurrenceData);
    function PlainVerseText(const XML: string): string;
  public
    class procedure WriteTheWordBible(Verses: TStringList; const FileName,
      Properties: string; Direction: TTextDirection); static;
    { USFM in an LXX / Catholic project's own versification }
    procedure WritePublishedUSFM(RowLines, RowRefs: TStringList;
      const FileName, FinalFileName, Properties: string; ZipOnly: Boolean);
    { e-Sword (.bblx/.bbli), USFM 3.0 (.usfm/.sfm, with a per-book folder, or a
      .zip of per-book files) or USFX (.usfx) by extension }
    { ExtraVerses / ExtraRefIDs: apocrypha lines ("b,c,v", book 67+), written
      after the canonical books. }
    procedure WriteESwordOrUSFMBible(Verses: TStringList; const FileName,
      FinalFileName, Properties: string; ExtraVerses: TStringList = nil;
      ExtraRefIDs: TStringList = nil);
    procedure WriteMySwordBible(Verses: TStringList; const FileName,
      Properties: string;
      ExtraVerses: TStringList = nil; ExtraRefIDs: TStringList = nil);
    constructor Create(AScope: TEscopoTexto; AVerseRepository: TProjectVerseRepository;
      AVerseRenderBuffer: TVerseRenderBuffer);
    procedure Attach(AScope: TEscopoTexto; AVerseRepository: TProjectVerseRepository;
      AVerseRenderBuffer: TVerseRenderBuffer;
      AVersification: TBibleVersification = bvKJV);
    { Partial export: only these verses ("book,chapter,verse", the list must be
      Sorted) are written; the others are left blank (theWord keeps its
      line positions) or left out (e-Sword, MySword, USFM, USFX). nil: all. }
    property Selection: TStringList read FSelection write FSelection;
    { Verses in the main Bible tree ("book,chapter,verse") in tree order; when
      non-nil and non-empty, concordance export limits to and orders by these
      verses instead of assuming a fixed 66-book theWord layout. }
    property TreeReferences: TStringList read FTreeReferences write FTreeReferences;
    function ExportDestinationTextWithStrongs(const FileName: string;
      ProgressBar: TProgressBar; const Options: TDestinationTextExportOptions;
      StartSession, FinishSession: TExportSessionProc;
      GetReference: TExportReferenceFunc): TExportResult;
    function ExportInterlinearText(const FileName: string;
      ProgressBar: TProgressBar; RulesRx: TRegexList; ReplaceTo: TStringList;
      const Options: TInterlinearTextExportOptions;
      StartSession, FinishSession: TExportSessionProc;
      GetReference: TExportReferenceFunc): TExportResult;
    function ExportPlainSourceText(const FileName: string;
      ProgressBar: TProgressBar; const Properties: string;
      Direction: TTextDirection; StartSession,
      FinishSession: TExportSessionProc): TExportResult;
    function ExportConcordance(const FileName: string;
      ProgressBar: TProgressBar; const Options: TConcordanceExportOptions;
      StartSession, FinishSession: TExportSessionProc;
      GetReference: TExportReferenceFunc;
      SuggestionManager: TSuggestionManager = nil;
      ProgressEvent: TConcordanceExportProgressEvent = nil): TExportResult;
  end;

{$INCLUDE include/bookdefs.inc}

const
  QStrongs: array[etOT..etONT] of SmallInt = (8674, 5624, 14298);

implementation

uses
  bible_versification, lxx_rahlfs_versification, LazUTF8;

resourcestring
  SExportWarningReportFailed = 'Could not save the export warnings report: %s';

constructor TProjectExporter.Create(AScope: TEscopoTexto;
  AVerseRepository: TProjectVerseRepository; AVerseRenderBuffer: TVerseRenderBuffer);
begin
  inherited Create;
  Attach(AScope, AVerseRepository, AVerseRenderBuffer);
end;

procedure TProjectExporter.Attach(AScope: TEscopoTexto;
  AVerseRepository: TProjectVerseRepository; AVerseRenderBuffer: TVerseRenderBuffer;
  AVersification: TBibleVersification);
begin
  FScope := AScope;
  FVersification := AVersification;
  FVerseRepository := AVerseRepository;
  FVerseRenderBuffer := AVerseRenderBuffer;
end;

function TProjectExporter.BuildKJVLineIndexMap(Lines: TStringList): TFPHashList;
var
  Enum: TBibleReferenceEnumerator;
  Idx: PtrUInt;
begin
  Result := nil;
  if not IsProfileVersification(FVersification) then
    Exit;
  Result := TFPHashList.Create;
  FLXXLastLine := -1;
  FLXXLastBook := 0;
  FLXXPending := '';
  FLXXPendingBook := 0;
  Enum := TBibleReferenceEnumerator.Create(FScope, bvKJV);
  try
    Idx := 0;
    while Enum.MoveNext do
    begin
      Lines.Add('');
      Inc(Idx);
      Result.Add(Enum.ReferenceID, Pointer(Idx));
    end;
  finally
    Enum.Free;
  end;
end;

{ Text of Rahlfs-only verses that came before the first KJV verse of their
  book (Esther's Addition A before 1:1) and had nowhere to go yet. }
procedure TProjectExporter.FlushLXXPending(Lines: TStringList);
begin
  if (FLXXPending <> '') and (FLXXLastLine >= 0) and
     (FLXXLastLine < Lines.Count) then
    Lines[FLXXLastLine] := TrimRight(Lines[FLXXLastLine]) + ' ' + FLXXPending;
  FLXXPending := '';
end;

{ An LXX project is exported in KJV verse order through each verse's KJV
  reference. A verse the KJV does not have (a lettered verse, a Greek
  addition such as the Prayer of Azariah or Psalm 151, the parts of Esther)
  is not left out: its text joins the KJV verse of its book before it, or
  the first one after it at the start of a book. Deuterocanonical books go
  to the apocrypha under their KJV Apocrypha references. }
procedure TProjectExporter.AppendLineForExport(Lines, ApocLines, ApocRefs: TStringList;
  KjvMap: TFPHashList; const RefID, KjvRefID, RenderedLine: string);
var
  RawPtr: Pointer;
  LineIdx: PtrUInt;
  Book: Integer;
  Text, ApocRef: string;
  Parts: TStringArray;
begin
  if Assigned(KjvMap) then
  begin
    Book := 0;
    Parts := RefID.Split(',');
    if Length(Parts) = 3 then
      Book := StrToIntDef(Parts[0], 0);
    if Trim(KjvRefID) <> '' then
    begin
      RawPtr := KjvMap.Find(Trim(KjvRefID));
      if RawPtr <> nil then
      begin
        LineIdx := PtrUInt(RawPtr) - 1;
        if LineIdx < PtrUInt(Lines.Count) then
        begin
          Text := RenderedLine;
          if FLXXPending <> '' then
          begin
            if FLXXPendingBook = Book then
            begin
              if Trim(Text) = '' then
                Text := FLXXPending
              else
                Text := FLXXPending + ' ' + Text;
              FLXXPending := '';
            end
            else
              FlushLXXPending(Lines);
          end;
          if Lines[LineIdx] = '' then
            Lines[LineIdx] := Text
          else if Trim(Text) <> '' then
            Lines[LineIdx] := Lines[LineIdx] + ' ' + Text;
          FLXXLastLine := LineIdx;
          FLXXLastBook := Book;
          Exit;
        end;
      end;
    end;
    if (Book >= 1) and (Book <= 39) then
    begin
      { a Rahlfs Old Testament verse with no KJV verse of its own }
      if Trim(RenderedLine) = '' then
        Exit;
      if (FLXXLastBook = Book) and (FLXXLastLine >= 0) then
        Lines[FLXXLastLine] := TrimRight(Lines[FLXXLastLine]) + ' ' + RenderedLine
      else
      begin
        if (FLXXPending <> '') and (FLXXPendingBook <> Book) then
          FlushLXXPending(Lines);
        if FLXXPending = '' then
          FLXXPending := RenderedLine
        else
          FLXXPending := FLXXPending + ' ' + RenderedLine;
        FLXXPendingBook := Book;
      end;
      Exit;
    end;
    if Trim(RenderedLine) <> '' then
    begin
      ApocRef := Trim(KjvRefID);
      if ApocRef = '' then
        ApocRef := RefID;
      if (ApocRefs.Count > 0) and (ApocRefs[ApocRefs.Count - 1] = ApocRef) then
        ApocLines[ApocLines.Count - 1] := ApocLines[ApocLines.Count - 1] + ' ' + RenderedLine
      else
      begin
        ApocLines.Add(RenderedLine);
        ApocRefs.Add(ApocRef);
      end;
    end;
    Exit;
  end;

  if IsApocryphaReference(RefID) then
  begin
    if Trim(RenderedLine) <> '' then
    begin
      ApocLines.Add(RenderedLine);
      ApocRefs.Add(RefID);
    end;
  end
  else
    Lines.Add(RenderedLine);
end;

function TProjectExporter.IsSelected(const ReferenceID: string): Boolean;
var
  Index: Integer;
begin
  Result := (FSelection = nil) or FSelection.Find(ReferenceID, Index);
end;

function TProjectExporter.FirstFilledLine(Lines: TStringList): Integer;
begin
  for Result := 0 to Lines.Count - 1 do
    if Trim(Lines[Result]) <> '' then
      Exit;
  Result := 0;
end;

procedure TProjectExporter.RequireDependencies;
begin
  if not Assigned(FVerseRepository) then
    raise Exception.Create('Project exporter repository is not attached');

  if not Assigned(FVerseRenderBuffer) then
    raise Exception.Create('Project exporter render buffer is not attached');

  if FScope = etNone then
    raise Exception.Create('Project exporter scope is not attached');
end;

class procedure TProjectExporter.ConfigureProgressBar(ProgressBar: TProgressBar;
  MaxValue: Integer);
begin
  if not Assigned(ProgressBar) then
    Exit;

  ProgressBar.Style := pbstNormal;
  ProgressBar.Position := 0;
  ProgressBar.Min := 0;
  ProgressBar.Max := MaxValue;
  ProgressBar.Step := 1;
  ProgressBar.Visible := True;
end;

class procedure TProjectExporter.AdvanceProgressBar(ProgressBar: TProgressBar;
  ProcessMessagesEvery: Integer);
begin
  if not Assigned(ProgressBar) then
    Exit;

  ProgressBar.StepIt;
  if (ProcessMessagesEvery > 0) and ((ProgressBar.Position mod ProcessMessagesEvery) = 0) then
    Application.ProcessMessages;
end;

class function TProjectExporter.CurrentReference(
  GetReference: TExportReferenceFunc): string;
begin
  if Assigned(GetReference) then
    Result := GetReference()
  else
    Result := '';
end;

class function TProjectExporter.FormatCorruptionMessage(const BaseMessage,
  Reference, Details: string): string;
begin
  Result := BaseMessage + #13#10#13#10 + Reference + #13#10 + Details;
end;

class function TProjectExporter.StrongBelongsToScope(const Strong: string;
  Scope: TEscopoTexto): Boolean;
var
  NormalizedStrong: string;
begin
  NormalizedStrong := UpperCase(Strong);
  case Scope of
    etOT:
      Result := NormalizedStrong.StartsWith('H');
    etNT:
      Result := NormalizedStrong.StartsWith('G');
    etONT:
      Result := True;
  else
    Result := False;
  end;
end;

class procedure TProjectExporter.CompleteExport(var ExportResult: TExportResult;
  Errors: TStringList; const FileName: string);
var
  Staging: TExportFileStaging;
begin
  ExportResult.Status := esSuccess;
  if not Assigned(Errors) then
    Exit;
  ExportResult.WarningCount := Errors.Count;
  if Errors.Count = 0 then
    Exit;
  ExportResult.Status := esWarnings;
  if FileName = '' then
    Exit;
  Staging := nil;
  try
    try
      Staging := TExportFileStaging.Create(FileName);
      Errors.SaveToFile(Staging.StagingFileName);
      Staging.Publish;
      ExportResult.ErrorReportFileName := Staging.FinalFileName;
    except
      on E: Exception do
      begin
        Inc(ExportResult.WarningCount);
        ExportResult.ErrorMessage := Format(SExportWarningReportFailed, [E.Message]);
      end;
    end;
  finally
    Staging.Free;
  end;
end;

{ Removes formatting pairs that enclose nothing (<FI><Fi>, <FR><Fr>, ...),
  which an edit can leave behind. Repeats so that nested empties go too. }
function PruneEmptyFormattingTags(const Line: string): string;
const
  EmptyPairs: array[0..11] of string = (
    '<FI><Fi>', '<FR><Fr>', '<FO><Fo>', '<FU><Fu>', '<TS><Ts>', '<RF><Rf>',
    '<b></b>', '<i></i>', '<u></u>', '<s></s>', '<sup></sup>', '<sub></sub>');
var
  Pair: Integer;
  Changed: Boolean;
begin
  Result := Line;
  if Pos('><', Result) = 0 then
    Exit;
  repeat
    Changed := False;
    for Pair := 0 to High(EmptyPairs) do
      if Pos(EmptyPairs[Pair], Result) > 0 then
      begin
        Result := StringReplace(Result, EmptyPairs[Pair], '', [rfReplaceAll]);
        Changed := True;
      end;
  until not Changed;
end;

function DecodeBasicHtmlEntities(const S: string): string;
var
  I, SemPos, CodeVal: Integer;
  Ent, NumStr, TailStr: string;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '&' then
    begin
      SemPos := PosEx(';', S, I + 1);
      if (SemPos > I + 1) and (SemPos - I <= 10) then
      begin
        Ent := Copy(S, I + 1, SemPos - I - 1);
        if Ent = 'amp' then begin Result := Result + '&'; I := SemPos + 1; Continue; end
        else if Ent = 'lt' then begin Result := Result + '<'; I := SemPos + 1; Continue; end
        else if Ent = 'gt' then begin Result := Result + '>'; I := SemPos + 1; Continue; end
        else if Ent = 'quot' then begin Result := Result + '"'; I := SemPos + 1; Continue; end
        else if (Ent = 'apos') or (Ent = '#39') then begin Result := Result + ''''; I := SemPos + 1; Continue; end
        else if Ent = 'nbsp' then begin Result := Result + ' '; I := SemPos + 1; Continue; end
        else if (Length(Ent) >= 2) and (Ent[1] = '#') then
        begin
          if (Length(Ent) >= 3) and ((Ent[2] = 'x') or (Ent[2] = 'X')) then
            NumStr := '$' + Copy(Ent, 3, MaxInt)
          else
            NumStr := Copy(Ent, 2, MaxInt);
          if TryStrToInt(NumStr, CodeVal) and (CodeVal > 0) then
          begin
            TailStr := UnicodeToUTF8(Cardinal(CodeVal));
            Result := Result + TailStr;
            I := SemPos + 1;
            Continue;
          end;
        end;
      end;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

function EncodeTheWordRtfText(const S: string): string;
var
  P: PChar;
  CharLen: Integer;
  CP, Val: Cardinal;
  S16, HiSurr, LoSurr: SmallInt;
begin
  Result := '';
  if S = '' then
    Exit;
  P := PChar(S);
  while P^ <> #0 do
  begin
    CP := UTF8CodepointToUnicode(P, CharLen);
    if CharLen <= 0 then
      CharLen := 1;
    if CP < $80 then
    begin
      case Chr(CP) of
        '\': Result := Result + '\\';
        '{': Result := Result + '\{';
        '}': Result := Result + '\}';
        #13, #10, #9: Result := Result + ' ';
      else
        Result := Result + Chr(CP);
      end;
    end
    else if CP < $10000 then
    begin
      S16 := SmallInt(Word(CP));
      Result := Result + Format('\u%d?', [S16]);
    end
    else
    begin
      Val := CP - $10000;
      HiSurr := SmallInt(Word($D800 + (Val shr 10)));
      LoSurr := SmallInt(Word($DC00 + (Val and $3FF)));
      Result := Result + Format('\u%d?\u%d?', [HiSurr, LoSurr]);
    end;
    Inc(P, CharLen);
  end;
end;

function ExtractHtmlHref(const Attrs: string): string;
var
  LowAttrs: string;
  PosHref, EqPos, QStart, QEnd: Integer;
  QChar: Char;
begin
  Result := '';
  LowAttrs := LowerCase(Attrs);
  PosHref := Pos('href', LowAttrs);
  if PosHref = 0 then
    Exit;
  EqPos := PosHref + 4;
  while (EqPos <= Length(Attrs)) and (Attrs[EqPos] in [' ', #9, #10, #13]) do
    Inc(EqPos);
  if (EqPos > Length(Attrs)) or (Attrs[EqPos] <> '=') then
    Exit;
  QStart := EqPos + 1;
  while (QStart <= Length(Attrs)) and (Attrs[QStart] in [' ', #9, #10, #13]) do
    Inc(QStart);
  if QStart > Length(Attrs) then
    Exit;
  if Attrs[QStart] in ['"', ''''] then
  begin
    QChar := Attrs[QStart];
    QEnd := PosEx(QChar, Attrs, QStart + 1);
    if QEnd > QStart then
      Result := DecodeBasicHtmlEntities(Copy(Attrs, QStart + 1, QEnd - QStart - 1));
  end;
end;

function LooksLikeHtmlAbout(const S: string): Boolean;
const
  Tags: array[0..16] of string = (
    '<p', '<h1', '<h2', '<h3', '<h4', '<br', '<div', '<ol', '<ul',
    '<li', '<a ', '<b', '<i', '<em', '<strong', '<span', '<center'
  );
var
  Low: string;
  Idx: Integer;
begin
  Result := False;
  Low := LowerCase(S);
  for Idx := 0 to High(Tags) do
    if Pos(Tags[Idx], Low) > 0 then
      Exit(True);
end;

function HtmlAboutToTheWordRtf(const AboutStr: string): string;
var
  Trimmed, Body, RawTag, TagBody, TagName, Attrs, AttrsLow, PlainText, Href: string;
  I, Len, GtPos, SpPos, OlIdx, RedDepth: Integer;
  IsClose, InOl, InLink: Boolean;
begin
  Trimmed := Trim(AboutStr);
  if Trimmed = '' then
    Exit('');
  if AnsiStartsText('{\rtf', Trimmed) then
    Exit(Trimmed);
  if not LooksLikeHtmlAbout(Trimmed) then
    Exit(Trimmed);

  Body := '';
  I := 1;
  Len := Length(Trimmed);
  InOl := False;
  OlIdx := 0;
  InLink := False;
  RedDepth := 0;

  while I <= Len do
  begin
    if Trimmed[I] = '<' then
    begin
      GtPos := PosEx('>', Trimmed, I + 1);
      if GtPos = 0 then
      begin
        Body := Body + EncodeTheWordRtfText(DecodeBasicHtmlEntities(Copy(Trimmed, I, MaxInt)));
        Break;
      end;
      RawTag := Trim(Copy(Trimmed, I + 1, GtPos - I - 1));
      I := GtPos + 1;
      if (RawTag = '') or (RawTag[1] = '!') then
        Continue;
      IsClose := RawTag[1] = '/';
      TagBody := RawTag;
      if IsClose then
        Delete(TagBody, 1, 1);
      if (TagBody <> '') and (TagBody[Length(TagBody)] = '/') then
        SetLength(TagBody, Length(TagBody) - 1);
      TagBody := Trim(TagBody);
      SpPos := 1;
      while (SpPos <= Length(TagBody)) and not (TagBody[SpPos] in [' ', #9, #10, #13]) do
        Inc(SpPos);
      if SpPos <= Length(TagBody) then
      begin
        TagName := LowerCase(Copy(TagBody, 1, SpPos - 1));
        Attrs := Trim(Copy(TagBody, SpPos + 1, MaxInt));
      end
      else
      begin
        TagName := LowerCase(TagBody);
        Attrs := '';
      end;
      AttrsLow := LowerCase(Attrs);

      if not IsClose then
      begin
        if (TagName = 'h1') or (TagName = 'h2') then
        begin
          if Pos('center', AttrsLow) > 0 then
            Body := Body + '\pard\qc\sa120\b\fs28 '
          else
            Body := Body + '\pard\sa120\b\fs28 ';
        end
        else if (TagName = 'h3') or (TagName = 'h4') then
          Body := Body + '\pard\sb120\sa80\b\fs24 '
        else if TagName = 'center' then
          Body := Body + '\qc '
        else if TagName = 'p' then
        begin
          if Pos('text-indent', AttrsLow) > 0 then
            Body := Body + '\pard\fi360\sa120 '
          else
            Body := Body + '\pard\sa120 ';
        end
        else if TagName = 'ol' then
        begin
          InOl := True;
          OlIdx := 0;
        end
        else if TagName = 'ul' then
          InOl := False
        else if TagName = 'li' then
        begin
          if InOl then
          begin
            Inc(OlIdx);
            Body := Body + Format('\pard\li360\fi-240\sa80 %d. ', [OlIdx]);
          end
          else
            Body := Body + '\pard\li360\fi-240\sa80 \bullet  ';
        end
        else if TagName = 'br' then
          Body := Body + '\line '
        else if (TagName = 'b') or (TagName = 'strong') or (TagName = 'code') then
          Body := Body + '\b '
        else if (TagName = 'i') or (TagName = 'em') then
          Body := Body + '\i '
        else if TagName = 'u' then
          Body := Body + '\ul '
        else if TagName = 'span' then
        begin
          if (Pos('color', AttrsLow) > 0) and (Pos('red', AttrsLow) > 0) then
          begin
            Inc(RedDepth);
            Body := Body + '\cf2 ';
          end;
        end
        else if TagName = 'a' then
        begin
          Href := ExtractHtmlHref(Attrs);
          if (Href <> '') and (not InLink) then
          begin
            Body := Body + '{\field{\*\fldinst{HYPERLINK "' + EncodeTheWordRtfText(Href) + '"}}{\fldrslt\cf1\ul ';
            InLink := True;
          end;
        end;
      end
      else
      begin
        if (TagName = 'h1') or (TagName = 'h2') or (TagName = 'h3') or (TagName = 'h4') then
          Body := Body + '\b0\fs20\par '
        else if (TagName = 'p') or (TagName = 'li') then
          Body := Body + '\par '
        else if TagName = 'ol' then
          InOl := False
        else if (TagName = 'b') or (TagName = 'strong') or (TagName = 'code') then
          Body := Body + '\b0 '
        else if (TagName = 'i') or (TagName = 'em') then
          Body := Body + '\i0 '
        else if TagName = 'u' then
          Body := Body + '\ulnone '
        else if TagName = 'span' then
        begin
          if RedDepth > 0 then
          begin
            Dec(RedDepth);
            Body := Body + '\cf0 ';
          end;
        end
        else if TagName = 'a' then
        begin
          if InLink then
          begin
            Body := Body + '}}';
            InLink := False;
          end;
        end;
      end;
      Continue;
    end;

    SpPos := PosEx('<', Trimmed, I);
    if SpPos = 0 then
    begin
      PlainText := Copy(Trimmed, I, MaxInt);
      I := Len + 1;
    end
    else
    begin
      PlainText := Copy(Trimmed, I, SpPos - I);
      I := SpPos;
    end;
    Body := Body + EncodeTheWordRtfText(DecodeBasicHtmlEntities(PlainText));
  end;

  if InLink then
    Body := Body + '}}';
  Body := TrimRight(Body);
  if AnsiEndsStr('\par', Body) then
    SetLength(Body, Length(Body) - 4);
  Body := TrimRight(Body);
  Result := '{\rtf1\ansi\deff0{\fonttbl{\f0\fnil\fcharset0 Segoe UI;}}{\colortbl ;\red0\green0\blue238;\red204\green0\blue0;}\uc1\pard\f0\fs20 ' + Body + '}';
end;

function NormalizeTheWordAboutToRtf(const Properties: string): string;
var
  Lines, OutLines: TStringList;
  I: Integer;
  Line, Val: string;
begin
  Lines := TStringList.Create;
  OutLines := TStringList.Create;
  try
    Lines.Text := Properties;
    I := 0;
    while I < Lines.Count do
    begin
      Line := Lines[I];
      if AnsiStartsText('about=', TrimLeft(Line)) then
      begin
        Val := Copy(Line, Pos('=', Line) + 1, MaxInt);
        while (Val <> '') and (Val[Length(Val)] = '\') and (I + 1 < Lines.Count) do
        begin
          Inc(I);
          Val := Copy(Val, 1, Length(Val) - 1) + ' ' + TrimLeft(Lines[I]);
        end;
        OutLines.Add('about=' + HtmlAboutToTheWordRtf(Val));
      end
      else
        OutLines.Add(Line);
      Inc(I);
    end;
    OutLines.LineBreak := #13#10;
    Result := OutLines.Text;
    if AnsiEndsStr(#13#10, Result) and not AnsiEndsStr(#13#10, Properties) and not AnsiEndsStr(#10, Properties) then
      SetLength(Result, Length(Result) - 2);
  finally
    OutLines.Free;
    Lines.Free;
  end;
end;

class procedure TProjectExporter.WriteTheWordBible(Verses: TStringList;
  const FileName, Properties: string; Direction: TTextDirection);
var
  Stream: TFileStream;
  Index: Integer;
  FinalProps: string;
begin
  // one verse per line: stray CR/LF inside a verse would shift every
  // following verse in theWord (as the 1.0.1 mod's export guarded against)
  for Index := 0 to Verses.Count - 1 do
  begin
    if (Pos(#13, Verses[Index]) > 0) or (Pos(#10, Verses[Index]) > 0) then
      Verses[Index] := StringReplace(StringReplace(Verses[Index], #13#10, ' ',
        [rfReplaceAll]), #10, ' ', [rfReplaceAll]).Replace(#13, ' ');
    Verses[Index] := PruneEmptyFormattingTags(Verses[Index]);
  end;
  Verses.LineBreak := #13#10;
  Verses.Add('');
  FinalProps := NormalizeTheWordR2LProperties(NormalizeTheWordAboutToRtf(Properties), Direction);
  Verses.Add(FinalProps);
  Verses[0] := #239#187#191 + Verses.Strings[0];
  Stream := TFileStream.Create(FileName, fmCreate or fmOpenWrite or fmShareDenyNone);
  try
    Stream.Size := 0;
    Verses.SaveToStream(Stream);
  finally
    Stream.Free;
  end;
end;

function IsESwordOrUSFMExport(const FileName: string): Boolean;
begin
  // .mybible is a MySword module, written by TMySwordModule, not by the e-Sword writer
  Result := (not SameText(ExtractFileExt(FileName), '.mybible')) and
    (TESwordModule.IsESwordFileName(FileName) or
     TESwordModule.IsUSFMOrUSFXFileName(FileName) or
     TESwordModule.IsUSFMZipFileName(FileName));
end;

function ExportPublishModeForFile(const FileName: string): TExportPublishMode;
begin
  if TESwordModule.IsUSFMZipFileName(FileName) then
    Result := epReplaceFile
  else if TESwordModule.IsUSFMOrUSFXFileName(FileName) then
    Result := epTextModule
  else if SameText(ExtractFileExt(FileName), '.mybible') or
          TESwordModule.IsESwordFileName(FileName) then
    Result := epSQLiteModule
  else
    Result := epTextModule;
end;

class function TProjectExporter.IsApocryphaReference(const ReferenceID: string): Boolean;
var
  CommaPos: Integer;
begin
  CommaPos := Pos(',', ReferenceID);
  Result := (CommaPos > 1) and (StrToIntDef(Copy(ReferenceID, 1, CommaPos - 1), 0) >= 67);
end;

{ USFM in the project's published versification: the books in the layout's
  order (file numbers follow it; books outside the layout come after, by
  number), each book's chapters and rows as the project holds them, and the
  printed verse numbers (Gen 31:50a stays \v 50a). }
procedure TProjectExporter.WritePublishedUSFM(RowLines, RowRefs: TStringList;
  const FileName, FinalFileName, Properties: string; ZipOnly: Boolean);
var
  FileNo: array[0..87] of Integer;
  Keys, Verses, Refs, Labels, Names, Numbers: TStringList;
  B, C, V, I, Row, Count, Idx, No: Integer;
  Parts: TStringArray;
begin
  for B := 0 to 87 do
    FileNo[B] := 0;
  Count := ProfileBookCount(FVersification);
  for B := 1 to 87 do
  begin
    Idx := ProfileBookOrderIndex(FVersification, B);
    if Idx >= 0 then
      FileNo[B] := Idx + 1;
  end;
  for B := 1 to 87 do
    if FileNo[B] = 0 then
    begin
      Inc(Count);
      FileNo[B] := Count;
    end;

  Keys := TStringList.Create;
  Verses := TStringList.Create;
  Refs := TStringList.Create;
  Labels := TStringList.Create;
  Names := TStringList.Create;
  Numbers := TStringList.Create;
  try
    for I := 0 to Min(RowLines.Count, RowRefs.Count) - 1 do
    begin
      if Trim(RowLines[I]) = '' then
        Continue;
      Parts := RowRefs[I].Split(',');
      if Length(Parts) <> 3 then
        Continue;
      B := StrToIntDef(Parts[0], 0);
      C := StrToIntDef(Parts[1], -1);
      V := StrToIntDef(Parts[2], -1);
      if (B < 1) or (C < 0) or (V < 0) then
        Continue;
      if B <= 87 then
        No := FileNo[B] - 1
      else
        No := 999;
      Keys.AddObject(Format('%.4d|%.6d|%.6d', [No, C, V]), TObject(PtrInt(I)));
    end;
    Keys.Sort;
    for I := 0 to Keys.Count - 1 do
    begin
      Row := PtrInt(Keys.Objects[I]);
      Parts := RowRefs[Row].Split(',');
      B := StrToInt(Parts[0]);
      C := StrToInt(Parts[1]);
      V := StrToInt(Parts[2]);
      Verses.Add(RowLines[Row]);
      Refs.Add(RowRefs[Row]);
      if IsProfileOTBook(FVersification, B) then
        Labels.Add(ProfileVerseLabel(FVersification, B, C, V))
      else
        Labels.Add(IntToStr(V));
      Names.Add(ProfileBookName(FVersification, B));
      if B <= 87 then
        Numbers.Add(IntToStr(FileNo[B]))
      else
        Numbers.Add('99');
    end;
    TESwordModule.ExportUSFMBibleLabeled(Verses, Refs, Labels, Names, Numbers,
      FileName, FinalFileName, Properties, ZipOnly);
  finally
    Numbers.Free;
    Names.Free;
    Labels.Free;
    Refs.Free;
    Verses.Free;
    Keys.Free;
  end;
end;

procedure TProjectExporter.WriteESwordOrUSFMBible(Verses: TStringList;
  const FileName, FinalFileName, Properties: string; ExtraVerses: TStringList;
  ExtraRefIDs: TStringList);
var
  RefIDs, AllVerses: TStringList;
  Module: TESwordModule;
  BookIndex, ChapterIndex, VerseIndex, Line, ExtraIndex: Integer;
  HasOT, HasNT, HasApocrypha: Boolean;
begin
  HasOT := FScope in [etOT, etONT];
  HasNT := FScope in [etNT, etONT];
  HasApocrypha := False;
  RefIDs := TStringList.Create;
  AllVerses := TStringList.Create;
  try
    for BookIndex := 0 to QLivros[FScope] - 1 do
      for ChapterIndex := 0 to QCapitulos[FScope][BookIndex] - 1 do
        for VerseIndex := 0 to QVersiculos[FScope][QCapLivros[FScope][BookIndex] + ChapterIndex - 1] - 1 do
          RefIDs.Add(Format('%d,%d,%d', [BookIndex + OffsetLivros[FScope] + 1,
            ChapterIndex + 1, VerseIndex + 1]));

    // canonical lines, in scope order
    for Line := 0 to Min(Verses.Count, RefIDs.Count) - 1 do
      AllVerses.Add(Verses[Line]);
    while RefIDs.Count > AllVerses.Count do
      RefIDs.Delete(RefIDs.Count - 1);

    // apocrypha lines follow the canonical books
    if Assigned(ExtraVerses) and Assigned(ExtraRefIDs) then
      for ExtraIndex := 0 to Min(ExtraVerses.Count, ExtraRefIDs.Count) - 1 do
        if Trim(ExtraVerses[ExtraIndex]) <> '' then
        begin
          AllVerses.Add(ExtraVerses[ExtraIndex]);
          RefIDs.Add(ExtraRefIDs[ExtraIndex]);
          HasApocrypha := True;
        end;
    if HasApocrypha then
      HasOT := True;

    if TESwordModule.IsUSFXFileName(FileName) then
      TESwordModule.ExportUSFXBible(AllVerses, RefIDs, FileName, Properties, HasOT, HasNT)
    else if TESwordModule.IsUSFMZipFileName(FileName) then
      TESwordModule.ExportUSFMBibleEx(AllVerses, RefIDs, FileName, FinalFileName,
        Properties, HasOT, HasNT, True)
    else if TESwordModule.IsUSFMFileName(FileName) then
      TESwordModule.ExportUSFMBibleEx(AllVerses, RefIDs, FileName, FinalFileName,
        Properties, HasOT, HasNT, False)
    else
    begin
      Module := TESwordModule.Create(FileName, HasOT, HasNT, True, Properties,
        SameText(ExtractFileExt(FileName), '.bbli'), HasApocrypha);
      try
        for Line := 0 to Min(AllVerses.Count, RefIDs.Count) - 1 do
        begin
          if Assigned(FSelection) and (Trim(AllVerses[Line]) = '') then
            Continue;
          SScanf(RefIDs[Line], '%d,%d,%d', [@BookIndex, @ChapterIndex, @VerseIndex]);
          Module.AddVerse(AllVerses[Line], BookIndex, ChapterIndex, VerseIndex);
        end;
        Module.Commit;
      finally
        Module.Free;
      end;
    end;
  finally
    AllVerses.Free;
    RefIDs.Free;
  end;
end;

procedure TProjectExporter.WriteMySwordBible(Verses: TStringList;
  const FileName, Properties: string; ExtraVerses: TStringList;
  ExtraRefIDs: TStringList);
var
  Module: TMySwordModule;
  RefIDs, AllVerses: TStringList;
  BookIndex, ChapterIndex, VerseIndex, Line, ExtraIndex: Integer;
  HasOT, HasNT, HasApocrypha, HasStrongs: Boolean;
  Text: string;
begin
  HasOT := FScope in [etOT, etONT];
  HasNT := FScope in [etNT, etONT];
  HasApocrypha := False;
  HasStrongs := False;
  RefIDs := TStringList.Create;
  AllVerses := TStringList.Create;
  try
    for BookIndex := 0 to QLivros[FScope] - 1 do
      for ChapterIndex := 0 to QCapitulos[FScope][BookIndex] - 1 do
        for VerseIndex := 0 to QVersiculos[FScope][QCapLivros[FScope][BookIndex] + ChapterIndex - 1] - 1 do
          RefIDs.Add(Format('%d,%d,%d', [BookIndex + OffsetLivros[FScope] + 1,
            ChapterIndex + 1, VerseIndex + 1]));

    // canonical lines, in scope order (never more lines than verses)
    for Line := 0 to Min(Verses.Count, RefIDs.Count) - 1 do
      AllVerses.Add(Verses[Line]);
    while RefIDs.Count > AllVerses.Count do
      RefIDs.Delete(RefIDs.Count - 1);

    // apocrypha lines (book 67+) follow the canonical books
    if Assigned(ExtraVerses) and Assigned(ExtraRefIDs) then
      for ExtraIndex := 0 to Min(ExtraVerses.Count, ExtraRefIDs.Count) - 1 do
        if Trim(ExtraVerses[ExtraIndex]) <> '' then
        begin
          AllVerses.Add(ExtraVerses[ExtraIndex]);
          RefIDs.Add(ExtraRefIDs[ExtraIndex]);
          HasApocrypha := True;
        end;
    if HasApocrypha then
      HasOT := True;

    // empty formatting pairs are dropped; MySword wants <RX1.2.3>, not the
    // theWord spelling <RX 1.2.3>
    for Line := 0 to AllVerses.Count - 1 do
    begin
      Text := PruneEmptyFormattingTags(AllVerses[Line]);
      Text := StringReplace(Text, '<RX ', '<RX', [rfReplaceAll]);
      AllVerses[Line] := Text;
      if (Pos('<WG', Text) > 0) or (Pos('<WH', Text) > 0) then
        HasStrongs := True;
    end;

    Module := TMySwordModule.Create(FileName, HasOT, HasNT, HasStrongs, Properties);
    try
      for Line := 0 to AllVerses.Count - 1 do
      begin
        if Assigned(FSelection) and (Trim(AllVerses[Line]) = '') then
          Continue;
        SScanf(RefIDs[Line], '%d,%d,%d', [@BookIndex, @ChapterIndex, @VerseIndex]);
        Module.AddVerse(AllVerses[Line], BookIndex, ChapterIndex, VerseIndex);
      end;
      Module.Commit;
    finally
      Module.Free;
    end;
  finally
    AllVerses.Free;
    RefIDs.Free;
  end;
end;

function TProjectExporter.ExportDestinationTextWithStrongs(
  const FileName: string; ProgressBar: TProgressBar;
  const Options: TDestinationTextExportOptions; StartSession,
  FinishSession: TExportSessionProc; GetReference: TExportReferenceFunc): TExportResult;
var
  VerseData: TVerseData;
  Lines, ApocLines, ApocRefs: TStringList;
  RowLines, RowRefs: TStringList;
  Errors: TStringList;
  HasTags: Boolean;
  RenderedLine: string;
  CorruptionDetails: string;
  ProjectionBaseMessage: string;
  Reference: string;
  FirstLine: Integer;
  KjvMap: TFPHashList;
  Staging: TExportFileStaging;
begin
  Result := Default(TExportResult);
  Lines := nil;
  ApocLines := nil;
  ApocRefs := nil;
  RowLines := nil;
  RowRefs := nil;
  Errors := nil;
  KjvMap := nil;
  Staging := nil;
  try
    try
    RequireDependencies;
    ConfigureProgressBar(ProgressBar, DeclaredBibleVerseCount(FScope, FVersification));
    Lines := TStringList.Create;
    ApocLines := TStringList.Create;
    ApocRefs := TStringList.Create;
    RowLines := TStringList.Create;
    RowRefs := TStringList.Create;
    Errors := TStringList.Create;
    KjvMap := BuildKJVLineIndexMap(Lines);

    if Assigned(StartSession) then
      StartSession;
    try
      FVerseRepository.First;
      while not FVerseRepository.EOF do
      begin
        VerseData := FVerseRepository.ReadCurrentVerseData;
        if not IsSelected(FVerseRepository.CurrentReferenceID) then
        begin
          { a verse that was not chosen is exported empty }
          VerseData.OriginalText := '';
          VerseData.TranslatedText := '';
          VerseData.Associations := '';
          VerseData.Comments := '';
        end;
        RenderedLine := VerseData.TranslatedText;
        if (VerseData.Associations <> '') and
          (not FVerseRenderBuffer.TryBuildDestinationLineONT(
              VerseData.OriginalText,
              VerseData.TranslatedText,
              VerseData.Associations,
              Options.ExportMorphology,
              Options.ExportNAAsItalics,
              Options.MarkReusedStrongs,
              Options.MarkUntranslatedStrongs,
              RenderedLine,
              CorruptionDetails)) then
        begin
          Errors.Add(FormatCorruptionMessage(Options.CorruptedDataMessage,
            CurrentReference(GetReference), CorruptionDetails) + #13#10);
          RenderedLine := VerseData.TranslatedText;
        end;

        try
          RenderedLine := string(AppendEditorialCommentAsRF(
            UnicodeString(RenderedLine), UnicodeString(VerseData.Comments),
            Options.ExportComments));
        except
          on E: ERFEditorialCommentProjectionError do
          begin
            Reference := CurrentReference(GetReference);
            if Reference = '' then
              Reference := FVerseRepository.CurrentReferenceID;
            ProjectionBaseMessage := Options.CorruptedDataMessage;
            if ProjectionBaseMessage = '' then
              ProjectionBaseMessage :=
                'Unable to export editorial comment as a translator note.';
            raise ERFEditorialCommentProjectionError.Create(
              FormatCorruptionMessage(ProjectionBaseMessage, Reference,
                E.Message));
          end;
        end;

        AppendLineForExport(Lines, ApocLines, ApocRefs, KjvMap,
          FVerseRepository.CurrentReferenceID,
          FVerseRepository.CurrentKJVReferenceID, RenderedLine);
        { every row as it is, for USFM in the project's own versification }
        RowLines.Add(RenderedLine);
        RowRefs.Add(FVerseRepository.CurrentReferenceID);

        AdvanceProgressBar(ProgressBar, 50);
        FVerseRepository.Next;
      end;
    finally
      if Assigned(FinishSession) then
        FinishSession;
    end;

    if Assigned(KjvMap) then
      FlushLXXPending(Lines);
    Result.ProcessedVerseCount := Lines.Count;
    Staging := TExportFileStaging.Create(FileName);
      if IsProfileVersification(FVersification) and
         (TESwordModule.IsUSFMZipFileName(FileName) or
          TESwordModule.IsUSFMFileName(FileName)) then
        { an LXX / Catholic project: USFM keeps the published versification
          (the layout's book order and printed verse numbers such as 50a);
          theWord and e-Sword stay in KJV verse slots }
        WritePublishedUSFM(RowLines, RowRefs, Staging.StagingFileName,
          Staging.FinalFileName, Options.Properties,
          TESwordModule.IsUSFMZipFileName(FileName))
      else if IsESwordOrUSFMExport(FileName) then
        WriteESwordOrUSFMBible(Lines, Staging.StagingFileName, Staging.FinalFileName,
          Options.Properties, ApocLines, ApocRefs)
      else if SameText(ExtractFileExt(FileName), '.mybible') then
        WriteMySwordBible(Lines, Staging.StagingFileName, Options.Properties,
          ApocLines, ApocRefs)
      else
      begin
        { the marker goes on the first verse that has text }
        FirstLine := FirstFilledLine(Lines);
        HasTags := (Lines.Count > 0) and
          ((Pos('<WG', Lines[FirstLine]) > 0) or (Pos('<WH', Lines[FirstLine]) > 0));
        if (Lines.Count > 0) and not HasTags then
          Lines[FirstLine] := Lines[FirstLine] + '<_MORPH_>';

        WriteTheWordBible(Lines, Staging.StagingFileName, Options.Properties,
          Options.Direction);
      end;
    Staging.Publish(ExportPublishModeForFile(FileName));
    Result.OutputFileName := Staging.FinalFileName;
    CompleteExport(Result, Errors, Options.ErrorReportFileName);
    except
      on E: Exception do
      begin
        Result.Status := esFailed;
        Result.ErrorMessage := E.Message;
      end;
    end;
  finally
    Staging.Free;
    FreeAndNil(KjvMap);
    FreeAndNil(Lines);
    FreeAndNil(ApocLines);
    FreeAndNil(ApocRefs);
    FreeAndNil(RowLines);
    FreeAndNil(RowRefs);
    FreeAndNil(Errors);
    if Assigned(ProgressBar) then
      ProgressBar.Visible := False;
  end;
end;

function TProjectExporter.ExportInterlinearText(const FileName: string;
  ProgressBar: TProgressBar; RulesRx: TRegexList; ReplaceTo: TStringList;
  const Options: TInterlinearTextExportOptions; StartSession,
  FinishSession: TExportSessionProc; GetReference: TExportReferenceFunc): TExportResult;
var
  RuleIndex: Integer;
  VerseData: TVerseData;
  Lines, ApocLines, ApocRefs: TStringList;
  Errors: TStringList;
  RenderedLine: string;
  CorruptionDetails: string;
  RenderMode: TRenderInterlinearMode;
  Selected: Boolean;
  KjvMap: TFPHashList;
  Staging: TExportFileStaging;
begin
  Result := Default(TExportResult);
  Lines := nil;
  ApocLines := nil;
  ApocRefs := nil;
  Errors := nil;
  KjvMap := nil;
  Staging := nil;
  try
    try
    RequireDependencies;
    ConfigureProgressBar(ProgressBar, DeclaredBibleVerseCount(FScope, FVersification));
    Lines := TStringList.Create;
    ApocLines := TStringList.Create;
    ApocRefs := TStringList.Create;
    Errors := TStringList.Create;
    KjvMap := BuildKJVLineIndexMap(Lines);
    if SameText(ExtractFileExt(FileName), '.mybible') then
      RenderMode := rimMySword
    else
      RenderMode := rimTheWord;

    if Assigned(StartSession) then
      StartSession;
    try
      FVerseRepository.First;
      while not FVerseRepository.EOF do
      begin
        VerseData := FVerseRepository.ReadCurrentVerseData;
        Selected := IsSelected(FVerseRepository.CurrentReferenceID);
        if not Selected then
        begin
          VerseData.OriginalText := '';
          VerseData.TranslatedText := '';
          VerseData.Associations := '';
        end;
        RenderedLine := VerseData.OriginalText;
        if (VerseData.Associations <> '') and
          (not FVerseRenderBuffer.TryBuildInterlinearLine(
              VerseData.OriginalText,
              VerseData.TranslatedText,
              VerseData.Associations,
              RenderMode,
              RenderedLine,
              CorruptionDetails)) then
        begin
          Errors.Add(FormatCorruptionMessage(Options.CorruptedDataMessage,
            CurrentReference(GetReference), CorruptionDetails) + #13#10);
          RenderedLine := VerseData.OriginalText;
        end;

        if Assigned(RulesRx) and Selected then
          for RuleIndex := 0 to RulesRx.Count - 1 do
          begin
            try
              RenderedLine := RulesRx[RuleIndex].Replace(RenderedLine,
                ReplaceTo[RuleIndex]);
            except
              on E: Exception do
                Errors.Add(Options.VerseRuleReplaceErrorMessage + #13#10#13#10 +
                  CurrentReference(GetReference) + #13#10 + E.Message + #13#10);
            end;
          end;

        AppendLineForExport(Lines, ApocLines, ApocRefs, KjvMap,
          FVerseRepository.CurrentReferenceID,
          FVerseRepository.CurrentKJVReferenceID, RenderedLine);

        AdvanceProgressBar(ProgressBar, 50);
        FVerseRepository.Next;
      end;
    finally
      if Assigned(FinishSession) then
        FinishSession;
    end;

    if Assigned(KjvMap) then
      FlushLXXPending(Lines);
    Result.ProcessedVerseCount := Lines.Count;
    Staging := TExportFileStaging.Create(FileName);
      if IsESwordOrUSFMExport(FileName) then
        WriteESwordOrUSFMBible(Lines, Staging.StagingFileName, Staging.FinalFileName,
          Options.Properties, ApocLines, ApocRefs)
      else if SameText(ExtractFileExt(FileName), '.mybible') then
        WriteMySwordBible(Lines, Staging.StagingFileName, Options.Properties,
          ApocLines, ApocRefs)
      else
        WriteTheWordBible(Lines, Staging.StagingFileName, Options.Properties,
          Options.Direction);
    Staging.Publish(ExportPublishModeForFile(FileName));
    Result.OutputFileName := Staging.FinalFileName;
    CompleteExport(Result, Errors, Options.ErrorReportFileName);
    except
      on E: Exception do
      begin
        Result.Status := esFailed;
        Result.ErrorMessage := E.Message;
      end;
    end;
  finally
    Staging.Free;
    FreeAndNil(KjvMap);
    FreeAndNil(Lines);
    FreeAndNil(ApocLines);
    FreeAndNil(ApocRefs);
    FreeAndNil(Errors);
    if Assigned(ProgressBar) then
      ProgressBar.Visible := False;
  end;
end;

function TProjectExporter.ExportPlainSourceText(const FileName: string;
  ProgressBar: TProgressBar; const Properties: string;
  Direction: TTextDirection; StartSession,
  FinishSession: TExportSessionProc): TExportResult;
var
  VerseData: TVerseData;
  Lines, ApocLines, ApocRefs: TStringList;
  RenderedLine: string;
  KjvMap: TFPHashList;
  Staging: TExportFileStaging;
begin
  Result := Default(TExportResult);
  Lines := nil;
  ApocLines := nil;
  ApocRefs := nil;
  KjvMap := nil;
  Staging := nil;
  try
    try
      RequireDependencies;
      ConfigureProgressBar(ProgressBar, DeclaredBibleVerseCount(FScope, FVersification));
      Lines := TStringList.Create;
      ApocLines := TStringList.Create;
      ApocRefs := TStringList.Create;
      KjvMap := BuildKJVLineIndexMap(Lines);

      if Assigned(StartSession) then
        StartSession;
      try
        FVerseRepository.First;
        while not FVerseRepository.EOF do
        begin
          VerseData := FVerseRepository.ReadCurrentVerseData;
          if IsSelected(FVerseRepository.CurrentReferenceID) then
            RenderedLine := VerseData.OriginalText
          else
            RenderedLine := '';

          AppendLineForExport(Lines, ApocLines, ApocRefs, KjvMap,
            FVerseRepository.CurrentReferenceID,
            FVerseRepository.CurrentKJVReferenceID, RenderedLine);

          AdvanceProgressBar(ProgressBar, 50);
          FVerseRepository.Next;
        end;
      finally
        if Assigned(FinishSession) then
          FinishSession;
      end;

      if Assigned(KjvMap) then
      FlushLXXPending(Lines);
    Result.ProcessedVerseCount := Lines.Count;
      Staging := TExportFileStaging.Create(FileName);
      if IsESwordOrUSFMExport(FileName) then
        WriteESwordOrUSFMBible(Lines, Staging.StagingFileName, Staging.FinalFileName,
          Properties, ApocLines, ApocRefs)
      else if SameText(ExtractFileExt(FileName), '.mybible') then
        WriteMySwordBible(Lines, Staging.StagingFileName, Properties,
          ApocLines, ApocRefs)
      else
        WriteTheWordBible(Lines, Staging.StagingFileName, Properties, Direction);

      Staging.Publish(ExportPublishModeForFile(FileName));
      Result.OutputFileName := Staging.FinalFileName;
      CompleteExport(Result, nil, '');
    except
      on E: Exception do
      begin
        Result.Status := esFailed;
        Result.ErrorMessage := E.Message;
      end;
    end;
  finally
    Staging.Free;
    FreeAndNil(KjvMap);
    FreeAndNil(Lines);
    FreeAndNil(ApocLines);
    FreeAndNil(ApocRefs);
    if Assigned(ProgressBar) then
      ProgressBar.Visible := False;
  end;
end;

function TProjectExporter.PlainVerseText(const XML: string): string;
var
  Token: TSyntagmToken;
  Tokenizer: TONTTokenizer;
  RFBody: string;
  RFClosingTag: string;
begin
  Result := '';
  Tokenizer := TTokenizerFactory.CreateTokenizer(
    FVerseRenderBuffer.DestinationVerse.TokenizerVersion, XML);
  try
    while Tokenizer.ReadSyntagm(Token) <> skNull do
    begin
      if Token.Kind = skTag then
      begin
        if IsRFOpeningTag(Token.Value) then
        begin
          ReadRFNoteBody(Tokenizer, RFBody, RFClosingTag);
          Continue;
        end;
        if AnsiStartsStr('<TS', Token.Value) then
        begin
          Tokenizer.ReadToTag(Token, '<Ts>');
          Continue;
        end;
      end;
      if Token.Kind in [skWhitespace, skSyntagm, skPunctuation] then
        Result := Result + Token.Value;
    end;
  finally
    Tokenizer.Free;
  end;
  Result := Trim(Result);
end;

function CompareStrongCodes(List: TStringList; Index1, Index2: Integer): Integer;
var
  A, B, RestA, RestB: string;
  PrefixA, PrefixB: Char;
  NumA, NumB: Int64;
  LenA, LenB, PosA, PosB: Integer;
begin
  A := UpperCase(Trim(List[Index1]));
  B := UpperCase(Trim(List[Index2]));
  if (A = '') or (B = '') then
    Exit(CompareStr(A, B));
  PrefixA := A[1];
  PrefixB := B[1];
  if PrefixA <> PrefixB then
  begin
    if PrefixA = 'H' then Exit(-1);
    if PrefixB = 'H' then Exit(1);
    Exit(Ord(PrefixA) - Ord(PrefixB));
  end;
  LenA := Length(A);
  PosA := 2;
  NumA := 0;
  while (PosA <= LenA) and (A[PosA] in ['0'..'9']) do
  begin
    if NumA < 1000000000 then
      NumA := NumA * 10 + (Ord(A[PosA]) - Ord('0'));
    Inc(PosA);
  end;
  LenB := Length(B);
  PosB := 2;
  NumB := 0;
  while (PosB <= LenB) and (B[PosB] in ['0'..'9']) do
  begin
    if NumB < 1000000000 then
      NumB := NumB * 10 + (Ord(B[PosB]) - Ord('0'));
    Inc(PosB);
  end;
  if (PosA > 2) and (PosB > 2) and (NumA <> NumB) then
  begin
    if NumA < NumB then Exit(-1) else Exit(1);
  end;
  RestA := Copy(A, PosA, MaxInt);
  RestB := Copy(B, PosB, MaxInt);
  Result := CompareStr(RestA, RestB);
  if Result = 0 then
    Result := CompareStr(A, B);
end;

procedure TProjectExporter.AddIndexedConcordanceOccurrence(
  const Data: TConcordanceOccurrenceData);
var
  Context: string;
  OrderPtr: PtrUInt;
  EffectiveOrder: Integer;
begin
  if not Assigned(FActiveConcordance) then
    Exit;

  if Assigned(FReferenceOrderMap) then
  begin
    OrderPtr := PtrUInt(FReferenceOrderMap.Find(Data.ReferenceID));
    if OrderPtr = 0 then
      Exit;
    EffectiveOrder := Integer(OrderPtr - 1);
  end
  else
  begin
    if not IsSelected(Data.ReferenceID) then
      Exit;
    EffectiveOrder := Data.ReferenceOrder;
  end;

  Context := '';
  if Data.ReferenceID <> FLastIndexedReference then
  begin
    Inc(FIndexedVerseCount);
    FLastIndexedReference := Data.ReferenceID;
    if FIndexedIncludeVerseContext then
      FLastIndexedContext := PlainVerseText(Data.DestinationText);
  end;
  if FIndexedIncludeVerseContext then
    Context := FLastIndexedContext;

  FActiveConcordance.AddOccurrence(Data.SourcePhrase, Data.TargetPhrase,
    Data.ReferenceID, Context, Data.Occurrences, EffectiveOrder);
  Inc(FIndexedProcessed);
  if Assigned(FIndexedProgressEvent) and
    ((FIndexedProcessed mod 100) = 0) then
  begin
    FIndexedProgressEvent(cepReadingAssociations,
      FIndexedProcessed, FIndexedTotal);
    Application.ProcessMessages;
  end;
end;

function TProjectExporter.ExportConcordance(const FileName: string;
  ProgressBar: TProgressBar; const Options: TConcordanceExportOptions;
  StartSession, FinishSession: TExportSessionProc;
  GetReference: TExportReferenceFunc; SuggestionManager: TSuggestionManager;
  ProgressEvent: TConcordanceExportProgressEvent): TExportResult;
var
  VerseData: TVerseData;
  Concordance: TConcordance;
  Entries: TStringList;
  Errors: TStringList;
  Dictionary: TTheWordDictionary;
  LemmaRegex: IRegex;
  Match: IMatch;
  AssociationData: TAssociationPairDataArray;
  Entry: string;
  Strong: string;
  Lemma: string;
  CorruptionDetails: string;
  TitleText: string;
  Context: string;
  ReferenceOrder: Integer;
  FormattedEntries: Integer;
  ReadingTotal: Integer;
  UseIndexedOccurrences: Boolean;
  UnindexedReferences: TStringList;
  Staging: TExportFileStaging;
  ExportedStrongs: TFPHashList;
  ExtraStrongs: TStringList;
  LemmasPath, NormStrong: string;
  HasGreek, HasHebrew: Boolean;
  TotalStrongs, SelectedTreeCount, TreeIdx: Integer;

  procedure ReportProgress(Phase: TConcordanceExportPhase;
    Current, Total: Integer; ForceMessages: Boolean = False);
  begin
    if Assigned(ProgressEvent) then
      ProgressEvent(Phase, Current, Total)
    else if Assigned(ProgressBar) then
    begin
      if Total > 0 then
      begin
        ProgressBar.Style := pbstNormal;
        ProgressBar.Max := Total;
        ProgressBar.Position := Min(Current, Total);
      end
      else
        ProgressBar.Style := pbstMarquee;
      ProgressBar.Visible := True;
      ProgressBar.Update;
    end;
    if ForceMessages then
      Application.ProcessMessages;
  end;

  procedure ReadCanonicalAssociations;
  var
    AssociationIndex: Integer;
    HighlightRanges: TConcordanceHighlightRangeArray;
    SyntagmRanges: TConcordanceHighlightRangeArray;
    CurrentRefID: string;
    OrderPtr: PtrUInt;
    EffectiveOrder: Integer;
  begin
    HighlightRanges := nil;
    SyntagmRanges := nil;
    if Assigned(FReferenceOrderMap) then
      ReadingTotal := SelectedTreeCount
    else
      ReadingTotal := DeclaredBibleVerseCount(FScope, FVersification);
    ReportProgress(cepReadingAssociations, 0, ReadingTotal, True);
    ReferenceOrder := 0;
    FVerseRepository.First;
    while not FVerseRepository.EOF do
    begin
      CurrentRefID := FVerseRepository.CurrentReferenceID;
      if Assigned(FReferenceOrderMap) then
      begin
        OrderPtr := PtrUInt(FReferenceOrderMap.Find(CurrentRefID));
        if OrderPtr = 0 then
        begin
          FVerseRepository.Next;
          Continue;
        end;
        EffectiveOrder := Integer(OrderPtr - 1);
      end
      else
      begin
        if not IsSelected(CurrentRefID) then
        begin
          FVerseRepository.Next;
          Continue;
        end;
        EffectiveOrder := ReferenceOrder;
      end;

      VerseData := FVerseRepository.ReadCurrentVerseData;
      if VerseData.Associations <> '' then
      begin
        SetLength(AssociationData, 0);
        if FVerseRenderBuffer.TryExtractAssociationPairData(
            VerseData.OriginalText,
            VerseData.TranslatedText,
            VerseData.Associations,
            plAll,
            AssociationData,
            CorruptionDetails) then
        begin
          Context := '';
          SetLength(SyntagmRanges, 0);
          if Options.ContextMode <> ccmReferencesOnly then
            BuildVisibleDestinationProjection(
              FVerseRenderBuffer.DestinationVerse, Context, SyntagmRanges);
          for AssociationIndex := 0 to High(AssociationData) do
          begin
            if not TryProjectAssociationHighlightRanges(
                AssociationData[AssociationIndex], Context, SyntagmRanges,
                HighlightRanges) then
              HighlightRanges := nil;
            Concordance.AddOccurrence(
              AssociationData[AssociationIndex].SourcePhrase,
              AssociationData[AssociationIndex].TargetPhrase,
              CurrentRefID, Context, 1,
              EffectiveOrder, HighlightRanges);
          end;
        end
        else
          Errors.Add(FormatCorruptionMessage(Options.CorruptedDataMessage,
            CurrentReference(GetReference), CorruptionDetails) + #13#10);
      end;

      Inc(ReferenceOrder);
      if ((ReferenceOrder mod 20) = 0) then
        ReportProgress(cepReadingAssociations, ReferenceOrder,
          ReadingTotal, True);
      FVerseRepository.Next;
    end;
    ReportProgress(cepReadingAssociations, ReadingTotal,
      ReadingTotal, True);
  end;

  procedure ReadIndexedAssociations;
  begin
    ReadingTotal := SuggestionManager.IndexedConcordanceOccurrenceCount;
    ReportProgress(cepReadingAssociations, 0, ReadingTotal, True);
    FActiveConcordance := Concordance;
    FIndexedIncludeVerseContext :=
      Options.ContextMode <> ccmReferencesOnly;
    FIndexedProcessed := 0;
    FIndexedVerseCount := 0;
    FIndexedTotal := ReadingTotal;
    FIndexedProgressEvent := ProgressEvent;
    FLastIndexedReference := '';
    FLastIndexedContext := '';
    try
      SuggestionManager.EnumerateIndexedConcordanceOccurrences(
        @AddIndexedConcordanceOccurrence);
      ReportProgress(cepReadingAssociations, ReadingTotal,
        ReadingTotal, True);
    finally
      FActiveConcordance := nil;
      FIndexedProgressEvent := nil;
      FLastIndexedReference := '';
      FLastIndexedContext := '';
    end;
  end;

  procedure EmitStrongEntry(const ANormStrong, ALemma: string);
  begin
    Dictionary.AddEntry(ANormStrong, ALemma,
      Concordance.GetStrongRtf(ALemma, ANormStrong));
    ExportedStrongs.Add(ANormStrong, Pointer(1));
    if ANormStrong.StartsWith('G') then
      HasGreek := True
    else if ANormStrong.StartsWith('H') then
      HasHebrew := True;
    Inc(FormattedEntries);
    if (FormattedEntries mod 20) = 0 then
      ReportProgress(cepFormattingEntries, FormattedEntries,
        TotalStrongs, True);
  end;

  function IndexedOccurrencesCoverCanonicalData(
    References: TStringList): Boolean;
  var
    ReferenceIndex: Integer;
    MissingPairs: TStringList;
    MissingVerse: TVerseData;
  begin
    Result := True;
    for ReferenceIndex := 0 to References.Count - 1 do
    begin
      if not FVerseRepository.TryReadVerseData(
          References[ReferenceIndex], '', MissingVerse) then
      begin
        Result := False;
        Exit;
      end;

      MissingPairs := nil;
      if FVerseRenderBuffer.TryExtractPairsList(
          MissingVerse.OriginalText, MissingVerse.TranslatedText,
          MissingVerse.Associations, plAll, MissingPairs,
          CorruptionDetails) then
      begin
        try
          // An associated verse without an indexed pair means the cache is
          // incomplete. A verse whose associations are all ignored syntagms
          // legitimately contributes no concordance entry.
          if MissingPairs.Count > 0 then
          begin
            Result := False;
            Exit;
          end;
        finally
          MissingPairs.Free;
        end;
      end
      else
        Errors.Add(FormatCorruptionMessage(Options.CorruptedDataMessage,
          References[ReferenceIndex], CorruptionDetails) + #13#10);
    end;
  end;
begin
  Result := Default(TExportResult);
  Concordance := nil;
  Entries := nil;
  Errors := nil;
  Dictionary := nil;
  Staging := nil;
  ExportedStrongs := nil;
  ExtraStrongs := nil;
  FReferenceOrderMap := nil;
  try
    try
    RequireDependencies;
    Concordance := TConcordance.Create;
    Concordance.Mode := Options.Mode;
    Concordance.ContextMode := Options.ContextMode;
    Concordance.ContextMaxCharacters := Options.ContextMaxCharacters;
    Errors := TStringList.Create;

    SelectedTreeCount := 0;
    if Assigned(FTreeReferences) and (FTreeReferences.Count > 0) then
    begin
      FReferenceOrderMap := TFPHashList.Create;
      for TreeIdx := 0 to FTreeReferences.Count - 1 do
        if IsSelected(FTreeReferences[TreeIdx]) then
        begin
          FReferenceOrderMap.Add(FTreeReferences[TreeIdx],
            Pointer(PtrUInt(TreeIdx + 1)));
          Inc(SelectedTreeCount);
        end;
    end;

    if Options.Mode = cemAnalytical then
      TitleText := Format('%s %s', [Options.Abbreviation, Options.AnalyticalCaption])
    else
      TitleText := Format('%s %s', [Options.Abbreviation, Options.SyntheticCaption]);

    Staging := TExportFileStaging.Create(FileName);
    Dictionary := TTheWordDictionary.Create(Staging.StagingFileName, True);
    with Dictionary do
    begin
      Title := TitleText;
      TitleEnglish := Format('%s %s', [Options.Abbreviation,
        IfThen(Options.Mode = cemAnalytical,
          'Analytical Concordance', 'Synthetic Concordance')]);
      Language := Options.LanguageId;
      Description := TitleText;
      EnglishDescription := TitleEnglish;
      VersionDate := FormatDateTime('YYYY-MM-DD', Now);
      Abbrev := Options.Abbreviation;
    end;

    if Assigned(StartSession) then
      StartSession;
    try
      UseIndexedOccurrences := Options.UseIndexedOccurrences and
        (Options.Mode = cemSynthetic) and
        (Options.ContextMode = ccmReferencesOnly) and
        Assigned(SuggestionManager);
      if UseIndexedOccurrences then
      begin
        UnindexedReferences := SuggestionManager.GetUnindexedAssociatedReferences;
        try
          UseIndexedOccurrences :=
            not SuggestionManager.IndexedConcordanceHasTaggedTargets and
            IndexedOccurrencesCoverCanonicalData(UnindexedReferences);
        finally
          UnindexedReferences.Free;
        end;
      end;

      if UseIndexedOccurrences then
      begin
        ReadIndexedAssociations;
        Result.ProcessedVerseCount := FIndexedVerseCount;
      end
      else
      begin
        ReadCanonicalAssociations;
        Result.ProcessedVerseCount := ReferenceOrder;
      end;

      Entries := TStringList.Create;
      LemmasPath := IncludeTrailingPathDelimiter(
        ExtractFilePath(ParamStr(0))) + 'lemmas.dat';
      if FileExists(LemmasPath) then
        Entries.LoadFromFile(LemmasPath);
      LemmaRegex := RegexCreate('^(.*?),(.*?)$', [rcoUTF8]);
      ExportedStrongs := TFPHashList.Create;
      ExtraStrongs := TStringList.Create;
      HasGreek := False;
      HasHebrew := False;
      FormattedEntries := 0;
      TotalStrongs := Concordance.StrongCount;
      ReportProgress(cepFormattingEntries, 0, TotalStrongs, True);

      // 1. Export canonical Strong's entries present in the tree using lemmas.dat
      for Entry in Entries do
      begin
        Match := LemmaRegex.Match(Entry);
        if Match.Success then
        begin
          NormStrong := UpperCase(Trim(Match.Groups[1].Value));
          if Concordance.HasStrong(NormStrong) and
             (ExportedStrongs.Find(NormStrong) = nil) then
            EmitStrongEntry(NormStrong, Match.Groups[2].Value);
        end;
      end;

      // 2. Export any remaining Strong's numbers from the tree (e.g. LXX/Apocrypha)
      Concordance.CollectStrongs(ExtraStrongs);
      ExtraStrongs.CustomSort(@CompareStrongCodes);
      for Strong in ExtraStrongs do
      begin
        NormStrong := UpperCase(Trim(Strong));
        if ExportedStrongs.Find(NormStrong) <> nil then
          Continue;
        EmitStrongEntry(NormStrong,
          Concordance.FallbackLemmaForStrong(NormStrong));
      end;

      Dictionary.SetStrongLanguages(HasGreek, HasHebrew);
      ReportProgress(cepFormattingEntries, TotalStrongs,
        TotalStrongs, True);
      ReportProgress(cepWritingModule, 0, 0, True);
      Dictionary.Commit;
      ReportProgress(cepFinalizing, 1, 1, True);
    finally
      if Assigned(FinishSession) then
        FinishSession;
    end;

    FreeAndNil(Dictionary);
    Staging.Publish(epSQLiteModule);
    Result.OutputFileName := Staging.FinalFileName;
    CompleteExport(Result, Errors, Options.ErrorReportFileName);
    except
      on E: Exception do
      begin
        Result.Status := esFailed;
        Result.ErrorMessage := E.Message;
      end;
    end;
  finally
    Application.ProcessMessages;
    FreeAndNil(ExtraStrongs);
    FreeAndNil(ExportedStrongs);
    FreeAndNil(FReferenceOrderMap);
    FreeAndNil(Entries);
    FreeAndNil(Errors);
    FreeAndNil(Concordance);
    FreeAndNil(Dictionary);
    Staging.Free;
    if Assigned(ProgressBar) then
      ProgressBar.Visible := False;
  end;
end;

end.
