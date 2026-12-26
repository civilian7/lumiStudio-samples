unit Charts.Finance;

{ Price charts. }

interface

implementation

{$REGION 'uses'}
uses
  System.Types,
  Vcl.Chart,
  Charting.Types,
  Charting.Figure,
  ChartData,
  ChartCatalog;
{$ENDREGION}
procedure DrawCandlestick(Chart: TChart; Data: TChartData);
begin
  { the last ninety days }
  var First := Length(Data.Dates('dates')) - 90;
  Chart.Figure.AddCandlestick(Copy(Data.Dates('dates'), First), Copy(Data.Numbers('open'), First),
    Copy(Data.Numbers('high'), First), Copy(Data.Numbers('low'), First), Copy(Data.Numbers('close'), First), 'BTC/USDT');

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawOHLC(Chart: TChart; Data: TChartData);
begin
  var First := Length(Data.Dates('dates')) - 90;
  Chart.Figure.AddOHLC(Copy(Data.Dates('dates'), First), Copy(Data.Numbers('open'), First),
    Copy(Data.Numbers('high'), First), Copy(Data.Numbers('low'), First), Copy(Data.Numbers('close'), First), 'BTC/USDT');

  Chart.Figure.Layout.XAxis.AxisType := cpatDate;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawPriceAndVolume(Chart: TChart; Data: TChartData);
begin
  { two plots in one chart, each a figure of its own }
  var Dates := Data.Dates('dates');

  var Prices := TChartFigure.Create;
  Prices.PanelRect01 := TRectF.Create(0, 0, 1, 0.7);
  Prices.AddCandlestick(Dates, Data.Numbers('open'), Data.Numbers('high'), Data.Numbers('low'), Data.Numbers('close'), '가격');
  Prices.Layout.PlotColor := Chart.Figure.Layout.PlotColor;
  Prices.Layout.XAxis.AxisType := cpatDate;
  Prices.Layout.YAxis.TickFormat := '#,##0';
  Chart.Figure.SubPlots.Add(Prices);

  var Volumes := TChartFigure.Create;
  Volumes.PanelRect01 := TRectF.Create(0, 0.7, 1, 1);
  Paint(Volumes.AddBar(Dates, Data.Numbers('volume'), '거래량(BTC)'), 7);
  Volumes.Layout.PlotColor := Chart.Figure.Layout.PlotColor;
  Volumes.Layout.XAxis.AxisType := cpatDate;
  Volumes.Layout.YAxis.TickUnit := cptuThousand;
  Chart.Figure.SubPlots.Add(Volumes);
end;

procedure RegisterCharts;
begin
  var List := Category('시세', 'SOURCE_FINANCE');
  List.Add('캔들: 비트코인 일봉', 'DrawCandlestick', 'bitcoin', DrawCandlestick);
  List.Add('OHLC: 비트코인 일봉', 'DrawOHLC', 'bitcoin', DrawOHLC);
  List.Add('가격과 거래량: 비트코인', 'DrawPriceAndVolume', 'bitcoin', DrawPriceAndVolume);
end;

initialization
  RegisterCharts;

end.
