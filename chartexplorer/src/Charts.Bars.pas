unit Charts.Bars;

{ Bars and their relatives. }

interface

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.Chart,
  Charting.Types,
  Charting.Color,
  Charting.Figure,
  Charting.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}

const
  MONTH_NAMES: TArray<string> = ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];

{ an axis of names in place of numbers }
procedure NameAxis(AAxis: TChartAxisSpec; const ANames: TArray<string>);
begin
  AAxis.AxisType := cpatCategory;
  AAxis.Categories := ANames;
end;

procedure DrawBar(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('perCapita'), '1인당 CO₂ 배출량');

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}톤';
end;

procedure DrawColoredBar(Chart: TChart; Data: TChartData);
begin
  { a colour for each bar }
  var Countries := Data.Texts('countries');
  var Trace := Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('perCapita'));
  var Colors: TArray<TChartColor>;
  SetLength(Colors, Length(Countries));
  for var I := 0 to High(Colors) do
    Colors[I] := if Countries[I] = '한국' then ColorwayAt(3) else ColorwayAt(7);
  Trace.Marker.ColorArray := Colors;

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}톤';
end;

procedure DrawGroupedBar(Chart: TChart; Data: TChartData);
begin
  { traces that share their positions stand side by side }
  var Countries := Data.Texts('countries');
  Paint(Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('before'), '1960년'), 7);
  Paint(Chart.Figure.AddBar(Positions(Length(Countries)), Data.Numbers('after'), '2024년'), 0);

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}세';
end;

procedure DrawStackedBar(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBarStacked(Positions(Length(Countries)), Data.Grid('amounts'), Data.Texts('kinds'));

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.Title := 'TWh';
end;

procedure DrawStackedBarPercent(Chart: TChart; Data: TChartData);
begin
  { every bar is as tall as the others: what is read is each kind's share }
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBarStackedPercent(Positions(Length(Countries)), Data.Grid('amounts'), Data.Texts('kinds'));

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
end;

procedure DrawBarH(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBarH(Positions(Length(Countries)), Data.Numbers('total'), 'CO₂ 배출량');

  NameAxis(Chart.Figure.Layout.YAxis, Countries);
  Chart.Figure.Layout.YAxis.Inverse := True;
  Chart.Figure.Layout.XAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.XAxis.Title := '백만 톤';
end;

procedure DrawStackedBarH(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddBarStacked(Positions(Length(Countries)), Data.Grid('amounts'), Data.Texts('kinds'), True);

  NameAxis(Chart.Figure.Layout.YAxis, Countries);
  Chart.Figure.Layout.XAxis.Title := 'TWh';
end;

procedure DrawBarBackground(Chart: TChart; Data: TChartData);
begin
  { the axis runs to 100, and the track behind a bar shows what is left }
  var Axes := Data.Texts('axes');
  var Trace := Chart.Figure.AddBar(Positions(Length(Axes)), Data.Grid('scores')[0], '한국');
  Trace.Bar.ShowBackground := True;

  NameAxis(Chart.Figure.Layout.XAxis, Axes);
  Chart.Figure.Layout.YAxis.SetRange(0, 100);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}점';
end;

procedure DrawPictorialBar(Chart: TChart; Data: TChartData);
begin
  var Stages := Data.Texts('stages');
  var Trace := Chart.Figure.AddBar(Positions(Length(Stages)), Data.Numbers('teams'), '남은 나라');
  Trace.Bar.PictorialSymbol := pbsCircle;

  NameAxis(Chart.Figure.Layout.XAxis, Stages);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}개국';
end;

procedure DrawBarRange(Chart: TChart; Data: TChartData);
begin
  { the coldest and the hottest hour of each month's mean day }
  var Months := Data.Grid('temperature');
  var Lows := Positions(Length(Months));
  var Highs := Positions(Length(Months));
  for var I := 0 to High(Months) do
  begin
    Lows[I] := Months[I][0];
    Highs[I] := Months[I][0];
    for var Degrees in Months[I] do
    begin
      if Degrees < Lows[I] then
        Lows[I] := Degrees;
      if Degrees > Highs[I] then
        Highs[I] := Degrees;
    end;
  end;
  Chart.Figure.AddBarRange(Positions(Length(Months)), Lows, Highs, '하루 중 기온 폭');

  NameAxis(Chart.Figure.Layout.XAxis, MONTH_NAMES);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawDumbbell(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddDumbbell(Positions(Length(Countries)), Data.Numbers('before'), Data.Numbers('after'), '1960년 → 2024년');

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}세';
end;

procedure DrawLollipop(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  Chart.Figure.AddLollipop(Positions(Length(Countries)), Data.Numbers('perCapita'), '1인당 CO₂ 배출량');

  NameAxis(Chart.Figure.Layout.XAxis, Countries);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}톤';
end;

procedure DrawEqualizer(Chart: TChart; Data: TChartData);
begin
  { the last year of the thirty }
  var Rain := Data.Grid('monthlyRain');
  Chart.Figure.AddEqualizer(Positions(12), Rain[High(Rain)], '2025년 강수량');

  NameAxis(Chart.Figure.Layout.XAxis, MONTH_NAMES);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}mm';
end;

procedure DrawWing(Chart: TChart; Data: TChartData);
begin
  var Ages := Data.Texts('ages');
  Chart.Figure.AddWing(Positions(Length(Ages)), Data.Numbers('male'), Data.Numbers('female'), '왼쪽 남성, 오른쪽 여성');

  NameAxis(Chart.Figure.Layout.YAxis, Ages);
end;

procedure DrawWaterfall(Chart: TChart; Data: TChartData);
begin
  { what adds to the GDP, and the imports that take from it }
  var Items := Data.Texts('items');
  Chart.Figure.AddWaterfall(Positions(Length(Items)), Data.Numbers('amounts'));

  NameAxis(Chart.Figure.Layout.XAxis, Items);
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.YAxis.Title := '조 원';
end;

procedure DrawPareto(Chart: TChart; Data: TChartData);
begin
  { sorts the bars itself and adds the running share on the right axis }
  Chart.Figure.AddPareto(Data.Numbers('total'), Data.Texts('countries'), 'CO₂ 배출량(백만 톤)');

  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.YAxisRight.LabelFormat := '{value}%';
end;

procedure DrawGantt(Chart: TChart; Data: TChartData);
begin
  var Kings := Data.Texts('names');
  Chart.Figure.AddGantt(Data.Numbers('starts'), Data.Numbers('ends'), Positions(Length(Kings)), '재위 기간');

  Chart.Figure.Layout.XAxis.SetRange(1390, 1912);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  NameAxis(Chart.Figure.Layout.YAxis, Kings);
  Chart.Figure.Layout.YAxis.SetRange(-0.7, High(Kings) + 0.7);
  Chart.Figure.Layout.YAxis.Inverse := True;
end;

procedure RegisterCharts;
begin
  var List := Category('막대', 'SOURCE_BARS');
  List.Add('막대: 1인당 CO₂ 배출량', 'DrawBar', 'co2', DrawBar);
  List.Add('막대마다 다른 색: 1인당 CO₂ 배출량', 'DrawColoredBar', 'co2', DrawColoredBar);
  List.Add('묶은 막대: 1960년과 2024년 기대수명', 'DrawGroupedBar', 'life-expectancy', DrawGroupedBar);
  List.Add('누적 막대: 나라별 발전 구성', 'DrawStackedBar', 'electricity-nations', DrawStackedBar);
  List.Add('100% 누적 막대: 나라별 발전 비중', 'DrawStackedBarPercent', 'electricity-nations', DrawStackedBarPercent);
  List.Add('가로 막대: CO₂ 배출량', 'DrawBarH', 'co2', DrawBarH);
  List.Add('가로 누적 막대: 나라별 발전 구성', 'DrawStackedBarH', 'electricity-nations', DrawStackedBarH);
  List.Add('배경이 있는 막대: 한국의 거버넌스 점수', 'DrawBarBackground', 'governance', DrawBarBackground);
  List.Add('그림 막대: 2026 월드컵에 남은 나라', 'DrawPictorialBar', 'world-cup-2026', DrawPictorialBar);
  List.Add('범위 막대: 달마다 하루 중 기온 폭', 'DrawBarRange', 'seoul-hourly', DrawBarRange);
  List.Add('덤벨: 기대수명의 변화', 'DrawDumbbell', 'life-expectancy', DrawDumbbell);
  List.Add('막대사탕: 1인당 CO₂ 배출량', 'DrawLollipop', 'co2', DrawLollipop);
  List.Add('이퀄라이저: 서울의 월 강수량', 'DrawEqualizer', 'seoul-climate', DrawEqualizer);
  List.Add('날개 막대: 한국의 인구 피라미드', 'DrawWing', 'korea-population', DrawWing);
  List.Add('폭포: 한국 GDP 의 구성', 'DrawWaterfall', 'korea-gdp', DrawWaterfall);
  List.Add('파레토: CO₂ 배출량 상위 12개국', 'DrawPareto', 'co2', DrawPareto);
  List.Add('간트: 조선 왕의 재위 기간', 'DrawGantt', 'joseon-kings', DrawGantt);
end;

initialization
  RegisterCharts;

end.
