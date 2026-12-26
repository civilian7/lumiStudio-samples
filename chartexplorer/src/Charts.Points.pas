unit Charts.Points;

{ Points, distributions and comparisons of many variables. }

interface

implementation

{$REGION 'uses'}
uses
  System.Math,
  Vcl.Chart,
  Charting.Types,
  Charting.Color,
  Charting.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}
procedure DrawScatter(Chart: TChart; Data: TChartData);
begin
  var Species := Data.Texts('species');
  for var I := 0 to High(Species) do
  begin
    var Trace := Chart.Figure.AddScatter(Data.Grid('flipperLength')[I], Data.Grid('bodyMass')[I], Species[I]);
    Trace.Mode := cptmMarkers;
    Paint(Trace, I);
  end;

  Chart.Figure.Layout.XAxis.Title := '날개 길이(mm)';
  Chart.Figure.Layout.YAxis.Title := '몸무게(g)';
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawSymbols(Chart: TChart; Data: TChartData);
const
  SHAPES: array[0..2] of TChartSymbolShape = (cpssTriangle, cpssDiamond, cpssRect);
begin
  var Species := Data.Texts('species');
  for var I := 0 to High(Species) do
  begin
    var Trace := Chart.Figure.AddScatter(Data.Grid('beakLength')[I], Data.Grid('beakDepth')[I], Species[I]);
    Trace.Mode := cptmMarkers;
    Paint(Trace, I);
    Trace.Marker.Shape := SHAPES[I];
    Trace.Marker.Size := 9;
    Trace.Marker.BorderWidth := 1;
    Trace.Marker.BorderColor := ParseColor('#FFFFFF', Trace.Marker.Color);
  end;

  Chart.Figure.Layout.XAxis.Title := '부리 길이(mm)';
  Chart.Figure.Layout.YAxis.Title := '부리 높이(mm)';
end;

procedure DrawBubble(Chart: TChart; Data: TChartData);
begin
  { the area of a bubble stands for the population, its colour for the region }
  var Population := Data.Numbers('population');
  var Regions := Data.Texts('regions');
  var Sizes := Copy(Population);
  var Colors: TArray<TChartColor>;
  SetLength(Colors, Length(Regions));
  var Known: TArray<string> := [];
  for var I := 0 to High(Population) do
  begin
    Sizes[I] := 5 + Sqrt(Population[I]) * 1.6;

    var Turn := 0;
    while (Turn < Length(Known)) and (Known[Turn] <> Regions[I]) do
      Inc(Turn);
    if Turn = Length(Known) then
      Known := Known + [Regions[I]];
    Colors[I] := DimAlpha(ColorwayAt(Turn), 0.7);
  end;

  var Trace := Chart.Figure.AddBubble(Data.Numbers('gdpPerCapita'), Data.Numbers('lifeExpectancy'), Sizes);
  Trace.Marker.ColorArray := Colors;

  Chart.Figure.Layout.XAxis.AxisType := cpatLog;
  Chart.Figure.Layout.XAxis.SetRange(700, 200000);
  Chart.Figure.Layout.XAxis.ShowMinorTicks := True;
  Chart.Figure.Layout.XAxis.Title := '1인당 GDP(구매력, 달러)';
  Chart.Figure.Layout.YAxis.Title := '기대수명(세)';
end;

procedure DrawTrendline(Chart: TChart; Data: TChartData);
begin
  var Duration := Data.Numbers('duration');
  var Waiting := Data.Numbers('waiting');
  Chart.Figure.AddScatter(Duration, Waiting, '분출').Mode := cptmMarkers;
  Paint(Chart.Figure.AddTrendline(Duration, Waiting, '회귀선'), 3);

  Chart.Figure.Layout.XAxis.Title := '분출 시간(분)';
  Chart.Figure.Layout.YAxis.Title := '다음 분출까지(분)';
end;

procedure DrawHistogram(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddHistogram(Data.Numbers('waiting'), 18, '분출 횟수');

  Chart.Figure.Layout.XAxis.Title := '다음 분출까지(분)';
  Chart.Figure.Layout.YAxis.Title := '횟수';
end;

procedure DrawBellCurve(Chart: TChart; Data: TChartData);
begin
  { the normal curve with the data's own mean and deviation }
  Chart.Figure.AddBellCurve(Data.Numbers('august'), '8월 일평균 기온');

  Chart.Figure.Layout.XAxis.LabelFormat := '{value}°C';
end;

procedure RegisterCharts;
begin
  var List := Category('점과 통계', 'SOURCE_POINTS');
  List.Add('산점도: 펭귄의 날개 길이와 몸무게', 'DrawScatter', 'penguins', DrawScatter);
  List.Add('표식 모양: 펭귄의 부리', 'DrawSymbols', 'penguins', DrawSymbols);
  List.Add('거품: 소득과 기대수명', 'DrawBubble', 'world-2023', DrawBubble);
  List.Add('추세선: 간헐천의 분출', 'DrawTrendline', 'old-faithful', DrawTrendline);
  List.Add('히스토그램: 간헐천의 분출 간격', 'DrawHistogram', 'old-faithful', DrawHistogram);
  List.Add('정규분포 곡선: 서울의 8월 기온', 'DrawBellCurve', 'seoul-climate', DrawBellCurve);
end;

initialization
  RegisterCharts;

end.
