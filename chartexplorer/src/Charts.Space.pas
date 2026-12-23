unit Charts.Space;

{ Charts in three dimensions: drag to turn them, the wheel to come nearer. }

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

{ where the camera stands (degrees around, degrees above, how far), and how high the box is against its floor }
procedure LookFrom(Chart: TChart; AAround, AAbove, AFar: Double; AHeight: Double = 1);
begin
  var Scene := Chart.Figure.Layout.Scene3D;
  Scene.Camera.Azimuth := DegToRad(AAround);
  Scene.Camera.Elevation := DegToRad(AAbove);
  Scene.Camera.Distance := AFar;
  Scene.AspectZ := AHeight;
  Chart.Figure.Layout.Scene3D := Scene;
end;

procedure DrawSurface(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddSurface3D(Data.Grid('elevation'), Data.Numbers('longitude'), Data.Numbers('latitude'), 'Viridis');

  { the mountain is far wider than it is high }
  LookFrom(Chart, 45, 28, 4, 0.7);
end;

procedure DrawSurfaceOrthographic(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddSurface3D(Data.Grid('temperature'), nil, nil, 'Jet');

  { no perspective, from the other side }
  var Scene := Chart.Figure.Layout.Scene3D;
  Scene.Camera.Orthographic := True;
  Scene.Camera.Azimuth := DegToRad(-50);
  Chart.Figure.Layout.Scene3D := Scene;
end;

procedure DrawScatter3D(Chart: TChart; Data: TChartData);
begin
  { depth goes down; the colour is the depth again, and the sinking plate shows as a sheet }
  var Depths := Data.Numbers('depth');
  var Heights := Copy(Depths);
  var Colors: TArray<TChartColor>;
  SetLength(Colors, Length(Depths));
  for var I := 0 to High(Depths) do
  begin
    Heights[I] := -Depths[I];
    Colors[I] := CPColorscale('Jet', EnsureRange(Depths[I] / 600, 0, 1));
  end;

  var Trace := Chart.Figure.AddScatter3D(Data.Numbers('longitude'), Data.Numbers('latitude'), Heights, '진원');
  Trace.Marker.Size := 4;
  Trace.Marker.ColorArray := Colors;

  { seen from the south, a little above }
  LookFrom(Chart, -80, 14, 4);
end;

procedure DrawLine3D(Chart: TChart; Data: TChartData);
begin
  { the track on the floor, the wind as the height }
  var Trace := Chart.Figure.AddLine3D(Data.Numbers('longitude'), Data.Numbers('latitude'), Data.Numbers('wind'), '최대 풍속');
  Trace.Line.Width := 3;
  Trace.Line.Color := CPColorwayAt(3);

  LookFrom(Chart, 45, 28, 4);
end;

procedure DrawBubble3D(Chart: TChart; Data: TChartData);
begin
  { income as its logarithm, life, births, and the people as the size }
  var Income := Data.Numbers('gdpPerCapita');
  var Sizes := Data.Numbers('population');
  for var I := 0 to High(Income) do
  begin
    Income[I] := Log10(Income[I]);
    Sizes[I] := 4 + Sqrt(Sizes[I]) * 1.2;
  end;

  var Trace := Chart.Figure.AddBubble3D(Income, Data.Numbers('lifeExpectancy'), Data.Numbers('fertility'), Sizes, '나라');
  Trace.Marker.Color := CPDimAlpha(CPColorwayAt(0), 0.75);

  LookFrom(Chart, 110, 18, 4);
end;

procedure DrawMesh3D(Chart: TChart; Data: TChartData);
begin
  { corners, and the triangles that join them by number }
  var Trace := Chart.Figure.AddMesh3D(Data.Numbers('longitude'), Data.Numbers('latitude'), Data.Numbers('elevation'),
    Data.Numbers('faceI'), Data.Numbers('faceJ'), Data.Numbers('faceK'), '울릉도');
  Trace.Colorscale := 'Viridis';
  LookFrom(Chart, 45, 28, 4, 0.6);
end;

procedure DrawCone3D(Chart: TChart; Data: TChartData);
begin
  { metres a second shortened to degrees; the wind here has no upward part }
  var East := Data.Numbers('u');
  var North := Data.Numbers('v');
  var Upward := Positions(Length(East));
  for var I := 0 to High(East) do
  begin
    East[I] := East[I] * 0.05;
    North[I] := North[I] * 0.05;
    Upward[I] := 0;
  end;

  Chart.Figure.AddCone3D(Data.Numbers('longitude'), Data.Numbers('latitude'), Data.Numbers('height'), East, North, Upward, 'Jet', '바람');

  LookFrom(Chart, 45, 28, 4);
end;

procedure DrawBar3D(Chart: TChart; Data: TChartData);
begin
  { a row for each year, a column for each month: ten years of rain }
  var Rain := Data.Grid('monthlyRain');
  Chart.Figure.AddBar3D(Copy(Rain, Length(Rain) - 10), '월 강수량(mm)').Colorscale := 'Viridis';

  LookFrom(Chart, 45, 28, 4);
end;

procedure DrawStackedBar3D(Chart: TChart; Data: TChartData);
begin
  { for each country, fossil at the bottom, then nuclear, then the renewables }
  var Amounts := Data.Grid('amounts');
  var Below: TNumberGrid := [Positions(Length(Amounts[0]))];
  for var I := 0 to High(Below[0]) do
    Below[0][I] := 0;

  for var I := 0 to 4 do
  begin
    Chart.Figure.AddBar3D([Amounts[I]], Below, Data.Texts('kinds')[I]).Fill.Color := CPColorwayAt(I);

    var Above := Copy(Below[0]);
    for var J := 0 to High(Above) do
      Above[J] := Above[J] + Amounts[I][J];
    Below := [Above];
  end;

  { one row of countries: a narrow floor }
  LookFrom(Chart, 60, 20, 3.4);
  var Scene := Chart.Figure.Layout.Scene3D;
  Scene.AspectY := 0.3;
  Chart.Figure.Layout.Scene3D := Scene;
end;

procedure DrawColoredBar3D(Chart: TChart; Data: TChartData);
begin
  { the picture as columns: each as high as its pixel is bright, in the pixel's own colour }
  const Step = 5;
  var Rows := Data.Texts('rows');
  var Heights: TNumberGrid := [];
  var Colors: TArray<TArray<TChartColor>> := [];
  for var I := 0 to (Length(Rows) div Step) - 1 do
  begin
    var Line := Rows[Length(Rows) - 1 - I * Step];
    var RowHeights: TNumbers := [];
    var RowColors: TArray<TChartColor> := [];
    for var J := 0 to (Length(Line) div 6 div Step) - 1 do
    begin
      var Pixel := CPParseColor('#' + Copy(Line, J * Step * 6 + 1, 6), Default(TChartColor));
      var Red := (Pixel.Value shr 16) and 255;
      var Green := (Pixel.Value shr 8) and 255;
      var Blue := Pixel.Value and 255;
      RowHeights := RowHeights + [(Red + Green + Blue) / 3];
      RowColors := RowColors + [Pixel];
    end;
    Heights := Heights + [RowHeights];
    Colors := Colors + [RowColors];
  end;
  Chart.Figure.AddBar3D(Heights, Colors, '밝기');
  LookFrom(Chart, -90, 55, 3.6, 0.4);
end;

procedure RegisterCharts;
begin
  var List := Category('3차원', 'SOURCE_SPACE');
  List.Add('곡면: 한라산', 'DrawSurface', 'hallasan', DrawSurface);
  List.Add('정사영 곡면: 월·시각별 기온', 'DrawSurfaceOrthographic', 'seoul-hourly', DrawSurfaceOrthographic);
  List.Add('3차원 점: 일본 부근의 진원', 'DrawScatter3D', 'earthquakes-japan', DrawScatter3D);
  List.Add('3차원 선: 태풍 카눈의 경로와 풍속', 'DrawLine3D', 'typhoon-track', DrawLine3D);
  List.Add('3차원 거품: 소득·수명·출산율', 'DrawBubble3D', 'world-2023', DrawBubble3D);
  List.Add('그물: 울릉도', 'DrawMesh3D', 'ulleungdo', DrawMesh3D);
  List.Add('원뿔: 태풍 카눈의 높이별 바람', 'DrawCone3D', 'typhoon-levels', DrawCone3D);
  List.Add('3차원 막대: 서울의 월 강수량', 'DrawBar3D', 'seoul-climate', DrawBar3D);
  List.Add('3차원 누적 막대: 나라별 발전 구성', 'DrawStackedBar3D', 'electricity-nations', DrawStackedBar3D);
  List.Add('색을 준 3차원 막대: 지구 사진', 'DrawColoredBar3D', 'blue-marble', DrawColoredBar3D);
end;

initialization
  RegisterCharts;

end.
