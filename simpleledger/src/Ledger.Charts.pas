unit Ledger.Charts;

{ The dashboard's chart as the chart control's JSON, and its colours. Income is blue and expenses are orange in the chart and in the bars; the steps for
  a dark window are their own. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.UITypes,
  Ledger.CashPlan,
  Ledger.Dashboard;
{$ENDREGION}

function MonthChart(const ADashboard: TDashboard; ADark: Boolean): string;
{ the balance at the end of each day, in steps, with a line at nothing and at what is to be kept }
function BalanceChart(const APlan: TCashPlan; ADark: Boolean): string;
{ for what the window draws itself: the legend, and the bars of the expenses (the chart leaves out names when it is low) }
function IncomeColor(ADark: Boolean): TColor;
function ExpenseColor(ADark: Boolean): TColor;

implementation

{ ten thousands of won: the axis stays readable }
function Scaled(AAmount: Int64): string;
begin
  Result := IntToStr(Round(AAmount / 10000));
end;

function IncomeText(ADark: Boolean): string;
begin
  Result := if ADark then '#338ced' else '#257de0';
end;

function ExpenseText(ADark: Boolean): string;
begin
  Result := if ADark then '#e76624' else '#f47230';
end;

{ the same, with the red in the low byte }
function IncomeColor(ADark: Boolean): TColor;
begin
  Result := if ADark then TColor($ED8C33) else TColor($E07D25);
end;

function ExpenseColor(ADark: Boolean): TColor;
begin
  Result := if ADark then TColor($2466E7) else TColor($3072F4);
end;

function MonthChart(const ADashboard: TDashboard; ADark: Boolean): string;
begin
  var Months: TArray<string> := nil;
  var Income: TArray<string> := nil;
  var Expense: TArray<string> := nil;
  for var I := 1 to 12 do
  begin
    Months := Months + ['"' + IntToStr(I) + '월"'];
    Income := Income + [Scaled(ADashboard.MonthIncome[I])];
    Expense := Expense + [Scaled(ADashboard.MonthExpense[I])];
  end;
  Result := '{"tooltip":{"trigger":"axis"},"legend":{"show":false},"xAxis":{"type":"category","data":[' + string.Join(',', Months) +
    ']},"yAxis":{"type":"value"},"series":[' +
    '{"name":"수입","type":"bar","barMaxWidth":20,"itemStyle":{"color":"' + IncomeText(ADark) + '"},"data":[' +
    string.Join(',', Income) + ']},' +
    '{"name":"비용","type":"bar","barMaxWidth":20,"itemStyle":{"color":"' + ExpenseText(ADark) + '"},"data":[' +
    string.Join(',', Expense) + ']}]}';
end;

function BalanceChart(const APlan: TCashPlan; ADark: Boolean): string;
begin
  var Days: TArray<string> := nil;
  var Balances: TArray<string> := nil;
  for var Day in APlan.Days do
  begin
    Days := Days + ['"' + Copy(Day.Day, 6, 5) + '"'];
    Balances := Balances + [Scaled(Day.Amount)];
  end;
  var Limits := '{"yAxis":0}';
  if APlan.Setting.Keep > 0 then
    Limits := Limits + ',{"yAxis":' + Scaled(APlan.Setting.Keep) + ',"name":"남겨 둘 금액","label":{"position":"insideEndTop"}}';
  Result := '{"tooltip":{"trigger":"axis"},"legend":{"show":false},"xAxis":{"type":"category","data":[' + string.Join(',', Days) +
    ']},"yAxis":{"type":"value"},"series":[{"name":"잔액","type":"line","step":"end","symbol":"none","lineStyle":{"width":2,"color":"' +
    IncomeText(ADark) + '"},"itemStyle":{"color":"' + IncomeText(ADark) + '"},"data":[' + string.Join(',', Balances) + ']' +
    (if Length(Days) = 0 then '' else ',"markLine":{"symbol":"none","data":[' + Limits + ']}') + '}]}';
end;

end.
