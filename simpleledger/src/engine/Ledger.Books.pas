unit Ledger.Books;

{ The books beside the ledger: of an account, of a partner, the profit by month and against the year before. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts;
{$ENDREGION}

const
  NoPartner = '(거래처 없음)';

{ one account with its sums by month, and the sum since the start of the year }
function AccountBook(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil, AAccountCode: string;
  ASubId: Int64 = 0; const ASubName: string = ''): TSheet;
{ what was sold to and bought from each }
function PartnerTotals(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TSheet;
function PartnerBook(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil, APartnerName: string): TSheet;
{ the names in the entries, NoPartner last }
function PartnerNames(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TArray<string>;
function ProfitByMonth(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
{ a year that goes on is compared up to AToday }
function YearComparison(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const AToday: string): TSheet;

implementation

{$REGION 'uses'}
uses
  Ledger.Reports;
{$ENDREGION}

function DayBefore(const ADay: string): string;
begin
  Result := DayText(DayValue(ADay) - 1);
end;

{ of the account, or only of the user's below it }
function AccountBook(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil, AAccountCode: string;
  ASubId: Int64; const ASubName: string): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '계정별 원장 - ' + (if ASubId <> 0 then ASubName else AccountOf(AAccountCode).Caption);
  AddLedgerHead(Result, AStore, ALedgerId, AFrom + ' ~ ' + AUntil);
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('거래내용', 46);
  Result.AddColumn('거래처', 32);
  Result.AddColumn('금액', 26, caRight);
  Result.AddColumn('부가세', 22, caRight);
  Result.AddColumn('누계', 28, caRight);
  Result.AddColumn('비고', 32);

  var Sum: Int64 := 0;
  var Count := 0;
  var Amount: Int64 := 0;
  var Vat: Int64 := 0;
  { of the year up to the period }
  var YearStart := FirstDay(YearOf(AFrom));
  if AFrom > YearStart then
  begin
    for var Entry in AStore.Entries(ALedgerId, YearStart, DayBefore(AFrom)) do
      if (Entry.AccountCode = AAccountCode) and ((ASubId = 0) or (Entry.SubId = ASubId)) then
        Sum := Sum + Entry.Amount;
    Result.AddRow(['', '앞에서 넘어온 누계', '', '', '', Won(Sum), ''], rsMuted);
  end;

  var MonthAmount: Int64 := 0;
  var MonthVat: Int64 := 0;
  var Month := '';
  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
  begin
    if (Entry.AccountCode <> AAccountCode) or ((ASubId <> 0) and (Entry.SubId <> ASubId)) then
      Continue;
    if (Month <> '') and (Copy(Entry.EntryDate, 1, 7) <> Month) then
    begin
      Result.AddRow([Month, '월계', '', Won(MonthAmount), Won(MonthVat), Won(Sum), ''], rsTotal);
      MonthAmount := 0;
      MonthVat := 0;
    end;
    { the sum of a year starts with it }
    if (Month <> '') and (Copy(Entry.EntryDate, 1, 4) <> Copy(Month, 1, 4)) then
      Sum := 0;
    Month := Copy(Entry.EntryDate, 1, 7);
    Sum := Sum + Entry.Amount;
    MonthAmount := MonthAmount + Entry.Amount;
    MonthVat := MonthVat + Entry.Vat;
    Amount := Amount + Entry.Amount;
    Vat := Vat + Entry.Vat;
    Inc(Count);
    Result.AddRow([Entry.EntryDate, Entry.Description, Entry.PartnerName, Won(Entry.Amount), WonOrBlank(Entry.Vat), Won(Sum),
      RemarkOf(Entry)], rsNormal, Entry.Id);
  end;
  if Month <> '' then
    Result.AddRow([Month, '월계', '', Won(MonthAmount), Won(MonthVat), Won(Sum), ''], rsTotal);
  Result.AddRow(['합계', IntToStr(Count) + '건', '', Won(Amount), Won(Vat), Won(Sum), ''], rsTotal);
end;

function PartnerOf(const AEntry: TEntry): string;
begin
  Result := if AEntry.PartnerName = '' then NoPartner else AEntry.PartnerName;
end;

{ an asset sold is a sale, an asset bought is a purchase }
function IsSale(const AEntry: TEntry): Boolean;
begin
  Result := AEntry.Kind in [ekIncome, ekAssetSell];
end;

function PartnerNames(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TArray<string>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT DISTINCT partner_name FROM entry WHERE ledger_id = :ledger ' +
    'AND entry_date BETWEEN :first AND :last AND account_code <> :depreciation ORDER BY partner_name = :blank, partner_name',
    ['ledger', ALedgerId, 'first', AFrom, 'last', AUntil, 'depreciation', DepreciationAccount, 'blank', '']);
  while not Query.Eof do
  begin
    Result := Result + [if Query.Fields[0].AsString = '' then NoPartner else Query.Fields[0].AsString];
    Query.Next;
  end;
end;

function PartnerTotals(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '거래처별 집계표';
  AddLedgerHead(Result, AStore, ALedgerId, AFrom + ' ~ ' + AUntil);
  Result.AddColumn('거래처', 50);
  for var Group in ['매출', '매입'] do
  begin
    Result.AddColumn('건수', 14, caRight, Group);
    Result.AddColumn('금액', 28, caRight, Group);
    Result.AddColumn('부가세', 24, caRight, Group);
  end;

  { of a name: count, amount and tax of the sales, then of the purchases }
  var Names := PartnerNames(AStore, ALedgerId, AFrom, AUntil);
  var Sums: TArray<TArray<Int64>>;
  SetLength(Sums, Length(Names) + 1);
  for var I := 0 to High(Sums) do
    Sums[I] := [0, 0, 0, 0, 0, 0];
  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
  begin
    if Entry.AccountCode = DepreciationAccount then
      Continue;
    var Place := if IsSale(Entry) then 0 else 3;
    for var I := 0 to High(Sums) do
      if (I = High(Sums)) or (Names[I] = PartnerOf(Entry)) then
      begin
        Inc(Sums[I][Place]);
        Sums[I][Place + 1] := Sums[I][Place + 1] + Entry.Amount;
        Sums[I][Place + 2] := Sums[I][Place + 2] + Entry.Vat;
      end;
  end;
  for var I := 0 to High(Sums) do
  begin
    var Cells: TArray<string> := [if I = High(Sums) then '합계' else Names[I]];
    for var J := 0 to 5 do
      Cells := Cells + [WonOrBlank(Sums[I][J])];
    Result.AddRow(Cells, if I = High(Sums) then rsTotal else rsNormal);
    if I < High(Sums) then
      Result.Rows[I].Drill := 'partner:' + Names[I];
  end;
end;

function PartnerBook(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil, APartnerName: string): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '거래처별 원장 - ' + APartnerName;
  AddLedgerHead(Result, AStore, ALedgerId, AFrom + ' ~ ' + AUntil);
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('계정과목', 28);
  Result.AddColumn('거래내용', 44);
  for var Group in ['매출(부가세 포함)', '매입(부가세 포함)'] do
  begin
    Result.AddColumn('금액', 26, caRight, Group);
    Result.AddColumn('누계', 26, caRight, Group);
  end;
  Result.AddColumn('비고', 32);

  var Sold: Int64 := 0;
  var Bought: Int64 := 0;
  var Count := 0;
  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
  begin
    if (Entry.AccountCode = DepreciationAccount) or (PartnerOf(Entry) <> APartnerName) then
      Continue;
    Inc(Count);
    var Paid := Entry.Amount + Entry.Vat;
    var Sale := IsSale(Entry);
    if Sale then
      Sold := Sold + Paid
    else
      Bought := Bought + Paid;
    Result.AddRow([Entry.EntryDate, Entry.AccountCaption, Entry.Description, if Sale then Won(Paid) else '',
      if Sale then Won(Sold) else '', if Sale then '' else Won(Paid), if Sale then '' else Won(Bought), RemarkOf(Entry)],
      rsNormal, Entry.Id);
  end;
  Result.AddRow(['합계', '', IntToStr(Count) + '건', Won(Sold), '', Won(Bought), '', ''], rsTotal);
end;

type
  { by month; [0] the whole }
  TMonths = array[0..12] of Int64;

{ the amounts of the accounts in the days; one of the notice has those below it in its sum }
function SumsOf(AStore: TLedgerStore; ALedgerId: Int64; const AAccounts: TArray<TAccountChoice>;
  const AFrom, AUntil: string): TArray<TMonths>;
begin
  SetLength(Result, Length(AAccounts));
  for var I := 0 to High(Result) do
    for var J := 0 to 12 do
      Result[I][J] := 0;
  var Query := autofree AStore.Open('SELECT account_code, COALESCE(sub_id, 0) AS sub_ref, ' +
    'CAST(substr(entry_date, 6, 2) AS INTEGER) AS month, SUM(amount) FROM entry ' +
    'WHERE ledger_id = :ledger AND entry_date BETWEEN :first AND :last GROUP BY account_code, sub_ref, month',
    ['ledger', ALedgerId, 'first', AFrom, 'last', AUntil]);
  while not Query.Eof do
  begin
    var Month := Query.Fields[2].AsInteger;
    var Amount := Query.Fields[3].AsLargeInt;
    for var I := 0 to High(AAccounts) do
      if (AAccounts[I].AccountCode = Query.Fields[0].AsString) and
        ((AAccounts[I].SubId = 0) or (AAccounts[I].SubId = Query.Fields[1].AsLargeInt)) then
      begin
        Result[I][Month] := Result[I][Month] + Amount;
        Result[I][0] := Result[I][0] + Amount;
      end;
    Query.Next;
  end;
end;

{ as a line of a table, and where it leads }
function LineCaption(const AAccount: TAccountChoice): string;
begin
  Result := if AAccount.SubId = 0 then AAccount.Caption else PartMark + AAccount.SubName;
end;

function LineDrill(const AAccount: TAccountChoice): string;
begin
  Result := 'account:' + AAccount.AccountCode;
  if AAccount.SubId <> 0 then
    Result := Result + '/' + IntToStr(AAccount.SubId) + '/' + AAccount.SubName;
end;

function ProfitByMonth(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
var
  Sheet: TSheet;

  procedure Add(const ACaption: string; const AMonths: TMonths; AStyle: TRowStyle; const ADrill: string);
  begin
    var Cells: TArray<string> := [ACaption];
    for var I := 1 to 12 do
      Cells := Cells + [WonOrBlank(AMonths[I])];
    Sheet.AddRow(Cells + [Won(AMonths[0])], AStyle);
    Sheet.Rows[High(Sheet.Rows)].Drill := ADrill;
  end;

begin
  Sheet := Default(TSheet);
  Sheet.Title := '월별 손익표';
  Sheet.Landscape := True;
  AddLedgerHead(Sheet, AStore, ALedgerId, FirstDay(AYear) + ' ~ ' + LastDay(AYear));
  Sheet.AddColumn('계정과목', 28);
  for var I := 1 to 12 do
  begin
    Sheet.AddColumn(IntToStr(I) + '월', 21, caRight);
    Sheet.Columns[I].Drill := 'period:' + IntToStr(I);
  end;
  Sheet.AddColumn('합계', 25, caRight);
  Sheet.Columns[13].Drill := 'period:0';

  var Shown := EveryAccount(AStore);
  var Sums := SumsOf(AStore, ALedgerId, Shown, FirstDay(AYear), LastDay(AYear));
  var Profit: TMonths;
  for var I := 0 to 12 do
    Profit[I] := 0;
  for var Kind in [ekIncome, ekExpense] do
  begin
    var Whole: TMonths;
    for var I := 0 to 12 do
      Whole[I] := 0;
    for var I := 0 to High(Shown) do
    begin
      if Shown[I].Kind <> Kind then
        Continue;
      var Used := False;
      for var J := 0 to 12 do
      begin
        Used := Used or (Sums[I][J] <> 0);
        { a part is in the sum of the line above it }
        if Shown[I].SubId <> 0 then
          Continue;
        Whole[J] := Whole[J] + Sums[I][J];
        Profit[J] := Profit[J] + (if Kind = ekIncome then Sums[I][J] else -Sums[I][J]);
      end;
      if Used then
        Add(LineCaption(Shown[I]), Sums[I], if Shown[I].SubId = 0 then rsNormal else rsMuted, LineDrill(Shown[I]));
    end;
    Add(if Kind = ekIncome then '수입 합계' else '비용 합계', Whole, rsTotal, 'kinds:' + IntToStr(Ord(Kind)));
  end;
  Add('이익', Profit, rsTotal, '');
  Sheet.FootLines := ['장부에 적은 금액입니다. 재고 증감과 세무조정은 들어 있지 않아 신고서식의 소득금액과 다를 수 있습니다.'];
  Result := Sheet;
end;

function YearComparison(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; const AToday: string): TSheet;
var
  Sheet: TSheet;

  procedure Add(const ACaption: string; ANow, ABefore: Int64; AStyle: TRowStyle; const ADrill: string);
  begin
    var Change := '';
    if ABefore <> 0 then
    begin
      var Tenths := Round((ANow - ABefore) * 1000 / Abs(ABefore));
      Change := (if Tenths < 0 then '△' else '') + FormatFloat('#,##0.0', Abs(Tenths) / 10) + '%';
    end;
    Sheet.AddRow([ACaption, Won(ANow), Won(ABefore), Won(ANow - ABefore), Change], AStyle);
    Sheet.Rows[High(Sheet.Rows)].Drill := ADrill;
  end;

begin
  { the same days of both years: 29 February is compared with the 28th }
  var Last := if YearOf(AToday) = AYear then AToday else LastDay(AYear);
  var LastBefore := IntToStr(AYear - 1) + (if Copy(Last, 5, 6) = '-02-29' then '-02-28' else Copy(Last, 5, 6));
  Sheet := Default(TSheet);
  Sheet.Title := '작년 대비표';
  AddLedgerHead(Sheet, AStore, ALedgerId, FirstDay(AYear) + ' ~ ' + Last);
  Sheet.HeadLines := Sheet.HeadLines + ['견준 기간: ' + FirstDay(AYear - 1) + ' ~ ' + LastBefore];
  Sheet.AddColumn('계정과목', 40);
  Sheet.AddColumn(IntToStr(AYear) + '년', 32, caRight);
  Sheet.AddColumn(IntToStr(AYear - 1) + '년', 32, caRight);
  Sheet.AddColumn('증감', 32, caRight);
  Sheet.AddColumn('증감률', 22, caRight);
  for var I := 0 to 4 do
    Sheet.Columns[I].Drill := if I = 2 then 'days:' + FirstDay(AYear - 1) + '~' + LastBefore else
      'days:' + FirstDay(AYear) + '~' + Last;

  var Shown := EveryAccount(AStore);
  var Now := SumsOf(AStore, ALedgerId, Shown, FirstDay(AYear), Last);
  var Before := SumsOf(AStore, ALedgerId, Shown, FirstDay(AYear - 1), LastBefore);
  var Profit: Int64 := 0;
  var ProfitBefore: Int64 := 0;
  for var Kind in [ekIncome, ekExpense] do
  begin
    var Whole: Int64 := 0;
    var WholeBefore: Int64 := 0;
    for var I := 0 to High(Shown) do
    begin
      if (Shown[I].Kind <> Kind) or ((Now[I][0] = 0) and (Before[I][0] = 0)) then
        Continue;
      Add(LineCaption(Shown[I]), Now[I][0], Before[I][0], if Shown[I].SubId = 0 then rsNormal else rsMuted,
        LineDrill(Shown[I]));
      if Shown[I].SubId <> 0 then
        Continue;
      Whole := Whole + Now[I][0];
      WholeBefore := WholeBefore + Before[I][0];
    end;
    Add(if Kind = ekIncome then '수입 합계' else '비용 합계', Whole, WholeBefore, rsTotal, 'kinds:' + IntToStr(Ord(Kind)));
    Profit := Profit + (if Kind = ekIncome then Whole else -Whole);
    ProfitBefore := ProfitBefore + (if Kind = ekIncome then WholeBefore else -WholeBefore);
  end;
  Add('이익', Profit, ProfitBefore, rsTotal, '');
  Result := Sheet;
end;

end.
