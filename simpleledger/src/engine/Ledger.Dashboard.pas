unit Ledger.Dashboard;

{ The state of a book at a glance: the year's results, its months, where the money goes, the tax ahead and the returns due.
  Computed from the book each time; nothing here is kept. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  { before the ledger's units: they have a YearOf of their own }
  System.DateUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.DaysOff,
  Ledger.TaxDays,
  Ledger.Reports,
  Ledger.Checks;
{$ENDREGION}

const
  { by name; the rest are one more }
  ShownExpenses = 6;

type
  TNamedAmount = record
    Caption: string;
    Amount: Int64;
  end;

  TDeadline = record
    Day: string;
    Caption: string;
    DaysLeft: Integer;
  end;

  { what was entered on a day; the amounts are without the VAT and without the depreciation, as in the months }
  TDaySum = record
    Day: string;
    EntryCount: Integer;
    Income: Int64;
    Expense: Int64;
  end;

  TDashboard = record
    { form 74 after the adjustments: lines 14, 18 and 22 }
    Revenue: Int64;
    Expense: Int64;
    Income: Int64;
    { the book's revenue up to ComparedUntil, and of the same days a year before; Unknown when that year has no entries }
    RevenueSoFar: Int64;
    RevenueBefore: Int64;
    ComparedUntil: string;
    { what was entered, without the depreciation, which is one line on the last day }
    MonthIncome: array[1..12] of Int64;
    MonthExpense: array[1..12] of Int64;
    { the largest first; the rest in one }
    Expenses: TArray<TNamedAmount>;
    { of the half year; only for one under the general VAT }
    HasVat: Boolean;
    VatHalf: Integer;
    VatOut: Int64;
    VatIn: Int64;
    { this year's revenue against the limit: may a simplified ledger be kept the next year }
    NextYear: TEligibility;
    Deadlines: TArray<TDeadline>;
    Findings: TArray<TFinding>;
    function VatDue: Int64;
    { the change of the revenue in tenths of a percent; False when there is nothing to compare with }
    function RevenueChange(out ATenths: Int64): Boolean;
  end;

{ AToday is a parameter: the tests have their own }
function DashboardOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const AToday: string): TDashboard;
{ the days with entries, the earliest first }
function DaySums(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TArray<TDaySum>;
{ what is due within a year from the day on, the nearest first; what is kept from wages only as far as the published
  calendar goes }
function DeadlinesOf(const ABusiness: TBusiness; AVatType: TVatType; const AToday: string;
  ACalendar: TWorkCalendar; const ATaxDays: TArray<TTaxDay>; AWithholding: TWithholding): TArray<TDeadline>;

{ the charts' tables, which are also what is printed and exported }
function MonthSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const ADashboard: TDashboard): TSheet;
function TodoSheet(const ADashboard: TDashboard): TSheet;
function DeadlineSheet(const ADashboard: TDashboard): TSheet;

implementation

function TDashboard.VatDue: Int64;
begin
  Result := VatOut - VatIn;
end;

function TDashboard.RevenueChange(out ATenths: Int64): Boolean;
begin
  ATenths := 0;
  Result := RevenueBefore > 0;
  if Result then
    ATenths := (RevenueSoFar - RevenueBefore) * 1000 div RevenueBefore;
end;

function DeadlinesOf(const ABusiness: TBusiness; AVatType: TVatType; const AToday: string;
  ACalendar: TWorkCalendar; const ATaxDays: TArray<TTaxDay>; AWithholding: TWithholding): TArray<TDeadline>;
var
  Found: TArray<TDeadline>;
  LastDue: string;

  { in the order of the days; what is due on the same day stays in the order it came }
  procedure Insert(const ADay, ACaption: string);
  begin
    if (ADay < AToday) or (ADay > LastDue) then
      Exit;
    var Deadline: TDeadline;
    Deadline.Day := ADay;
    Deadline.Caption := ACaption;
    Deadline.DaysLeft := Round(DayValue(ADay) - DayValue(AToday));
    var Position := Length(Found);
    while (Position > 0) and (Found[Position - 1].Day > ADay) do
      Dec(Position);
    Found := Copy(Found, 0, Position) + [Deadline] + Copy(Found, Position, Length(Found));
  end;

  { a return of a period the business was open in }
  procedure Add(const ADay, ACaption, AFrom, AUntil: string; AKind: TTaxDayKind);
  begin
    if (AUntil < ABusiness.OpenedOn) or ((ABusiness.ClosedOn <> '') and (AFrom > ABusiness.ClosedOn)) then
      Exit;
    { the published day may be later than the law's; a holiday declared since then is not in it }
    var Due := ACalendar.OnWorkday(ADay);
    var Published := PublishedDay(ATaxDays, AKind, ADay);
    Insert(if Published > Due then Published else Due, ACaption);
  end;

  { the statements due on one day are one line }
  procedure AddWages;
  begin
    var PaymentDay := '';
    var Payments := '';
    for var TaxDay in TaxDaysFor(ATaxDays, AVatType, AWithholding) do
    begin
      { what the last wages were for is due in the second month after them }
      if (TaxDay.Day < ABusiness.OpenedOn) or
        ((ABusiness.ClosedOn <> '') and (DayValue(TaxDay.Day) > DayValue(ABusiness.ClosedOn) + 62)) then
        Continue;
      case KindOf(TaxDay) of
        tkWithholding, tkWithholdingHalf:
          Insert(ACalendar.OnWorkday(TaxDay.Day), '원천세 신고(' + TaxDay.Period + ')');
        tkPayments:
          begin
            if TaxDay.Day <> PaymentDay then
            begin
              if PaymentDay <> '' then
                Insert(ACalendar.OnWorkday(PaymentDay), '지급명세서 제출(' + Payments + ')');
              PaymentDay := TaxDay.Day;
              Payments := '';
            end;
            if Pos(PaymentsOf(TaxDay), Payments) = 0 then
              Payments := Payments + (if Payments = '' then '' else '·') + PaymentsOf(TaxDay);
          end;
      end;
    end;
    if PaymentDay <> '' then
      Insert(ACalendar.OnWorkday(PaymentDay), '지급명세서 제출(' + Payments + ')');
  end;

begin
  Found := nil;
  LastDue := DayText(DayValue(AToday) + 365);
  for var Year := YearOf(AToday) to YearOf(AToday) + 1 do
  begin
    var Text := IntToStr(Year);
    var Before := IntToStr(Year - 1);
    if AVatType = vtGeneral then
      Add(Text + '-01-25', Before + '년 2기 부가가치세 확정신고', Before + '-07-01', Before + '-12-31', tkVat)
    else if AVatType = vtSimple then
      Add(Text + '-01-25', Before + '년 부가가치세 신고', Before + '-01-01', Before + '-12-31', tkVat)
    else
      Add(Text + '-02-10', Before + '년 사업장 현황신고', Before + '-01-01', Before + '-12-31', tkExempt);
    Add(Text + '-05-31', Before + '년 귀속 종합소득세 확정신고', Before + '-01-01', Before + '-12-31', tkIncomeTax);
    if AVatType = vtGeneral then
      Add(Text + '-07-25', Text + '년 1기 부가가치세 확정신고', Text + '-01-01', Text + '-06-30', tkVat);
  end;
  AddWages;
  Result := Found;
end;

{ the same day of the year before; 29 February is the 28th }
function YearBefore(const ADay: string): string;
begin
  Result := DayText(IncYear(DayValue(ADay), -1));
end;

function RevenueBetween(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): Int64;
begin
  Result := AStore.Number('SELECT COALESCE(SUM(amount), 0) FROM entry WHERE ledger_id = :ledger AND kind = 0 AND ' +
    'entry_date BETWEEN :first AND :last', ['ledger', ALedgerId, 'first', AFrom, 'last', AUntil]);
end;

function LargestExpenses(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TArray<TNamedAmount>;
begin
  Result := nil;
  var Rest := Default(TNamedAmount);
  Rest.Caption := '그 밖';
  var Totals := autofree AStore.Open('SELECT account_code, SUM(amount) AS total FROM entry WHERE ledger_id = :ledger AND ' +
    'kind = 1 AND entry_date BETWEEN :first AND :last GROUP BY account_code HAVING SUM(amount) <> 0 ' +
    'ORDER BY total DESC, account_code', ['ledger', ALedgerId, 'first', FirstDay(AYear), 'last', LastDay(AYear)]);
  while not Totals.Eof do
  begin
    var Item: TNamedAmount;
    Item.Caption := AccountOf(Totals.Fields[0].AsString).Caption;
    Item.Amount := Totals.Fields[1].AsLargeInt;
    if Length(Result) < ShownExpenses then
      Result := Result + [Item]
    else
      Rest.Amount := Rest.Amount + Item.Amount;
    Totals.Next;
  end;
  if Rest.Amount <> 0 then
    Result := Result + [Rest];
end;

function DaySums(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TArray<TDaySum>;
begin
  Result := nil;
  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
  begin
    if (Length(Result) = 0) or (Result[High(Result)].Day <> Entry.EntryDate) then
    begin
      var Fresh := Default(TDaySum);
      Fresh.Day := Entry.EntryDate;
      Result := Result + [Fresh];
    end;
    var Last := High(Result);
    Inc(Result[Last].EntryCount);
    if Entry.Kind = ekIncome then
      Result[Last].Income := Result[Last].Income + Entry.Amount
    else if (Entry.Kind = ekExpense) and (Entry.AccountCode <> DepreciationAccount) then
      Result[Last].Expense := Result[Last].Expense + Entry.Amount;
  end;
end;

function DashboardOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const AToday: string): TDashboard;
begin
  Result := Default(TDashboard);
  var Business := AStore.BusinessOf(AStore.LedgerOf(ALedgerId).BusinessId);
  var Statement := IncomeStatementOf(AStore, ALedgerId, AYear);
  Result.Revenue := Statement.Lines[14];
  Result.Expense := Statement.Lines[18];
  Result.Income := Statement.Lines[22];

  { a year that goes on is compared up to today }
  Result.ComparedUntil := if YearOf(AToday) = AYear then AToday else LastDay(AYear);
  Result.RevenueSoFar := RevenueBetween(AStore, ALedgerId, FirstDay(AYear), Result.ComparedUntil);
  Result.RevenueBefore := Unknown;
  if AStore.Number('SELECT COUNT(*) FROM entry WHERE ledger_id = :ledger AND kind = 0 AND entry_date BETWEEN :first AND :last',
    ['ledger', ALedgerId, 'first', FirstDay(AYear - 1), 'last', LastDay(AYear - 1)]) > 0 then
    Result.RevenueBefore := RevenueBetween(AStore, ALedgerId, FirstDay(AYear - 1), YearBefore(Result.ComparedUntil));

  Result.VatHalf := if MonthOf(Result.ComparedUntil) <= 6 then 1 else 2;
  Result.HasVat := AStore.VatTypeOn(Business.Id, Result.ComparedUntil) = vtGeneral;
  for var Entry in AStore.Entries(ALedgerId, FirstDay(AYear), LastDay(AYear)) do
  begin
    var Month := MonthOf(Entry.EntryDate);
    if Entry.Kind = ekIncome then
      Result.MonthIncome[Month] := Result.MonthIncome[Month] + Entry.Amount
    else if (Entry.Kind = ekExpense) and (Entry.AccountCode <> DepreciationAccount) then
      Result.MonthExpense[Month] := Result.MonthExpense[Month] + Entry.Amount;
    if (Month - 1) div 6 + 1 = Result.VatHalf then
      if Entry.Kind in [ekIncome, ekAssetSell] then
        Result.VatOut := Result.VatOut + Entry.Vat
      else
        Result.VatIn := Result.VatIn + Entry.Vat;
  end;

  Result.Expenses := LargestExpenses(AStore, ALedgerId, AYear);
  Result.NextYear := EligibilityOf(AStore, AYear + 1);
  var Calendar := autofree TWorkCalendar.Create(AStore, Business.Id);
  Result.Deadlines := DeadlinesOf(Business, AStore.VatTypeOn(Business.Id, AToday), AToday, Calendar, TaxDaysOf(AStore),
    WithholdingOf(AStore, Business.Id));
  Result.Findings := FindingsOf(AStore, ALedgerId, AYear);
end;

function MonthSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const ADashboard: TDashboard): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '월별 수입과 비용';
  Result.HeadLines := ['상호: ' + AStore.LedgerOf(ALedgerId).Caption + '    기간: ' + FirstDay(AYear) + ' ~ ' + LastDay(AYear)];
  Result.AddColumn('월', 24, caCenter);
  Result.AddColumn('수입', 40, caRight);
  Result.AddColumn('비용', 40, caRight);
  Result.AddColumn('차액', 40, caRight);
  var Income: Int64 := 0;
  var Expense: Int64 := 0;
  for var I := 1 to 12 do
  begin
    Income := Income + ADashboard.MonthIncome[I];
    Expense := Expense + ADashboard.MonthExpense[I];
    Result.AddRow([IntToStr(I) + '월', Won(ADashboard.MonthIncome[I]), Won(ADashboard.MonthExpense[I]),
      Won(ADashboard.MonthIncome[I] - ADashboard.MonthExpense[I])]);
  end;
  Result.AddRow(['합계', Won(Income), Won(Expense), Won(Income - Expense)], rsTotal);
  Result.FootLines := ['비용은 장부에 적은 금액입니다. 감가상각비, 재고, 세무조정은 들어 있지 않습니다.'];
end;

{ the notes are left to the page of the checks }
function TodoSheet(const ADashboard: TDashboard): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '확인할 것';
  Result.AddColumn('구분', 14, caCenter);
  Result.AddColumn('내용', 150);
  for var Level := flProblem to flWarning do
    for var Finding in ADashboard.Findings do
      if Finding.Level = Level then
        Result.AddRow([LevelNames[Level], Finding.Text], rsNormal, Finding.EntryId);
end;

function DeadlineSheet(const ADashboard: TDashboard): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '다가오는 신고';
  Result.AddColumn('기한', 24, caCenter);
  Result.AddColumn('남은 날', 16, caRight);
  Result.AddColumn('신고', 64);
  for var Deadline in ADashboard.Deadlines do
    Result.AddRow([Deadline.Day, if Deadline.DaysLeft = 0 then '오늘' else IntToStr(Deadline.DaysLeft) + '일', Deadline.Caption]);
end;

end.
