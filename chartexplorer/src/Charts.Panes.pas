unit Charts.Panes;

{ Plots under one another that share the axis across: each has a value axis of its own and a share of the height.
  The border between two plots is dragged with the mouse (PanesView). }

interface

implementation

{$REGION 'uses'}
uses
  Charting.Types,
  Charting.Figure,
  Charting.Trace,
  ChartData,
  ChartCatalog,
  PanesView;
{$ENDREGION}

procedure DrawPricePanes(View: TPanesView; Data: TChartData);
begin
  { the prices have three parts of the height, the volume one }
  var Dates := Data.Dates('dates');
  var Prices := View.AddPane(3);
  Prices.AddCandlestick(Dates, Data.Numbers('open'), Data.Numbers('high'), Data.Numbers('low'), Data.Numbers('close'), 'BTC/USDT');
  Prices.Layout.YAxis.TickFormat := '#,##0';

  var Volumes := View.AddPane(1);
  Paint(Volumes.AddBar(Dates, Data.Numbers('volume'), '거래량(BTC)'), 7);
  Volumes.Layout.YAxis.TickUnit := cptuThousand;

  { the plots stand in one column, so they are given the same range across; its labels are written once, at the bottom }
  for var Pane in View.Figures do
  begin
    Pane.Layout.XAxis.AxisType := cpatDate;
    Pane.Layout.XAxis.SetRange(Dates[0] - 1, Dates[High(Dates)] + 1);
  end;
end;

procedure DrawThreePanes(View: TPanesView; Data: TChartData);
const
  NAMES: array[0..2] of string = ('기대수명(세)', '합계출산율(명)', '인터넷 이용률(%)');
  FIELDS: array[0..2] of string = ('lifeExpectancy', 'fertility', 'internet');
  WEIGHTS: array[0..2] of Single = (2, 1, 1);
begin
  for var I := 0 to 2 do
  begin
    var Pane := View.AddPane(WEIGHTS[I]);
    Paint(Pane.AddScatter(Data.Numbers('years'), Data.Numbers(FIELDS[I]), NAMES[I]), I);
    Pane.Layout.XAxis.SetRange(1960, 2024);
    Pane.Layout.XAxis.TickFormat := '0';
    Pane.Layout.YAxis.Title := NAMES[I];
  end;
end;

procedure DrawPanesWithRightAxis(View: TPanesView; Data: TChartData);
begin
  { a plot has its own right axis as well: the day's rain at the left, the year's rain so far at the right }
  var Dates := Data.Dates('dates');
  var Rain := Data.Numbers('rain');
  var SoFar := Copy(Rain);
  for var I := 1 to High(SoFar) do
    SoFar[I] := SoFar[I - 1] + SoFar[I];

  var Warmth := View.AddPane(1);
  Paint(Warmth.AddScatter(Dates, Data.Numbers('high'), '최고 기온'), 3);
  Paint(Warmth.AddScatter(Dates, Data.Numbers('low'), '최저 기온'), 0);
  Warmth.Layout.YAxis.LabelFormat := '{value}°C';

  var Wet := View.AddPane(1);
  Paint(Wet.AddBar(Dates, Rain, '하루 강수량'), 9);
  var Total := Wet.AddScatter(Dates, SoFar, '누적 강수량');
  Total.VAxis := cvaRight;
  Paint(Total, 1);
  Wet.Layout.YAxis.LabelFormat := '{value}mm';
  Wet.Layout.YAxisRight.LabelFormat := '{value}mm';

  for var Pane in View.Figures do
  begin
    Pane.Layout.XAxis.AxisType := cpatDate;
    Pane.Layout.XAxis.SetRange(Dates[0] - 1, Dates[High(Dates)] + 1);
  end;
end;

procedure DrawPanesAxisAbove(View: TPanesView; Data: TChartData);
begin
  { with the axis across at the top, its labels are written above the first plot }
  var Dates := Data.Dates('dates');
  Paint(View.AddPane(2).AddScatter(Dates, Data.Numbers('rates'), '원/달러'), 0);

  { how far each day moved from the day before }
  var Rates := Data.Numbers('rates');
  var Moves := Copy(Rates);
  Moves[0] := 0;
  for var I := 1 to High(Rates) do
    Moves[I] := Rates[I] - Rates[I - 1];
  Paint(View.AddPane(1).AddBar(Dates, Moves, '전날과의 차이'), 7);

  for var Pane in View.Figures do
  begin
    Pane.Layout.XAxis.AxisType := cpatDate;
    Pane.Layout.XAxis.Position := cpapTop;
    Pane.Layout.XAxis.SetRange(Dates[0] - 1, Dates[High(Dates)] + 1);
    Pane.Layout.YAxis.TickFormat := '#,##0';
  end;
end;

procedure RegisterCharts;
begin
  var List := Category('영역 나누기', 'SOURCE_PANES');
  List.Add('가격과 거래량: 비트코인', 'DrawPricePanes', 'bitcoin', DrawPricePanes);
  List.Add('세 영역: 한국의 60년', 'DrawThreePanes', 'korea-history', DrawThreePanes);
  List.Add('영역마다 양쪽 세로축: 서울의 기온과 비', 'DrawPanesWithRightAxis', 'seoul-daily', DrawPanesWithRightAxis);
  List.Add('가로축을 위에: 원/달러 환율', 'DrawPanesAxisAbove', 'usd-krw', DrawPanesAxisAbove);
end;

initialization
  RegisterCharts;

end.
