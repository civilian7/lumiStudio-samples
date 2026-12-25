unit Charts.Stock;

{ The stock chart (TStockChart, package vclstock): bars of prices over their volume, indicators in plots of their own,
  drawing tools. The wheel widens and narrows it, dragging moves it, and the borders between its plots are dragged. }

interface

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.Timers,
  Vcl.StockChart,
  Stock.Types,
  Stock.Map,
  Stock.Alerts,
  Stock.Scene,
  Stock.Drawings,
  ChartData,
  ChartCatalog;
{$ENDREGION}

{ the chart takes its bars as records: a time (yyyymmddhhnnss), four prices and a volume }
function BarsOf(Data: TChartData): TStockBarArray;
begin
  var Dates := Data.Dates('dates');
  var Opens := Data.Numbers('open');
  var Highs := Data.Numbers('high');
  var Lows := Data.Numbers('low');
  var Closes := Data.Numbers('close');
  var Volumes := Data.Numbers('volume');
  SetLength(Result, Length(Dates));
  for var I := 0 to High(Dates) do
    Result[I] := TStockBar.Make(StockTime(Dates[I]), Opens[I], Highs[I], Lows[I], Closes[I], Volumes[I]);
end;

procedure DrawStockCandles(Chart: TStockChart; Data: TChartData);
begin
  { the moving averages lie on the prices; the volume has a plot of its own }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.IndicatorList.Text := 'PriceMA';
  Chart.ShowLast(120);
end;

procedure DrawStockSession(Chart: TStockChart; Data: TChartData);
begin
  { a coin trades round the clock, so the hours here are made up: a session from midnight to four in the morning,
    with the minutes before and after it as the trades outside the hours }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.ShowLast(420);
  Chart.Session := TStockSession.Make(0, 0, 4, 0);
  Chart.ShowSessionShade := True;
  Chart.ShowSessionPrices := True;
  Chart.ShowLastChange := True;
end;

procedure DrawStockLevels(Chart: TStockChart; Data: TChartData);
begin
  { the prices the highs and lows came back to; a turn of five percent suits a coin's days better than three }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.ShowLast(250);
  var Params := Chart.LevelParams;
  Params.SwingPercent := 5;
  Params.TolerancePercent := 1.5;
  Chart.LevelParams := Params;
  Chart.ShowAutoLevels := True;

  { and the lines under the lows and over the highs that have not been broken yet }
  Params := Chart.TrendParams;
  Params.SwingPercent := 5;
  Params.TolerancePercent := 1.5;
  Chart.TrendParams := Params;
  Chart.ShowAutoTrends := True;
end;

procedure DrawStockIndicators(Chart: TStockChart; Data: TChartData);
begin
  { an indicator to a line, with its numbers; those that are not prices get plots below }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.IndicatorList.Add('BollingerBands period=20');
  Chart.IndicatorList.Add('RSI period=14');
  Chart.IndicatorList.Add('MACD');
  Chart.ShowLast(150);
end;

procedure DrawStockIchimoku(Chart: TStockChart; Data: TChartData);
begin
  Chart.Bars.SetData(BarsOf(Data));
  Chart.IndicatorList.Text := 'Ichimoku';
  Chart.ShowVolume := False;
  Chart.ShowLast(180);
end;

procedure DrawStockBars(Chart: TStockChart; Data: TChartData);
begin
  { a line from the high to the low, the open at its left, the close at its right }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckBar;
  Chart.ShowLast(90);
end;

procedure DrawStockHollow(Chart: TStockChart; Data: TChartData);
begin
  { rising candles left hollow, on colours of its own }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Colors := TStockColors.Bloomberg;
  var Style := TStockBarStyle.Default;
  Style.FillUpBody := False;
  Chart.BarStyle := Style;
  Chart.ShowLast(90);
end;

procedure DrawStockHeikinAshi(Chart: TStockChart; Data: TChartData);
begin
  { candles of averaged prices: a trend shows as a run of one colour }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckHeikinAshi;
  Chart.ShowLast(120);
end;

procedure DrawStockArea(Chart: TStockChart; Data: TChartData);
begin
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckArea;
end;

procedure DrawStockRenko(Chart: TStockChart; Data: TChartData);
begin
  { a brick for every 2,000 dollars the close moved; time does not count }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckRenko;
  Chart.BoxSize := 2000;
  Chart.ShowVolume := False;
end;

procedure DrawStockLineBreak(Chart: TStockChart; Data: TChartData);
begin
  { three line break: a new line only when the close passes the last three }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckLineBreak;
  Chart.ShowVolume := False;
end;

procedure DrawStockKagi(Chart: TStockChart; Data: TChartData);
begin
  { the line turns when the close comes back 6,000 dollars; thick above the last shoulder, thin below the last waist }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckKagi;
  Chart.BoxSize := 6000;
  Chart.ShowVolume := False;
  Chart.ShowLast(0);
end;

procedure DrawStockPointFigure(Chart: TStockChart; Data: TChartData);
begin
  { a cross for every 2,000 dollars up, a nought for every 2,000 down; three boxes back start the next column }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckPointFigure;
  Chart.BoxSize := 2000;
  Chart.ReversalBoxes := 3;
  Chart.ShowVolume := False;
end;

procedure DrawStockEquiVolume(Chart: TStockChart; Data: TChartData);
begin
  { a box from the low to the high, as wide as the day's volume }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckEquiVolume;
  Chart.ShowVolume := False;
  Chart.ShowLast(80);
end;

procedure DrawStockEnvelope(Chart: TStockChart; Data: TChartData);
begin
  { the closes as one line, wrapped in a band from the high to the low }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckEnvelope;
  Chart.ShowLast(150);
end;

procedure DrawStockZigZag(Chart: TStockChart; Data: TChartData);
begin
  { a line from turn to turn: a turn is ten percent back from the farthest price }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Kind := sckZigZag;
  Chart.SwingPercent := 10;
  Chart.ShowLast(400);
end;

procedure DrawStockWeeks(Chart: TStockChart; Data: TChartData);
begin
  { the days gathered into weeks; the indicators are counted again from the weeks }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Frame := stfWeek;
  Chart.IndicatorList.Text := 'PriceMA';
end;

procedure DrawStockLog(Chart: TStockChart; Data: TChartData);
begin
  { equal steps for equal rates of change }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.LogScale := True;
  Chart.Kind := sckLine;
end;

procedure DrawStockDrawings(Chart: TStockChart; Data: TChartData);

  { a tool's point is a bar's time and a price, so it stays in place when bars are added or gathered }
  function At(const ABar: TStockBar; APrice: Double): TStockPoint;
  begin
    Result := Default(TStockPoint);
    Result.Time := ABar.Time;
    Result.Price := APrice;
  end;

begin
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.ShowLast(200);

  { the lowest and the highest close of the last two hundred days }
  var First := High(Bars) - 199;
  var Lowest := First;
  var Highest := First;
  for var I := First to High(Bars) do
  begin
    if Bars[I].Close < Bars[Lowest].Close then
      Lowest := I;
    if Bars[I].Close > Bars[Highest].Close then
      Highest := I;
  end;

  Chart.Drawings.Add(dkFibRetracement, [At(Bars[Lowest], Bars[Lowest].Close), At(Bars[Highest], Bars[Highest].Close)]);
  Chart.Drawings.Add(dkTrendLine, [At(Bars[Lowest], Bars[Lowest].Low), At(Bars[High(Bars)], Bars[High(Bars)].Low)]);
  Chart.Drawings.Add(dkHorizontalLine, [At(Bars[High(Bars)], Bars[High(Bars)].Close)]);
  Chart.Drawings.Add(dkPriceLabel, [At(Bars[Highest], Bars[Highest].High)]);
  Chart.Changed;
end;

procedure DrawStockPosition(Chart: TStockChart; Data: TChartData);

  function At(const ABar: TStockBar; APrice: Double): TStockPoint;
  begin
    Result := Default(TStockPoint);
    Result.Time := ABar.Time;
    Result.Price := APrice;
  end;

begin
  { entry, target, stop: bought at the close of sixty days ago, to gain ten percent or lose five }
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.ShowLast(100);

  var Bought := Bars[High(Bars) - 60];
  var Closed := Bars[High(Bars) - 30];
  Chart.Drawings.Add(dkLongPosition, [At(Bought, Bought.Close), At(Closed, Bought.Close * 1.1), At(Closed, Bought.Close * 0.95)]);

  { sold first: the target is below }
  var Sold := Bars[High(Bars) - 95];
  Closed := Bars[High(Bars) - 70];
  Chart.Drawings.Add(dkShortPosition, [At(Sold, Sold.Close), At(Closed, Sold.Close * 0.9), At(Closed, Sold.Close * 1.05)]);
  Chart.Changed;
end;

procedure DrawStockProfile(Chart: TStockChart; Data: TChartData);
begin
  { where the trading was: the volume of the bars in sight, gathered by price; and the highest and the lowest of them }
  Chart.Bars.SetData(BarsOf(Data));
  Chart.ShowVolumeProfile := True;
  Chart.ProfileRows := 30;
  Chart.ShowExtremes := True;
  Chart.ShowLast(150);
end;

procedure DrawStockCompare(Chart: TStockChart; Data: TChartData);
begin
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.Kind := sckLine;
  Chart.ShowVolume := False;
  Chart.ShowLast(180);

  { the other one has closes only: a bar of one price each day }
  var Closes := Data.Numbers('ethereum');
  var Other: TStockBarArray;
  SetLength(Other, Length(Closes));
  for var I := 0 to High(Closes) do
    Other[I] := TStockBar.Make(Bars[I].Time, Closes[I], Closes[I], Closes[I], Closes[I], 0);

  { drawn on the prices of the first, from the same height at the first bar in sight }
  Chart.AddCompare('이더리움', Other);
end;

type
  { trades as they would come from a market: a timer that walks the price up and down. The chart owns it, so it goes
    with the chart. }
  TTradeFeed = class(TTimer)
  private
    FChart: TStockChart;
    FPrice: Double;
    FTime: TDateTime;
    FSeed: Cardinal;
    function Next(Count: Integer): Integer;
    procedure Trade(Sender: TObject);
  public
    constructor CreateFor(Chart: TStockChart; Price: Double; Time: TDateTime);
  end;

constructor TTradeFeed.CreateFor(Chart: TStockChart; Price: Double; Time: TDateTime);
begin
  inherited Create(Chart);
  FChart := Chart;
  FPrice := Price;
  FTime := Time;
  FSeed := 20251231;
  Interval := 350;
  { the timer runs once it has a handler }
  OnTimer := Trade;
end;

{ the same trades every time: a small generator of its own }
function TTradeFeed.Next(Count: Integer): Integer;
begin
  FSeed := FSeed * 1103515245 + 12345;
  Result := (FSeed shr 16) mod Cardinal(Count);
end;

procedure TTradeFeed.Trade(Sender: TObject);
begin
  { a step of up to a thirtieth of a percent either way, and a volume of 0.1 to 4 }
  FPrice := Round(FPrice * (1 + (Next(201) - 100) / 300000));
  { the trades go on from the minute of the last bar }
  FChart.AddTick(FTime, FPrice, (Next(40) + 1) / 10);
  FTime := FTime + 20 / SecsPerDay;

  { the orders waiting on both sides of the price: ten steps of ten dollars, the sellers above and the buyers below }
  var Asks, Bids: TStockBookLevels;
  SetLength(Asks, 10);
  SetLength(Bids, 10);
  for var I := 0 to 9 do
  begin
    Asks[I] := TStockBookLevel.Make(FPrice + (I + 1) * 10, (Next(90) + 10) / 10);
    Bids[I] := TStockBookLevel.Make(FPrice - (I + 1) * 10, (Next(90) + 10) / 10);
  end;

  FChart.SetOrderBook(Asks, Bids);
end;

procedure DrawStockTrades(Chart: TStockChart; Data: TChartData);
begin
  { bars of one minute: the day they belong to is drawn as one large bar at the right end }
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.ShowLast(90);
  Chart.ShowTodayBar := True;
  Chart.ShowLastChange := True;
  Chart.ShowBarTip := True;

  { the highest and lowest prices of the day, given by the caller. A coin has none: thirty percent either way of the
    last close of the day before stands in for them }
  var Before := High(Bars);
  while (Before > 0) and (Bars[Before].Time div 1000000 = Bars[High(Bars)].Time div 1000000) do
    Dec(Before);
  Chart.SetPriceLimits(Bars[Before].Close * 1.3, Bars[Before].Close * 0.7);
  Chart.ShowLimitGauge := True;

  { each trade grows the last bar and the day's; its volume rises beside the bar and fades: above for a higher price, below for a lower }
  Chart.TickEffectMs := 1500;
  var Times := Data.Dates('dates');

  { bars made to stand out, as an alert or a signal would: a mark over the highest of the last ninety that stays,
    a ring around the lowest that blinks }
  var Highest := High(Bars) - 89;
  var Lowest := Highest;
  for var I := Highest to High(Bars) do
  begin
    if Bars[I].High > Bars[Highest].High then
      Highest := I;
    if Bars[I].Low < Bars[Lowest].Low then
      Lowest := I;
  end;
  Chart.HighlightBar(Times[Highest], sheMarker, $002B2BE0, False, 0, '고');
  Chart.HighlightBar(Times[Lowest], sheRing, $00D06A1E, True);
  TTradeFeed.CreateFor(Chart, Bars[High(Bars)].Close, Times[High(Times)] + 5 / SecsPerDay);
end;

procedure DrawStockReplay(Chart: TStockChart; Data: TChartData);
begin
  Chart.Bars.SetData(BarsOf(Data));
  Chart.Indicators.Add('BollingerBands');
  Chart.Indicators.Add('RSI');
  Chart.ShowLast(90);

  { from 120 bars before the end, three bars a second: Space stops it, the arrow keys take it a bar at a time }
  Chart.Replay.Start(Chart.Bars.Count - 120);
  Chart.Replay.IntervalMs := 330;
  Chart.Replay.Play;
end;

procedure DrawStockMinimap(Chart: TStockChart; Data: TChartData);
begin
  Chart.Bars.SetData(BarsOf(Data));
  Chart.ShowLast(120);

  { the whole time below: drag the part in sight, or either end of it }
  Chart.ShowMinimap := True;
end;

procedure DrawStockLonger(Chart: TStockChart; Data: TChartData);
begin
  Chart.Bars.SetData(BarsOf(Data));
  Chart.ShowLast(90);

  { bars of a day, with those of a week and of a month behind them }
  Chart.LongerBars := '1w, 1mo';
end;

procedure DrawStockAlerts(Chart: TStockChart; Data: TChartData);
begin
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.Indicators.Add('RSI');
  Chart.ShowLast(90);

  { a price above the last close rings when it is reached from below, one below it when it is reached from above }
  var Price := Bars[High(Bars)].Close;
  Chart.AddAlert(Round(Price * 1.0008), '돌파');
  Chart.AddAlert(Round(Price * 0.9992), '이탈');

  { an indicator rings once for each bar that meets the condition }
  Chart.AddIndicatorAlert('RSI', '', saoCrossUp, 50);

  { trades made up to go on from the last bar: a bar that rings gets a blinking ring }
  var Times := Data.Dates('dates');
  TTradeFeed.CreateFor(Chart, Price, Times[High(Times)] + 5 / SecsPerDay);
end;

procedure DrawStockMarks(Chart: TStockChart; Data: TChartData);
begin
  var Bars := BarsOf(Data);
  Chart.Bars.SetData(Bars);
  Chart.ShowLast(150);

  { bought at the lowest close of the last hundred and fifty days, sold at the highest after it }
  var Bought := High(Bars) - 149;
  for var I := Bought to High(Bars) do
    if Bars[I].Close < Bars[Bought].Close then
      Bought := I;

  var Sold := Bought;
  for var I := Bought to High(Bars) do
    if Bars[I].Close > Bars[Sold].Close then
      Sold := I;

  Chart.AddMark(Bars[Bought].Time, smkBuy, '매수');
  if Sold > Bought then
    Chart.AddMark(Bars[Sold].Time, smkSell, '매도');

  { lines across the plot at prices of one's own; they can be dragged to other prices }
  Chart.MovablePriceLines := True;
  Chart.AddPriceLine(Bars[Bought].Close, '매입가');
  Chart.AddPriceLine(Bars[Bought].Close * 1.2, '목표가 +20%', Chart.Colors.UpColor);
  Chart.AddPriceLine(Bars[Bought].Close * 0.93, '손절가 -7%', Chart.Colors.DownColor);
end;

procedure RegisterCharts;
begin
  var List := Category('주식 차트', 'SOURCE_STOCK');
  List.Add('캔들과 이동평균, 거래량', 'DrawStockCandles', 'bitcoin', DrawStockCandles);
  List.Add('보조지표: 볼린저 밴드, RSI, MACD', 'DrawStockIndicators', 'bitcoin', DrawStockIndicators);
  List.Add('일목균형표', 'DrawStockIchimoku', 'bitcoin', DrawStockIchimoku);
  List.Add('시고저종 막대', 'DrawStockBars', 'bitcoin', DrawStockBars);
  List.Add('속 빈 봉과 배색', 'DrawStockHollow', 'bitcoin', DrawStockHollow);
  List.Add('하이킨 아시', 'DrawStockHeikinAshi', 'bitcoin', DrawStockHeikinAshi);
  List.Add('영역', 'DrawStockArea', 'bitcoin', DrawStockArea);
  List.Add('렌코', 'DrawStockRenko', 'bitcoin', DrawStockRenko);
  List.Add('삼선전환도', 'DrawStockLineBreak', 'bitcoin', DrawStockLineBreak);
  List.Add('카기', 'DrawStockKagi', 'bitcoin', DrawStockKagi);
  List.Add('점수도(P&F)', 'DrawStockPointFigure', 'bitcoin', DrawStockPointFigure);
  List.Add('이퀴볼륨', 'DrawStockEquiVolume', 'bitcoin', DrawStockEquiVolume);
  List.Add('봉 감싸기: 종가선과 고저 띠', 'DrawStockEnvelope', 'bitcoin', DrawStockEnvelope);
  List.Add('지그재그', 'DrawStockZigZag', 'bitcoin', DrawStockZigZag);
  List.Add('주봉으로 묶기', 'DrawStockWeeks', 'bitcoin', DrawStockWeeks);
  List.Add('일봉 뒤에 주봉과 월봉', 'DrawStockLonger', 'bitcoin', DrawStockLonger);
  List.Add('미니맵: 전체 기간에서 옮기기', 'DrawStockMinimap', 'bitcoin', DrawStockMinimap);
  List.Add('다시 보기: 지난 봉을 하나씩', 'DrawStockReplay', 'bitcoin', DrawStockReplay);
  List.Add('로그 축', 'DrawStockLog', 'bitcoin', DrawStockLog);
  List.Add('그리기 도구: 피보나치 되돌림, 추세선', 'DrawStockDrawings', 'bitcoin', DrawStockDrawings);
  List.Add('그리기 도구: 매수·매도 포지션과 손익비', 'DrawStockPosition', 'bitcoin', DrawStockPosition);
  List.Add('매물대와 최고·최저', 'DrawStockProfile', 'bitcoin', DrawStockProfile);
  List.Add('매매 표시와 가격선', 'DrawStockMarks', 'bitcoin', DrawStockMarks);
  List.Add('자동 지지·저항선과 추세선', 'DrawStockLevels', 'bitcoin', DrawStockLevels);
  List.Add('종목 비교: 비트코인과 이더리움', 'DrawStockCompare', 'bitcoin', DrawStockCompare);
  List.Add('정규장 시간: 장 밖 음영, 시가·종가 선', 'DrawStockSession', 'bitcoin-minutes', DrawStockSession);
  List.Add('실시간 체결: 당일 봉, 호가 잔량, 체결량', 'DrawStockTrades', 'bitcoin-minutes', DrawStockTrades);
  List.Add('알림: 가격과 지표', 'DrawStockAlerts', 'bitcoin-minutes', DrawStockAlerts);
end;

initialization
  RegisterCharts;

end.
