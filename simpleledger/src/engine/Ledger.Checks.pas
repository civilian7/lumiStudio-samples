unit Ledger.Checks;

{ What the guide asks of the taxpayer, looked for in the book before the return: evidence, stock, limits and who may keep
  the simplified ledger at all. Nothing here changes the book. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Reports;
{$ENDREGION}

type
  TFindingLevel = (flProblem, flWarning, flNote);

  TFinding = record
    Level: TFindingLevel;
    { short and fixed: tests and the help go by it }
    Code: string;
    Text: string;
    Basis: string;
    { the entry it is about; 0 none }
    EntryId: Int64;
  end;

  TEligibility = record
    { False: double-entry books are due }
    Allowed: Boolean;
    { nobody entered last year's revenue }
    Undecided: Boolean;
    Reason: string;
    { last year's revenue in the terms of the main industry; Unknown when undecided }
    Revenue: Int64;
    Limit: Int64;
  end;

const
  LevelNames: array[TFindingLevel] of string = ('오류', '확인', '안내');

{ may the taxpayer keep a simplified ledger for the year (article 208 (5) and (7) of the decree) }
function EligibilityOf(AStore: TLedgerStore; AYear: Integer): TEligibility;
function FindingsOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TArray<TFinding>;
function FindingSheet(const AFindings: TArray<TFinding>; AYear: Integer): TSheet;
{ the books and the evidence are kept until this day }
function KeepUntil(AYear: Integer): string;

implementation

{$REGION 'uses'}
uses
  Ledger.Depreciation,
  Ledger.Inbox,
  Ledger.Receipts;
{$ENDREGION}

function KeepUntil(AYear: Integer): string;
begin
  { five years from the end of the time for the return, 31 May of the next year }
  Result := Format('%.4d-05-31', [AYear + 6]);
end;

function EligibilityOf(AStore: TLedgerStore; AYear: Integer): TEligibility;
begin
  Result := Default(TEligibility);
  Result.Allowed := True;
  Result.Revenue := Unknown;

  var Ledgers := AStore.Ledgers;
  var Known := False;
  var AllNew := True;
  var MainRevenue: Int64 := -1;
  for var Ledger in Ledgers do
  begin
    if Ledger.Professional then
    begin
      Result.Allowed := False;
      Result.Reason := '전문직 사업자는 수입금액과 상관없이 복식부기 의무자입니다.';
      Exit;
    end;
    if YearOf(AStore.BusinessOf(Ledger.BusinessId).OpenedOn) < AYear then
      AllNew := False;
    var Revenue := AStore.RevenueOf(Ledger.Id, AYear - 1);
    if Revenue <> Unknown then
      Known := True;
    if Revenue > MainRevenue then
    begin
      MainRevenue := Revenue;
      Result.Limit := ScaleLimits[Ledger.ScaleGroup];
    end;
  end;

  if AllNew then
  begin
    Result.Reason := '올해 사업을 시작한 사업자는 간편장부 대상자입니다.';
    Exit;
  end;
  if not Known then
  begin
    Result.Undecided := True;
    Result.Reason := '직전연도 수입금액이 없어 간편장부 대상자인지 알 수 없습니다.';
    Exit;
  end;

  { the main industry's revenue, and the others' in proportion to the limits }
  Result.Revenue := 0;
  for var Ledger in Ledgers do
  begin
    var Revenue := AStore.RevenueOf(Ledger.Id, AYear - 1);
    if Revenue > 0 then
      Result.Revenue := Result.Revenue + Revenue * Result.Limit div ScaleLimits[Ledger.ScaleGroup];
  end;
  Result.Allowed := Result.Revenue < Result.Limit;
  Result.Reason := '직전연도 환산 수입금액 ' + Won(Result.Revenue) + '원, 기준금액 ' + Won(Result.Limit) + '원: ' +
    (if Result.Allowed then '간편장부 대상자입니다.' else '복식부기 의무자입니다. 간편장부로 신고하면 가산세를 물 수 있습니다.');
end;

function FindingsOf(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): TArray<TFinding>;
var
  Found: TArray<TFinding>;

  procedure Add(ALevel: TFindingLevel; const ACode, AText, ABasis: string; AEntryId: Int64 = 0);
  begin
    var Finding: TFinding;
    Finding.Level := ALevel;
    Finding.Code := ACode;
    Finding.Text := AText;
    Finding.Basis := ABasis;
    Finding.EntryId := AEntryId;
    Found := Found + [Finding];
  end;

begin
  Found := nil;
  var Ledger := AStore.LedgerOf(ALedgerId);
  var Business := AStore.BusinessOf(Ledger.BusinessId);
  var Statement := ExpenseStatementOf(AStore, ALedgerId, AYear);
  var Income := IncomeStatementOf(AStore, ALedgerId, AYear);

  var Eligibility := EligibilityOf(AStore, AYear);
  if not Eligibility.Allowed then
    Add(flProblem, 'eligibility', Eligibility.Reason, '소득세법 시행령 제208조')
  else if Eligibility.Undecided then
    Add(flWarning, 'eligibility-unknown', Eligibility.Reason, '소득세법 시행령 제208조');
  if Ledger.IndustryCode = '' then
    Add(flWarning, 'industry-code', '신고서식에 들어갈 주업종코드가 없습니다.', '별지 제74호서식');

  { entry by entry }
  for var Entry in AStore.Entries(ALedgerId, FirstDay(AYear), LastDay(AYear)) do
  begin
    var Where := Entry.EntryDate + ' ' + Entry.AccountCaption + ' "' + Entry.Description + '" ' +
      Won(Entry.Amount + Entry.Vat) + '원: ';
    if (Entry.EntryDate < Business.OpenedOn) or ((Business.ClosedOn <> '') and (Entry.EntryDate > Business.ClosedOn) and
      (Entry.AccountCode <> DepreciationAccount)) then
      Add(flWarning, 'outside-business', Where + '개업일 전이거나 폐업일 뒤의 거래입니다.', '', Entry.Id);

    var NoEvidence := (Entry.Evidence in [evReceipt, evNone]) and (Entry.Amount + Entry.Vat > 30000);
    if NoEvidence and (Entry.AccountCode = 'entertainment') then
      Add(flProblem, 'entertainment-evidence', Where +
        '법정 증빙이 없는 3만원 초과 기업업무추진비는 필요경비가 아닙니다. 경조금(20만원까지)이 아니면 ⑯에 넣으십시오.',
        '국세청 업종별 작성사례', Entry.Id)
    else if NoEvidence and (Entry.Kind in [ekExpense, ekAssetBuy]) and AccountOf(Entry.AccountCode).NeedsEvidence and
      { insurance needs none, the case books of the Tax Service say }
      (Pos('보험료', Entry.Description) = 0) then
      Add(flWarning, 'evidence', Where + '3만원을 넘으면 세금계산서, 계산서, 신용카드매출전표, 현금영수증을 받아야 합니다.',
        '소득세법 제160조의2', Entry.Id);
    if (Entry.SalesCount > 0) and (Entry.SalesCount < 50) then
      Add(flNote, 'daily-total', Where + '하루 매출의 합계 기재는 1일 평균 매출건수가 50건 이상일 때 할 수 있습니다.',
        '간편장부 고시 별표 3.가.2)', Entry.Id);
    if (Entry.Kind in [ekExpense, ekAssetBuy]) and (Entry.AccountCode <> DepreciationAccount) and (Entry.PartnerName = '') then
      Add(flNote, 'partner', Where + '거래처가 없습니다.', '간편장부 고시 별표 3.나.④', Entry.Id);
  end;

  var Waiting := WaitingCount(AStore, ALedgerId, FirstDay(AYear), LastDay(AYear));
  if Waiting > 0 then
    Add(flWarning, 'inbox', '받은 내역 ' + IntToStr(Waiting) + '건을 아직 확정하거나 제외하지 않았습니다.', '');

  var Pictures := WaitingReceipts(AStore, ALedgerId, AYear);
  if Pictures > 0 then
    Add(flWarning, 'receipts', '영수증 ' + IntToStr(Pictures) + '장을 아직 확정하거나 버리지 않았습니다.', '');

  { the stock }
  var Stock := AStore.InventoryOf(ALedgerId, AYear);
  var Before := AStore.InventoryOf(ALedgerId, AYear - 1);
  if ((AStore.AccountTotal(ALedgerId, AYear, 'goods') <> 0) and (Stock.GoodsClosing = Unknown)) or
    ((Statement.Lines[19] <> 0) and (Stock.MaterialClosing = Unknown)) then
    Add(flWarning, 'inventory', '매입이 있는데 기말 재고액이 없습니다. 적지 않으면 기초와 기말의 재고액이 같은 것으로 봅니다.',
      '간편장부 고시 별표 3.가.4)');
  if ((Stock.GoodsOpening <> Unknown) and (Before.GoodsClosing <> Unknown) and (Stock.GoodsOpening <> Before.GoodsClosing)) or
    ((Stock.MaterialOpening <> Unknown) and (Before.MaterialClosing <> Unknown) and
    (Stock.MaterialOpening <> Before.MaterialClosing)) then
    Add(flProblem, 'inventory-carry', '기초 재고액이 직전연도의 기말 재고액과 다릅니다.', '별지 제74호서식 부표 작성방법 4');

  { assets }
  for var Item in AStore.AssetYears(ALedgerId, AYear) do
  begin
    if (Item.WriteOff.Limit > 0) and (Item.Amount = 0) then
      Add(flNote, 'depreciation', '"' + Item.Asset.AssetName + '"의 감가상각비를 적지 않았습니다. 한도액은 ' +
        Won(Item.WriteOff.Limit) + '원입니다.', '소득세법 시행령 제62조');
    if (YearOf(Item.Asset.AcquiredOn) = AYear) and (Item.Asset.Cost <= 1000000) and (Item.Asset.Method <> dmNone) then
      Add(flNote, 'small-asset', '"' + Item.Asset.AssetName +
        '"은 거래단위별 취득가액이 100만원 이하라 자산으로 두지 않고 필요경비로 적을 수 있습니다. 대량 보유 자산과 개업·확장용 자산은 예외입니다.',
        '소득세법 시행령 제67조');
  end;

  { papers that go with the return }
  if Statement.Lines[31] <> 0 then
    Add(flNote, 'attach-depreciation', '감가상각비가 있으므로 감가상각비 조정명세서를 함께 냅니다.', '간편장부 고시 별표 3.가.5)');
  if Statement.Lines[30] <> 0 then
    Add(flNote, 'attach-donation', '기부금이 있으므로 기부금명세서를 함께 내고 한도초과액을 ⑳에 적습니다.',
      '간편장부 고시 별표 3.가.5)');
  var MonthCount := MonthsUsed(AYear, Business.OpenedOn, Business.ClosedOn);
  var EntertainmentLimit := Int64(if Business.SmallBusiness then 36000000 else 12000000) * MonthCount div 12;
  if Statement.Lines[29] > EntertainmentLimit then
    Add(flWarning, 'entertainment-limit', '기업업무추진비가 ' + Won(EntertainmentLimit) +
      '원을 넘어 기업업무추진비 조정명세서를 붙여야 합니다.', '별지 제74호서식 부표 작성방법 7');

  if Income.Lines[22] < 0 then
    Add(flNote, 'loss', '결손금 ' + Won(-Income.Lines[22]) + '원은 앞으로 15년 동안 소득에서 공제할 수 있습니다.' +
      (if Ledger.IncomeType = 30 then ' 부동산임대업의 결손금은 부동산임대업의 소득에서만 공제합니다.' else ''),
      '국세청 간편장부 안내');
  Add(flNote, 'keep', '장부와 증빙서류를 ' + KeepUntil(AYear) + '까지 보관하십시오.', '국세기본법 제85조의3');
  Result := Found;
end;

function FindingSheet(const AFindings: TArray<TFinding>; AYear: Integer): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '신고 전 점검 (' + IntToStr(AYear) + ' 귀속)';
  Result.Landscape := True;
  Result.AddColumn('구분', 18, caCenter);
  Result.AddColumn('내용', 232);
  Result.AddColumn('근거', 58);
  for var Level := Low(TFindingLevel) to High(TFindingLevel) do
    for var Finding in AFindings do
      if Finding.Level = Level then
        Result.AddRow([LevelNames[Level], Finding.Text, Finding.Basis], if Level = flNote then rsMuted else rsNormal,
          Finding.EntryId);
end;

end.
