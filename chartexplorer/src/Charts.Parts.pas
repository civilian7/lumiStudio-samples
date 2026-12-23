unit Charts.Parts;

{ Parts of a whole, hierarchies and links. }

interface

implementation

{$REGION 'uses'}
uses
  Vcl.Chart,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Color,
  Vcl.Chart.Core.Trace,
  ChartData,
  ChartCatalog;
{$ENDREGION}

{ one country's column of a [kind][country] table }
function CountryAmounts(Data: TChartData; ACountry: Integer): TNumbers;
begin
  var Amounts := Data.Grid('amounts');
  SetLength(Result, Length(Amounts));
  for var I := 0 to High(Amounts) do
    Result[I] := Amounts[I][ACountry];
end;

procedure DrawPie(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddPie(CountryAmounts(Data, 0), Data.Texts('kinds'));
end;

procedure DrawDonut(Chart: TChart; Data: TChartData);
begin
  var Trace := Chart.Figure.AddPie(CountryAmounts(Data, 3), Data.Texts('kinds'));
  Trace.Pie.RadiusInner := 0.45;
  Trace.Pie.PadAngleDeg := 2;
  Trace.Pie.BorderRadius := 6;
end;

procedure DrawHalfDonut(Chart: TChart; Data: TChartData);
begin
  { half a turn, from nine o'clock }
  var Trace := Chart.Figure.AddPie(CountryAmounts(Data, 4), Data.Texts('kinds'));
  Trace.Pie.RadiusInner := 0.5;
  Trace.Pie.RadiusOuter := 0.9;
  Trace.Pie.StartAngleDeg := 180;
  Trace.Pie.SweepDeg := 180;
  Trace.Pie.CenterY01 := 0.7;
end;

procedure DrawRoseRadius(Chart: TChart; Data: TChartData);
begin
  { equal angles; the radius is the value }
  var Trace := Chart.Figure.AddPie(CountryAmounts(Data, 2), Data.Texts('kinds'));
  Trace.Pie.RoseType := crtRadius;
  Trace.Pie.RadiusInner := 0.1;
end;

procedure DrawRoseArea(Chart: TChart; Data: TChartData);
begin
  { equal angles; the area is the value }
  var Trace := Chart.Figure.AddPie(CountryAmounts(Data, 2), Data.Texts('kinds'));
  Trace.Pie.RoseType := crtArea;
  Trace.Pie.RadiusInner := 0.1;
end;

procedure DrawFunnel(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddFunnel(Data.Numbers('teams')).Headers := Data.Texts('stages');
end;

procedure DrawFunnelAscending(Chart: TChart; Data: TChartData);
begin
  { the narrow end up, against the left side }
  var Trace := Chart.Figure.AddFunnel(Data.Numbers('teams'));
  Trace.Headers := Data.Texts('stages');
  Trace.Funnel.Sort := cpfsAscending;
  Trace.Funnel.Align := cpfaLeft;
end;

procedure DrawTreemap(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddTreemap(Data.Numbers('total')).Headers := Data.Texts('countries');
end;

procedure DrawTreemapTree(Chart: TChart; Data: TChartData);
begin
  { a country's parent is its region's position in the list, -1 at the top }
  Chart.Figure.AddTreemapTree(Data.Numbers('parents'), Data.Numbers('values'), Data.Texts('labels'));
end;

procedure DrawSunburst(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddSunburst(Data.Numbers('total')).Headers := Data.Texts('countries');
end;

procedure DrawSunburstTree(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddSunburstTree(Data.Numbers('parents'), Data.Numbers('values'), Data.Texts('labels'));
end;

procedure DrawIcicle(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddIcicle(Data.Numbers('total')).Headers := Data.Texts('countries');
end;

procedure DrawTree(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddTree(Data.Numbers('parents'), Data.Texts('labels'));
end;

procedure DrawTreeDown(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddTree(Data.Numbers('parents'), Data.Texts('labels')).TreeLayout := 'TB';
end;

procedure DrawTreeRadial(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddTree(Data.Numbers('parents'), Data.Texts('labels')).TreeLayout := 'radial';
end;

procedure DrawSankey(Chart: TChart; Data: TChartData);
begin
  { kinds of power on the left, countries on the right, a link for every amount; oil, the smallest, is left out }
  var Kinds := Data.Texts('kinds');
  var Countries := Data.Texts('countries');
  var Amounts := Data.Grid('amounts');
  Delete(Kinds, 2, 1);
  Delete(Amounts, 2, 1);

  var Sources: TNumbers := [];
  var Targets: TNumbers := [];
  var Flows: TNumbers := [];
  for var I := 0 to High(Kinds) do
    for var J := 0 to High(Countries) do
      if Amounts[I][J] > 0 then
      begin
        Sources := Sources + [I];
        Targets := Targets + [Length(Kinds) + J];
        Flows := Flows + [Amounts[I][J]];
      end;

  Chart.Figure.AddSankey(Sources, Targets, Flows, Kinds + Countries);
end;

procedure DrawGraph(Chart: TChart; Data: TChartData);
begin
  { sources and targets are positions in the names }
  Chart.Figure.AddGraph(Data.Numbers('sources'), Data.Numbers('targets'), Data.Texts('names'));
end;

procedure DrawWordcloud(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddWordcloud(Data.Texts('words'), Data.Numbers('counts'));
end;

procedure RegisterCharts;
begin
  var List := Category('비율과 관계', 'SOURCE_PARTS');
  List.Add('파이: 한국의 발전 구성', 'DrawPie', 'electricity-nations', DrawPie);
  List.Add('도넛: 프랑스의 발전 구성', 'DrawDonut', 'electricity-nations', DrawDonut);
  List.Add('반 도넛: 영국의 발전 구성', 'DrawHalfDonut', 'electricity-nations', DrawHalfDonut);
  List.Add('장미(반지름): 독일의 발전 구성', 'DrawRoseRadius', 'electricity-nations', DrawRoseRadius);
  List.Add('장미(면적): 독일의 발전 구성', 'DrawRoseArea', 'electricity-nations', DrawRoseArea);
  List.Add('깔때기: 2026 월드컵', 'DrawFunnel', 'world-cup-2026', DrawFunnel);
  List.Add('뒤집은 깔때기: 2026 월드컵', 'DrawFunnelAscending', 'world-cup-2026', DrawFunnelAscending);
  List.Add('트리맵: CO₂ 배출량', 'DrawTreemap', 'co2', DrawTreemap);
  List.Add('계층 트리맵: 세계 인구', 'DrawTreemapTree', 'world-population', DrawTreemapTree);
  List.Add('선버스트: CO₂ 배출량', 'DrawSunburst', 'co2', DrawSunburst);
  List.Add('계층 선버스트: 세계 인구', 'DrawSunburstTree', 'world-population', DrawSunburstTree);
  List.Add('고드름: CO₂ 배출량', 'DrawIcicle', 'co2', DrawIcicle);
  List.Add('트리(가로): 식육목의 분류', 'DrawTree', 'carnivora', DrawTree);
  List.Add('트리(세로): 식육목의 분류', 'DrawTreeDown', 'carnivora-small', DrawTreeDown);
  List.Add('트리(방사형): 식육목의 분류', 'DrawTreeRadial', 'carnivora', DrawTreeRadial);
  List.Add('산키: 발전원과 나라', 'DrawSankey', 'electricity-nations', DrawSankey);
  List.Add('네트워크: 레 미제라블의 인물', 'DrawGraph', 'miserables', DrawGraph);
  List.Add('낱말 구름: 대한민국헌법', 'DrawWordcloud', 'constitution', DrawWordcloud);
end;

initialization
  RegisterCharts;

end.
