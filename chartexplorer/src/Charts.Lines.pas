unit Charts.Lines;

{ Lines and areas. }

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

const
  MONTH_NAMES: TArray<string> = ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];

procedure DrawLine(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddScatter(Data.Numbers('years'), Data.Numbers('lifeExpectancy'), '기대수명');

  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}세';
end;

procedure DrawLinesMarkers(Chart: TChart; Data: TChartData);
begin
  var Years := Data.Numbers('years');
  var Kinds := Data.Texts('kinds');
  var Amounts := Data.Grid('amounts');

  for var I := 0 to 3 do
  begin
    var Trace := Chart.Figure.AddScatter(Years, Amounts[I], Kinds[I]);
    Trace.Mode := cptmLinesMarkers;
    Paint(Trace, I);
  end;

  Chart.Figure.Layout.XAxis.SetRange(1990, 2025);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.Title := 'TWh';
end;

procedure DrawSmoothLine(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddScatter(Positions(12), Data.Numbers('monthlyMean'), '30년 평균 기온');
  Trace.Mode := cptmLinesMarkers;
  Trace.Smooth := True;
  Trace.Line.Width := 3;

  var Axis := Chart.Figure.Layout.XAxis;
  Axis.AxisType := cpatCategory;
  Axis.Categories := MONTH_NAMES;
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawStepLine(Chart: TChart; Data: TChartData);
begin
  { a month of daily rates: each holds until the next one is published }
  var Trace := Chart.Figure.AddScatter(Copy(Data.Dates('dates'), 1, 22), Copy(Data.Numbers('rates'), 1, 22), '원/달러');
  Trace.Step := cpsmEnd;

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawDashedLines(Chart: TChart; Data: TChartData);
const
  DASHES: array[0..2] of TChartLineDash = (cpldSolid, cpldDashed, cpldDotted);
begin
  var Kinds := Data.Texts('kinds');
  var Amounts := Data.Grid('amounts');

  { solar, wind and biomass: the last three }
  for var I := 0 to 2 do
  begin
    var Trace := Chart.Figure.AddScatter(Data.Numbers('years'), Amounts[5 + I], Kinds[5 + I]);
    Paint(Trace, I);
    Trace.Line.Dash := DASHES[I];
    Trace.Line.Width := 2.5;
  end;

  Chart.Figure.Layout.XAxis.SetRange(1990, 2025);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.Title := 'TWh';
end;

procedure DrawGradientLine(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddScatter(Data.Dates('dates'), Data.Numbers('mean'), '일평균 기온');
  Trace.Line.Gradient := True;
  Trace.Line.Color := ParseColor('#D62728', Trace.Line.Color);
  Trace.Line.Color2 := ParseColor('#1F77B4', Trace.Line.Color);

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawColoredLine(Chart: TChart; Data: TChartData);
begin
  var Highs := Data.Numbers('high');
  var Trace := Chart.Figure.AddScatter(Data.Dates('dates'), Highs, '일최고 기온');

  { a colour for each point, by its own value: -10 to 40 degrees over the scale }
  var Colors: TArray<TChartColor>;
  SetLength(Colors, Length(Highs));
  for var I := 0 to High(Highs) do
    Colors[I] := ColorscaleAt('Jet', EnsureRange((Highs[I] + 10) / 50, 0, 1));
  Trace.SegColors := Colors;

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawEndLabels(Chart: TChart; Data: TChartData);
begin
  var Kinds := Data.Texts('kinds');
  var Amounts := Data.Grid('amounts');
  for var I := 0 to 3 do
  begin
    var Trace := Chart.Figure.AddScatter(Data.Numbers('years'), Amounts[I], Kinds[I]);
    Trace.EndLabel := True;
    Paint(Trace, I);
  end;

  Chart.Figure.Layout.ShowLegend := False;
  Chart.Figure.Layout.XAxis.SetRange(1990, 2032);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
end;

procedure DrawFastLine(Chart: TChart; Data: TChartData);
begin
  { the 8,760 hours of a year, end to end }
  var Hours: TNumbers := [];
  for var Day in Data.Grid('days') do
    Hours := Hours + Day;
  Chart.Figure.AddFastLine(Positions(Length(Hours)), Hours, '시간별 기온');

  Chart.Figure.Layout.XAxis.SetRange(0, 8760);
  Chart.Figure.Layout.XAxis.TickFormat := '#,##0';
  Chart.Figure.Layout.XAxis.Title := '1월 1일 0시부터 지난 시간';
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawLinesGL(Chart: TChart; Data: TChartData);
begin
  { 365 lines in one trace: a NaN lifts the pen between days }
  var Days := Data.Grid('days');
  var X: TNumbers;
  var Y: TNumbers;
  SetLength(X, Length(Days) * 25);
  SetLength(Y, Length(X));
  for var I := 0 to High(Days) do
    for var J := 0 to 24 do
    begin
      X[I * 25 + J] := if J < 24 then J else NaN;
      Y[I * 25 + J] := if J < 24 then Days[I][J] else NaN;
    end;
  Chart.Figure.AddLinesGL(X, Y, '하루의 기온');

  Chart.Figure.Layout.XAxis.SetRange(0, 23);
  Chart.Figure.Layout.XAxis.LabelFormat := '{value}시';
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawBump(Chart: TChart; Data: TChartData);
begin
  var Countries := Data.Texts('countries');
  var Ranks := Data.Grid('ranks');
  for var I := 0 to High(Countries) do
    Paint(Chart.Figure.AddBump(Data.Numbers('years'), Ranks[I], Countries[I]), I);

  Chart.Figure.Layout.XAxis.SetRange(1989, 2026);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.SetRange(0, 17);
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}위';
end;

procedure DrawArea(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddArea(Data.Numbers('years'), Data.Numbers('gdpPerCapita'), '1인당 GDP');
  Trace.Fill.Gradient := True;
  Trace.Fill.Color := ParseColor('#1F77B4CC', Trace.Fill.Color);
  Trace.Fill.Color2 := ParseColor('#1F77B411', Trace.Fill.Color);

  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.TickFormat := '$#,##0';
end;

procedure DrawStackedAreaPercent(Chart: TChart; Data: TChartData);
begin
  { the whole is a hundred in every year: how the shares have moved }
  Chart.Figure.AddAreaStackedPercent(Data.Numbers('years'), Data.Grid('amounts'), Data.Texts('kinds'));

  Chart.Figure.Layout.XAxis.SetRange(1990, 2025);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
end;

procedure DrawStackedArea(Chart: TChart; Data: TChartData);
begin
  var Kinds := Data.Texts('kinds');
  var Amounts := Data.Grid('amounts');

  { each area stands on the total of those before it }
  var Below: TNumbers;
  SetLength(Below, Length(Amounts[0]));
  for var I := 0 to High(Kinds) do
  begin
    var Above := Copy(Below);
    for var J := 0 to High(Above) do
      Above[J] := Above[J] + Amounts[I][J];

    var Trace := Chart.Figure.AddArea(Data.Numbers('years'), Above, Kinds[I]);
    Trace.Base := Below;
    Paint(Trace, I);
    Below := Above;
  end;

  Chart.Figure.Layout.XAxis.SetRange(1990, 2025);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.Title := 'TWh';
end;

procedure DrawAreaH(Chart: TChart; Data: TChartData);
begin
  var Ages := Data.Texts('ages');
  Chart.Figure.AddAreaH(Positions(Length(Ages)), Data.Numbers('female'), '여성');

  var Axis := Chart.Figure.Layout.YAxis;
  Axis.AxisType := cpatCategory;
  Axis.Categories := Ages;
  Chart.Figure.Layout.XAxis.SetRange(0, 240);
  Chart.Figure.Layout.XAxis.LabelFormat := '{value}만 명';
end;

procedure DrawAreaRange(Chart: TChart; Data: TChartData);
begin
  var Dates := Data.Dates('dates');
  var Band := Chart.Figure.AddAreaRange(Dates, Data.Numbers('low'), Data.Numbers('high'), '최저~최고');
  Band.Fill.Color := ParseColor('#FF7F0E66', Band.Fill.Color);
  Band.Line.Color := Band.Fill.Color;
  Paint(Chart.Figure.AddScatter(Dates, Data.Numbers('mean'), '평균'), 3);

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}°C';
end;

procedure DrawBandedArea(Chart: TChart; Data: TChartData);
const
  STARTS: array[0..3] of Integer = (1960, 1980, 1997, 2008);
  COLORS: array[0..3] of string = ('#9ECAE1', '#6BAED6', '#FD8D3C', '#3182BD');
begin
  var Trace := Chart.Figure.AddArea(Data.Numbers('years'), Data.Numbers('gdpPerCapita'), '1인당 GDP');

  { a colour for each stretch of years }
  var Bands: TArray<TChartXBand>;
  SetLength(Bands, Length(STARTS));
  for var I := 0 to High(STARTS) do
  begin
    Bands[I].XMin := STARTS[I];
    Bands[I].XMax := if I < High(STARTS) then STARTS[I + 1] else 2024;
    Bands[I].Color := ParseColor(COLORS[I], Trace.Fill.Color);
  end;
  Trace.XBands := Bands;

  Chart.Figure.Layout.XAxis.SetRange(1960, 2024);
  Chart.Figure.Layout.XAxis.TickFormat := '0';
  Chart.Figure.Layout.YAxis.TickFormat := '$#,##0';
end;

procedure DrawThemeRiver(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddThemeRiver(Data.Numbers('years'), Data.Grid('amounts'), Data.Texts('kinds'));
end;

procedure RegisterCharts;
begin
  var List := Category('선과 영역', 'SOURCE_LINES');
  List.Add('선: 한국인의 기대수명', 'DrawLine', 'korea-history', DrawLine);
  List.Add('선과 표식: 발전원별 발전량', 'DrawLinesMarkers', 'electricity-korea', DrawLinesMarkers);
  List.Add('부드러운 선: 서울의 월평균 기온', 'DrawSmoothLine', 'seoul-climate', DrawSmoothLine);
  List.Add('계단 선: 2024년 1월 원/달러 환율', 'DrawStepLine', 'usd-krw', DrawStepLine);
  List.Add('실선·파선·점선: 재생에너지 발전량', 'DrawDashedLines', 'electricity-korea', DrawDashedLines);
  List.Add('그라디언트 선: 서울의 일평균 기온', 'DrawGradientLine', 'seoul-daily', DrawGradientLine);
  List.Add('값에 따라 색이 바뀌는 선: 일최고 기온', 'DrawColoredLine', 'seoul-daily', DrawColoredLine);
  List.Add('선 끝 이름표: 발전원별 발전량', 'DrawEndLabels', 'electricity-korea', DrawEndLabels);
  List.Add('빠른 선: 8,760시간의 기온', 'DrawFastLine', 'seoul-hourly', DrawFastLine);
  List.Add('선 다발: 365일의 하루 기온', 'DrawLinesGL', 'seoul-hourly', DrawLinesGL);
  List.Add('순위 변화: 세계 GDP 순위', 'DrawBump', 'gdp-ranking', DrawBump);
  List.Add('영역: 한국의 1인당 GDP', 'DrawArea', 'korea-history', DrawArea);
  List.Add('누적 영역: 한국의 발전 구성', 'DrawStackedArea', 'electricity-korea', DrawStackedArea);
  List.Add('100% 누적 영역: 한국의 발전 비중', 'DrawStackedAreaPercent', 'electricity-korea', DrawStackedAreaPercent);
  List.Add('가로 영역: 나이별 여성 인구', 'DrawAreaH', 'korea-population', DrawAreaH);
  List.Add('범위 영역: 하루 최저와 최고 기온', 'DrawAreaRange', 'seoul-daily', DrawAreaRange);
  List.Add('구간별 색 영역: 1인당 GDP', 'DrawBandedArea', 'korea-history', DrawBandedArea);
  List.Add('흐름 그래프: 한국의 발전 구성', 'DrawThemeRiver', 'electricity-korea', DrawThemeRiver);
end;

initialization
  RegisterCharts;

end.
