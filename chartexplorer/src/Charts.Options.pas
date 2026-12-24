unit Charts.Options;

{ What goes with a chart whatever its kind: axes, marks, tools, styles, and figures given as JSON. }

interface

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Types,
  Vcl.Chart,
  Charting.Types,
  Charting.Color,
  Charting.Figure,
  Charting.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}

procedure DrawLogAxis(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddScatter(Data.Numbers('years'), Data.Numbers('gdpPerCapita'), '1인당 GDP');

  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.AxisType := cpatLog;
  Chart.Figure.Layout.YAxis.SetRange(50, 100000);
  Chart.Figure.Layout.YAxis.ShowMinorTicks := True;
  Chart.Figure.Layout.YAxis.ShowMinorGrid := True;
end;

procedure DrawTwoAxes(Chart: TChart; Data: TChartData);
begin
  { the rain on the left axis, the temperature on the right }
  var Rain := Data.Grid('monthlyRain');
  Chart.Figure.AddBar(Positions(12), Rain[High(Rain)], '2025년 강수량');

  var Trace := Chart.Figure.AddScatter(Positions(12), Data.Numbers('monthlyMean'), '30년 평균 기온');
  Trace.Mode := cptmLinesMarkers;
  Trace.VAxis := cvaRight;
  Paint(Trace, 3);

  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}mm';
  Chart.Figure.Layout.YAxisRight.LabelFormat := '{value}°C';
end;

procedure DrawTopAxis(Chart: TChart; Data: TChartData);
begin
  { the same readings by two scales: minutes below, waiting time above }
  var Count := Positions(60);
  Paint(Chart.Figure.AddScatter(Copy(Data.Numbers('duration'), 0, 60), Count, '분출 시간'), 0);
  Paint(Chart.Figure.AddScatter(Copy(Data.Numbers('waiting'), 0, 60), Count, '다음 분출까지'), 1);
  Chart.Figure.Data[0].Mode := cptmMarkers;
  Chart.Figure.Data[1].Mode := cptmMarkers;
  Chart.Figure.Data[1].HAxis := chaTop;

  Chart.Figure.Layout.XAxis.Title := '분출 시간(분)';
  Chart.Figure.Layout.XAxisTop.Title := '다음 분출까지(분)';
  Chart.Figure.Layout.YAxis.Title := '관측 순서';
end;

procedure DrawAxisSides(Chart: TChart; Data: TChartData);
begin
  { the axis across at the top, the upright one at the right }
  Paint(Chart.Figure.AddScatter(Data.Numbers('years'), Data.Numbers('population'), '인구'), 2);

  Chart.Figure.Layout.XAxis.Position := cpapTop;
  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.Position := cpapRight;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawSecondAxisBelow(Chart: TChart; Data: TChartData);
begin
  { the first axis across is put at the top, so the second, which the other series reads, goes below }
  var Count := Positions(60);
  Paint(Chart.Figure.AddScatter(Copy(Data.Numbers('duration'), 0, 60), Count, '분출 시간'), 0);
  Paint(Chart.Figure.AddScatter(Copy(Data.Numbers('waiting'), 0, 60), Count, '다음 분출까지'), 1);
  Chart.Figure.Data[0].Mode := cptmMarkers;
  Chart.Figure.Data[1].Mode := cptmMarkers;
  Chart.Figure.Data[1].HAxis := chaTop;

  Chart.Figure.Layout.XAxis.Position := cpapTop;
  Chart.Figure.Layout.XAxis.Title := '분출 시간(분)';
  Chart.Figure.Layout.XAxisTop.Title := '다음 분출까지(분)';
  Chart.Figure.Layout.YAxis.Title := '관측 순서';
end;

procedure DrawAxisStyle(Chart: TChart; Data: TChartData);
begin
  Paint(Chart.Figure.AddScatter(Data.Numbers('years'), Data.Numbers('fertility'), '합계출산율'), 4);

  var Horizontal := Chart.Figure.Layout.XAxis;
  Horizontal.SetRange(1960, 2024);
  Horizontal.TickFormat := '0"년"';
  Horizontal.LabelAngle := -45;
  Horizontal.ShowMinorTicks := True;
  Horizontal.TicksInner := True;
  Horizontal.LineWidth := 2;

  var Vertical := Chart.Figure.Layout.YAxis;
  Vertical.GridStyle := gsDash;
  Vertical.LabelBold := True;
  Vertical.LabelFormat := '{value}명';
  Vertical.Title := '여성 한 명이 낳는 아이';

  Chart.Figure.Layout.SplitArea := True;
end;

procedure DrawTickUnits(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddBar(Data.Dates('dates'), Data.Numbers('volume'), '하루 거래량(BTC)');

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.TickUnit := cptuAuto;
end;

procedure DrawMarks(Chart: TChart; Data: TChartData);
begin
  { the two years around the financial crisis, the peak and the average }
  var Years := Data.Numbers('years');
  var Growth: TNumbers := [];
  var Income := Data.Numbers('gdpPerCapita');
  var Best := 0;
  var Total: Double := 0;
  for var I := 1 to High(Income) do
  begin
    Growth := Growth + [(Income[I] / Income[I - 1] - 1) * 100];
    Total := Total + Growth[I - 1];
    if Growth[I - 1] > Growth[Best] then
      Best := I - 1;
  end;
  Chart.Figure.AddScatter(Copy(Years, 1), Growth, '1인당 GDP 증가율(달러 기준)');

  var Layout := Chart.Figure.Layout;
  Layout.AddMarkArea(1997, 1998, '외환위기', ParseColor('#D6272833', Layout.LabelColor));
  Layout.AddMarkArea(2008, 2009, '금융위기', ParseColor('#D6272833', Layout.LabelColor));
  Layout.AddMarkLine(cpmlHorizontal, Total / Length(Growth), Format('평균 %.1f%%', [Total / Length(Growth)]), ColorwayAt(5), mlpInsideStartTop);
  Layout.AddMarkPoint(Years[Best + 1], Growth[Best], Format('%.0f%%', [Growth[Best]]), ColorwayAt(3));
  Layout.XAxis.SetRange(1960, 2024);
  Layout.XAxis.TickFormat := '0';
  Layout.YAxis.LabelFormat := '{value}%';
end;

procedure DrawBarLabels(Chart: TChart; Data: TChartData);
begin
  { each bar's value above it, in a font of its own; the bars take half of their band }
  var Countries := Data.Texts('countries');
  var Trace := Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('perCapita'), '1인당 CO₂ 배출량');
  Trace.Bar.ShowLabels := True;
  Trace.Bar.LabelPosition := blpTop;
  Trace.Bar.LabelFormat := '{c}톤';
  Trace.Bar.WidthRatio := 0.5;

  Chart.Figure.Layout.LabelFontName := 'Consolas';
  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := Countries;
end;

procedure DrawStackGroups(Chart: TChart; Data: TChartData);
begin
  { two stacks beside each other in every band: what burns (the first three kinds) and what does not }
  var Countries := Data.Texts('countries');
  var Amounts := Data.Grid('amounts');
  var Kinds := Data.Texts('kinds');
  var Burning := Chart.Figure.AddBarStacked(Positions(Length(Countries)), Copy(Amounts, 0, 3), Copy(Kinds, 0, 3));
  var Clean := Chart.Figure.AddBarStacked(Positions(Length(Countries)), Copy(Amounts, 3), Copy(Kinds, 3));
  for var Trace in Burning do
    Trace.Bar.StackGroup := 'burning';
  for var I := 0 to High(Clean) do
  begin
    Clean[I].Bar.StackGroup := 'clean';
    Paint(Clean[I], 3 + I);
  end;

  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := Countries;
  Chart.Figure.Layout.YAxis.Title := 'TWh';
end;

procedure DrawMillionPoints(Chart: TChart; Data: TChartData);
const
  COUNT = 1000000;
begin
  { a line with more points than the plot has pixels is drawn by the pixel: the first, lowest, highest and last
    point of each column. The picture is the same and takes a hundredth of the time. }
  var Steps: TNumbers;
  SetLength(Steps, COUNT);
  var Seed: Cardinal := 20251225;
  var Height: Double := 0;
  for var I := 0 to COUNT - 1 do
  begin
    Seed := Seed * 1664525 + 1013904223;
    Height := Height + (Seed shr 8) / (1 shl 24) - 0.5;
    Steps[I] := Height;
  end;

  Chart.Figure.AddScatter(Positions(COUNT), Steps, '걸음 100만 번');
  Chart.Figure.Layout.XAxis.SetRange(0, COUNT);
  Chart.Figure.Layout.XAxis.TickFormat := '#,##0';
end;

procedure DrawDataZoom(Chart: TChart; Data: TChartData);
begin
  { drag the strip below, or its handles }
  Chart.Figure.AddScatter(Data.Dates('dates'), Data.Numbers('rates'), '원/달러');

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.ShowDataZoom := True;
  Chart.Figure.Layout.DataZoomStart := 40;
  Chart.Figure.Layout.DataZoomEnd := 80;
end;

procedure DrawVisualMap(Chart: TChart; Data: TChartData);
const
  NAMES: array[0..3] of string = ('0°C 미만', '0~10°C', '10~20°C', '20°C 이상');
  COLORS: array[0..3] of string = ('#3182BD', '#9ECAE1', '#FDAE6B', '#E6550D');
begin
  { a colour for each step, and the list of steps beside the chart }
  var Means := Data.Numbers('mean');
  var Trace := Chart.Figure.AddScatter(Data.Dates('dates'), Means);
  Trace.Mode := cptmMarkers;

  var PointColors: TArray<TChartColor>;
  SetLength(PointColors, Length(Means));
  for var I := 0 to High(Means) do
  begin
    var Step := if Means[I] < 0 then 0 else if Means[I] < 10 then 1 else if Means[I] < 20 then 2 else 3;
    PointColors[I] := ParseColor(COLORS[Step], Trace.Marker.Color);
  end;
  Trace.Marker.ColorArray := PointColors;

  var Pieces: TArray<TChartVisualMapPiece>;
  SetLength(Pieces, Length(NAMES));
  for var I := 0 to High(NAMES) do
  begin
    Pieces[I].Text := NAMES[I];
    Pieces[I].Color := ParseColor(COLORS[I], Trace.Marker.Color);
  end;
  Chart.Figure.Layout.VisualMapPieces := Pieces;

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawPointerAndTools(Chart: TChart; Data: TChartData);
begin
  { the pointer follows the mouse; the tools' icons stand at the top right }
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('perCapita'), '1인당 CO₂ 배출량');

  var Layout := Chart.Figure.Layout;
  Layout.XAxis.AxisType := cpatCategory;
  Layout.XAxis.Categories := Countries;
  Layout.AxisPointer := True;
  Layout.AxisPointerShadow := True;
  Layout.ToolboxTools := ['dataZoom', 'restore', 'dataView', 'magicType', 'saveAsImage'];
end;

procedure DrawLegendAndBorder(Chart: TChart; Data: TChartData);
begin
  { colours of its own, an upright legend at the top right, a border around }
  var Layout := Chart.Figure.Layout;
  var Countries := Data.Texts('countries');
  var Scores := Data.Grid('scores');
  for var I := 0 to High(Countries) do
    Paint(Chart.Figure.AddBar(Positions(Length(Scores[I])), Scores[I], Countries[I]), 4 + I);

  Layout.XAxis.AxisType := cpatCategory;
  Layout.XAxis.Categories := Data.Texts('axes');
  Layout.YAxis.SetRange(0, 100);
  Layout.LegendPosition := cplpTopRight;
  Layout.LegendOrientation := cploVertical;
  Layout.LegendFontSize := 10;
  Layout.ShowBorder := True;
  Layout.BorderWidth := 2;
end;

procedure DrawGraphics(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddArea(Data.Numbers('years'), Data.Numbers('internet'), '인터넷 이용률');
  Chart.Figure.Layout.XAxis.SetRange(1990, 2024);
  Chart.Figure.Layout.YAxis.SetRange(0, 100);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}%';

  { a note anywhere on the chart: here a third across and a third down }
  var Note := Default(TChartGraphic);
  Note.Text := '초고속 인터넷 보급';
  Note.X01 := 0.3;
  Note.Y01 := 0.35;
  Note.HAlign := ctaCenter;
  Note.Color := ParseColor('#FFFFFF', Note.Color);
  Note.BgColor := ParseColor('#D62728', Note.Color);
  Note.HasBg := True;
  Note.Opacity := 0.9;
  Note.FontSize := 13;
  Note.FontBold := True;
  Note.RotationDeg := -12;
  Chart.Figure.Layout.Graphics := [Note];
end;

procedure DrawCss(Chart: TChart; Data: TChartData);
begin
  { the style sheet is applied when the figure is read from JSON }
  Chart.FigureJson.Text := Data.Json('figure');
  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
end;

procedure DrawSubPlots(Chart: TChart; Data: TChartData);
const
  NAMES: array[0..3] of string = ('기대수명(세)', '합계출산율(명)', '1인당 GDP(달러)', '인터넷 이용률(%)');
  FIELDS: array[0..3] of string = ('lifeExpectancy', 'fertility', 'gdpPerCapita', 'internet');
begin
  { four plots, two by two: each has its place in the whole, 0 to 1 }
  for var I := 0 to 3 do
  begin
    var Plot := TChartFigure.Create;
    var Left := (I mod 2) * 0.5;
    var Top := (I div 2) * 0.5;
    Plot.PanelRect01 := TRectF.Create(Left, Top, Left + 0.5, Top + 0.5);
    Paint(Plot.AddScatter(Data.Numbers('years'), Data.Numbers(FIELDS[I]), NAMES[I]), I);
    Plot.Layout.PlotColor := Chart.Figure.Layout.PlotColor;
    Plot.Layout.XAxis.SetRange(1960, 2025);
    Plot.Layout.XAxis.TickFormat := '0';
    Chart.Figure.SubPlots.Add(Plot);
  end;
end;

procedure DrawMatrix(Chart: TChart; Data: TChartData);
begin
  { a table whose cells are little charts: the mean day of the month, temperature and humidity }
  var Months: TArray<Integer> := [0, 3, 6, 9];
  var Fields: TArray<string> := ['temperature', 'humidity'];
  var Layout := Chart.Figure.Layout;
  Layout.MatrixMode := True;
  Layout.MatrixCorner := '하루';
  Layout.MatrixCols := ['1월', '4월', '7월', '10월'];
  Layout.MatrixRows := ['기온', '습도'];
  Layout.MatrixBreakRow := -1;

  for var I := 0 to High(Fields) do
    for var J := 0 to High(Months) do
    begin
      var Cell := TChartFigure.Create;
      var Width := (1 - 0.115) / Length(Months);
      var Height := (1 - 0.06) / Length(Fields);
      var Left := 0.115 + J * Width;
      var Top := 0.06 + I * Height;
      Cell.PanelRect01 := TRectF.Create(Left + 0.01, Top + 0.02, Left + Width - 0.01, Top + Height - 0.02);
      Cell.Layout.PlotColor := Chart.Figure.Layout.PlotColor;
      Cell.Layout.XAxis.SetRange(0, 23);
      Cell.Layout.ShowAxes := False;
      Cell.Layout.ShowLegend := False;
      Paint(Cell.AddScatter(Positions(24), Data.Grid(Fields[I])[Months[J]]), I);
      Chart.Figure.SubPlots.Add(Cell);
    end;
  Layout.ShowLegend := False;
end;

procedure DrawDraggable(Chart: TChart; Data: TChartData);
begin
  { take a point and move it }
  var Trace := Chart.Figure.AddScatter(Positions(12), Data.Numbers('monthlyMean'), '월평균 기온');
  Trace.Mode := cptmLinesMarkers;
  Trace.Marker.Size := 12;
  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
  Chart.Figure.Layout.Draggable := True;
end;

procedure DrawPen(Chart: TChart; Data: TChartData);
begin
  { a click on the plot adds a point to the first line, a double click ends it }
  var Trace := Chart.Figure.AddScatter(Data.Numbers('longitude'), Data.Numbers('latitude'), '태풍 카눈의 경로');
  Trace.Mode := cptmLinesMarkers;
  Chart.Figure.Layout.XAxis.SetRange(120, 145);
  Chart.Figure.Layout.YAxis.SetRange(10, 45);
  Chart.Figure.Layout.DrawMode := True;
end;

procedure DrawPlotlyJson(Chart: TChart; Data: TChartData);
begin
  { the whole figure as JSON, in Plotly's words: data and layout }
  Chart.FigureJson.Text := Data.Json('figure');

  { it is an ordinary figure from here on }
  Chart.Figure.Layout.XAxis.TickFormat := '0';
end;

procedure DrawEChartsJson(Chart: TChart; Data: TChartData);
begin
  { the same property takes an ECharts option }
  Chart.FigureJson.Text := Data.Json('option');
end;

procedure DrawGraphGL(Chart: TChart; Data: TChartData);
begin
  { makes its own network: a show of how much it can draw, with no data to give }
  Chart.Figure.AddGraphGL;
end;

procedure RegisterCharts;
begin
  var List := Category('축·표시·조작', 'SOURCE_OPTIONS');
  List.Add('로그 축: 한국의 1인당 GDP', 'DrawLogAxis', 'korea-history', DrawLogAxis);
  List.Add('양쪽 세로축: 강수량과 기온', 'DrawTwoAxes', 'seoul-climate', DrawTwoAxes);
  List.Add('위쪽 가로축: 간헐천 관측', 'DrawTopAxis', 'old-faithful', DrawTopAxis);
  List.Add('축의 자리 바꾸기: 한국의 인구', 'DrawAxisSides', 'korea-history', DrawAxisSides);
  List.Add('아래쪽 둘째 가로축: 간헐천 관측', 'DrawSecondAxisBelow', 'old-faithful', DrawSecondAxisBelow);
  List.Add('축과 눈금 꾸미기: 합계출산율', 'DrawAxisStyle', 'korea-history', DrawAxisStyle);
  List.Add('눈금 단위 줄이기: 비트코인 거래량', 'DrawTickUnits', 'bitcoin', DrawTickUnits);
  List.Add('기준선·표시점·표시 영역: 소득 증가율', 'DrawMarks', 'korea-history', DrawMarks);
  List.Add('막대에 값 적기: CO₂ 배출량', 'DrawBarLabels', 'co2', DrawBarLabels);
  List.Add('나란히 선 누적 막대: 나라별 발전량', 'DrawStackGroups', 'electricity-nations', DrawStackGroups);
  List.Add('점 100만 개(내부 생성 자료)', 'DrawMillionPoints', 'million-points', DrawMillionPoints);
  List.Add('범위 막대로 확대: 원/달러 환율', 'DrawDataZoom', 'usd-krw', DrawDataZoom);
  List.Add('값 구간 범례: 서울의 일평균 기온', 'DrawVisualMap', 'seoul-daily', DrawVisualMap);
  List.Add('축 포인터와 도구 상자: CO₂ 배출량', 'DrawPointerAndTools', 'co2', DrawPointerAndTools);
  List.Add('범례 위치와 테두리: 거버넌스 점수', 'DrawLegendAndBorder', 'governance', DrawLegendAndBorder);
  List.Add('자유 위치 글상자: 인터넷 이용률', 'DrawGraphics', 'korea-history', DrawGraphics);
  List.Add('여러 그림 나누기: 한국의 60년', 'DrawSubPlots', 'korea-history', DrawSubPlots);
  List.Add('표 안의 작은 차트: 서울의 하루', 'DrawMatrix', 'seoul-hourly', DrawMatrix);
  List.Add('점 끌기: 서울의 월평균 기온', 'DrawDraggable', 'seoul-climate', DrawDraggable);
  List.Add('점 찍기: 태풍 경로 이어 그리기', 'DrawPen', 'typhoon-track', DrawPen);
  List.Add('CSS 로 꾸미기: 한국의 인구', 'DrawCss', 'figure-css', DrawCss);
  List.Add('Plotly 형식 JSON: 기대수명', 'DrawPlotlyJson', 'figure-plotly', DrawPlotlyJson);
  List.Add('ECharts 형식 JSON: 기온과 강수량', 'DrawEChartsJson', 'figure-echarts', DrawEChartsJson);
  List.Add('대용량 네트워크(내부 생성 자료)', 'DrawGraphGL', 'graph-gl', DrawGraphGL);
end;

initialization
  RegisterCharts;

end.
