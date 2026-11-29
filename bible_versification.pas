unit bible_versification;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, BibleScope;

type
  TBibleReferenceEnumerator = class
  private
    FScope: TEscopoTexto;
    FVersification: TBibleVersification;
    FBookIndex: Integer;
    FChapterIndex: Integer;
    FChapterNumber: Integer;
    FVerseNumber: Integer;
    FStarted: Boolean;
    FFinished: Boolean;
    function GetBookID: Integer;
    function GetReferenceID: string;
    function GetKJVReferenceID: string;
  public
    constructor Create(AScope: TEscopoTexto;
      AVersification: TBibleVersification = bvKJV);
    function MoveNext: Boolean;
    property BookID: Integer read GetBookID;
    property ChapterNumber: Integer read FChapterNumber;
    property VerseNumber: Integer read FVerseNumber;
    property ReferenceID: string read GetReferenceID;
    property KJVReferenceID: string read GetKJVReferenceID;
  end;

function DeclaredBibleVerseCount(Scope: TEscopoTexto;
  Versification: TBibleVersification = bvKJV): Integer;
function CalculateBibleVerseCount(Scope: TEscopoTexto;
  Versification: TBibleVersification = bvKJV): Integer;
function TryBibleReferenceAt(Scope: TEscopoTexto; ZeroBasedIndex: Integer;
  out ReferenceID: string;
  Versification: TBibleVersification = bvKJV): Boolean;
{ Protestant canon helpers by absolute book number (1 = Genesis .. 66 =
  Revelation), or Rahlfs OT/DC when Versification = bvLXXRahlfs. }
function BibleChapterCount(BookID: Integer;
  Versification: TBibleVersification = bvKJV): Integer;
function BibleVerseCount(BookID, Chapter: Integer;
  Versification: TBibleVersification = bvKJV): Integer;
function BibleBookInScope(Scope: TEscopoTexto; BookID: Integer;
  Versification: TBibleVersification = bvKJV): Boolean;

implementation

uses
  lxx_rahlfs_versification;

{$INCLUDE include/bookdefs.inc}

procedure RequireValidScope(Scope: TEscopoTexto);
begin
  if Scope = etNone then
    raise EArgumentException.Create('A Bible scope is required.');
end;

constructor TBibleReferenceEnumerator.Create(AScope: TEscopoTexto;
  AVersification: TBibleVersification);
begin
  inherited Create;
  RequireValidScope(AScope);
  FScope := AScope;
  FVersification := AVersification;
  FBookIndex := 0;
  FChapterIndex := 0;
  FChapterNumber := 1;
  FVerseNumber := 1;
  FStarted := False;
  FFinished := False;
end;

function TBibleReferenceEnumerator.GetBookID: Integer;
begin
  if not FStarted or FFinished then
    Exit(0);
  if FVersification = bvLXXRahlfs then
  begin
    if FScope = etNT then
      Exit(40 + FBookIndex);
    if FBookIndex < RAHLFS_OT_BOOK_COUNT then
      Exit(RahlfsOTBookOrder[FBookIndex]);
    Exit(40 + (FBookIndex - RAHLFS_OT_BOOK_COUNT));
  end;
  Result := FBookIndex + OffsetLivros[FScope] + 1;
end;

function TBibleReferenceEnumerator.GetReferenceID: string;
begin
  if not FStarted or FFinished then
    Exit('');
  Result := Format('%d,%d,%d', [BookID, FChapterNumber, FVerseNumber]);
end;

function TBibleReferenceEnumerator.GetKJVReferenceID: string;
begin
  if not FStarted or FFinished then
    Exit('');
  if FVersification = bvLXXRahlfs then
    Result := RahlfsToKJVReference(BookID, FChapterNumber, FVerseNumber)
  else
    Result := GetReferenceID;
end;

function TBibleReferenceEnumerator.MoveNext: Boolean;
var
  VerseCount, TotalBooks, CurBookID, ChCount: Integer;
begin
  if FFinished then
    Exit(False);

  if FVersification = bvLXXRahlfs then
  begin
    case FScope of
      etOT: TotalBooks := RAHLFS_OT_BOOK_COUNT;
      etNT: TotalBooks := 27;
      etONT: TotalBooks := RAHLFS_OT_BOOK_COUNT + 27;
    else
      TotalBooks := 0;
    end;

    if not FStarted then
    begin
      FStarted := True;
      if FBookIndex >= TotalBooks then
      begin
        FFinished := True;
        Exit(False);
      end;
      CurBookID := GetBookID;
      if (FScope <> etNT) and (FBookIndex < RAHLFS_OT_BOOK_COUNT) then
        FChapterNumber := RahlfsChapterNumberAt(CurBookID, 0)
      else
        FChapterNumber := 1;
      FVerseNumber := 1;
      Exit(True);
    end;

    CurBookID := GetBookID;
    if (FScope <> etNT) and (FBookIndex < RAHLFS_OT_BOOK_COUNT) then
    begin
      VerseCount := RahlfsVerseCount(CurBookID, FChapterNumber);
      ChCount := RahlfsChapterCount(CurBookID);
    end
    else
    begin
      VerseCount := QVersiculosONT[QCapLivrosONT[CurBookID] + FChapterNumber - 1];
      ChCount := QCapitulosONT[CurBookID];
    end;

    Inc(FVerseNumber);
    if FVerseNumber > VerseCount then
    begin
      FVerseNumber := 1;
      Inc(FChapterIndex);
      if FChapterIndex >= ChCount then
      begin
        FChapterIndex := 0;
        Inc(FBookIndex);
        if FBookIndex >= TotalBooks then
        begin
          FFinished := True;
          Exit(False);
        end;
        CurBookID := GetBookID;
        if (FScope <> etNT) and (FBookIndex < RAHLFS_OT_BOOK_COUNT) then
          FChapterNumber := RahlfsChapterNumberAt(CurBookID, 0)
        else
          FChapterNumber := 1;
      end
      else
      begin
        if (FScope <> etNT) and (FBookIndex < RAHLFS_OT_BOOK_COUNT) then
          FChapterNumber := RahlfsChapterNumberAt(CurBookID, FChapterIndex)
        else
          FChapterNumber := FChapterIndex + 1;
      end;
    end;
    Exit(True);
  end;

  if not FStarted then
    FStarted := True
  else
  begin
    VerseCount := QVersiculos[FScope][
      QCapLivros[FScope][FBookIndex] + FChapterNumber - 2];
    Inc(FVerseNumber);
    if FVerseNumber > VerseCount then
    begin
      FVerseNumber := 1;
      Inc(FChapterNumber);
      if FChapterNumber > QCapitulos[FScope][FBookIndex] then
      begin
        FChapterNumber := 1;
        Inc(FBookIndex);
      end;
    end;
  end;

  if FBookIndex >= QLivros[FScope] then
  begin
    FFinished := True;
    Exit(False);
  end;
  Result := True;
end;

function DeclaredBibleVerseCount(Scope: TEscopoTexto;
  Versification: TBibleVersification): Integer;
begin
  RequireValidScope(Scope);
  if Versification = bvLXXRahlfs then
  begin
    case Scope of
      etOT: Result := RAHLFS_OT_VERSE_COUNT;
      etNT: Result := QLinhas[etNT];
      etONT: Result := RAHLFS_OT_VERSE_COUNT + QLinhas[etNT];
    else
      Result := 0;
    end;
  end
  else
    Result := QLinhas[Scope];
end;

function CalculateBibleVerseCount(Scope: TEscopoTexto;
  Versification: TBibleVersification): Integer;
var
  Enumerator: TBibleReferenceEnumerator;
begin
  Result := 0;
  Enumerator := TBibleReferenceEnumerator.Create(Scope, Versification);
  try
    while Enumerator.MoveNext do
      Inc(Result);
  finally
    Enumerator.Free;
  end;
end;

function TryBibleReferenceAt(Scope: TEscopoTexto; ZeroBasedIndex: Integer;
  out ReferenceID: string; Versification: TBibleVersification): Boolean;
var
  Enumerator: TBibleReferenceEnumerator;
  CurrentIndex: Integer;
begin
  ReferenceID := '';
  Result := False;
  if ZeroBasedIndex < 0 then
    Exit;

  CurrentIndex := 0;
  Enumerator := TBibleReferenceEnumerator.Create(Scope, Versification);
  try
    while Enumerator.MoveNext do
    begin
      if CurrentIndex = ZeroBasedIndex then
      begin
        ReferenceID := Enumerator.ReferenceID;
        Exit(True);
      end;
      Inc(CurrentIndex);
    end;
  finally
    Enumerator.Free;
  end;
end;

function BibleChapterCount(BookID: Integer;
  Versification: TBibleVersification): Integer;
begin
  if Versification = bvLXXRahlfs then
  begin
    if IsRahlfsOTBook(BookID) then
      Exit(RahlfsChapterCount(BookID));
    if (BookID >= 40) and (BookID <= 66) then
      Exit(QCapitulosONT[BookID]);
    Exit(0);
  end;
  if (BookID >= 1) and (BookID <= 66) then
    Result := QCapitulosONT[BookID]
  else
    Result := 0;
end;

function BibleVerseCount(BookID, Chapter: Integer;
  Versification: TBibleVersification): Integer;
begin
  Result := 0;
  if Versification = bvLXXRahlfs then
  begin
    if IsRahlfsOTBook(BookID) then
      Exit(RahlfsVerseCount(BookID, Chapter));
    if (BookID >= 40) and (BookID <= 66) and
       (Chapter >= 1) and (Chapter <= QCapitulosONT[BookID]) then
      Exit(QVersiculosONT[QCapLivrosONT[BookID] + Chapter - 1]);
    Exit(0);
  end;
  if (BookID < 1) or (BookID > 66) then
    Exit;
  if (Chapter < 1) or (Chapter > QCapitulosONT[BookID]) then
    Exit;
  Result := QVersiculosONT[QCapLivrosONT[BookID] + Chapter - 1];
end;

function BibleBookInScope(Scope: TEscopoTexto; BookID: Integer;
  Versification: TBibleVersification): Boolean;
begin
  if Scope = etNone then
    Exit(False);
  if Versification = bvLXXRahlfs then
    Exit(RahlfsBookInScope(Scope, BookID));
  Result := (BookID > OffsetLivros[Scope]) and
    (BookID <= OffsetLivros[Scope] + QLivros[Scope]);
end;

end.
