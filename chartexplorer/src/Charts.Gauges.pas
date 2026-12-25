unit Charts.Gauges;

{ Gauges and single figures. }

interface

implementation

{$REGION 'uses'}
uses
  Vcl.Chart,
  Charting.Types,
  Charting.Color,
  Charting.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}

{ the last value of a list }
function Latest(const AValues: TNumbers): Double;
begin
  Result := AValues[High(AValues)];
end;

{ a stretch of a gauge: up to AStop (0 to 1) in AColor }
function Stretch(AStop: Double; const AColor: string): TChartGaugeSegment;
begin
  Result.Stop := AStop;
  Result.Color := ParseColor(AColor, Default(TChartColor));
end;

procedure DrawGauge(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddGauge(Latest(Data.Numbers('internet')), 0, 100, '인터넷 이용률');
  Trace.Gauge.DetailFormatter := '{value}%';
end;

procedure DrawGaugeSegments(Chart: TChart; Data: TChartData);
begin
  { the first score is "voice and accountability" }
  var Trace := Chart.Figure.AddGauge(Data.Grid('scores')[0][0], 0, 100, Data.Texts('axes')[0]);
  Trace.Gauge.StartAngleDeg := 225;
  Trace.Gauge.EndAngleDeg := -45;
  Trace.Gauge.Segments := [Stretch(0.4, '#D62728'), Stretch(0.7, '#EECA3B'), Stretch(1, '#2CA02C')];
  Trace.Gauge.DetailFormatter := '{value}점';
end;

procedure DrawGaugeProgress(Chart: TChart; Data: TChartData);
begin
  { a ring that fills: no needle, no marks }
  var Trace := Chart.Figure.AddGauge(Latest(Data.Numbers('internet')), 0, 100, '인터넷 이용률');
  Trace.Gauge.StartAngleDeg := 90;
  Trace.Gauge.EndAngleDeg := -270;
  Trace.Gauge.ShowPointer := False;
  Trace.Gauge.ShowAxisTick := False;
  Trace.Gauge.ShowSplitLine := False;
  Trace.Gauge.ShowAxisLabel := False;
  Trace.Gauge.ShowProgress := True;
  Trace.Gauge.RoundCap := True;
  Trace.Gauge.AxisWidth := 24;
  Trace.Gauge.TitleOffY := -0.15;
  Trace.Gauge.DetailOffY := 0.1;
  Trace.Gauge.DetailFormatter := '{value}%';
end;

procedure DrawGaugeCircular(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddGaugeCircular(Latest(Data.Numbers('lifeExpectancy')), 0, 100, '기대수명(세)');
end;

procedure DrawGaugeLinear(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddGaugeLinear(Latest(Data.Numbers('internet')), 0, 100, '인터넷 이용률(%)');
end;

procedure DrawRadialBar(Chart: TChart; Data: TChartData);
begin
  { a ring to a score, all against the same hundred }
  Chart.Figure.AddRadialBar(Data.Grid('scores')[0], Data.Texts('axes'), 100);
end;

procedure DrawSparkline(Chart: TChart; Data: TChartData);
begin
  { no axes, no legend: only the run of the line, and a dot on the last value }
  Chart.Figure.AddSparkline(Data.Numbers('rates'), '원/달러');
end;

procedure DrawBullet(Chart: TChart; Data: TChartData);
begin
  { Korea's score against Japan's as the mark }
  var Scores := Data.Grid('scores');
  var Trace := Chart.Figure.AddBulletGauge(Scores[0][2], Scores[1][2], 0, 100, '정부 효율성');
  Trace.Gauge.Segments := [Stretch(0.5, '#BDBDBD'), Stretch(0.75, '#D9D9D9'), Stretch(1, '#EEEEEE')];
end;

procedure DrawIndicator(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddIndicator(Latest(Data.Numbers('population')), '백만 명');
end;

procedure DrawIndicatorDelta(Chart: TChart; Data: TChartData);
begin
  { the last year against the one before }
  var Income := Data.Numbers('gdpPerCapita');
  Chart.Figure.AddIndicatorDelta(Latest(Income), Income[High(Income) - 1], '달러');
end;

procedure RegisterCharts;
begin
  var List := Category('계기', 'SOURCE_GAUGES');
  List.Add('게이지: 한국의 인터넷 이용률', 'DrawGauge', 'korea-history', DrawGauge);
  List.Add('색 구간 게이지: 거버넌스 점수', 'DrawGaugeSegments', 'governance', DrawGaugeSegments);
  List.Add('진행 고리: 인터넷 이용률', 'DrawGaugeProgress', 'korea-history', DrawGaugeProgress);
  List.Add('원형 게이지: 기대수명', 'DrawGaugeCircular', 'korea-history', DrawGaugeCircular);
  List.Add('선형 게이지: 인터넷 이용률', 'DrawGaugeLinear', 'korea-history', DrawGaugeLinear);
  List.Add('방사형 막대: 한국의 거버넌스 점수', 'DrawRadialBar', 'governance', DrawRadialBar);
  List.Add('스파크라인: 원/달러 환율', 'DrawSparkline', 'usd-krw', DrawSparkline);
  List.Add('불릿: 한국과 일본의 정부 효율성', 'DrawBullet', 'governance', DrawBullet);
  List.Add('지표: 2024년 한국 인구', 'DrawIndicator', 'korea-history', DrawIndicator);
  List.Add('증감 지표: 2024년 1인당 GDP', 'DrawIndicatorDelta', 'korea-history', DrawIndicatorDelta);
end;

initialization
  RegisterCharts;

end.
