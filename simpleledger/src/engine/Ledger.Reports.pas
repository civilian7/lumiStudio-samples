unit Ledger.Reports;

{ The book, the summaries and the forms of the income tax return, each as a sheet. The numbers of the forms are of forms
  74 and its annex of the Income Tax Act's rules, and of the depreciation statements 20(1), 20(2) and 20(4). }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  { the annex: statement of gross income and necessary expenses, lines 11 to 41 }
  TExpenseStatement = record
    Lines: array[11..41] of Int64;
  end;

  { form 74: lines 11 to 22 }
  TIncomeStatement = record
    Lines: array[11..22] of Int64;
  end;

{ the book itself, as the notice draws it, with the stock lines }
function LedgerSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TSheet; overload;
{ some of its entries, and their sums; AWithFiles adds a column for the screen that the notice does not have }
function LedgerSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string; const AFilter: TEntryFilter;
  AWithFiles: Boolean): TSheet; overload;
{ one kind of dealings; '' every account of the kind }
function AccountSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string; AKind: TEntryKind;
  const AAccountCode: string): TSheet;
{ by month, quarter, half and year }
function PeriodSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
{ value-added tax by half year and evidence }
function VatSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
function AssetSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
function PartnerSheet(AStore: TLedgerStore): TSheet;
{ paid over 30,000 won without legal evidence }
function ReceiptSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;

function ExpenseStatementOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TExpenseStatement;
function IncomeStatementOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TIncomeStatement;
{ every ledger in a column, letting first, with the sum of a kind of income that has more than one }
function ExpenseStatementSheet(AStore: TLedgerStore; AYear: Integer): TSheet;
function IncomeStatementSheet(AStore: TLedgerStore; AYear: Integer): TSheet;
{ no columns when no asset is written off by the method }
function DepreciationSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; AMethod: TDepreciationMethod): TSheet;
function DepreciationSummarySheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;

{ the 8th column: evidence, payment and what else was noted }
function RemarkOf(const AEntry: TEntry): string;
{ the name of the shop, its number and the period }
procedure AddLedgerHead(var ASheet: TSheet; AStore: TLedgerStore; ALedgerId: Int64; const APeriod: string);

implementation

{$REGION 'uses'}
uses
  System.Generics.Collections,
  Ledger.Attachments,
  Ledger.Depreciation;
{$ENDREGION}

function RemarkOf(const AEntry: TEntry): string;

  procedure Add(const AText: string);
  begin
    if AText <> '' then
      Result := Result + (if Result = '' then '' else ', ') + AText;
  end;

begin
  Result := '';
  if AEntry.AccountCode <> DepreciationAccount then
  begin
    Add(EvidenceMarks[AEntry.Evidence]);
    { a card slip says how it was paid }
    if not ((AEntry.Evidence = evCard) and (AEntry.Payment = pyCard)) and
      { scrapped: nobody paid }
      not ((AEntry.Kind = ekAssetSell) and (AEntry.Amount = 0)) then
      Add(PaymentNames[AEntry.Payment]);
  end;
  if AEntry.SalesCount > 0 then
    Add('1일 합계 ' + IntToStr(AEntry.SalesCount) + '건');
  Add(AEntry.Memo);
end;

procedure AddHead(var ASheet: TSheet; AStore: TLedgerStore; ALedgerId: Int64; const APeriod: string);
begin
  var Ledger := AStore.LedgerOf(ALedgerId);
  var Business := AStore.BusinessOf(Ledger.BusinessId);
  ASheet.HeadLines := ['상호: ' + Ledger.Caption + '    사업자등록번호: ' + RegNoText(Business.RegNo) + '    기간: ' + APeriod];
end;

function YearPeriod(AYear: Integer): string;
begin
  Result := FirstDay(AYear) + ' ~ ' + LastDay(AYear);
end;

{ the line of the head that every sheet of a ledger has }
procedure AddLedgerHead(var ASheet: TSheet; AStore: TLedgerStore; ALedgerId: Int64; const APeriod: string);
begin
  AddHead(ASheet, AStore, ALedgerId, APeriod);
end;

{ all but the files, which are counted for many entries at once }
function IsWanted(const AEntry: TEntry; const AFilter: TEntryFilter): Boolean;
begin
  var Paid := Abs(AEntry.Amount + AEntry.Vat);
  if ((AFilter.Kinds <> []) and not (AEntry.Kind in AFilter.Kinds)) or
    ((AFilter.AccountCode <> '') and (AEntry.AccountCode <> AFilter.AccountCode)) or
    ((AFilter.SubId <> 0) and (AEntry.SubId <> AFilter.SubId)) or
    ((AFilter.Evidence >= 0) and ((Ord(AEntry.Evidence) <> AFilter.Evidence) or (AEntry.AccountCode = DepreciationAccount))) or
    ((AFilter.Payment >= 0) and (Ord(AEntry.Payment) <> AFilter.Payment)) or
    ((AFilter.PartnerName <> '') and
      (Pos(AnsiLowerCase(AFilter.PartnerName), AnsiLowerCase(AEntry.PartnerName)) = 0)) or
    ((AFilter.LowAmount <> Unknown) and (Paid < AFilter.LowAmount)) or
    ((AFilter.HighAmount <> Unknown) and (Paid > AFilter.HighAmount)) or
    (AFilter.WithoutFile and (AEntry.AccountCode = DepreciationAccount)) then
    Exit(False);
  if AFilter.Words = '' then
    Exit(True);
  var Line := string.Join(#9, [AEntry.EntryDate, AEntry.AccountCaption, AEntry.Description, AEntry.PartnerName,
    Won(AEntry.Amount), Won(AEntry.Vat), RemarkOf(AEntry)]);
  Result := Pos(AnsiLowerCase(AFilter.Words), AnsiLowerCase(Line)) > 0;
end;

{ what an entry adds to its columns; an asset that leaves is below zero, a scrapped one by what was left of it }
function BookedAmount(AStore: TLedgerStore; const AEntry: TEntry): Int64;
begin
  if AEntry.Kind <> ekAssetSell then
    Result := AEntry.Amount
  else if (AEntry.Amount = 0) and (AEntry.AssetId <> 0) then
    Result := -AStore.AssetYear(AStore.AssetOf(AEntry.AssetId), YearOf(AEntry.EntryDate)).BookValue
  else
    Result := -AEntry.Amount;
end;

function LedgerSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TSheet;
begin
  Result := LedgerSheet(AStore, ALedgerId, AFrom, AUntil, TEntryFilter.Everything, False);
end;

function LedgerSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string; const AFilter: TEntryFilter;
  AWithFiles: Boolean): TSheet;
var
  Totals: array[0..5] of Int64;
  Sheet: TSheet;

  procedure AddStock(const ADay, AAccount, AText: string; AAmount: Int64);
  begin
    if AAmount <> Unknown then
      Sheet.AddRow([ADay, AAccount, AText, '', '', '', '', '', '', '', Won(AAmount)], rsMuted);
  end;

begin
  Sheet := Default(TSheet);
  Sheet.Title := '간편장부';
  Sheet.Landscape := True;
  AddHead(Sheet, AStore, ALedgerId, AFrom + ' ~ ' + AUntil);
  Sheet.AddColumn('① 일자', 22, caCenter);
  Sheet.AddColumn('② 계정과목', 28);
  Sheet.AddColumn('③ 거래내용', 44);
  Sheet.AddColumn('④ 거래처', 32);
  for var Group in ['⑤ 수입(매출)', '⑥ 비용(원가관련 매입포함)', '⑦ 사업용 유형자산 및 무형자산 증감(매매)'] do
  begin
    Sheet.AddColumn('금액', 26, caRight, Group);
    Sheet.AddColumn('부가세', 23, caRight, Group);
  end;
  Sheet.AddColumn('⑧ 비고', if AWithFiles then 25 else 38);
  if AWithFiles then
    Sheet.AddColumn('첨부', 13, caCenter);
  var Whole := AFilter.IsEverything and (AFilter.Words = '');
  if not Whole and (AFilter.Caption <> '') then
    Sheet.HeadLines := Sheet.HeadLines + ['조건: ' + AFilter.Caption];
  var Files := autofree AttachmentCounts(AStore, ALedgerId, AFrom, AUntil);
  for var I := 0 to 5 do
    Totals[I] := 0;

  { the notice wants the stock on the first and the last day of the year }
  var FirstStock := AStore.InventoryOf(ALedgerId, YearOf(AFrom));
  if Whole and (AFrom = FirstDay(YearOf(AFrom))) then
  begin
    AddStock(AFrom, '상품', '기초재고', FirstStock.GoodsOpening);
    AddStock(AFrom, '원재료', '기초재고', FirstStock.MaterialOpening);
  end;

  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
  begin
    var FileCount := 0;
    Files.TryGetValue(Entry.Id, FileCount);
    if not IsWanted(Entry, AFilter) or (AFilter.WithoutFile and (FileCount > 0)) then
      Continue;
    var Cells: array[0..5] of string;
    for var I := 0 to 5 do
      Cells[I] := '';
    var Place := case Entry.Kind of
      ekIncome: 0;
      ekExpense: 2;
    else 4;
    var Sign := if Entry.Kind = ekAssetSell then -1 else 1;
    var Amount := BookedAmount(AStore, Entry);
    Cells[Place] := Won(Amount);
    Cells[Place + 1] := WonOrBlank(Entry.Vat * Sign);
    if (Entry.Kind = ekAssetSell) and (Amount = 0) then
      Cells[Place] := '△0';
    Totals[Place] := Totals[Place] + Amount;
    Totals[Place + 1] := Totals[Place + 1] + Entry.Vat * Sign;

    Sheet.AddRow([Entry.EntryDate, Entry.AccountCaption, Entry.Description, Entry.PartnerName, Cells[0],
      Cells[1], Cells[2], Cells[3], Cells[4], Cells[5], RemarkOf(Entry), if FileCount = 0 then '' else IntToStr(FileCount)], rsNormal, Entry.Id);
  end;

  if Whole and (AUntil = LastDay(YearOf(AUntil))) then
  begin
    var LastStock := AStore.InventoryOf(ALedgerId, YearOf(AUntil));
    AddStock(AUntil, '상품', '기말재고', LastStock.GoodsClosing);
    AddStock(AUntil, '원재료', '기말재고', LastStock.MaterialClosing);
  end;
  Sheet.AddRow(['합계', '', '', '', Won(Totals[0]), Won(Totals[1]), Won(Totals[2]), Won(Totals[3]), Won(Totals[4]),
    Won(Totals[5]), ''], rsTotal);
  Result := Sheet;
end;

function AccountSheet(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string; AKind: TEntryKind;
  const AAccountCode: string): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '거래유형별 현황 - ' + (if AAccountCode = '' then EntryKindNames[AKind] else AccountOf(AAccountCode).Caption);
  AddHead(Result, AStore, ALedgerId, AFrom + ' ~ ' + AUntil);
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('계정과목', 28);
  Result.AddColumn('거래내용', 46);
  Result.AddColumn('거래처', 32);
  Result.AddColumn('금액', 26, caRight);
  Result.AddColumn('부가세', 23, caRight);
  Result.AddColumn('비고', 32);

  var Amount: Int64 := 0;
  var Vat: Int64 := 0;
  var Count := 0;
  for var Entry in AStore.Entries(ALedgerId, AFrom, AUntil) do
    if (Entry.Kind = AKind) and ((AAccountCode = '') or (Entry.AccountCode = AAccountCode)) then
    begin
      Result.AddRow([Entry.EntryDate, Entry.AccountCaption, Entry.Description, Entry.PartnerName,
        Won(Entry.Amount), WonOrBlank(Entry.Vat), RemarkOf(Entry)], rsNormal, Entry.Id);
      Amount := Amount + Entry.Amount;
      Vat := Vat + Entry.Vat;
      Inc(Count);
    end;
  Result.AddRow(['합계', '', IntToStr(Count) + '건', '', Won(Amount), Won(Vat), ''], rsTotal);
end;

function PeriodSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
type
  TAmounts = array of Int64;
begin
  Result := Default(TSheet);
  Result.Title := '유형별·기간별 집계표';
  Result.Landscape := True;
  AddHead(Result, AStore, ALedgerId, YearPeriod(AYear));

  var Used: TArray<TAccount> := nil;
  for var Account in Accounts do
    if AStore.AccountTotal(ALedgerId, AYear, Account.Code) <> 0 then
      Used := Used + [Account];

  Result.AddColumn('기간', 24, caCenter);
  for var Group in ['수입', '비용', '사업용 자산 증감'] do
  begin
    Result.AddColumn('금액', 26, caRight, Group);
    Result.AddColumn('부가세', 23, caRight, Group);
  end;
  for var I := 1 to 6 do
    Result.Columns[I].Drill := case (I - 1) div 2 of
      0: 'kinds:0';
      1: 'kinds:1';
    else 'kinds:23';
  for var Account in Used do
    if Account.Kind in [ekIncome, ekExpense] then
    begin
      Result.AddColumn(Account.Caption, 25, caRight, if Account.Kind = ekIncome then '수입금액' else '비용');
      Result.Columns[High(Result.Columns)].Drill := 'account:' + Account.Code;
    end;

  { a month a row; the sums of the quarters, halves and the year are added up from them }
  var Width := Length(Result.Columns);
  var Months: array[1..12] of TAmounts;
  for var I := 1 to 12 do
  begin
    SetLength(Months[I], Width);
    for var J := 0 to Width - 1 do
      Months[I][J] := 0;
  end;
  for var Entry in AStore.Entries(ALedgerId, FirstDay(AYear), LastDay(AYear)) do
  begin
    var Month := MonthOf(Entry.EntryDate);
    var Place := case Entry.Kind of
      ekIncome: 1;
      ekExpense: 3;
    else 5;
    var Sign := if Entry.Kind = ekAssetSell then -1 else 1;
    Months[Month][Place] := Months[Month][Place] + BookedAmount(AStore, Entry);
    Months[Month][Place + 1] := Months[Month][Place + 1] + Entry.Vat * Sign;
    var Column := 7;
    for var Account in Used do
      if Account.Kind in [ekIncome, ekExpense] then
      begin
        if Account.Code = Entry.AccountCode then
          Months[Month][Column] := Months[Month][Column] + Entry.Amount;
        Inc(Column);
      end;
  end;

  for var I := 1 to 12 do
    for var J in [1, 3, 6, 12] do
      if I mod J = 0 then
      begin
        var Cells: TArray<string>;
        SetLength(Cells, Width);
        Cells[0] := case J of
          1: IntToStr(I) + '월';
          3: IntToStr(I div 3) + '분기 합계';
          6: if I = 6 then '상반기 합계' else '하반기 합계';
        else '연 합계';
        for var K := 1 to Width - 1 do
        begin
          var Sum: Int64 := 0;
          for var Month := I - J + 1 to I do
            Sum := Sum + Months[Month][K];
          Cells[K] := WonOrBlank(Sum);
        end;
        Result.AddRow(Cells, if J = 1 then rsNormal else rsTotal);
        Result.Rows[High(Result.Rows)].Drill := 'period:' + IntToStr(case J of
          1: I;
          3: 12 + I div 3;
          6: 16 + I div 6;
        else 0);
      end;
end;

function VatSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '부가가치세 집계표';
  AddHead(Result, AStore, ALedgerId, YearPeriod(AYear));
  Result.AddColumn('과세기간', 26, caCenter);
  Result.AddColumn('구분', 30);
  Result.AddColumn('증빙', 30);
  Result.AddColumn('건수', 18, caRight);
  Result.AddColumn('금액', 32, caRight);
  Result.AddColumn('부가세', 28, caRight);
  Result.MergedColumns := 2;

  for var Half := 1 to 2 do
  begin
    var First := Format('%.4d-%.2d-01', [AYear, Half * 6 - 5]);
    var Last := if Half = 1 then Format('%.4d-06-30', [AYear]) else LastDay(AYear);
    var Payable: Int64 := 0;
    for var Side := 0 to 1 do
    begin
      var Sales := Side = 0;
      { an asset sold is a sale, an asset bought is a purchase }
      var Query := autofree AStore.Open('''
        SELECT evidence, COUNT(*) AS entries, SUM(amount) AS amount, SUM(vat) AS vat FROM entry
        WHERE ledger_id = :ledger AND entry_date BETWEEN :first AND :last AND kind IN (:kind1, :kind2)
          AND account_code <> 'depreciation'
        GROUP BY evidence ORDER BY evidence
        ''', ['ledger', ALedgerId, 'first', First, 'last', Last, 'kind1', if Sales then Ord(ekIncome) else Ord(ekExpense),
        'kind2', if Sales then Ord(ekAssetSell) else Ord(ekAssetBuy)]);
      while not Query.Eof do
      begin
        var Vat := Query.Fields[3].AsLargeInt;
        Result.AddRow([IntToStr(Half) + '기', if Sales then '매출' else '매입',
          EvidenceNames[TEvidence(Query.Fields[0].AsInteger)], Query.Fields[1].AsString, Won(Query.Fields[2].AsLargeInt),
          Won(Vat)]);
        Result.Rows[High(Result.Rows)].Drill := 'period:' + IntToStr(16 + Half) + '|kinds:' + (if Sales then '03' else '12') +
          '|evidence:' + Query.Fields[0].AsString;
        Payable := Payable + (if Sales then Vat else -Vat);
        Query.Next;
      end;
    end;
    Result.AddRow([IntToStr(Half) + '기', '매출세액 - 매입세액', '', '', '', Won(Payable)], rsTotal);
  end;
end;

function AssetSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '사업용 자산대장';
  Result.Landscape := True;
  AddHead(Result, AStore, ALedgerId, YearPeriod(AYear));
  Result.AddColumn('자산종류', 24);
  Result.AddColumn('자산명', 30);
  Result.AddColumn('취득일', 22, caCenter);
  Result.AddColumn('취득금액', 24, caRight);
  Result.AddColumn('처분일', 22, caCenter);
  Result.AddColumn('처분금액', 20, caRight);
  Result.AddColumn('상각방법', 17, caCenter);
  Result.AddColumn('내용연수', 16, caRight);
  Result.AddColumn('상각률', 15, caRight);
  Result.AddColumn('전기말 누계액', 24, caRight, '감가상각');
  Result.AddColumn('당기 한도액', 23, caRight, '감가상각');
  Result.AddColumn('당기 상각비', 23, caRight, '감가상각');
  Result.AddColumn('누계액', 24, caRight, '감가상각');
  Result.AddColumn('장부가액', 24, caRight);

  var Sums: array[0..5] of Int64;
  for var I := 0 to 5 do
    Sums[I] := 0;
  for var Item in AStore.AssetYears(ALedgerId, AYear) do
  begin
    { sold in a later year: this year does not know it yet }
    var Sold := (Item.Asset.DisposedOn <> '') and (YearOf(Item.Asset.DisposedOn) = AYear);
    var Depreciates := Item.Asset.Method <> dmNone;
    Result.AddRow([AssetKindNames[Item.Asset.Kind], Item.Asset.AssetName, Item.Asset.AcquiredOn, Won(Item.Cost),
      if Sold then Item.Asset.DisposedOn else '', if Sold then Won(Item.Asset.DisposedAmount) else '',
      MethodNames[Item.Asset.Method], if Depreciates then IntToStr(Item.Asset.LifeYears) + '년' else '',
      if Depreciates then Format('0.%.3d', [DepreciationRate(Item.Asset.Method, Item.Asset.LifeYears)]) else '',
      Won(Item.AccumulatedBefore), Won(Item.WriteOff.Limit), Won(Item.Amount), Won(Item.Accumulated), Won(Item.BookValue)],
      rsNormal, Item.Asset.Id);
    Sums[0] := Sums[0] + Item.Cost;
    Sums[1] := Sums[1] + Item.AccumulatedBefore;
    Sums[2] := Sums[2] + Item.WriteOff.Limit;
    Sums[3] := Sums[3] + Item.Amount;
    Sums[4] := Sums[4] + Item.Accumulated;
    Sums[5] := Sums[5] + Item.BookValue;
  end;
  Result.AddRow(['합계', '', '', Won(Sums[0]), '', '', '', '', '', Won(Sums[1]), Won(Sums[2]), Won(Sums[3]), Won(Sums[4]),
    Won(Sums[5])], rsTotal);
end;

function PartnerSheet(AStore: TLedgerStore): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '거래처 목록';
  Result.AddColumn('상호', 70);
  Result.AddColumn('사업자등록번호', 40, caCenter);
  for var Partner in AStore.Partners do
    Result.AddRow([Partner.PartnerName, RegNoText(Partner.RegNo)], rsNormal, Partner.Id);
end;

function ReceiptSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '3만원 초과 거래 중 법정 지출증빙이 없는 거래';
  AddHead(Result, AStore, ALedgerId, YearPeriod(AYear));
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('상호', 38);
  Result.AddColumn('사업자등록번호', 32, caCenter);
  Result.AddColumn('계정과목', 30);
  Result.AddColumn('거래내용', 46);
  Result.AddColumn('금액(부가세 포함)', 32, caRight);

  var Sum: Int64 := 0;
  for var Entry in AStore.Entries(ALedgerId, FirstDay(AYear), LastDay(AYear)) do
    if (Entry.Kind in [ekExpense, ekAssetBuy]) and AccountOf(Entry.AccountCode).NeedsEvidence and
      (Entry.Evidence in [evReceipt, evNone]) and (Entry.Amount + Entry.Vat > 30000) then
    begin
      var RegNo := autofree AStore.Open('SELECT reg_no FROM partner WHERE name = :name', ['name', Entry.PartnerName]);
      Result.AddRow([Entry.EntryDate, Entry.PartnerName, if RegNo.IsEmpty then '' else RegNoText(RegNo.Fields[0].AsString),
        Entry.AccountCaption, Entry.Description, Won(Entry.Amount + Entry.Vat)], rsNormal, Entry.Id);
      Sum := Sum + Entry.Amount + Entry.Vat;
    end;
  Result.AddRow(['합계', '', '', '', IntToStr(Length(Result.Rows)) + '건', Won(Sum)], rsTotal);
  Result.FootLines := ['영수증수취명세서를 적을 때 씁니다. 농어민과의 직거래처럼 증빙 수취 의무가 없는 거래는 빼고 적습니다.'];
end;

{ the forms }

function ExpenseStatementOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TExpenseStatement;
begin
  for var I := Low(Result.Lines) to High(Result.Lines) do
    Result.Lines[I] := 0;
  for var Account in Accounts do
    if Account.FormLine <> 0 then
      Result.Lines[Account.FormLine] := AStore.AccountTotal(ALedgerId, AYear, Account.Code);
  Result.Lines[13] := Result.Lines[11] + Result.Lines[12];

  var Stock := AStore.EffectiveInventory(ALedgerId, AYear);
  Result.Lines[18] := Stock.MaterialOpening;
  Result.Lines[20] := Stock.MaterialClosing;
  Result.Lines[21] := Result.Lines[18] + Result.Lines[19] - Result.Lines[20];
  Result.Lines[24] := Result.Lines[21] + Result.Lines[22] + Result.Lines[23];

  { goods bought, and for a maker what the goods cost to make }
  Result.Lines[14] := Stock.GoodsOpening;
  Result.Lines[15] := Result.Lines[15] + Result.Lines[24];
  Result.Lines[16] := Stock.GoodsClosing;
  Result.Lines[17] := Result.Lines[14] + Result.Lines[15] - Result.Lines[16];

  for var I := 25 to 39 do
    Result.Lines[40] := Result.Lines[40] + Result.Lines[I];
  Result.Lines[41] := Result.Lines[17] + Result.Lines[40];
end;

{ from the lines the user or the annex gives, those that are reckoned }
procedure Reckon(var AStatement: TIncomeStatement);
begin
  AStatement.Lines[14] := AStatement.Lines[11] - AStatement.Lines[12] + AStatement.Lines[13];
  AStatement.Lines[18] := AStatement.Lines[15] - AStatement.Lines[16] + AStatement.Lines[17];
  AStatement.Lines[19] := AStatement.Lines[14] - AStatement.Lines[18];
  AStatement.Lines[22] := AStatement.Lines[19] + AStatement.Lines[20] - AStatement.Lines[21];
end;

function IncomeStatementOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TIncomeStatement;
begin
  var Expenses := ExpenseStatementOf(AStore, ALedgerId, AYear);
  Result.Lines[11] := Expenses.Lines[13];
  Result.Lines[12] := AStore.AdjustmentTotal(ALedgerId, AYear, ajIncomeExclude);
  Result.Lines[13] := AStore.AdjustmentTotal(ALedgerId, AYear, ajIncomeAdd);
  Result.Lines[15] := Expenses.Lines[41];
  Result.Lines[16] := AStore.AdjustmentTotal(ALedgerId, AYear, ajExpenseExclude);
  Result.Lines[17] := AStore.AdjustmentTotal(ALedgerId, AYear, ajExpenseAdd);
  Result.Lines[20] := AStore.AdjustmentTotal(ALedgerId, AYear, ajDonationOver);
  Result.Lines[21] := AStore.AdjustmentTotal(ALedgerId, AYear, ajDonationCarry);
  Reckon(Result);
end;

type
  TFormColumn = record
    { 0 the sum of a kind of income }
    LedgerId: Int64;
    IncomeType: Integer;
  end;

{ in the order the form asks for: letting, its sum, other business, its sum }
function FormColumns(AStore: TLedgerStore; AYear: Integer): TArray<TFormColumn>;
begin
  Result := nil;
  for var IncomeType in [30, 40] do
  begin
    var Members: TArray<TFormColumn> := nil;
    for var Ledger in AStore.Ledgers do
    begin
      var Business := AStore.BusinessOf(Ledger.BusinessId);
      if (Ledger.IncomeType = IncomeType) and (YearOf(Business.OpenedOn) <= AYear) and
        ((Business.ClosedOn = '') or (YearOf(Business.ClosedOn) >= AYear)) then
      begin
        var Column: TFormColumn;
        Column.LedgerId := Ledger.Id;
        Column.IncomeType := IncomeType;
        Members := Members + [Column];
      end;
    end;

    if Length(Members) > 1 then
    begin
      var Sum: TFormColumn;
      Sum.LedgerId := 0;
      Sum.IncomeType := IncomeType;
      Members := [Sum] + Members;
    end;
    Result := Result + Members;
  end;
end;

{ lines 1 to 10, the same on both forms }
procedure StartForm(var ASheet: TSheet; AStore: TLedgerStore; AYear: Integer; const AColumns: TArray<TFormColumn>);
begin
  { who hands it in is written on the paper by hand: the program does not ask }
  ASheet.HeadLines := ['① 주소지:' + StringOfChar(' ', 90) + '② 전화번호:',
    '③ 성명:' + StringOfChar(' ', 94) + '④ 생년월일:'];
  ASheet.AddColumn('구분', 28, caCenter);
  ASheet.AddColumn('항목', 62);
  for var I := 0 to High(AColumns) do
    ASheet.AddColumn(if AColumns[I].LedgerId = 0 then '합계' else '사업장', 42, caRight);
  ASheet.MergedColumns := 1;

  const Captions: array[5..10] of string = ('⑤ 소재지', '⑥ 업종', '⑦ 주업종코드', '⑧ 사업자등록번호', '⑨ 과세기간',
    '⑩ 소득종류');
  for var I := Low(Captions) to High(Captions) do
  begin
    var Cells: TArray<string> := ['사업장', Captions[I]];
    for var Column in AColumns do
    begin
      var Text := '';
      if Column.LedgerId = 0 then
      begin
        if I = 10 then
          Text := IntToStr(Column.IncomeType);
      end
      else
      begin
        var Ledger := AStore.LedgerOf(Column.LedgerId);
        var Business := AStore.BusinessOf(Ledger.BusinessId);
        var First := if YearOf(Business.OpenedOn) = AYear then Business.OpenedOn else FirstDay(AYear);
        var Last := if (Business.ClosedOn <> '') and (YearOf(Business.ClosedOn) = AYear) then Business.ClosedOn
          else LastDay(AYear);
        Text := case I of
          5: Business.Address;
          6: Ledger.Industry;
          7: Ledger.IndustryCode;
          8: RegNoText(Business.RegNo);
          9: First + ' ~ ' + Last;
        else IntToStr(Ledger.IncomeType);
      end;
      Cells := Cells + [Text];
    end;
    ASheet.AddRow(Cells);
  end;
end;

function ExpenseStatementSheet(AStore: TLedgerStore; AYear: Integer): TSheet;
const
  Captions: array[11..41] of string = ('⑪ 매출액', '⑫ 기타', '⑬ 수입금액 합계 (⑪+⑫)', '⑭ 기초 재고액',
    '⑮ 당기 상품매입액 또는 제조비용(㉔)', '⑯ 기말 재고액', '⑰ 매출원가 (⑭+⑮-⑯)', '⑱ 재료비 기초 재고액',
    '⑲ 재료비 당기 매입액', '⑳ 재료비 기말 재고액', '㉑ 당기 재료비 (⑱+⑲-⑳)', '㉒ 노무비', '㉓ 경비',
    '㉔ 당기제조비용 (㉑+㉒+㉓)', '㉕ 급료', '㉖ 제세공과금', '㉗ 임차료', '㉘ 지급이자', '㉙ 기업업무추진비', '㉚ 기부금',
    '㉛ 감가상각비', '㉜ 차량유지비', '㉝ 지급수수료', '㉞ 소모품비', '㉟ 복리후생비', '㊱ 운반비', '㊲ 광고선전비',
    '㊳ 여비교통비', '㊴ 기타', '㊵ 일반관리비등 계 (㉕~㊴의 합계)', '㊶ 필요경비 합계 (⑰+㊵)');
begin
  Result := Default(TSheet);
  Result.Title := '총수입금액 및 필요경비명세서 (' + IntToStr(AYear) + ' 귀속)';
  var Columns := FormColumns(AStore, AYear);
  StartForm(Result, AStore, AYear, Columns);

  var Values: TArray<TExpenseStatement>;
  SetLength(Values, Length(Columns));
  for var I := 0 to High(Columns) do
  begin
    Values[I] := Default(TExpenseStatement);
    for var Column in Columns do
      if (Column.LedgerId <> 0) and ((Column.LedgerId = Columns[I].LedgerId) or
        ((Columns[I].LedgerId = 0) and (Column.IncomeType = Columns[I].IncomeType))) then
      begin
        var Member := ExpenseStatementOf(AStore, Column.LedgerId, AYear);
        for var J := 11 to 41 do
          Values[I].Lines[J] := Values[I].Lines[J] + Member.Lines[J];
      end;
  end;

  for var I := 11 to 41 do
  begin
    var Part := case I of
      11..13: '장부상 수입금액';
      14..17: '매출원가';
      18..24: '제조비용';
      25..40: '일반관리비 등';
    else '필요경비';
    var Cells: TArray<string> := [Part, Captions[I]];
    for var Value in Values do
      Cells := Cells + [WonOrBlank(Value.Lines[I])];
    Result.AddRow(Cells, if I in [13, 17, 24, 40, 41] then rsTotal else rsNormal);
  end;
end;

function IncomeStatementSheet(AStore: TLedgerStore; AYear: Integer): TSheet;
const
  Captions: array[11..22] of string = ('⑪ 장부상 수입금액 (부표 ⑬의 금액)', '⑫ 수입금액에서 제외할 금액',
    '⑬ 수입금액에 가산할 금액', '⑭ 세무조정 후 수입금액 (⑪-⑫+⑬)', '⑮ 장부상 필요경비 (부표 ㊶의 금액)',
    '⑯ 필요경비에서 제외할 금액', '⑰ 필요경비에 가산할 금액', '⑱ 세무조정 후 필요경비 (⑮-⑯+⑰)', '⑲ 차가감 소득금액 (⑭-⑱)',
    '⑳ 기부금 한도초과액', '㉑ 기부금이월액 중 필요경비 산입액', '㉒ 해당 연도 소득금액 (⑲+⑳-㉑)');
begin
  Result := Default(TSheet);
  Result.Title := '간편장부소득금액계산서 (' + IntToStr(AYear) + ' 귀속)';
  var Columns := FormColumns(AStore, AYear);
  StartForm(Result, AStore, AYear, Columns);

  var Values: TArray<TIncomeStatement>;
  SetLength(Values, Length(Columns));
  for var I := 0 to High(Columns) do
  begin
    Values[I] := Default(TIncomeStatement);
    for var Column in Columns do
      if (Column.LedgerId <> 0) and ((Column.LedgerId = Columns[I].LedgerId) or
        ((Columns[I].LedgerId = 0) and (Column.IncomeType = Columns[I].IncomeType))) then
      begin
        var Member := IncomeStatementOf(AStore, Column.LedgerId, AYear);
        for var J := 11 to 22 do
          Values[I].Lines[J] := Values[I].Lines[J] + Member.Lines[J];
      end;
  end;

  for var I := 11 to 22 do
  begin
    var Part := case I of
      11..14: '총수입금액';
      15..18: '필요경비';
    else '소득금액';
    var Cells: TArray<string> := [Part, Captions[I]];
    for var Value in Values do
      Cells := Cells + [WonOrBlank(Value.Lines[I])];
    Result.AddRow(Cells, if I in [14, 18, 19, 22] then rsTotal else rsNormal);
  end;
  Result.FootLines := ['「소득세법」 제70조제4항제3호 단서 및 같은 법 시행령 제132조에 따라 간편장부소득금액계산서를 제출합니다.',
    '                년    월    일        제출인                    (서명 또는 인)        세무대리인                    (서명 또는 인)',
    '세무서장 귀하        첨부서류: 총수입금액 및 필요경비명세서 1부'];
end;

function DepreciationSheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer; AMethod: TDepreciationMethod): TSheet;
var
  Items: TArray<TAssetYear>;
  Sheet: TSheet;

  procedure AddText(const APart, ACaption: string; const AText: TFunc<TAssetYear, string>);
  begin
    var Cells: TArray<string> := [APart, ACaption, ''];
    for var Item in Items do
      Cells := Cells + [AText(Item)];
    Sheet.AddRow(Cells);
  end;

  procedure AddAmount(const APart, ACaption: string; const AAmount: TFunc<TAssetYear, Int64>; ATotal: Boolean = False);
  begin
    var Sum: Int64 := 0;
    var Cells: TArray<string> := [APart, ACaption, ''];
    for var Item in Items do
    begin
      Cells := Cells + [Won(AAmount(Item))];
      Sum := Sum + AAmount(Item);
    end;
    Cells[2] := Won(Sum);
    Sheet.AddRow(Cells, if ATotal then rsTotal else rsNormal);
  end;

begin
  Sheet := Default(TSheet);
  Items := nil;
  for var Item in AStore.AssetYears(ALedgerId, AYear) do
    if Item.Asset.Method = AMethod then
      Items := Items + [Item];
  if Length(Items) = 0 then
    Exit(Sheet);

  var Declining := AMethod = dmDecliningBalance;
  Sheet.Title := if Declining then '유형자산감가상각비 조정명세서(정률법)' else '유형·무형자산감가상각비 조정명세서(정액법)';
  AddHead(Sheet, AStore, ALedgerId, YearPeriod(AYear));
  Sheet.AddColumn('구분', 36, caCenter);
  Sheet.AddColumn('항목', 56);
  Sheet.AddColumn('총계', 34, caRight);
  for var I := 0 to High(Items) do
    Sheet.AddColumn('자산 ' + IntToStr(I + 1), 34, caRight);
  Sheet.MergedColumns := 1;
  Sheet.Landscape := Length(Items) > 3;

  AddText('자산구분', '⑴ 종류 또는 업종명', function(AItem: TAssetYear): string
    begin
      Result := AssetKindNames[AItem.Asset.Kind];
    end);
  AddText('자산구분', '⑵ 구조(용도) 또는 자산명', function(AItem: TAssetYear): string
    begin
      Result := AItem.Asset.AssetName;
    end);
  AddText('자산구분', '⑶ 취득일', function(AItem: TAssetYear): string
    begin
      Result := AItem.Asset.AcquiredOn;
    end);
  AddText('자산구분', '⑷ 내용연수(기준·신고)', function(AItem: TAssetYear): string
    begin
      Result := IntToStr(AItem.Asset.LifeYears) + '년';
    end);
  AddAmount('상각계산의 기초가액', '⑸ 기말현재액', function(AItem: TAssetYear): Int64
    begin
      Result := AItem.Cost;
    end);
  AddAmount('상각계산의 기초가액', '⑹ 감가상각누계액', function(AItem: TAssetYear): Int64
    begin
      Result := AItem.Accumulated;
    end);
  AddAmount('상각계산의 기초가액', '⑺ 미상각잔액 (⑸-⑹)', function(AItem: TAssetYear): Int64
    begin
      Result := AItem.BookValue;
    end);

  if Declining then
  begin
    AddAmount('상각계산의 기초가액', '⑻ 회사계산감가상각비', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Amount;
      end);
    AddAmount('상각계산의 기초가액', '⑿ 가감계 (⑺+⑻+⑼-⑽+⑾)', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.BookValue + AItem.Amount;
      end, True);
  end
  else
  begin
    AddAmount('상각계산의 기초가액', '⑻ 전기말누계', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.AccumulatedBefore;
      end);
    AddAmount('상각계산의 기초가액', '⑼ 당기상각비', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Amount;
      end);
    AddAmount('상각계산의 기초가액', '⑽ 당기말누계 (⑻+⑼)', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Accumulated;
      end);
    AddAmount('상각계산의 기초가액', '⒁ 취득가액 (⑺+⑽+⒀)', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Cost;
      end, True);
  end;

  AddText('상각범위액 계산', if Declining then '⒀ 일반상각률' else '⒂ 일반상각률', function(AItem: TAssetYear): string
    begin
      Result := Format('0.%.3d', [DepreciationRate(AItem.Asset.Method, AItem.Asset.LifeYears)]);
    end);
  AddAmount('상각범위액 계산', if Declining then '⒁ 일반상각액' else '⒃ 일반상각액', function(AItem: TAssetYear): Int64
    begin
      Result := AItem.WriteOff.Calculated;
    end);
  if Declining then
  begin
    AddAmount('상각범위액 계산', '⒄ 전기말현재취득가액', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Cost - AItem.Added;
      end);
    AddAmount('상각범위액 계산', '⒅ 당기회사계산증가액', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Added;
      end);
    AddAmount('상각범위액 계산', '⒇ 취득가액 계 (⒄+⒅+⒆)', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Cost;
      end);
    AddAmount('상각범위액 계산', '(21) 잔존가액 (⒇×5/100)', function(AItem: TAssetYear): Int64
      begin
        Result := AItem.Cost div 20;
      end);
  end;
  AddAmount('상각범위액 계산', if Declining then '(22) 당기상각시인범위액' else '⒆ 당기상각시인범위액',
    function(AItem: TAssetYear): Int64
    begin
      Result := AItem.WriteOff.Limit;
    end, True);
  AddAmount('상각범위액 계산', if Declining then '(23) 회사계상상각액' else '⒇ 회사계상상각액', function(AItem: TAssetYear): Int64
    begin
      Result := AItem.Amount;
    end);
  AddAmount('상각범위액 계산', if Declining then '(24) 차감액 ((23)-(22))' else '(21) 차감액 (⒇-⒆)',
    function(AItem: TAssetYear): Int64
    begin
      Result := AItem.Amount - AItem.WriteOff.Limit;
    end);
  Sheet.FootLines := ['특별상각, 상각부인액, 의제상각, 신고조정 칸은 해당 금액이 없어 뺐습니다.'];
  Result := Sheet;
end;

function DepreciationSummarySheet(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TSheet;
const
  Captions: array[1..5] of string = ('01 기말현재액', '02 감가상각누계액', '03 미상각잔액', '04 상각범위액', '05 회사손비계상액');
var
  { the sum, buildings, machines, other tangible, intangible }
  Sums: array[1..5, 0..4] of Int64;
begin
  Result := Default(TSheet);
  Result.Title := '감가상각비 조정명세서 합계표';
  AddHead(Result, AStore, ALedgerId, YearPeriod(AYear));
  Result.AddColumn('자산구분', 50);
  Result.AddColumn('② 합계액', 32, caRight);
  Result.AddColumn('③ 건축물', 32, caRight, '유형자산');
  Result.AddColumn('④ 기계장치', 32, caRight, '유형자산');
  Result.AddColumn('⑤ 기타자산', 32, caRight, '유형자산');
  Result.AddColumn('⑥ 무형자산', 32, caRight);
  for var I := 1 to 5 do
    for var J := 0 to 4 do
      Sums[I, J] := 0;

  for var Item in AStore.AssetYears(ALedgerId, AYear) do
    if Item.Asset.Method <> dmNone then
    begin
      var Place := case Item.Asset.Kind of
        akBuilding: 1;
        akMachine: 2;
        akIntangible: 4;
      else 3;
      for var J in [0, Place] do
      begin
        Sums[1, J] := Sums[1, J] + Item.Cost;
        Sums[2, J] := Sums[2, J] + Item.Accumulated;
        Sums[3, J] := Sums[3, J] + Item.BookValue;
        Sums[4, J] := Sums[4, J] + Item.WriteOff.Limit;
        Sums[5, J] := Sums[5, J] + Item.Amount;
      end;
    end;
  for var I := 1 to 5 do
    Result.AddRow([Captions[I], Won(Sums[I, 0]), Won(Sums[I, 1]), Won(Sums[I, 2]), Won(Sums[I, 3]), Won(Sums[I, 4])]);
end;

end.
