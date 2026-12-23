unit Charts.Finance;

{ Price charts. }

interface

implementation

{$REGION 'uses'}
uses
  System.Types,
  Vcl.Chart,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Figure,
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

procedure DrawEquiVolume(Chart: TChart; Data: TChartData);
begin
  { the width of a box is the day's volume }
  var First := Length(Data.Dates('dates')) - 60;
  Chart.Figure.AddEquiVolume(Copy(Data.Numbers('open'), First), Copy(Data.Numbers('high'), First),
    Copy(Data.Numbers('low'), First), Copy(Data.Numbers('close'), First), Copy(Data.Numbers('volume'), First), 'BTC/USDT');

  Chart.Figure.Layout.XAxis.ShowLabels := False;
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawRenko(Chart: TChart; Data: TChartData);
begin
  { a brick for every ten won }
  Chart.Figure.AddRenko(Data.Numbers('rates'), 10, '원/달러');
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawKagi(Chart: TChart; Data: TChartData);
begin
  { the line turns after a move of fifteen won the other way }
  Chart.Figure.AddKagi(Data.Numbers('rates'), 15, '원/달러');
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawPointFigure(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddPointFigure(Data.Numbers('rates'), 8, '원/달러');
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure DrawDarvas(Chart: TChart; Data: TChartData);
begin
  Chart.Figure.AddDarvas(Data.Numbers('close'), 'BTC/USDT 종가');
  Chart.Figure.Layout.YAxis.TickFormat := '#,##0';
end;

procedure RegisterCharts;
begin
  var List := Category('시세', 'SOURCE_FINANCE');
  List.Add('캔들: 비트코인 일봉', 'DrawCandlestick', 'bitcoin', DrawCandlestick);
  List.Add('OHLC: 비트코인 일봉', 'DrawOHLC', 'bitcoin', DrawOHLC);
  List.Add('가격과 거래량: 비트코인', 'DrawPriceAndVolume', 'bitcoin', DrawPriceAndVolume);
  List.Add('이퀴볼륨: 비트코인', 'DrawEquiVolume', 'bitcoin', DrawEquiVolume);
  List.Add('렌코: 원/달러 환율', 'DrawRenko', 'usd-krw', DrawRenko);
  List.Add('카기: 원/달러 환율', 'DrawKagi', 'usd-krw', DrawKagi);
  List.Add('포인트 앤 피겨: 원/달러 환율', 'DrawPointFigure', 'usd-krw', DrawPointFigure);
  List.Add('다바스 상자: 비트코인', 'DrawDarvas', 'bitcoin', DrawDarvas);
end;

initialization
  RegisterCharts;

end.
