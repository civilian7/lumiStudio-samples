unit Charts.Points;

{ Points, distributions and comparisons of many variables. }

interface

implementation

{$REGION 'uses'}
uses
  System.Math,
  Vcl.Chart,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Color,
  Vcl.Chart.Core.Trace,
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
    Trace.Marker.BorderColor := CPParseColor('#FFFFFF', Trace.Marker.Color);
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
    Colors[I] := CPDimAlpha(CPColorwayAt(Turn), 0.7);
  end;

  var Trace := Chart.Figure.AddBubble(Data.Numbers('gdpPerCapita'), Data.Numbers('lifeExpectancy'), Sizes);
  Trace.Marker.ColorArray := Colors;

  Chart.Figure.Layout.XAxis.AxisType := cpatLog;
  Chart.Figure.Layout.XAxis.SetRange(700, 200000);
  Chart.Figure.Layout.XAxis.ShowMinorTicks := True;
  Chart.Figure.Layout.XAxis.Title := '1인당 GDP(구매력, 달러)';
  Chart.Figure.Layout.YAxis.Title := '기대수명(세)';
end;

procedure DrawEffectScatter(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddEffectScatter(Data.Numbers('longitude'), Data.Numbers('latitude'), '규모 7.5 이상');
  Paint(Trace, 3);

  Chart.Figure.Layout.XAxis.SetRange(-180, 180);
  Chart.Figure.Layout.XAxis.Title := '경도';
  Chart.Figure.Layout.YAxis.Title := '위도';
end;

procedure DrawScatterGL(Chart: TChart; Data: TChartData);
begin
  { ten years of earthquakes, enough to draw the edges of the plates }
  Chart.Figure.AddScatterGL(Data.Numbers('longitude'), Data.Numbers('latitude'), '규모 5.0 이상');

  Chart.Figure.Layout.XAxis.SetRange(-180, 180);
  Chart.Figure.Layout.YAxis.SetRange(-80, 90);
  Chart.Figure.Layout.XAxis.Title := '경도';
  Chart.Figure.Layout.YAxis.Title := '위도';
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

procedure DrawErrorBars(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddErrorBars(Positions(12), Data.Numbers('monthlyMean'), Data.Numbers('monthlySpread'), '평균 ± 표준편차');

  var Axis := Chart.Figure.Layout.XAxis;
  Axis.AxisType := cpatCategory;
  Axis.Categories := ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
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

procedure DrawDensity(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddDensity2D(Data.Numbers('duration'), Data.Numbers('waiting'), 16, 16, 'Hot');

  Chart.Figure.Layout.XAxis.SetRange(-0.5, 15.5);
  Chart.Figure.Layout.YAxis.SetRange(-0.5, 15.5);

  { the axes count the cells, not the minutes }
  Chart.Figure.Layout.XAxis.ShowLabels := False;
  Chart.Figure.Layout.YAxis.ShowLabels := False;
  Chart.Figure.Layout.XAxis.Title := '분출 시간 →';
  Chart.Figure.Layout.YAxis.Title := '다음 분출까지 →';
end;

procedure DrawBoxPlot(Chart: TChart; Data: TChartData);
begin
  var Species := Data.Texts('species');
  Chart.Figure.AddBoxPlot(Positions(Length(Species)), Data.Grid('bodyMass'), '몸무게');

  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := Species;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.YAxis.Title := 'g';
end;

procedure DrawViolin(Chart: TChart; Data: TChartData);
begin
  var Species := Data.Texts('species');
  Chart.Figure.AddViolin(Positions(Length(Species)), Data.Grid('flipperLength'), '날개 길이');

  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := Species;
  Chart.Figure.Layout.YAxis.Title := 'mm';
end;

procedure DrawBeeswarm(Chart: TChart; Data: TChartData);
begin
  { thirty years, ten to a group }
  var Means := Data.Numbers('yearlyMean');
  Chart.Figure.AddBeeswarm(Positions(3), [Copy(Means, 0, 10), Copy(Means, 10, 10), Copy(Means, 20, 10)], '연평균 기온');

  Chart.Figure.Layout.XAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.XAxis.Categories := ['1996~2005년', '2006~2015년', '2016~2025년'];
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawSplom(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddSplom(Data.Grid('dimensions'), Data.Texts('labels'));
end;

procedure DrawParallelCoords(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddParallelCoords(Data.Grid('dimensions'), Data.Texts('labels'));
end;

procedure DrawParallelCategories(Chart: TChart; Data: TChartData);
begin
  { every passenger is a ribbon; the numbers are positions in the data's "categories" }
  Chart.Figure.AddParallelCategories(Data.Grid('dimensions'), Data.Texts('labels'));
end;

procedure RegisterCharts;
begin
  var List := Category('점과 통계', 'SOURCE_POINTS');
  List.Add('산점도: 펭귄의 날개 길이와 몸무게', 'DrawScatter', 'penguins', DrawScatter);
  List.Add('표식 모양: 펭귄의 부리', 'DrawSymbols', 'penguins', DrawSymbols);
  List.Add('거품: 소득과 기대수명', 'DrawBubble', 'world-2023', DrawBubble);
  List.Add('물결 점: 규모 7.5 이상 지진', 'DrawEffectScatter', 'earthquakes-major', DrawEffectScatter);
  List.Add('대용량 점: 10년 동안의 지진', 'DrawScatterGL', 'earthquakes', DrawScatterGL);
  List.Add('추세선: 간헐천의 분출', 'DrawTrendline', 'old-faithful', DrawTrendline);
  List.Add('오차 막대: 서울의 월평균 기온', 'DrawErrorBars', 'seoul-climate', DrawErrorBars);
  List.Add('히스토그램: 간헐천의 분출 간격', 'DrawHistogram', 'old-faithful', DrawHistogram);
  List.Add('정규분포 곡선: 서울의 8월 기온', 'DrawBellCurve', 'seoul-climate', DrawBellCurve);
  List.Add('2차원 밀도: 간헐천의 분출', 'DrawDensity', 'old-faithful', DrawDensity);
  List.Add('상자 그림: 펭귄의 몸무게', 'DrawBoxPlot', 'penguins', DrawBoxPlot);
  List.Add('바이올린: 펭귄의 날개 길이', 'DrawViolin', 'penguins', DrawViolin);
  List.Add('벌떼: 서울의 연평균 기온', 'DrawBeeswarm', 'seoul-climate', DrawBeeswarm);
  List.Add('산점도 행렬: 붓꽃', 'DrawSplom', 'iris', DrawSplom);
  List.Add('평행 좌표: 1970~82년 일본 차', 'DrawParallelCoords', 'cars', DrawParallelCoords);
  List.Add('평행 범주: 타이태닉 승객', 'DrawParallelCategories', 'titanic', DrawParallelCategories);
end;

initialization
  RegisterCharts;

end.
