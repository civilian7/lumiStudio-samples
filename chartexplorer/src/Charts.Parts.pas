unit Charts.Parts;

{ Parts of a whole, hierarchies and links. }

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

procedure RegisterCharts;
begin
  var List := Category('비율과 관계', 'SOURCE_PARTS');
  List.Add('파이: 한국의 발전 구성', 'DrawPie', 'electricity-nations', DrawPie);
  List.Add('도넛: 프랑스의 발전 구성', 'DrawDonut', 'electricity-nations', DrawDonut);
  List.Add('반 도넛: 영국의 발전 구성', 'DrawHalfDonut', 'electricity-nations', DrawHalfDonut);
  List.Add('장미(반지름): 독일의 발전 구성', 'DrawRoseRadius', 'electricity-nations', DrawRoseRadius);
  List.Add('장미(면적): 독일의 발전 구성', 'DrawRoseArea', 'electricity-nations', DrawRoseArea);
end;

initialization
  RegisterCharts;

end.
