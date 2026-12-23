unit Ledger.Printing;

{ A sheet on paper. Its columns are scaled to the page; when that would make them too small to read, they go on to further
  pages, each with the first columns again. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  System.Generics.Collections,
  Vcl.Canvas,
  Vcl.Printers,
  Ledger.Types;
{$ENDREGION}

type
  TSheetPrinter = class(TInterfacedObject, IPrintable, IPrintPaper)
  private type
    { some of the columns, on some of the rows }
    TPageRun = record
      Columns: TArray<Integer>;
      Scale: Single;
      FirstRow, LastRow: Integer;
    end;
  private
    FSheet: TSheet;
    FPages: TArray<TPageRun>;
    FReserve: Single;
    FFooter: string;
    FOwnNumbers: Boolean;
    function RowLines(ARow: Integer; const ARun: TPageRun): Integer;
    function RowHeight(ARow: Integer; const ARun: TPageRun): Single;
    function HeadHeight: Single;
    function GroupHeight(const ARun: TPageRun): Single;
    function ColumnBands(AWidth: Single): TArray<TPageRun>;
    procedure DrawCell(ACanvas: TCanvasBase; const AText: string; const ARect: TRectF; AAlign: TCellAlign; AScale: Single;
      AColor: TColorArgb);
  public
    constructor Create(const ASheet: TSheet);
    function PreparePrint(const APage: TPrintPageInfo): Integer;
    procedure PrintPage(ACanvas: TCanvasBase; const APage: TPrintPageInfo);
    function GetPaperSizeMM(out AWidthMM, AHeightMM: Single): Boolean;
    { kept free above the title of the first page }
    property Reserve: Single read FReserve write FReserve;
    { at the foot of the page when the numbers are not its own }
    property Footer: string read FFooter write FFooter;
    property OwnNumbers: Boolean read FOwnNumbers write FOwnNumbers;
  end;

  TNumbering = (nuThrough, nuEach, nuNone);

  TBinding = record
    { of the cover and of the job }
    Title: string;
    HasCover: Boolean;
    { under the title of the cover }
    CoverLines: TArray<string>;
    { the boxes for the signatures, on the first page; none }
    Signers: TArray<string>;
    Numbering: TNumbering;
    Landscape: Boolean;
  end;

  { several sheets one after the other }
  TBinder = class(TInterfacedObject, IPrintable, IPrintPaper)
  private
    FBinding: TBinding;
    FSheets: TArray<TSheet>;
    FPrinters: TObjectList<TSheetPrinter>;
    FCounts: TArray<Integer>;
    procedure DrawCover(ACanvas: TCanvasBase; const AArea: TRectF);
    procedure DrawSigners(ACanvas: TCanvasBase; ARight, ATop: Single);
  public
    constructor Create(const ASheets: TArray<TSheet>; const ABinding: TBinding);
    destructor Destroy; override;
    function PreparePrint(const APage: TPrintPageInfo): Integer;
    procedure PrintPage(ACanvas: TCanvasBase; const APage: TPrintPageInfo);
    function GetPaperSizeMM(out AWidthMM, AHeightMM: Single): Boolean;
  end;

const
  NumberingNames: array[TNumbering] of string = ('처음부터 이어서', '장부마다 새로', '넣지 않음');

procedure PreviewSheets(const ASheets: TArray<TSheet>; const ABinding: TBinding);
{ by the printer of Windows that writes PDF }
procedure SavePdf(const ASheets: TArray<TSheet>; const ABinding: TBinding; const AFileName: string);

procedure PreviewSheet(const ASheet: TSheet);

{ the text in lines of a width; also what the grids on the screen use for long texts }
function WrapText(const AText: string; AWidth, AFontSize: Single): TArray<string>;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  System.IOUtils,
  Vcl.PrintPreview;
{$ENDREGION}

const
  FontFamily = 'Malgun Gothic';
  { 96 a logical inch }
  Millimetre = 96 / 25.4;
  SmallestScale = 0.62;
  { rather this than a second page }
  SmallestWhole = 0.56;
  BodyPoints = 9;
  LineHeight = 16;
  CellPadding = 4;

procedure PreviewSheet(const ASheet: TSheet);
begin
  var Document: IPrintable := TSheetPrinter.Create(ASheet);
  TPrintPreviewForm.Execute(Document, ASheet.Title);
end;

{ a little more than Malgun Gothic takes: the lines are broken before there is a canvas to measure with }
function CharWidth(AChar: Char; AFontSize: Single): Single;
begin
  var Pixels: Single := AFontSize * 96 / 72;
  Result := if Ord(AChar) < $80 then Pixels * 0.58 else Pixels * 0.96;
end;

function WrapText(const AText: string; AWidth, AFontSize: Single): TArray<string>;
begin
  Result := nil;
  var Line := '';
  var Used: Single := 0;
  for var I := 1 to Length(AText) do
  begin
    var Width := CharWidth(AText[I], AFontSize);
    if (Used + Width > AWidth) and (Line <> '') then
    begin
      { at the last space, if it is not far back }
      var Space := Line.LastIndexOf(' ');
      var Rest := '';
      if (AText[I] <> ' ') and (Space > Length(Line) div 2) then
      begin
        Rest := Line.Substring(Space + 1);
        Line := Line.Substring(0, Space);
      end;
      Result := Result + [Line];
      Line := Rest;
      Used := 0;
      for var J := 1 to Length(Rest) do
        Used := Used + CharWidth(Rest[J], AFontSize);
      if AText[I] = ' ' then
        Continue;
    end;
    Line := Line + AText[I];
    Used := Used + Width;
  end;
  Result := Result + [Line];
end;

constructor TSheetPrinter.Create(const ASheet: TSheet);
begin
  inherited Create;
  FSheet := ASheet;
  FOwnNumbers := True;
end;

function TSheetPrinter.GetPaperSizeMM(out AWidthMM, AHeightMM: Single): Boolean;
begin
  AWidthMM := if FSheet.Landscape then 297 else 210;
  AHeightMM := if FSheet.Landscape then 210 else 297;
  Result := True;
end;

{ the title and the lines under it }
function TSheetPrinter.HeadHeight: Single;
begin
  Result := 34 + Length(FSheet.HeadLines) * LineHeight + 6;
end;

{ the upper row of the headings: as high as the longest group's name takes }
function TSheetPrinter.GroupHeight(const ARun: TPageRun): Single;
begin
  var Most := 1;
  var Position := 0;
  while Position <= High(ARun.Columns) do
  begin
    var Group := FSheet.Columns[ARun.Columns[Position]].Group;
    var Width: Single := 0;
    repeat
      Width := Width + FSheet.Columns[ARun.Columns[Position]].Width * Millimetre;
      Inc(Position);
    until (Position > High(ARun.Columns)) or (FSheet.Columns[ARun.Columns[Position]].Group <> Group);
    if Group <> '' then
      Most := Max(Most, Length(WrapText(Group, Width - CellPadding * 2, BodyPoints)));
  end;
  Result := (Most * LineHeight + 5) * ARun.Scale;
end;

function TSheetPrinter.ColumnBands(AWidth: Single): TArray<TPageRun>;
begin
  Result := nil;
  var Repeated := FSheet.MergedColumns + 1;
  if Repeated > Length(FSheet.Columns) then
    Repeated := Length(FSheet.Columns);
  var Fixed: Single := 0;
  for var I := 0 to Repeated - 1 do
    Fixed := Fixed + FSheet.Columns[I].Width * Millimetre;

  { how many pages side by side, and what each then takes: the last one is not left with a single column }
  var Others: Single := 0;
  for var I := Repeated to High(FSheet.Columns) do
    Others := Others + FSheet.Columns[I].Width * Millimetre;
  var Smallest: Single := if (Fixed + Others) * SmallestWhole <= AWidth then SmallestWhole else SmallestScale;
  var Room := Max(1, AWidth / Smallest - Fixed);
  var Share := Others / Max(1, Ceil(Others / Room - 0.001));

  var Next := Repeated;
  repeat
    var Run := Default(TPageRun);
    var Width := Fixed;
    for var I := 0 to Repeated - 1 do
      Run.Columns := Run.Columns + [I];
    while Next < Length(FSheet.Columns) do
    begin
      var More: Single := FSheet.Columns[Next].Width * Millimetre;
      if (Length(Run.Columns) > Repeated) and
        (((Width + More) * Smallest > AWidth + 0.01) or (Width - Fixed + More / 2 > Share)) then
        Break;
      Run.Columns := Run.Columns + [Next];
      Width := Width + More;
      Inc(Next);
    end;
    Run.Scale := AWidth / Width;
    if Run.Scale > 1 then
      Run.Scale := 1;
    Result := Result + [Run];
  until Next >= Length(FSheet.Columns);
end;

function TSheetPrinter.RowLines(ARow: Integer; const ARun: TPageRun): Integer;
begin
  Result := 1;
  for var Column in ARun.Columns do
    if FSheet.Columns[Column].Align <> caRight then
    begin
      var Lines := Length(WrapText(FSheet.Rows[ARow].Cells[Column],
        FSheet.Columns[Column].Width * Millimetre - CellPadding * 2, BodyPoints));
      if Lines > Result then
        Result := Lines;
    end;
end;

function TSheetPrinter.RowHeight(ARow: Integer; const ARun: TPageRun): Single;
begin
  Result := (RowLines(ARow, ARun) * LineHeight + 6) * ARun.Scale;
end;

function TSheetPrinter.PreparePrint(const APage: TPrintPageInfo): Integer;
begin
  FPages := nil;
  for var Band in ColumnBands(APage.ContentRect.Width) do
  begin
    var Run := Band;
    { two rows of headings, and the page number at the foot }
    var Room := APage.ContentRect.Height - HeadHeight - GroupHeight(Run) - (LineHeight + 5) * Run.Scale - LineHeight;
    var FootRoom: Single := Length(FSheet.FootLines) * LineHeight + 10;
    var Used: Single := 0;
    Run.FirstRow := 0;
    for var I := 0 to High(FSheet.Rows) do
    begin
      var Height := RowHeight(I, Run);
      { the last row takes the foot with it }
      var Needed := Height + (if (I = High(FSheet.Rows)) and (Length(FSheet.FootLines) > 0) then FootRoom else 0);
      var Free := Room - (if Length(FPages) = 0 then FReserve else 0);
      if (Used + Needed > Free) and (I > Run.FirstRow) then
      begin
        Run.LastRow := I - 1;
        FPages := FPages + [Run];
        Run.FirstRow := I;
        Used := 0;
      end;
      Used := Used + Height;
    end;
    Run.LastRow := High(FSheet.Rows);
    FPages := FPages + [Run];
  end;
  Result := Length(FPages);
end;

procedure TSheetPrinter.DrawCell(ACanvas: TCanvasBase; const AText: string; const ARect: TRectF; AAlign: TCellAlign;
  AScale: Single; AColor: TColorArgb);
begin
  if AText = '' then
    Exit;
  var Padding := CellPadding * AScale;
  var Lines: TArray<string>;
  if AAlign = caRight then
    Lines := [AText]
  else
    Lines := WrapText(AText, ARect.Width / AScale - CellPadding * 2, BodyPoints);

  ACanvas.PushClip(ARect);
  try
    var Top: Single := ARect.Top + (ARect.Height - Length(Lines) * LineHeight * AScale) / 2;
    for var Line in Lines do
    begin
      case AAlign of
        caLeft: ACanvas.DrawText(Line, ARect.Left + Padding, Top, AColor, taLeftJustify);
        caCenter: ACanvas.DrawText(Line, (ARect.Left + ARect.Right) / 2, Top, AColor, taCenter);
        caRight: ACanvas.DrawText(Line, ARect.Right - Padding, Top, AColor, taRightJustify);
      end;
      Top := Top + LineHeight * AScale;
    end;
  finally
    ACanvas.PopClip;
  end;
end;

procedure TSheetPrinter.PrintPage(ACanvas: TCanvasBase; const APage: TPrintPageInfo);
begin
  var Black := TColorArgb.FromRGB(0, 0, 0);
  var Red := TColorArgb.FromRGB(192, 0, 0);
  var LineColor := TColorArgb.FromRGB(120, 120, 120);
  var HeadColor := TColorArgb.FromRGB(238, 241, 245);
  var TotalColor := TColorArgb.FromRGB(246, 247, 249);
  var Run := FPages[APage.PageIndex - 1];
  var Area := APage.ContentRect;
  if APage.PageIndex = 1 then
    Area.Top := Area.Top + FReserve;

  ACanvas.SetFont(FontFamily, 15, True);
  ACanvas.DrawText(FSheet.Title, (Area.Left + Area.Right) / 2, Area.Top, Black, taCenter);
  ACanvas.SetFont(FontFamily, BodyPoints);
  var Top: Single := Area.Top + 34;
  for var Line in FSheet.HeadLines do
  begin
    ACanvas.DrawText(Line, Area.Left, Top, Black);
    Top := Top + LineHeight;
  end;
  Top := Area.Top + HeadHeight;

  { the edges of the columns }
  var Edges: TArray<Single> := [Area.Left];
  for var Column in Run.Columns do
    Edges := Edges + [Edges[High(Edges)] + FSheet.Columns[Column].Width * Millimetre * Run.Scale];
  var Right := Edges[High(Edges)];

  { the headings: a group over its columns }
  var Upper := GroupHeight(Run);
  var Both := Upper + (LineHeight + 5) * Run.Scale;
  ACanvas.FillRect(TRectF.Create(Area.Left, Top, Right, Top + Both), HeadColor);
  ACanvas.SetFont(FontFamily, BodyPoints * Run.Scale, True);
  var Position := 0;
  while Position <= High(Run.Columns) do
  begin
    var Group := FSheet.Columns[Run.Columns[Position]].Group;
    var Last := Position;
    if Group <> '' then
    begin
      while (Last < High(Run.Columns)) and (FSheet.Columns[Run.Columns[Last + 1]].Group = Group) do
        Inc(Last);
      var GroupRect := TRectF.Create(Edges[Position], Top, Edges[Last + 1], Top + Upper);
      DrawCell(ACanvas, Group, GroupRect, caCenter, Run.Scale, Black);
      ACanvas.StrokeRect(GroupRect, LineColor, 0.7);
    end;
    for var I := Position to Last do
    begin
      var CellTop := if Group = '' then Top else Top + Upper;
      var CellRect := TRectF.Create(Edges[I], CellTop, Edges[I + 1], Top + Both);
      DrawCell(ACanvas, FSheet.Columns[Run.Columns[I]].Caption, CellRect, caCenter, Run.Scale, Black);
      ACanvas.StrokeRect(CellRect, LineColor, 0.7);
    end;
    Position := Last + 1;
  end;
  Top := Top + Both;

  for var I := Run.FirstRow to Run.LastRow do
  begin
    var Row := FSheet.Rows[I];
    var Bottom := Top + RowHeight(I, Run);
    if Row.Style = rsTotal then
      ACanvas.FillRect(TRectF.Create(Area.Left, Top, Right, Bottom), TotalColor);
    ACanvas.SetFont(FontFamily, BodyPoints * Run.Scale, Row.Style = rsTotal);
    for var J := 0 to High(Run.Columns) do
    begin
      var Column := Run.Columns[J];
      { a cell that is the one above it goes on, as long as those on its left do }
      var Continued := (Column < FSheet.MergedColumns) and (I > Run.FirstRow) and (Row.Cells[Column] <> '');
      for var K := 0 to Column do
        Continued := Continued and (FSheet.Rows[I - 1].Cells[K] = Row.Cells[K]);
      if not Continued then
      begin
        ACanvas.DrawLine(Edges[J], Top, Edges[J + 1], Top, LineColor, 0.7);
        DrawCell(ACanvas, Row.Cells[Column], TRectF.Create(Edges[J], Top, Edges[J + 1], Bottom),
          FSheet.Columns[Column].Align, Run.Scale, if Row.Cells[Column].StartsWith('△') then Red else Black);
      end;
    end;
    for var Edge in Edges do
      ACanvas.DrawLine(Edge, Top, Edge, Bottom, LineColor, 0.7);
    Top := Bottom;
  end;
  ACanvas.DrawLine(Area.Left, Top, Right, Top, LineColor, 0.7);

  ACanvas.SetFont(FontFamily, BodyPoints);
  if Run.LastRow = High(FSheet.Rows) then
  begin
    Top := Top + 10;
    for var Line in FSheet.FootLines do
    begin
      ACanvas.DrawText(Line, Area.Left, Top, Black);
      Top := Top + LineHeight;
    end;
  end;
  var Foot := if FOwnNumbers then IntToStr(APage.PageIndex) + ' / ' + IntToStr(APage.PageCount) else FFooter;
  if Foot <> '' then
    ACanvas.DrawText(Foot, (Area.Left + Area.Right) / 2,
    Area.Bottom - LineHeight, Black, taCenter);
end;

{ ---- several sheets ---- }

const
  SignerWidth = 68;
  SignerHead = 20;
  SignerBox = 52;
  PdfPrinter = 'Microsoft Print to PDF';

constructor TBinder.Create(const ASheets: TArray<TSheet>; const ABinding: TBinding);
begin
  inherited Create;
  FSheets := ASheets;
  FBinding := ABinding;
  FPrinters := TObjectList<TSheetPrinter>.Create(True);
  for var Sheet in ASheets do
    FPrinters.Add(TSheetPrinter.Create(Sheet));
  for var I := 0 to FPrinters.Count - 1 do
    FPrinters[I].OwnNumbers := ABinding.Numbering = nuEach;
  if not ABinding.HasCover and (Length(ABinding.Signers) > 0) and (FPrinters.Count > 0) then
    FPrinters[0].Reserve := SignerHead + SignerBox + 12;
end;

destructor TBinder.Destroy;
begin
  FPrinters.Free;
  inherited;
end;

function TBinder.GetPaperSizeMM(out AWidthMM, AHeightMM: Single): Boolean;
begin
  AWidthMM := if FBinding.Landscape then 297 else 210;
  AHeightMM := if FBinding.Landscape then 210 else 297;
  Result := True;
end;

function TBinder.PreparePrint(const APage: TPrintPageInfo): Integer;
begin
  Result := if FBinding.HasCover then 1 else 0;
  FCounts := nil;
  for var I := 0 to FPrinters.Count - 1 do
  begin
    FCounts := FCounts + [FPrinters[I].PreparePrint(APage)];
    Result := Result + FCounts[I];
  end;
end;

procedure TBinder.PrintPage(ACanvas: TCanvasBase; const APage: TPrintPageInfo);
begin
  var Place := APage.PageIndex;
  if FBinding.HasCover then
  begin
    if Place = 1 then
    begin
      DrawCover(ACanvas, APage.ContentRect);
      Exit;
    end;
    Dec(Place);
  end;
  var Page := APage;
  { the cover has no number }
  var Through := IntToStr(Place) + ' / ' + IntToStr(APage.PageCount - (if FBinding.HasCover then 1 else 0));
  for var I := 0 to FPrinters.Count - 1 do
  begin
    if Place <= FCounts[I] then
    begin
      Page.PageIndex := Place;
      Page.PageCount := FCounts[I];
      FPrinters[I].Footer := if FBinding.Numbering = nuThrough then Through else '';
      FPrinters[I].PrintPage(ACanvas, Page);
      if (I = 0) and (Place = 1) and not FBinding.HasCover then
        DrawSigners(ACanvas, APage.ContentRect.Right, APage.ContentRect.Top);
      Exit;
    end;
    Place := Place - FCounts[I];
  end;
end;

procedure TBinder.DrawCover(ACanvas: TCanvasBase; const AArea: TRectF);
begin
  var Black := TColorArgb.FromRGB(0, 0, 0);
  var LineColor := TColorArgb.FromRGB(120, 120, 120);
  var Middle := (AArea.Left + AArea.Right) / 2;
  DrawSigners(ACanvas, AArea.Right, AArea.Top);
  var Top := AArea.Top + AArea.Height * 0.24;
  ACanvas.SetFont(FontFamily, 26, True);
  ACanvas.DrawText(FBinding.Title, Middle, Top, Black, taCenter);
  Top := Top + 58;
  ACanvas.DrawLine(Middle - 150, Top, Middle + 150, Top, LineColor, 1);
  Top := Top + 18;
  ACanvas.SetFont(FontFamily, 12);
  for var Line in FBinding.CoverLines do
  begin
    ACanvas.DrawText(Line, Middle, Top, Black, taCenter);
    Top := Top + 26;
  end;

  { what is inside, as far as the page goes }
  Top := Max(Top + 40, AArea.Top + AArea.Height * 0.48);
  ACanvas.SetFont(FontFamily, 10);
  for var I := 0 to High(FSheets) do
  begin
    if (Top + 40 > AArea.Bottom) and (I < High(FSheets)) then
    begin
      ACanvas.DrawText('외 ' + IntToStr(Length(FSheets) - I) + '건', Middle - 150, Top, Black);
      Break;
    end;
    ACanvas.DrawText(IntToStr(I + 1) + '. ' + FSheets[I].Title, Middle - 150, Top, Black);
    Top := Top + 20;
  end;
end;

procedure TBinder.DrawSigners(ACanvas: TCanvasBase; ARight, ATop: Single);
begin
  var Black := TColorArgb.FromRGB(0, 0, 0);
  var LineColor := TColorArgb.FromRGB(120, 120, 120);
  ACanvas.SetFont(FontFamily, BodyPoints);
  var Left := ARight - Length(FBinding.Signers) * SignerWidth;
  for var Signer in FBinding.Signers do
  begin
    ACanvas.DrawText(Signer, Left + SignerWidth / 2, ATop + 2, Black, taCenter);
    ACanvas.StrokeRect(TRectF.Create(Left, ATop, Left + SignerWidth, ATop + SignerHead), LineColor, 0.7);
    ACanvas.StrokeRect(TRectF.Create(Left, ATop + SignerHead, Left + SignerWidth, ATop + SignerHead + SignerBox), LineColor, 0.7);
    Left := Left + SignerWidth;
  end;
end;

procedure PreviewSheets(const ASheets: TArray<TSheet>; const ABinding: TBinding);
begin
  var Document: IPrintable := TBinder.Create(ASheets, ABinding);
  TPrintPreviewForm.Execute(Document, ABinding.Title);
end;

{ the spooler goes on writing after the job was handed over }
function IsWholePdf(const AFileName: string): Boolean;
begin
  Result := False;
  try
    var Stream := autofree TFileStream.Create(AFileName, fmOpenRead or fmShareExclusive);
    if Stream.Size < 64 then
      Exit;
    var Tail: TBytes;
    SetLength(Tail, 32);
    Stream.Position := Stream.Size - 32;
    Stream.ReadBuffer(Tail[0], 32);
    Result := Pos('%%EOF', TEncoding.ANSI.GetString(Tail)) > 0;
  except
    on EStreamError do
      Result := False;
  end;
end;

procedure SavePdf(const ASheets: TArray<TSheet>; const ABinding: TBinding; const AFileName: string);
begin
  var Place := Printer.Printers.IndexOf(PdfPrinter);
  if Place < 0 then
    raise ELedgerError.Create('Windows의 "' + PdfPrinter + '" 프린터가 없습니다. Windows 기능 켜기/끄기에서 "Microsoft PDF로 인쇄"를 켜십시오.');
  if FileExists(AFileName) and not DeleteFile(AFileName) then
    raise ELedgerError.Create('파일을 바꿀 수 없습니다. 다른 프로그램에서 열려 있는지 보십시오: ' + AFileName);
  var Document: IPrintable := TBinder.Create(ASheets, ABinding);
  var PlaceBefore := Printer.PrinterIndex;
  Printer.PrinterIndex := Place;
  try
    Printer.Orientation := if ABinding.Landscape then poLandscape else poPortrait;
    var Options := TPrintOptions.Default;
    Options.Title := ABinding.Title;
    if TD2DPrinter.ExportToXps(Document, Options, AFileName) = 0 then
      raise ELedgerError.Create('PDF를 만들지 못했습니다.');
  finally
    Printer.PrinterIndex := PlaceBefore;
  end;
  for var I := 1 to 300 do
  begin
    if IsWholePdf(AFileName) then
      Exit;
    Sleep(100);
  end;
  raise ELedgerError.Create('PDF를 끝까지 쓰지 못했습니다: ' + AFileName);
end;

end.
