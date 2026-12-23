unit Ledger.IncomeTax;

{ Roughly what income tax a year brings by each way of filing: by the simple and the standard expense rate, by this book,
  and by double-entry books a tax accountant keeps. The articles are those of the Income Tax Act and its decree. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  TFiling = (fiSimpleRate, fiStandardRate, fiBook, fiAccountant);

  { what the book does not know; amounts only }
  TTaxPlan = record
    OtherIncome: Int64;
    Deductions: Int64;
    { losses of the years before }
    LossCarried: Int64;
    { the accountant's for the year; Unknown when not asked yet }
    Fee: Int64;
  end;

  TFilingTax = record
    { '' this way is open; else in a word why not }
    Barred: string;
    Expenses: Int64;
    { of the business; less than zero is a loss }
    Income: Int64;
    LossUsed: Int64;
    TaxBase: Int64;
    Tax: Int64;
    Credit: Int64;
    Penalty: Int64;
    { with the penalty }
    IncomeTax: Int64;
    LocalTax: Int64;
    function Total: Int64;
  end;

  TTaxComparison = record
    Plan: TTaxPlan;
    Revenue: Int64;
    Filings: array[TFiling] of TFilingTax;
    { of the standard rate: goods, rent and wages, and what is not in them for want of evidence }
    MajorExpenses: Int64;
    WithoutEvidence: Int64;
    { '88.9%'; '' several ledgers }
    SimpleRateText: string;
    StandardRateText: string;
    { the way open to one without an accountant that costs the least }
    Cheapest: TFiling;
    HasCheapest: Boolean;
    { the fee below which the accountant costs less }
    FeeLimit: Int64;
    Notes: TArray<string>;
  end;

const
  FilingNames: array[TFiling] of string = ('단순경비율', '기준경비율', '간편장부', '세무사(복식부기)');
  PersonalDeduction = 1500000;

function TaxPlanOf(AStore: TLedgerStore; AYear: Integer): TTaxPlan;
procedure SaveTaxPlan(AStore: TLedgerStore; AYear: Integer; const APlan: TTaxPlan);
{ article 55 }
function IncomeTaxOn(ATaxBase: Int64): Int64;
function CompareFilings(AStore: TLedgerStore; AYear: Integer): TTaxComparison;
function ComparisonSheet(const AComparison: TTaxComparison; AYear: Integer): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Ledger.Reports,
  Ledger.Checks,
  Ledger.Industries;
{$ENDREGION}

const
  { article 143 (4) 2 of the decree }
  SimpleLimits: array[TScaleGroup] of Int64 = (60000000, 36000000, 24000000);
  { article 132 (4): no penalty for keeping no books }
  SmallRevenue = 48000000;
  { article 59-4 (9) }
  StandardCredit = 70000;
  { article 56-2 }
  BookCreditLimit = 1000000;
  { the notice of the rates, article 4 }
  ServiceBasicRevenue = 40000000;
  { article 67 of the rules, and the last year of the comparison in article 143 (3) 1 of the decree }
  SimplifiedMultiple = 28;
  DoubleEntryMultiple = 34;
  LastMultipleYear = 2027;

function TFilingTax.Total: Int64;
begin
  Result := IncomeTax + LocalTax;
end;

function TaxPlanOf(AStore: TLedgerStore; AYear: Integer): TTaxPlan;
begin
  Result := Default(TTaxPlan);
  Result.Deductions := PersonalDeduction;
  Result.Fee := Unknown;
  var Query := autofree AStore.Open('SELECT other_income, deductions, loss_carried, fee FROM tax_plan WHERE year = :year',
    ['year', AYear]);
  if Query.IsEmpty then
    Exit;
  Result.OtherIncome := Query.Fields[0].AsLargeInt;
  Result.Deductions := Query.Fields[1].AsLargeInt;
  Result.LossCarried := Query.Fields[2].AsLargeInt;
  Result.Fee := Query.Fields[3].AsLargeInt;
end;

procedure SaveTaxPlan(AStore: TLedgerStore; AYear: Integer; const APlan: TTaxPlan);
begin
  if (APlan.OtherIncome < 0) or (APlan.Deductions < 0) or (APlan.LossCarried < 0) or (APlan.Fee < Unknown) then
    raise ELedgerError.Create('0보다 작은 금액은 적을 수 없습니다.');
  AStore.Exec('INSERT OR REPLACE INTO tax_plan (year, other_income, deductions, loss_carried, fee) ' +
    'VALUES (:year, :other, :deductions, :loss, :fee)', ['year', AYear, 'other', APlan.OtherIncome,
    'deductions', APlan.Deductions, 'loss', APlan.LossCarried, 'fee', APlan.Fee]);
end;

function IncomeTaxOn(ATaxBase: Int64): Int64;
const
  Floors: array[0..7] of Int64 = (0, 14000000, 50000000, 88000000, 150000000, 300000000, 500000000, 1000000000);
  Percents: array[0..7] of Integer = (6, 15, 24, 35, 38, 40, 42, 45);
begin
  Result := 0;
  for var I := 0 to High(Floors) do
    if ATaxBase > Floors[I] then
    begin
      var Upper := if I = High(Floors) then ATaxBase else Min(ATaxBase, Floors[I + 1]);
      Result := Result + (Upper - Floors[I]) * Percents[I] div 100;
    end;
end;

{ what a rate in tenths of a percent makes of an amount }
function Portion(AAmount: Int64; ATenths: Integer): Int64;
begin
  Result := AAmount * ATenths div 1000;
end;

function RateText(ATenths: Integer): string;
begin
  Result := IntToStr(ATenths div 10) + '.' + IntToStr(ATenths mod 10) + '%';
end;

{ one who sells their own services has the limit of the second group: article 143 (4) 2 b }
function SimpleLimitOf(const ALedger: TLedger): Int64;
begin
  Result := if ALedger.IndustryCode.StartsWith('940') then SimpleLimits[sgIndustry] else SimpleLimits[ALedger.ScaleGroup];
end;

{ the revenue of a year in the terms of the main industry is below its limit; False too when nobody knows the revenue }
function BelowLimits(AStore: TLedgerStore; AYear: Integer; ASimple: Boolean): Boolean;

  function LimitOf(const ALedger: TLedger): Int64;
  begin
    Result := if ASimple then SimpleLimitOf(ALedger) else ScaleLimits[ALedger.ScaleGroup];
  end;

begin
  var MainRevenue: Int64 := Unknown;
  var MainLimit: Int64 := 0;
  for var Ledger in AStore.Ledgers do
  begin
    var Revenue := AStore.RevenueOf(Ledger.Id, AYear);
    if Revenue > MainRevenue then
    begin
      MainRevenue := Revenue;
      MainLimit := LimitOf(Ledger);
    end;
  end;
  if MainRevenue = Unknown then
    Exit(False);
  var Sum: Int64 := 0;
  for var Ledger in AStore.Ledgers do
  begin
    var Revenue := AStore.RevenueOf(Ledger.Id, AYear);
    if Revenue > 0 then
      Sum := Sum + Revenue * MainLimit div LimitOf(Ledger);
  end;
  Result := Sum < MainLimit;
end;

{ what was paid for an account with evidence of any kind, or without }
function PaidFor(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const ACode: string; AProved: Boolean): Int64;
begin
  Result := AStore.Number('SELECT SUM(amount) FROM entry WHERE ledger_id = :ledger AND account_code = :account ' +
    'AND entry_date BETWEEN :first AND :last AND (evidence <> :none) = :proved',
    ['ledger', ALedgerId, 'account', ACode, 'first', FirstDay(AYear), 'last', LastDay(AYear), 'none', Ord(evNone),
    'proved', Ord(AProved)]);
end;

{ from the income of the business to what is paid }
procedure Settle(var AFiling: TFilingTax; const APlan: TTaxPlan; ALettingIncome, AOtherBusiness: Int64;
  AByBook, AByAccountant, APenalty: Boolean);
begin
  AFiling.Income := ALettingIncome + AOtherBusiness;
  { the loss of letting is only set against letting: article 45 (2) }
  var Business := Max(ALettingIncome, 0) + AOtherBusiness;
  var Whole := Max(Business + APlan.OtherIncome, 0);
  { losses carried are not for one who files by a rate: article 45 (4) }
  AFiling.LossUsed := if AByBook then Min(APlan.LossCarried, Whole) else 0;
  Business := Max(Business - AFiling.LossUsed, 0);
  Whole := Whole - AFiling.LossUsed;
  AFiling.TaxBase := Max(Whole - APlan.Deductions, 0);
  AFiling.Tax := IncomeTaxOn(AFiling.TaxBase);

  { the share of the business in the whole income }
  var OfBusiness: Int64 := if Whole = 0 then 0 else Round(AFiling.Tax / Whole * Min(Business, Whole));
  AFiling.Credit := StandardCredit;
  if AByAccountant then
    AFiling.Credit := AFiling.Credit + Min(OfBusiness div 5, BookCreditLimit);
  AFiling.Credit := Min(AFiling.Credit, AFiling.Tax);
  AFiling.Penalty := if APenalty then OfBusiness div 5 else 0;
  AFiling.IncomeTax := AFiling.Tax - AFiling.Credit + AFiling.Penalty;
  AFiling.LocalTax := AFiling.IncomeTax div 10;
end;

function CompareFilings(AStore: TLedgerStore; AYear: Integer): TTaxComparison;
var
  { by TFiling, of letting and of other business }
  Incomes: array[TFiling, Boolean] of Int64;
  Notes: TArray<string>;

  procedure Note(const AText: string);
  begin
    Notes := Notes + [AText];
  end;

begin
  Result := Default(TTaxComparison);
  Notes := nil;
  for var Filing := Low(TFiling) to High(TFiling) do
  begin
    Incomes[Filing, False] := 0;
    Incomes[Filing, True] := 0;
  end;
  Result.Plan := TaxPlanOf(AStore, AYear);
  var Ledgers := AStore.Ledgers;
  var Eligible := EligibilityOf(AStore, AYear);
  var DoubleEntry := not Eligible.Allowed;

  var AllNew := True;
  var Professional := False;
  var RatesKnown := True;
  var PriorRevenue: Int64 := 0;
  for var Ledger in Ledgers do
  begin
    var Letting := Ledger.IncomeType = 30;
    Professional := Professional or Ledger.Professional;
    if YearOf(AStore.BusinessOf(Ledger.BusinessId).OpenedOn) < AYear then
      AllNew := False;
    PriorRevenue := PriorRevenue + Max(AStore.RevenueOf(Ledger.Id, AYear - 1), 0);

    var Statement := IncomeStatementOf(AStore, Ledger.Id, AYear);
    var Revenue := Statement.Lines[14];
    Result.Revenue := Result.Revenue + Revenue;
    for var Filing in [fiBook, fiAccountant] do
      Incomes[Filing, Letting] := Incomes[Filing, Letting] + Statement.Lines[22];

    if not FindIndustry(Ledger.IndustryCode, var Rate) then
    begin
      RatesKnown := False;
      Note('"' + Ledger.Caption + '" 장부에 ' + (if Ledger.IndustryCode = '' then '업종코드가 없어' else
        '적힌 업종코드 ' + Ledger.IndustryCode + '의 경비율이 없어') + ' 경비율로는 계산하지 못합니다.');
      Continue;
    end;
    Result.SimpleRateText := if Length(Ledgers) > 1 then '' else RateText(Rate.Simple);
    Result.StandardRateText := if Length(Ledgers) > 1 then '' else RateText(Rate.Standard);
    if Length(Ledgers) = 1 then
      Note('업종코드 ' + Ledger.IndustryCode + ' ' + Rate.Caption + ', ' + IntToStr(RatesYear) + '년 귀속 경비율입니다.' +
        (if AYear = RatesYear then '' else ' ' + IntToStr(AYear) + '년 귀속 경비율과 다를 수 있습니다.'));

    { the simple rate; that of the part over 40 million is lower for one's own services }
    var Basic := if Rate.SimpleOver = 0 then Revenue else Min(Revenue, ServiceBasicRevenue);
    var SimpleIncome := Revenue - Portion(Basic, Rate.Simple) - Portion(Revenue - Basic, Rate.SimpleOver);
    Incomes[fiSimpleRate, Letting] := Incomes[fiSimpleRate, Letting] + SimpleIncome;

    { the standard rate: goods used, rent and wages by their evidence, the rest by the rate }
    var Stock := AStore.EffectiveInventory(Ledger.Id, AYear);
    var Goods := Stock.GoodsOpening - Stock.GoodsClosing + Stock.MaterialOpening - Stock.MaterialClosing;
    for var Code in ['goods', 'material'] do
      Goods := Goods + PaidFor(AStore, Ledger.Id, AYear, Code, True);
    var Major := Max(Goods, 0) + PaidFor(AStore, Ledger.Id, AYear, 'rent', True) +
      { wages are proved by their statements of payments, not by a slip }
      AStore.AccountTotal(Ledger.Id, AYear, 'salary') + AStore.AccountTotal(Ledger.Id, AYear, 'mfg_labor');
    for var Code in ['goods', 'material', 'rent'] do
      Result.WithoutEvidence := Result.WithoutEvidence + PaidFor(AStore, Ledger.Id, AYear, Code, False);
    Result.MajorExpenses := Result.MajorExpenses + Major;
    var ByRate := Portion(Revenue, Rate.Standard);
    if DoubleEntry then
      ByRate := ByRate div 2;
    var StandardIncome := Max(Revenue - Major - ByRate, 0);
    if AYear <= LastMultipleYear then
      StandardIncome := Min(StandardIncome, SimpleIncome * (if DoubleEntry then DoubleEntryMultiple else SimplifiedMultiple) div 10);
    Incomes[fiStandardRate, Letting] := Incomes[fiStandardRate, Letting] + StandardIncome;
  end;

  { who may file by the simple rate: article 143 (4) and (7) of the decree }
  if not RatesKnown then
  begin
    Result.Filings[fiSimpleRate].Barred := '업종코드 확인';
    Result.Filings[fiStandardRate].Barred := '업종코드 확인';
  end
  else if DoubleEntry or Professional or (Result.Revenue > 0) and not BelowLimits(AStore, AYear, False) then
    Result.Filings[fiSimpleRate].Barred := '대상 아님'
  else if Eligible.Undecided then
    Result.Filings[fiSimpleRate].Barred := '직전연도 확인'
  else if not AllNew and not BelowLimits(AStore, AYear - 1, True) then
    Result.Filings[fiSimpleRate].Barred := '대상 아님';
  if DoubleEntry then
    Result.Filings[fiBook].Barred := '대상 아님';

  { no penalty for a small or a new business: article 81-5 }
  var Penalty := not AllNew and (Eligible.Undecided or (PriorRevenue >= SmallRevenue)) or DoubleEntry;
  for var Filing := Low(TFiling) to High(TFiling) do
  begin
    var ByBook := Filing in [fiBook, fiAccountant];
    Settle(Result.Filings[Filing], Result.Plan, Incomes[Filing, True], Incomes[Filing, False], ByBook,
      (Filing = fiAccountant) and not DoubleEntry, Penalty and not ByBook);
    Result.Filings[Filing].Expenses := Result.Revenue - Result.Filings[Filing].Income;
    if (Filing = fiAccountant) or (Result.Filings[Filing].Barred <> '') then
      Continue;
    if not Result.HasCheapest or (Result.Filings[Filing].Total < Result.Filings[Result.Cheapest].Total) then
    begin
      Result.HasCheapest := True;
      Result.Cheapest := Filing;
    end;
  end;

  if DoubleEntry or Eligible.Undecided then
    Note(Eligible.Reason);
  if Penalty and RatesKnown then
    Note(if Eligible.Undecided then '가산세는 직전연도 수입금액이 4,800만원 이상일 때 붙습니다.' else
      '경비율로 신고하면 장부를 쓰지 않은 가산세가 붙습니다.');
  { article 80 (3): the books come first, a rate is for want of them }
  if Result.HasCheapest and (Result.Filings[Result.Cheapest].Income < Result.Filings[fiBook].Income) then
    Note('경비율은 장부와 증빙이 없을 때의 방법입니다. 장부의 소득보다 적게 신고하면 세무서가 장부로 다시 계산해 세금과 가산세를 더 물릴 수 있습니다.');
  Note('세무사 칸은 장부와 같은 소득으로 계산했습니다.');
  if Result.Filings[fiBook].Income < 0 then
    Note('결손금 ' + Won(-Result.Filings[fiBook].Income) + '원은 장부로 신고해야 다음 해로 넘길 수 있습니다.');
  if Result.HasCheapest then
    Result.FeeLimit := Result.Filings[Result.Cheapest].Total - Result.Filings[fiAccountant].Total;
  Result.Notes := Notes;
end;

{ the accountant against one of the ways without }
function AgainstAccountant(const AComparison: TTaxComparison; AFiling: TFiling): string;
begin
  var Limit := AComparison.Filings[AFiling].Total - AComparison.Filings[fiAccountant].Total;
  Result := FilingNames[AFiling] + '보다 ';
  if AComparison.Plan.Fee <> Unknown then
  begin
    var Gain := Limit - AComparison.Plan.Fee;
    Result := Result + '수수료까지 ' + (if Gain > 0 then Won(Gain) + '원 적습니다.' else if Gain < 0 then Won(-Gain) + '원 많습니다.' else
      '많지도 적지도 않습니다.');
  end
  else if Limit > 0 then
    Result := Result + '세금이 ' + Won(Limit) + '원 적어, 한 해 수수료가 그보다 적으면 유리합니다.'
  else
    Result := Result + '세금이 적지 않습니다.';
end;

{ the answer in two lines }
function VerdictOf(const AComparison: TTaxComparison): TArray<string>;
begin
  if not AComparison.HasCheapest then
    Exit(['직접 신고할 방법을 계산하지 못했습니다.']);
  Result := ['직접 신고: ' + FilingNames[AComparison.Cheapest] + ' ' + Won(AComparison.Filings[AComparison.Cheapest].Total) +
    '원이 가장 적습니다.'];
  var Against := '';
  if AComparison.Filings[fiBook].Barred = '' then
    Against := ' ' + AgainstAccountant(AComparison, fiBook);
  if (Against = '') or (AComparison.Cheapest <> fiBook) then
    Against := Against + ' ' + AgainstAccountant(AComparison, AComparison.Cheapest);
  Result := Result + ['세무사:' + Against];
end;

function ComparisonSheet(const AComparison: TTaxComparison; AYear: Integer): TSheet;
var
  Sheet: TSheet;

  { ABarred: also of a way that is not open }
  procedure Add(const ACaption: string; const AValues: array of string; AStyle: TRowStyle = rsNormal; ABarred: Boolean = False);
  begin
    var Cells: TArray<string> := [ACaption];
    for var Filing := Low(TFiling) to High(TFiling) do
      Cells := Cells + [if ABarred or (AComparison.Filings[Filing].Barred = '') then AValues[Ord(Filing)] else '-'];
    Sheet.AddRow(Cells, AStyle);
  end;

  procedure AddAmounts(const ACaption: string; const AAmounts: array of Int64; AStyle: TRowStyle = rsNormal);
  begin
    Add(ACaption, [Won(AAmounts[0]), Won(AAmounts[1]), Won(AAmounts[2]), Won(AAmounts[3])], AStyle);
  end;

begin
  Sheet := Default(TSheet);
  Sheet.Title := IntToStr(AYear) + '년 귀속 종합소득세 비교';
  Sheet.HeadLines := VerdictOf(AComparison);
  Sheet.FootLines := AComparison.Notes;
  Sheet.AddColumn('', 50);
  for var Filing := Low(TFiling) to High(TFiling) do
    Sheet.AddColumn(FilingNames[Filing], 36, caRight);

  var Simple := AComparison.Filings[fiSimpleRate];
  var Standard := AComparison.Filings[fiStandardRate];
  var Book := AComparison.Filings[fiBook];
  var Accountant := AComparison.Filings[fiAccountant];
  var Plan := AComparison.Plan;
  Add('신고할 수 있는지', [if Simple.Barred = '' then '가능' else Simple.Barred,
    if Standard.Barred = '' then '가능' else Standard.Barred, if Book.Barred = '' then '가능' else Book.Barred, '가능'],
    rsNormal, True);
  AddAmounts('총수입금액', [AComparison.Revenue, AComparison.Revenue, AComparison.Revenue, AComparison.Revenue]);
  if AComparison.SimpleRateText <> '' then
    Add('경비율', [AComparison.SimpleRateText, AComparison.StandardRateText, '', '']);
  Add('매입비용, 임차료, 인건비', ['', Won(AComparison.MajorExpenses), '', '']);
  if AComparison.WithoutEvidence > 0 then
    Add('증빙이 없어 뺀 금액', ['', Won(AComparison.WithoutEvidence), '', ''], rsMuted);
  AddAmounts('필요경비', [Simple.Expenses, Standard.Expenses, Book.Expenses, Accountant.Expenses]);
  AddAmounts('사업소득금액', [Simple.Income, Standard.Income, Book.Income, Accountant.Income], rsTotal);
  if Plan.OtherIncome > 0 then
    AddAmounts('다른 소득금액', [Plan.OtherIncome, Plan.OtherIncome, Plan.OtherIncome, Plan.OtherIncome]);
  if Plan.LossCarried > 0 then
    AddAmounts('이월결손금 공제', [Simple.LossUsed, Standard.LossUsed, Book.LossUsed, Accountant.LossUsed]);
  AddAmounts('소득공제', [Plan.Deductions, Plan.Deductions, Plan.Deductions, Plan.Deductions]);
  AddAmounts('과세표준', [Simple.TaxBase, Standard.TaxBase, Book.TaxBase, Accountant.TaxBase]);
  AddAmounts('산출세액', [Simple.Tax, Standard.Tax, Book.Tax, Accountant.Tax]);
  AddAmounts('세액공제', [Simple.Credit, Standard.Credit, Book.Credit, Accountant.Credit]);
  AddAmounts('무기장 가산세', [Simple.Penalty, Standard.Penalty, Book.Penalty, Accountant.Penalty]);
  AddAmounts('지방소득세', [Simple.LocalTax, Standard.LocalTax, Book.LocalTax, Accountant.LocalTax]);
  AddAmounts('세금 합계', [Simple.Total, Standard.Total, Book.Total, Accountant.Total], rsTotal);
  if Plan.Fee <> Unknown then
  begin
    AddAmounts('세무사 수수료', [0, 0, 0, Plan.Fee]);
    AddAmounts('세금과 수수료', [Simple.Total, Standard.Total, Book.Total, Accountant.Total + Plan.Fee], rsTotal);
  end;
  Result := Sheet;
end;

end.
