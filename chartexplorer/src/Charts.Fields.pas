unit Charts.Fields;

{ Grids, fields, maps and the plots with axes of their own. }

interface

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.Chart,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Color,
  Vcl.Chart.Core.Figure,
  Vcl.Chart.Core.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}

procedure DrawHeatmap(Chart: TChart; Data: TChartData);
begin
  { a row for each month, a column for each hour }
  Chart.Figure.AddHeatmap(Data.Grid('temperature'), 'Jet');

  var Months: TArray<string> := ['1월', '2월', '3월', '4월', '5월', '6월', '7월', '8월', '9월', '10월', '11월', '12월'];
  Chart.Figure.Layout.YAxis.AxisType := cpatCategory;
  Chart.Figure.Layout.YAxis.Categories := Months;
  Chart.Figure.Layout.YAxis.Inverse := True;
  Chart.Figure.Layout.XAxis.SetRange(-0.5, 23.5);
  Chart.Figure.Layout.XAxis.LabelFormat := '{value}시';
end;

procedure DrawContour(Chart: TChart; Data: TChartData);
begin
  { the first row is the southernmost, at the foot of the axis }
  var Trace := Chart.Figure.AddContour(Data.Grid('elevation'), 'Viridis');
  Trace.X := Data.Numbers('longitude');
  Trace.Y := Data.Numbers('latitude');

  Chart.Figure.Layout.XAxis.SetRange(126.44, 126.62);
  Chart.Figure.Layout.YAxis.SetRange(33.29, 33.434);
  Chart.Figure.Layout.XAxis.Title := '경도';
  Chart.Figure.Layout.YAxis.Title := '위도';
end;

procedure DrawCalendar(Chart: TChart; Data: TChartData);
begin
  { seven days to a column, from January 1st }
  Chart.Figure.AddCalendar(Data.Numbers('mean'), 'Jet');
end;

procedure DrawArrows(Chart: TChart; Data: TChartData);
begin
  { metres a second shortened to degrees, so that the arrows stay in their cells }
  var East := Data.Numbers('u');
  var North := Data.Numbers('v');
  for var I := 0 to High(East) do
  begin
    East[I] := East[I] * 0.045;
    North[I] := North[I] * 0.045;
  end;
  Chart.Figure.AddArrows(Data.Numbers('longitude'), Data.Numbers('latitude'), East, North, '바람');

  Chart.Figure.Layout.XAxis.SetRange(120, 135);
  Chart.Figure.Layout.YAxis.SetRange(29, 41);
  Chart.Figure.Layout.XAxis.Title := '경도';
  Chart.Figure.Layout.YAxis.Title := '위도';
end;

procedure DrawCarpet(Chart: TChart; Data: TChartData);
begin
  { March to July by 6 to 14 o'clock: where each pair stands in temperature and humidity }
  var X: TNumberGrid := [];
  var Y: TNumberGrid := [];
  for var I := 2 to 6 do
  begin
    X := X + [Copy(Data.Grid('temperature')[I], 6, 9)];
    Y := Y + [Copy(Data.Grid('humidity')[I], 6, 9)];
  end;
  Chart.Figure.AddCarpet(X, Y);

  Chart.Figure.Layout.XAxis.LabelFormat := '{value}°C';
  Chart.Figure.Layout.YAxis.LabelFormat := '{value}%';
  Chart.Figure.Layout.XAxis.Title := '기온';
  Chart.Figure.Layout.YAxis.Title := '습도';
end;

procedure DrawImage(Chart: TChart; Data: TChartData);
begin
  { six hexadecimal digits a pixel }
  var Rows := Data.Texts('rows');
  var Pixels: TArray<TArray<TChartColor>>;
  SetLength(Pixels, Length(Rows));
  for var I := 0 to High(Rows) do
  begin
    SetLength(Pixels[I], Length(Rows[I]) div 6);
    for var J := 0 to High(Pixels[I]) do
      Pixels[I][J] := CPParseColor('#' + Copy(Rows[I], J * 6 + 1, 6), Default(TChartColor));
  end;
  Chart.Figure.AddImage(Pixels);
end;

procedure DrawTable(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddTable(Data.Texts('headers'), Data.TextGrid('cells'));
end;

procedure DrawRadar(Chart: TChart; Data: TChartData);
begin
  var Axes := Data.Texts('axes');
  var Countries := Data.Texts('countries');
  var Scores := Data.Grid('scores');

  { every axis runs from 40 to 100 points }
  var Tops := Positions(Length(Axes));
  var Bottoms := Positions(Length(Axes));
  for var I := 0 to High(Axes) do
  begin
    Tops[I] := 100;
    Bottoms[I] := 40;
  end;

  for var I := 0 to High(Countries) do
  begin
    var Trace := Chart.Figure.AddRadar(Scores[I], Axes, Tops, Bottoms);
    Trace.Name := Countries[I];
    Paint(Trace, I);
    Trace.Fill.Color := CPDimAlpha(CPColorwayAt(I), 0.15);
  end;
end;

procedure DrawPolar(Chart: TChart; Data: TChartData);
begin
  { a day as a turn: midnight at 0 degrees, 15 degrees an hour, and back to the start }
  var Hours := Positions(25);
  for var I := 0 to High(Hours) do
    Hours[I] := I * 15;

  var Humidity := Data.Grid('humidity');
  Paint(Chart.Figure.AddPolar(Hours, Humidity[7] + [Humidity[7][0]], '8월'), 0);
  Paint(Chart.Figure.AddPolar(Hours, Humidity[0] + [Humidity[0][0]], '1월'), 1);
end;

procedure DrawPolarBar(Chart: TChart; Data: TChartData);
begin
  { a wind rose: each speed stands on the slower ones }
  var Speeds := Data.Texts('speeds');
  var Hours := Data.Grid('hours');
  var Bottoms := Positions(16);
  for var I := 0 to 15 do
    Bottoms[I] := 0;

  var Longest: Double := 0;
  for var I := 0 to 15 do
  begin
    var Total := Hours[0][I] + Hours[1][I] + Hours[2][I];
    if Total > Longest then
      Longest := Total;
  end;

  for var I := 0 to High(Speeds) do
  begin
    var Tops := Copy(Bottoms);
    for var J := 0 to 15 do
      Tops[J] := Tops[J] + Hours[I][J];

    var Trace := Chart.Figure.AddPolarBar(Positions(16), Tops, Bottoms, CPColorwayAt(I), Speeds[I]);
    Paint(Trace, I);
    Trace.Polar.RMax := Longest;
    Trace.Polar.Primary := I = 0;
    Trace.Headers := Data.Texts('directions');
    Bottoms := Tops;
  end;
end;

procedure DrawTernary(Chart: TChart; Data: TChartData);
begin
  { the nearer a corner, the larger that share: farming at the top, industry on the left, services on the right }
  var Trace := Chart.Figure.AddTernary(Data.Numbers('agriculture'), Data.Numbers('industry'), Data.Numbers('services'),
    '위 농업 · 왼쪽 산업 · 오른쪽 서비스업');
  Trace.Marker.Size := 7;
end;

procedure DrawSmith(Chart: TChart; Data: TChartData);
begin
  Paint(Chart.Figure.AddSmith(Data.Numbers('resistance'), Data.Numbers('reactance'), '링 슬롯'), 3);
end;

procedure DrawPolygon(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddPolygon(Data.Numbers('longitude'), Data.Numbers('latitude'), '제주도');
  Trace.Fill.Color := CPParseColor('#54A24B99', Trace.Fill.Color);
  Trace.Line.Color := CPParseColor('#2F6B2A', Trace.Line.Color);

  Chart.Figure.Layout.XAxis.Title := '경도';
  Chart.Figure.Layout.YAxis.Title := '위도';
end;

procedure DrawMap(Chart: TChart; Data: TChartData);
begin
  { the values find their shapes by name }
  Chart.Figure.AddMap(Data.Json('map'), Data.Texts('names'), Data.Numbers('lifeExpectancy'), 'Viridis');
end;

procedure DrawKoreaMap(Chart: TChart; Data: TChartData);
begin
  { few enough shapes to carry their names }
  Chart.Figure.AddMap(Data.Json('map'), Data.Texts('names'), Data.Numbers('temperature'), 'Jet');
end;

procedure DrawMapOverlay(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddMap(Data.Json('map'));

  { the typhoon's track over the map: a dot every six hours, joined by lines (from lon, lat, to lon, lat) }
  var Longitudes := Data.Numbers('longitude');
  var Latitudes := Data.Numbers('latitude');
  Trace.Geo.PtLon := Longitudes;
  Trace.Geo.PtLat := Latitudes;
  Trace.Geo.PtVal := Data.Numbers('wind');

  var Lines: TNumbers := [];
  for var I := 1 to High(Longitudes) do
    Lines := Lines + [Longitudes[I - 1], Latitudes[I - 1], Longitudes[I], Latitudes[I]];
  Trace.Geo.Lines := Lines;
end;

procedure DrawGeoSvg(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddGeoSvg(Data.Caption('svg'));
end;

procedure RegisterCharts;
begin
  var List := Category('격자와 특수 좌표', 'SOURCE_FIELDS');
  List.Add('히트맵: 서울의 월·시각별 기온', 'DrawHeatmap', 'seoul-hourly', DrawHeatmap);
  List.Add('등고선: 한라산', 'DrawContour', 'hallasan', DrawContour);
  List.Add('달력: 2025년 서울의 일평균 기온', 'DrawCalendar', 'seoul-daily', DrawCalendar);
  List.Add('화살표: 태풍 힌남노의 바람', 'DrawArrows', 'typhoon-wind', DrawArrows);
  List.Add('카펫: 월과 시각의 기온·습도', 'DrawCarpet', 'seoul-hourly', DrawCarpet);
  List.Add('이미지: 아폴로 17호가 찍은 지구', 'DrawImage', 'blue-marble', DrawImage);
  List.Add('표: 나라 비교', 'DrawTable', 'country-table', DrawTable);
  List.Add('레이더: 거버넌스 점수', 'DrawRadar', 'governance', DrawRadar);
  List.Add('극좌표: 시각별 습도', 'DrawPolar', 'seoul-hourly', DrawPolar);
  List.Add('극좌표 막대: 서울의 바람 장미', 'DrawPolarBar', 'seoul-wind', DrawPolarBar);
  List.Add('삼각 좌표: 나라별 산업 구조', 'DrawTernary', 'economy-structure', DrawTernary);
  List.Add('스미스: 링 슬롯의 임피던스', 'DrawSmith', 'ring-slot', DrawSmith);

  var Maps := Category('지도', 'SOURCE_FIELDS');
  Maps.Add('단계 구분도: 세계의 기대수명', 'DrawMap', 'world-map', DrawMap);
  Maps.Add('이름표가 있는 지도: 시도별 연평균 기온', 'DrawKoreaMap', 'korea-map', DrawKoreaMap);
  Maps.Add('지도 위의 점과 선: 태풍 카눈의 경로', 'DrawMapOverlay', 'typhoon-map', DrawMapOverlay);
  Maps.Add('SVG 지도: 대한민국 시도', 'DrawGeoSvg', 'korea-svg', DrawGeoSvg);
  Maps.Add('다각형: 제주도 해안선', 'DrawPolygon', 'jeju-outline', DrawPolygon);
end;

initialization
  RegisterCharts;

end.
