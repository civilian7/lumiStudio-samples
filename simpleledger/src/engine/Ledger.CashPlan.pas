unit Ledger.CashPlan;

{ The money ahead: from what is there now, day by day, what comes in and goes out, and the day it runs short. It is of the
  whole file: one person's money, whichever ledger is chosen. Nothing of it is in the book or the forms. What is worked out
  is not kept, only what the user told or changed. docs/cash-plan-design.md }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Credits;
{$ENDREGION}

type
  { the numbers of the first six are in the file. The last: an entry of the book that has a day to come }
  TCashOrigin = (coRecurring, coCredit, coCardBill, coCardSales, coTax, coItem, coEntry);
  { in the file: new ones go at the end }
  TCashKind = (ckLoan, ckLiving, ckInsurance, ckInvestment, ckNewLoan, ckOwnMoney, ckOther, ckCardBill, ckTax);
  TCashGrouping = (cgDay, cgWeek, cgMonth);
  { the last two are shown for a while, so that they can be taken back }
  TCashStatus = (csExpected, csDone, csLeftOut);

  TCashSetting = record
    { what was on credit or due before it is taken as paid }
    StartsOn: string;
    { less than this is a warning }
    Keep: Int64;
  end;

  { where money is: an account, the cash, or a bank when no account is registered }
  TCashPlace = record
    SourceId: Int64;
    InCash: Boolean;
    Caption: string;
    Included: Boolean;
    { '' no balance is known }
    Day: string;
    Amount: Int64;
    ByBank: Boolean;
  end;

  { what the user expects, once or every few months }
  TCashItem = record
    Id: Int64;
    Day: string;
    EveryMonths: Integer;
    LastMonth: string;
    Kind: TCashKind;
    Caption: string;
    { less than zero goes out }
    Amount: Int64;
  end;

  TCashLine = record
    Day: string;
    Status: TCashStatus;
    { before today, and not done }
    Late: Boolean;
    { not what is done or left out; what is late to come in may never come: it is shown, but not counted }
    Counted: Boolean;
    Origin: TCashOrigin;
    { of cash_change }
    Key: string;
    { of the entry, the recurring one or the item }
    RecordId: Int64;
    LedgerId: Int64;
    GroupName: string;
    Caption: string;
    Amount: Int64;
    { the user gave it another day or amount }
    Changed: Boolean;
    { after it }
    Balance: Int64;
  end;

  TDayBalance = record
    Day: string;
    Amount: Int64;
  end;

  TCashPlan = record
    { False: the user has not begun with it }
    InUse: Boolean;
    { False: no balance is known, and nothing is worked out }
    HasBalance: Boolean;
    Setting: TCashSetting;
    Today: string;
    LastDay: string;
    Now: Int64;
    { the oldest of the balances it is made of }
    BalanceDay: string;
    Lines: TArray<TCashLine>;
    { at the end of each day from today on }
    Days: TArray<TDayBalance>;
    LowestDay: string;
    Lowest: Int64;
    { the first day with less than nothing, or than what is to be kept; '' none }
    ShortDay: string;
    ShortBalance: Int64;
    { of the next thirty days }
    ComingIn: Int64;
    GoingOut: Int64;
    { what could not be counted }
    UndatedCount: Integer;
    UndatedIn: Int64;
    UndatedOut: Int64;
    { from before the plan begins, and taken as paid }
    OldCount: Integer;
    CardCount: Integer;
    LateInCount: Integer;
    function Notes: TArray<string>;
  end;

const
  CashKindNames: array[TCashKind] of string = ('대출 상환', '생활비', '사회보험료·원천세', '설비·보증금', '새 대출', '내 돈을 넣음',
    '그 밖', '카드대금', '세금');
  CashGroupingNames: array[TCashGrouping] of string = ('날마다', '주마다', '달마다');
  { a balance older than so many days is pointed out }
  OldBalanceDays = 7;
  { how long what is done or left out is shown after its day }
  ShownAfterDays = 31;

{ False when there is none yet }
function FindCashSetting(AStore: TLedgerStore; out ASetting: TCashSetting): Boolean;
procedure SaveCashSetting(AStore: TLedgerStore; const ASetting: TCashSetting);

function CashPlaces(AStore: TLedgerStore): TArray<TCashPlace>;
{ of one day the last one counts, and it comes before the bank's }
procedure SaveBalance(AStore: TLedgerStore; const APlace: TCashPlace; const ADay: string; AAmount: Int64; const AToday: string);
procedure IncludePlace(AStore: TLedgerStore; const APlace: TCashPlace; AIncluded: Boolean);

function CashItemOf(AStore: TLedgerStore; AId: Int64): TCashItem;
procedure SaveCashItem(AStore: TLedgerStore; var AItem: TCashItem);
procedure DeleteCashItem(AStore: TLedgerStore; AId: Int64);

function CashPlanOf(AStore: TLedgerStore; const AToday, ALastDay: string): TCashPlan;

{ of this one time only; the amount of a credit is what is left of it, and is not changed }
procedure ChangeLine(AStore: TLedgerStore; const ALine: TCashLine; const ADay: string; AAmount: Int64);
procedure LeaveOutLine(AStore: TLedgerStore; const ALine: TCashLine);
procedure RestoreLine(AStore: TLedgerStore; const ALine: TCashLine);
{ the money has moved: a recurring one is entered in the book, a credit is paid }
procedure FinishLines(AStore: TLedgerStore; const ALines: TArray<TCashLine>; const AToday: string);

{ what the dashboard says of the days in the plan; '' nothing is short }
function ShortageText(const APlan: TCashPlan): string;

{ by days a row for each line, in their order }
function CashSheet(const APlan: TCashPlan; AGrouping: TCashGrouping): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Ledger.Inbox,
  Ledger.DaysOff,
  Ledger.Vouchers;
{$ENDREGION}

type
  { of cash_change }
  TLineState = (lsChanged, lsDone, lsLeftOut);

  TLineChange = record
    { '' and False: as it was }
    Day: string;
    HasAmount: Boolean;
    Amount: Int64;
    State: TLineState;
  end;

{ ---- what the user tells ---- }

function FindCashSetting(AStore: TLedgerStore; out ASetting: TCashSetting): Boolean;
begin
  ASetting := Default(TCashSetting);
  var Query := autofree AStore.Open('SELECT starts_on, keep FROM cash_setting', []);
  Result := not Query.Eof;
  if Result then
  begin
    ASetting.StartsOn := Query.Fields[0].AsString;
    ASetting.Keep := Query.Fields[1].AsLargeInt;
  end;
end;

procedure SaveCashSetting(AStore: TLedgerStore; const ASetting: TCashSetting);
begin
  if ASetting.StartsOn = '' then
    raise ELedgerError.Create('시작일을 적으십시오.');
  if ASetting.Keep < 0 then
    raise ELedgerError.Create('남겨 둘 금액은 0원 이상입니다.');
  AStore.Exec('INSERT OR REPLACE INTO cash_setting (id, starts_on, keep) VALUES (1, :day, :keep)',
    ['day', ASetting.StartsOn, 'keep', ASetting.Keep]);
end;

function CashPlaces(AStore: TLedgerStore): TArray<TCashPlace>;
var
  Found: TArray<TCashPlace>;

  procedure AddPlace(APlace: TCashPlace);
  begin
    if APlace.SourceId <> 0 then
    begin
      var ByBank := autofree AStore.Open('SELECT used_on, balance FROM received WHERE source_id = :source AND balance IS NOT NULL ' +
        'ORDER BY used_on DESC, used_at DESC, id DESC LIMIT 1', ['source', APlace.SourceId]);
      if not ByBank.Eof then
      begin
        APlace.Day := ByBank.Fields[0].AsString;
        APlace.Amount := ByBank.Fields[1].AsLargeInt;
        APlace.ByBank := True;
      end;
    end;
    var Told := autofree AStore.Open('SELECT day, amount FROM cash_balance WHERE COALESCE(source_id, 0) = :source ' +
      'AND in_cash = :cash ORDER BY day DESC, id DESC LIMIT 1', ['source', APlace.SourceId, 'cash', Ord(APlace.InCash)]);
    if not Told.Eof and (Told.Fields[0].AsString >= APlace.Day) then
    begin
      APlace.Day := Told.Fields[0].AsString;
      APlace.Amount := Told.Fields[1].AsLargeInt;
      APlace.ByBank := False;
    end;
    Found := Found + [APlace];
  end;

begin
  Found := nil;
  for var Ledger in AStore.Ledgers do
    for var Source in SourcesOf(AStore, Ledger.Id) do
      if Source.Kind = skAccount then
      begin
        var Place := Default(TCashPlace);
        Place.SourceId := Source.Id;
        Place.Caption := Source.SourceName;
        Place.Included := AStore.Number('SELECT COALESCE(in_plan, 1 - personal) FROM source WHERE id = :id', ['id', Source.Id]) = 1;
        AddPlace(Place);
      end;
  if Length(Found) = 0 then
  begin
    var Bank := Default(TCashPlace);
    Bank.Caption := '은행 통장';
    Bank.Included := True;
    AddPlace(Bank);
  end;
  var Cash := Default(TCashPlace);
  Cash.InCash := True;
  Cash.Caption := '현금';
  Cash.Included := True;
  AddPlace(Cash);
  Result := Found;
end;

procedure SaveBalance(AStore: TLedgerStore; const APlace: TCashPlace; const ADay: string; AAmount: Int64; const AToday: string);
begin
  if ADay = '' then
    raise ELedgerError.Create('잔액의 날짜를 적으십시오.');
  if ADay > AToday then
    raise ELedgerError.Create('아직 오지 않은 날입니다.');
  var Source: Variant := Null;
  if APlace.SourceId <> 0 then
    Source := APlace.SourceId;
  AStore.Exec('INSERT INTO cash_balance (source_id, in_cash, day, amount) VALUES (:source, :cash, :day, :amount)',
    ['source', Source, 'cash', Ord(APlace.InCash), 'day', ADay, 'amount', AAmount]);
end;

procedure IncludePlace(AStore: TLedgerStore; const APlace: TCashPlace; AIncluded: Boolean);
begin
  AStore.Exec('UPDATE source SET in_plan = :included WHERE id = :id', ['included', Ord(AIncluded), 'id', APlace.SourceId]);
end;

function CashItemsOf(AStore: TLedgerStore): TArray<TCashItem>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, day, every_months, last_month, kind, caption, amount FROM cash_item ORDER BY day, id', []);
  while not Query.Eof do
  begin
    var Item: TCashItem;
    Item.Id := Query.Fields[0].AsLargeInt;
    Item.Day := Query.Fields[1].AsString;
    Item.EveryMonths := Query.Fields[2].AsInteger;
    Item.LastMonth := Query.Fields[3].AsString;
    Item.Kind := TCashKind(Query.Fields[4].AsInteger);
    Item.Caption := Query.Fields[5].AsString;
    Item.Amount := Query.Fields[6].AsLargeInt;
    Result := Result + [Item];
    Query.Next;
  end;
end;

function CashItemOf(AStore: TLedgerStore; AId: Int64): TCashItem;
begin
  for var Item in CashItemsOf(AStore) do
    if Item.Id = AId then
      Exit(Item);
  raise ELedgerError.Create('예정이 없습니다.');
end;

procedure SaveCashItem(AStore: TLedgerStore; var AItem: TCashItem);
begin
  AItem.Caption := Trim(AItem.Caption);
  if AItem.Caption = '' then
    raise ELedgerError.Create('내용을 적으십시오.');
  if AItem.Day = '' then
    raise ELedgerError.Create('날짜를 적으십시오.');
  if AItem.Amount = 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  if AItem.EveryMonths = 0 then
    AItem.LastMonth := '';
  if (AItem.LastMonth <> '') and (AItem.LastMonth < Copy(AItem.Day, 1, 7)) then
    raise ELedgerError.Create('끝나는 달이 첫 날짜보다 빠릅니다.');
  if AItem.Id = 0 then
  begin
    AStore.Exec('INSERT INTO cash_item (day, kind, caption, amount) VALUES (:day, :kind, :caption, :amount)',
      ['day', AItem.Day, 'kind', Ord(AItem.Kind), 'caption', AItem.Caption, 'amount', AItem.Amount]);
    AItem.Id := AStore.LastId;
  end;
  AStore.Exec('UPDATE cash_item SET day = :day, every_months = :every, last_month = :last, kind = :kind, caption = :caption, ' +
    'amount = :amount WHERE id = :id', ['day', AItem.Day, 'every', AItem.EveryMonths, 'last', AItem.LastMonth,
    'kind', Ord(AItem.Kind), 'caption', AItem.Caption, 'amount', AItem.Amount, 'id', AItem.Id]);
end;

procedure DeleteCashItem(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Atomic(procedure
    begin
      AStore.Exec('DELETE FROM cash_change WHERE origin = :origin AND item_key LIKE :key',
        ['origin', Ord(coItem), 'key', IntToStr(AId) + '/%']);
      AStore.Exec('DELETE FROM cash_item WHERE id = :id', ['id', AId]);
    end);
end;

{ ---- the plan ---- }

{ to the business, or from it }
function SignOf(AKind: TEntryKind): Integer;
begin
  Result := if AKind in [ekIncome, ekAssetSell] then 1 else -1;
end;

function ReadChanges(AStore: TLedgerStore): TDictionary<string, TLineChange>;
begin
  Result := TDictionary<string, TLineChange>.Create;
  var Query := autofree AStore.Open('SELECT origin, item_key, day, amount, state FROM cash_change', []);
  while not Query.Eof do
  begin
    var Change: TLineChange;
    Change.Day := Query.Fields[2].AsString;
    Change.HasAmount := not Query.Fields[3].IsNull;
    Change.Amount := if Change.HasAmount then Query.Fields[3].AsLargeInt else 0;
    Change.State := TLineState(Query.Fields[4].AsInteger);
    Result.Add(Query.Fields[0].AsString + ':' + Query.Fields[1].AsString, Change);
    Query.Next;
  end;
end;

{ the balances, and what has moved since the days they are of }
function MoneyNow(AStore: TLedgerStore; const AToday: string; out ABalanceDay: string; out AAmount: Int64): Boolean;
begin
  ABalanceDay := '';
  AAmount := 0;
  { the last day the balances of the banks and of the cash know of; '' none }
  var BankDay := '';
  var CashDay := '';
  for var Place in CashPlaces(AStore) do
  begin
    if not Place.Included or (Place.Day = '') then
      Continue;
    AAmount := AAmount + Place.Amount;
    if (ABalanceDay = '') or (Place.Day < ABalanceDay) then
      ABalanceDay := Place.Day;
    if Place.InCash then
      CashDay := Place.Day
    else if Place.Day > BankDay then
      BankDay := Place.Day;
  end;
  Result := ABalanceDay <> '';
  if not Result then
    Exit;

  { what the bank's file brought is in its balance }
  var Entries := autofree AStore.Open('''
    SELECT e.kind, SUM(e.amount + e.vat) AS total
    FROM entry e
    WHERE e.entry_date <= :today AND e.account_code <> 'depreciation'
      AND ((e.payment = 0 AND :cash_known <> '' AND e.entry_date > :cash_day)
        OR (e.payment = 3 AND :bank_known <> '' AND e.entry_date > :bank_day AND NOT EXISTS (
          SELECT 1 FROM received_entry x JOIN received r ON r.id = x.received_id JOIN source s ON s.id = r.source_id
          WHERE x.entry_id = e.id AND s.kind = 2)))
    GROUP BY e.kind
    ''', ['today', AToday, 'cash_known', CashDay, 'cash_day', CashDay, 'bank_known', BankDay, 'bank_day', BankDay]);
  while not Entries.Eof do
  begin
    AAmount := AAmount + SignOf(TEntryKind(Entries.Fields[0].AsInteger)) * Entries.Fields[1].AsLargeInt;
    Entries.Next;
  end;

  { what is not in the book has no way of payment: taken as through the bank }
  var MovedSince := if BankDay <> '' then BankDay else CashDay;
  var Paid := autofree AStore.Open('''
    SELECT p.entry_id, p.id, p.amount, e.kind FROM credit_payment p JOIN entry e ON e.id = p.entry_id
    WHERE p.paid_on > :since AND p.paid_on <= :today
    ''', ['since', MovedSince, 'today', AToday]);
  while not Paid.Eof do
  begin
    { not when the bank has told of the same money }
    for var Payment in PaymentsOfCredit(AStore, Paid.Fields[0].AsLargeInt) do
      if not Payment.ByBank and (Payment.Id = Paid.Fields[1].AsLargeInt) then
        AAmount := AAmount + SignOf(TEntryKind(Paid.Fields[3].AsInteger)) * Payment.Amount;
    Paid.Next;
  end;
  AAmount := AAmount + AStore.Number('SELECT COALESCE(SUM(amount), 0) FROM cash_change WHERE state = 1 AND origin = :origin ' +
    'AND day > :since AND day <= :today', ['origin', Ord(coItem), 'since', MovedSince, 'today', AToday]);
end;

function CashPlanOf(AStore: TLedgerStore; const AToday, ALastDay: string): TCashPlan;
var
  Plan: TCashPlan;
  Changes: TDictionary<string, TLineChange>;

  procedure AddLine(ALine: TCashLine);
  begin
    if Changes.TryGetValue(IntToStr(Ord(ALine.Origin)) + ':' + ALine.Key, var Change) then
    begin
      ALine.Status := TCashStatus(Ord(Change.State));
      if Change.Day <> '' then
        ALine.Day := Change.Day;
      if Change.HasAmount and (ALine.Origin <> coCredit) then
        ALine.Amount := Change.Amount;
      ALine.Changed := True;
    end;
    if ALine.Day > ALastDay then
      Exit;
    if ALine.Status = csExpected then
    begin
      ALine.Late := ALine.Day < AToday;
      ALine.Counted := not ALine.Late or (ALine.Amount < 0);
      if not ALine.Counted then
        Inc(Plan.LateInCount);
    end
    else if DayValue(ALine.Day) < DayValue(AToday) - ShownAfterDays then
      Exit;
    Plan.Lines := Plan.Lines + [ALine];
  end;

begin
  Plan := Default(TCashPlan);
  Plan.Today := AToday;
  Plan.LastDay := ALastDay;
  Plan.InUse := FindCashSetting(AStore, Plan.Setting);
  if not Plan.InUse then
    Exit(Plan);
  Plan.HasBalance := MoneyNow(AStore, AToday, Plan.BalanceDay, Plan.Now);
  var Ledgers := AStore.Ledgers;
  if not Plan.HasBalance or (Length(Ledgers) = 0) then
    Exit(Plan);

  Changes := autofree ReadChanges(AStore);
  { of the public holidays only, which are the same for every business }
  var Calendar := autofree TWorkCalendar.Create(AStore, Ledgers[0].BusinessId);
  var Partners := autofree TDictionary<string, TPartner>.Create;
  for var Partner in AStore.Partners do
    Partners.AddOrSetValue(Partner.PartnerName, Partner);

  { what comes back and is not in the book yet }
  for var Ledger in Ledgers do
  begin
    var ByCard := autofree TDictionary<Int64, Boolean>.Create;
    for var Due in DueEntries(AStore, Ledger.Id, ALastDay) do
    begin
      if Due.Entry.EntryDate < Plan.Setting.StartsOn then
        Continue;
      if Due.Entry.Payment = pyCard then
      begin
        ByCard.AddOrSetValue(Due.RecurringId, True);
        Continue;
      end;
      var Line := Default(TCashLine);
      Line.Origin := coRecurring;
      Line.Key := IntToStr(Due.RecurringId) + '/' + Due.Month;
      Line.RecordId := Due.RecurringId;
      Line.LedgerId := Ledger.Id;
      Line.GroupName := '반복 거래';
      Line.Caption := Due.Entry.Description;
      Line.Amount := SignOf(Due.Entry.Kind) * (Due.Entry.Amount + Due.Entry.Vat);
      Line.Day := Due.Entry.EntryDate;
      if (Due.Entry.Payment = pyCredit) and Partners.TryGetValue(Due.Entry.PartnerName, var Partner) and
        (DueDayOf(Partner, Line.Day) <> '') then
        Line.Day := DueDayOf(Partner, Line.Day);
      if Due.Entry.Payment <> pyCash then
        Line.Day := Calendar.OnWorkday(Line.Day);
      AddLine(Line);
    end;
    Plan.CardCount := Plan.CardCount + Integer(ByCard.Count);
  end;

  for var Credit in CreditsOf(AStore, 0) do
  begin
    if Credit.Old then
    begin
      Inc(Plan.OldCount);
      Continue;
    end;
    var Line := Default(TCashLine);
    Line.Origin := coCredit;
    Line.Key := IntToStr(Credit.EntryId);
    Line.RecordId := Credit.EntryId;
    Line.LedgerId := Credit.LedgerId;
    Line.GroupName := if Credit.Incoming then '외상 받을 돈' else '외상 줄 돈';
    Line.Caption := Credit.PartnerName + (if Credit.PartnerName = '' then '' else ' ') + Credit.Description;
    Line.Amount := if Credit.Incoming then Credit.Left else -Credit.Left;
    if Credit.DueOn <> '' then
      Line.Day := Calendar.OnWorkday(Credit.DueOn)
    else if Credit.GivenDay = '' then
    begin
      Inc(Plan.UndatedCount);
      if Credit.Incoming then
        Plan.UndatedIn := Plan.UndatedIn + Credit.Left
      else
        Plan.UndatedOut := Plan.UndatedOut + Credit.Left;
      Continue;
    end;
    AddLine(Line);
  end;

  for var Item in CashItemsOf(AStore) do
  begin
    var Month := MonthNumber(Item.Day);
    var Last := if Item.EveryMonths = 0 then Month else MonthNumber(ALastDay);
    if Item.LastMonth <> '' then
      Last := Min(Last, MonthNumber(Item.LastMonth));
    while Month <= Last do
    begin
      var Line := Default(TCashLine);
      Line.Origin := coItem;
      Line.Key := IntToStr(Item.Id) + '/' + MonthText(Month);
      Line.RecordId := Item.Id;
      Line.GroupName := CashKindNames[Item.Kind];
      Line.Caption := Item.Caption;
      Line.Amount := Item.Amount;
      var Planned := DayIn(MonthText(Month), StrToInt(Copy(Item.Day, 9, 2)));
      Line.Day := Calendar.OnWorkday(Planned);
      if Planned >= Plan.Setting.StartsOn then
        AddLine(Line);
      if Item.EveryMonths = 0 then
        Break;
      Inc(Month, Item.EveryMonths);
    end;
  end;

  { entered in the book before their day }
  var Ahead := autofree AStore.Open('SELECT id, ledger_id, entry_date, kind, description, amount + vat AS total FROM entry ' +
    'WHERE entry_date > :today AND entry_date <= :last AND payment IN (0, 3) AND account_code <> ''depreciation'' AND amount <> 0 ' +
    'ORDER BY entry_date, id', ['today', AToday, 'last', ALastDay]);
  while not Ahead.Eof do
  begin
    var Line := Default(TCashLine);
    Line.Origin := coEntry;
    Line.RecordId := Ahead.Fields[0].AsLargeInt;
    Line.LedgerId := Ahead.Fields[1].AsLargeInt;
    Line.Day := Ahead.Fields[2].AsString;
    Line.GroupName := '장부의 거래';
    Line.Caption := Ahead.Fields[4].AsString;
    Line.Amount := SignOf(TEntryKind(Ahead.Fields[3].AsInteger)) * Ahead.Fields[5].AsLargeInt;
    AddLine(Line);
    Ahead.Next;
  end;

  { of one day what comes in is first: the last line is the balance at its end, and none before it is lower }
  TArray.Sort<TCashLine>(Plan.Lines, TComparer<TCashLine>.Construct(function(const ALeft, ARight: TCashLine): Integer
    begin
      Result := CompareStr(ALeft.Day, ARight.Day);
      if Result = 0 then
        Result := Ord(ALeft.Amount < 0) - Ord(ARight.Amount < 0);
      if Result = 0 then
        Result := Ord(ALeft.Origin) - Ord(ARight.Origin);
      if Result = 0 then
        Result := CompareStr(ALeft.Key, ARight.Key);
    end));

  var Balance := Plan.Now;
  var Soon := DayText(DayValue(AToday) + 30);
  var Next := 0;
  var Lowest := High(Int64);
  for var DayNumber := Trunc(DayValue(AToday)) to Trunc(DayValue(ALastDay)) do
  begin
    var Day := DayText(DayNumber);
    while (Next <= High(Plan.Lines)) and (Plan.Lines[Next].Day <= Day) do
    begin
      if Plan.Lines[Next].Counted then
      begin
        var Amount := Plan.Lines[Next].Amount;
        Balance := Balance + Amount;
        if Day <= Soon then
          if Amount > 0 then
            Plan.ComingIn := Plan.ComingIn + Amount
          else
            Plan.GoingOut := Plan.GoingOut - Amount;
      end;
      Plan.Lines[Next].Balance := Balance;
      Inc(Next);
    end;
    var AtEnd: TDayBalance;
    AtEnd.Day := Day;
    AtEnd.Amount := Balance;
    Plan.Days := Plan.Days + [AtEnd];
    if Balance < Lowest then
    begin
      Lowest := Balance;
      Plan.LowestDay := Day;
    end;
    if (Plan.ShortDay = '') and ((Balance < 0) or (Balance < Plan.Setting.Keep)) then
    begin
      Plan.ShortDay := Day;
      Plan.ShortBalance := Balance;
    end;
  end;
  Plan.Lowest := Lowest;
  Result := Plan;
end;

function TCashPlan.Notes: TArray<string>;
begin
  Result := nil;
  if UndatedCount > 0 then
  begin
    var Sums: TArray<string> := nil;
    if UndatedIn > 0 then
      Sums := Sums + ['받을 돈 ' + Won(UndatedIn) + '원'];
    if UndatedOut > 0 then
      Sums := Sums + ['줄 돈 ' + Won(UndatedOut) + '원'];
    Result := Result + ['날짜를 모르는 외상 ' + IntToStr(UndatedCount) + '건(' + string.Join(', ', Sums) + ')은 넣지 않았습니다.'];
  end;
  if OldCount > 0 then
    Result := Result + ['시작일 ' + Setting.StartsOn + ' 전의 외상 ' + IntToStr(OldCount) + '건은 다 갚은 것으로 보았습니다.'];
  if LateInCount > 0 then
    Result := Result + ['날이 지난 입금 ' + IntToStr(LateInCount) + '건은 잔액에 넣지 않았습니다.'];
  if CardCount > 0 then
    Result := Result + ['카드로 내는 반복 거래 ' + IntToStr(CardCount) + '건은 넣지 않았습니다.'];
  Result := Result + ['카드대금, 카드 매출 입금, 세금은 예정으로 적은 것만 들어 있습니다.'];
end;

{ ---- what the user does with a line ---- }

procedure WriteChange(AStore: TLedgerStore; const ALine: TCashLine; const ADay: string; const AAmount: Variant; AState: TLineState);
begin
  if ALine.Origin = coEntry then
    raise ELedgerError.Create('장부에 적은 거래는 장부에서 고칩니다.');
  AStore.Exec('INSERT OR REPLACE INTO cash_change (origin, item_key, day, amount, state) VALUES (:origin, :key, :day, :amount, :state)',
    ['origin', Ord(ALine.Origin), 'key', ALine.Key, 'day', ADay, 'amount', AAmount, 'state', Ord(AState)]);
end;

procedure ChangeLine(AStore: TLedgerStore; const ALine: TCashLine; const ADay: string; AAmount: Int64);
begin
  if ADay = '' then
    raise ELedgerError.Create('날짜를 적으십시오.');
  if AAmount = 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  var Amount: Variant := Null;
  if ALine.Origin <> coCredit then
    Amount := AAmount;
  WriteChange(AStore, ALine, ADay, Amount, lsChanged);
end;

procedure LeaveOutLine(AStore: TLedgerStore; const ALine: TCashLine);
begin
  WriteChange(AStore, ALine, ALine.Day, Null, lsLeftOut);
end;

procedure RestoreLine(AStore: TLedgerStore; const ALine: TCashLine);
begin
  AStore.Exec('DELETE FROM cash_change WHERE origin = :origin AND item_key = :key', ['origin', Ord(ALine.Origin), 'key', ALine.Key]);
end;

{ on the day it was paid, with the amount the plan had }
procedure PostLine(AStore: TLedgerStore; const ALine: TCashLine; const ADay, ALastDay: string);
begin
  for var Due in DueEntries(AStore, ALine.LedgerId, ALastDay) do
    if IntToStr(Due.RecurringId) + '/' + Due.Month = ALine.Key then
    begin
      var Posted := Due;
      { what is on credit is in the book on the day of the dealing, whenever it is paid }
      if Posted.Entry.Payment <> pyCredit then
        Posted.Entry.EntryDate := ADay;
      var Gross := Abs(ALine.Amount);
      if Gross <> Abs(Due.Entry.Amount + Due.Entry.Vat) then
        if Due.Entry.Vat <> 0 then
          SplitGross(Gross, Posted.Entry.Amount, Posted.Entry.Vat)
        else
          Posted.Entry.Amount := Gross;
      PostEntries(AStore, [Posted]);
      RestoreLine(AStore, ALine);
      Exit;
    end;
end;

procedure FinishLines(AStore: TLedgerStore; const ALines: TArray<TCashLine>; const AToday: string);
begin
  AStore.Atomic(procedure
    begin
      for var Line in ALines do
      begin
        if Line.Status <> csExpected then
          Continue;
        var Day := if Line.Day < AToday then Line.Day else AToday;
        case Line.Origin of
          coRecurring:
            PostLine(AStore, Line, Day, if Line.Day > AToday then Line.Day else AToday);
          coCredit:
            begin
              if FindCredit(AStore, Line.RecordId, var Credit) then
                AddCreditPayment(AStore, Credit, if Day < Credit.EntryDate then Credit.EntryDate else Day, Credit.Left, AToday);
              RestoreLine(AStore, Line);
            end;
        else
          WriteChange(AStore, Line, Day, Line.Amount, lsDone);
        end;
      end;
    end);
end;

{ ---- as a table ---- }

function ShortageText(const APlan: TCashPlan): string;
begin
  if APlan.ShortDay = '' then
    Exit('');
  var When := IntToStr(StrToInt(Copy(APlan.ShortDay, 6, 2))) + '월 ' + IntToStr(StrToInt(Copy(APlan.ShortDay, 9, 2))) + '일';
  Result := if APlan.ShortBalance < 0 then When + '에 ' + Won(-APlan.ShortBalance) + '원이 모자랍니다.'
    else When + '의 잔액이 ' + Won(APlan.ShortBalance) + '원으로, 남겨 둘 금액보다 적습니다.';
end;

function CashSheet(const APlan: TCashPlan; AGrouping: TCashGrouping): TSheet;

  function Shortage(ABalance: Int64): string;
  begin
    Result := if ABalance < 0 then '모자람' else if ABalance < APlan.Setting.Keep then '남겨 둘 금액보다 적음' else '';
  end;

begin
  Result := Default(TSheet);
  Result.Title := '자금계획';
  Result.HeadLines := ['기간: ' + APlan.Today + ' ~ ' + APlan.LastDay, '지금 있는 돈: ' + Won(APlan.Now) + '원 (' + APlan.BalanceDay + ' 잔액부터)'];
  Result.FootLines := APlan.Notes;
  if AGrouping = cgDay then
  begin
    Result.AddColumn('날짜', 24, caCenter);
    Result.AddColumn('구분', 32);
    Result.AddColumn('내용', 62);
    Result.AddColumn('들어옴', 27, caRight);
    Result.AddColumn('나감', 27, caRight);
    Result.AddColumn('잔액', 29, caRight);
    Result.AddColumn('알림', 46);
    for var Line in APlan.Lines do
    begin
      var Notes: TArray<string> := nil;
      if Line.Late then
        Notes := Notes + [if Line.Counted then '지난 예정' else '지난 예정, 잔액에서 뺌'];
      if Line.Status <> csExpected then
        Notes := [if Line.Status = csDone then '끝남' else '뺌']
      else if Line.Changed then
        Notes := Notes + ['고침'];
      if Line.Counted and (Shortage(Line.Balance) <> '') then
        Notes := Notes + [Shortage(Line.Balance)];
      Result.AddRow([Line.Day, Line.GroupName, Line.Caption, if Line.Amount > 0 then Won(Line.Amount) else '',
        if Line.Amount < 0 then Won(-Line.Amount) else '', Won(Line.Balance), string.Join(', ', Notes)],
        if not Line.Counted then rsMuted else if Shortage(Line.Balance) <> '' then rsWarning else rsNormal);
    end;
    Exit;
  end;

  Result.AddColumn('기간', 50, caCenter);
  Result.AddColumn('들어옴', 32, caRight);
  Result.AddColumn('나감', 32, caRight);
  Result.AddColumn('마지막 잔액', 34, caRight);
  Result.AddColumn('가장 적은 잔액', 34, caRight);
  Result.AddColumn('알림', 46);
  var First := 0;
  var Next := 0;
  while First <= High(APlan.Days) do
  begin
    var Start := DayValue(APlan.Days[First].Day);
    { a week ends on its Sunday }
    var Final := DayText(if AGrouping = cgWeek then Start + 7 - DayOfTheWeek(Start) else EndOfTheMonth(Start));
    var Last := First;
    var Lowest := APlan.Days[First].Amount;
    while (Last < High(APlan.Days)) and (APlan.Days[Last + 1].Day <= Final) do
    begin
      Inc(Last);
      Lowest := Min(Lowest, APlan.Days[Last].Amount);
    end;
    var ComingIn: Int64 := 0;
    var GoingOut: Int64 := 0;
    while (Next <= High(APlan.Lines)) and (APlan.Lines[Next].Day <= APlan.Days[Last].Day) do
    begin
      if APlan.Lines[Next].Counted then
        if APlan.Lines[Next].Amount > 0 then
          ComingIn := ComingIn + APlan.Lines[Next].Amount
        else
          GoingOut := GoingOut - APlan.Lines[Next].Amount;
      Inc(Next);
    end;
    Result.AddRow([APlan.Days[First].Day + ' ~ ' + Copy(APlan.Days[Last].Day, 6, 5), WonOrBlank(ComingIn), WonOrBlank(GoingOut),
      Won(APlan.Days[Last].Amount), Won(Lowest), Shortage(Lowest)], if Shortage(Lowest) <> '' then rsWarning else rsNormal);
    First := Last + 1;
  end;
end;

end.
