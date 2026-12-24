unit PanesView;

{ Plots under one another on one control, each with a value axis of its own. Charting.Panes lays them out and draws
  them; TChartControl, which every chart control of the library is made of, keeps the picture. The border between two
  plots is dragged with the mouse. }

interface

{$REGION 'uses'}
uses
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Canvas,
  Vcl.ChartControl,
  Charting.Figure;
{$ENDREGION}

type
  TPanesView = class(TChartControl)
  private
    FFigures: TObjectList<TChartFigure>;
    FWeights: TArray<Single>;
    { where the plots were drawn, to find the borders }
    FPlots: TArray<TRectF>;
    { the plot above the border that is held, or -1 }
    FHeld: Integer;
    FTitle: string;
    procedure PaintLegend(const ACanvas: TCanvasBase; AFigure: TChartFigure; const APlot: TRectF);
    procedure Render(const ACanvas: TCanvasBase; AWidth, AHeight: Single);
    function PlaceOf(AX, AY: Integer): TPointF;
  protected
    procedure PaintGround(const ACanvas: TCanvasBase; AWidth, AHeight: Single); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure Clear;
    /// <summary>A plot below the others, in the theme's colours. AWeight is its share of the height.</summary>
    function AddPane(AWeight: Single): TChartFigure;
    procedure SaveToPng(const AFileName: string);
    procedure SaveToSvg(const AFileName: string);

    property Figures: TObjectList<TChartFigure> read FFigures;
    /// <summary>Written above the plots.</summary>
    property Title: string read FTitle write FTitle;
  end;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  Vcl.Themes,
  Vcl.Direct2D,
  Vcl.Svg,
  Charting.Pipeline,
  Charting.Panes;
{$ENDREGION}

const
  { around the plots }
  MARGIN = 12;
  TITLE_HEIGHT = 34;
  TITLE_SIZE = 16;
  LEGEND_SIZE = 9;
  SWATCH = 10;

constructor TPanesView.Create(AOwner: TComponent);
begin
  inherited;
  FFigures := TObjectList<TChartFigure>.Create;
  FHeld := -1;
end;

destructor TPanesView.Destroy;
begin
  FFigures.Free;
  inherited;
end;

procedure TPanesView.Clear;
begin
  FFigures.Clear;
  FWeights := nil;
  FPlots := nil;
  FTitle := '';
  Invalidate;
end;

function TPanesView.AddPane(AWeight: Single): TChartFigure;
begin
  Result := TChartFigure.Create;
  FFigures.Add(Result);
  FWeights := FWeights + [AWeight];

  var Layout := Result.Layout;
  Layout.PaperColor := ToArgb(Theme('chart.paper.bg'));
  Layout.PlotColor := ToArgb(Theme('chart.plot.bg'));
  Layout.AxisColor := ToArgb(Theme('chart.axis'));
  Layout.GridColor := ToArgb(Theme('chart.grid'));
  Layout.LabelColor := ToArgb(Theme('chart.label'));
  Layout.TitleColor := ToArgb(Theme('chart.title'));
  Layout.LegendColor := ToArgb(Theme('chart.legend.fg'));
  { the title and the legends are the view's to write: a plot keeps no room for them }
  Layout.ShowLegend := False;
  Invalidate;
end;

{ the names of a plot's series in a row at its top left, each after its colour }
procedure TPanesView.PaintLegend(const ACanvas: TCanvasBase; AFigure: TChartFigure; const APlot: TRectF);
begin
  ACanvas.SetFont(AFigure.Layout.XAxis.LabelFontName, LEGEND_SIZE);
  var Left := APlot.Left + 8;
  var Top := APlot.Top + 6;
  for var Trace in AFigure.Data do
  begin
    if Trace.Name = '' then
      Continue;

    { a series that was given no colour (candles have two) is named without one }
    if Trace.Line.Color.A > 0 then
    begin
      ACanvas.FillRect(TRectF.Create(Left, Top + 2, Left + SWATCH, Top + 2 + SWATCH), Trace.Line.Color);
      Left := Left + SWATCH + 4;
    end;

    ACanvas.DrawText(Trace.Name, Left, Top, AFigure.Layout.LegendColor);
    Left := Left + ACanvas.MeasureText(Trace.Name).Width + 14;
  end;
end;

{ the places are those of 96 DPI, whatever the canvas }
procedure TPanesView.Render(const ACanvas: TCanvasBase; AWidth, AHeight: Single);
begin
  ACanvas.FillRect(TRectF.Create(0, 0, AWidth, AHeight), ToArgb(Theme('chart.paper.bg')));
  if FFigures.Count = 0 then
    Exit;

  var Area := TRectF.Create(MARGIN, MARGIN, AWidth - MARGIN, AHeight - MARGIN);
  if FTitle <> '' then
  begin
    ACanvas.SetFont(FFigures[0].Layout.XAxis.LabelFontName, TITLE_SIZE, True);
    ACanvas.DrawText(FTitle, Area.Left + 4, Area.Top, ToArgb(Theme('chart.title')));
    Area.Top := Area.Top + TITLE_HEIGHT;
  end;

  var Drawn := TChartPanes.Render(FFigures.ToArray, FWeights, ACanvas, Area);
  SetLength(FPlots, Length(Drawn));
  for var I := 0 to High(Drawn) do
  begin
    FPlots[I] := Drawn[I].PlotRect;
    PaintLegend(ACanvas, FFigures[I], FPlots[I]);
  end;
end;

procedure TPanesView.PaintGround(const ACanvas: TCanvasBase; AWidth, AHeight: Single);
begin
  Render(ACanvas, AWidth, AHeight);
end;

function TPanesView.PlaceOf(AX, AY: Integer): TPointF;
begin
  Result := TPointF.Create(AX * 96 / CurrentPPI, AY * 96 / CurrentPPI);
end;

procedure TPanesView.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  var Place := PlaceOf(AX, AY);
  if AButton = mbLeft then
    FHeld := TChartPanes.SplitterAt(FPlots, Place.X, Place.Y);
end;

procedure TPanesView.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  var Place := PlaceOf(AX, AY);
  if FHeld < 0 then
  begin
    Cursor := if TChartPanes.SplitterAt(FPlots, Place.X, Place.Y) >= 0 then crSizeNS else crDefault;
    Exit;
  end;

  { the two plots at the border share the height they had; the others keep theirs }
  FWeights := TChartPanes.DragSplitter(FPlots, FWeights, FHeld, Place.Y);
  Invalidate;
end;

procedure TPanesView.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  FHeld := -1;
end;

procedure TPanesView.SaveToPng(const AFileName: string);
begin
  var Picture := autofree TD2DBitmapCanvas.Create(ClientWidth, ClientHeight, CurrentPPI);
  Picture.BeginDraw;
  try
    Render(Picture, ClientWidth * 96 / CurrentPPI, ClientHeight * 96 / CurrentPPI);
  finally
    Picture.EndDraw;
  end;

  Picture.SaveToPng(AFileName);
end;

procedure TPanesView.SaveToSvg(const AFileName: string);
begin
  var Width := MulDiv(ClientWidth, 96, CurrentPPI);
  var Height := MulDiv(ClientHeight, 96, CurrentPPI);
  var Picture := autofree TSvgCanvas.Create(Width, Height);
  Picture.BeginDraw;
  try
    Render(Picture, Width, Height);
  finally
    Picture.EndDraw;
  end;

  Picture.SaveToFile(AFileName);
end;

end.
