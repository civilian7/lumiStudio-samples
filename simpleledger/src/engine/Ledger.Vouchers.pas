unit Ledger.Vouchers;

{ Many entries at once: changed or deleted together, and those that come back every month. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math,
  System.DateUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  { what is to be changed; the rest of an entry stays }
  TEntryChange = record
    { '' stays }
    AccountCode: string;
    SubId: Int64;
    { -1 stays }
    Evidence: Integer;
    Payment: Integer;
    ChangesPartner: Boolean;
    PartnerName: string;
    class function Nothing: TEntryChange; static;
    function IsNothing: Boolean;
  end;

  TRecurring = record
    Id: Int64;
    { of the month; 31 is the last day of a shorter one }
    Day: Integer;
    EveryMonths: Integer;
    { 'yyyy-mm' }
    FirstMonth: string;
    { '' without an end }
    LastMonth: string;
    { without its day and its id }
    Entry: TEntry;
  end;

  { an entry that is to be made for a month }
  TDueEntry = record
    RecurringId: Int64;
    Month: string;
    Entry: TEntry;
  end;

{ all of them or none. With other evidence the sum that was paid stays, and is divided anew when only one of the two has a
  tax of its own }
procedure ChangeEntries(AStore: TLedgerStore; const AIds: TArray<Int64>; const AChange: TEntryChange);
procedure DeleteEntries(AStore: TLedgerStore; const AIds: TArray<Int64>);

function RecurringsOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TRecurring>;
{ from an entry, for the months after it }
function RecurringFrom(const AEntry: TEntry): TRecurring;
procedure SaveRecurring(AStore: TLedgerStore; var ARecurring: TRecurring);
{ the entries it has made stay }
procedure DeleteRecurring(AStore: TLedgerStore; AId: Int64);

{ up to AToday, in the order of the days; not of closed years }
function DueEntries(AStore: TLedgerStore; ALedgerId: Int64; const AToday: string): TArray<TDueEntry>;
{ the entry was saved for the month }
procedure MarkDone(AStore: TLedgerStore; const ADue: TDueEntry; AEntryId: Int64);
{ how many }
function PostEntries(AStore: TLedgerStore; const ADue: TArray<TDueEntry>): Integer;
procedure SkipEntries(AStore: TLedgerStore; const ADue: TArray<TDueEntry>);

{ months since the year 0, to count with; and back to 'yyyy-mm' }
function MonthNumber(const AMonth: string): Integer;
function MonthText(ANumber: Integer): string;
{ the day of a month 'yyyy-mm', or its last one when it is shorter }
function DayIn(const AMonth: string; ADay: Integer): string;

function RecurringSheet(const ARecurrings: TArray<TRecurring>): TSheet;
function DueSheet(const ADue: TArray<TDueEntry>): TSheet;

implementation

class function TEntryChange.Nothing: TEntryChange;
begin
  Result := Default(TEntryChange);
  Result.Evidence := -1;
  Result.Payment := -1;
end;

function TEntryChange.IsNothing: Boolean;
begin
  Result := (AccountCode = '') and (Evidence < 0) and (Payment < 0) and not ChangesPartner;
end;

{ the price has its tax beside it }
function IsTaxed(AStore: TLedgerStore; const AEntry: TEntry): Boolean;
begin
  var VatType := AStore.VatTypeOn(AStore.LedgerOf(AEntry.LedgerId).BusinessId, AEntry.EntryDate);
  Result := UsualVat(VatType, AEntry.Kind, AEntry.Evidence, 1000) <> 0;
end;

procedure ChangeEntries(AStore: TLedgerStore; const AIds: TArray<Int64>; const AChange: TEntryChange);
begin
  AStore.Atomic(procedure
    begin
      for var Id in AIds do
      begin
        var Entry := AStore.EntryOf(Id);
        if AChange.AccountCode <> '' then
        begin
          Entry.AccountCode := AChange.AccountCode;
          Entry.SubId := AChange.SubId;
        end;
        if AChange.ChangesPartner then
          Entry.PartnerName := AChange.PartnerName;
        if (AChange.Evidence >= 0) and (AChange.Evidence <> Ord(Entry.Evidence)) then
        begin
          var WasTaxed := IsTaxed(AStore, Entry);
          Entry.Evidence := TEvidence(AChange.Evidence);
          if Entry.Evidence = evCard then
            Entry.Payment := pyCard;
          var Paid := Entry.Amount + Entry.Vat;
          if WasTaxed and not IsTaxed(AStore, Entry) then
          begin
            Entry.Amount := Paid;
            Entry.Vat := 0;
          end
          else if not WasTaxed and IsTaxed(AStore, Entry) and (Entry.Vat = 0) then
            SplitGross(Paid, Entry.Amount, Entry.Vat);
        end;
        if AChange.Payment >= 0 then
          Entry.Payment := TPayment(AChange.Payment);
        AStore.SaveEntry(Entry);
      end;
    end);
end;

procedure DeleteEntries(AStore: TLedgerStore; const AIds: TArray<Int64>);
begin
  AStore.Atomic(procedure
    begin
      for var Id in AIds do
        AStore.DeleteEntry(Id);
    end);
end;

{ ---- what comes back ---- }

{ months counted from the year 0 }
function MonthNumber(const AMonth: string): Integer;
begin
  Result := StrToInt(Copy(AMonth, 1, 4)) * 12 + StrToInt(Copy(AMonth, 6, 2)) - 1;
end;

function MonthText(ANumber: Integer): string;
begin
  Result := Format('%.4d-%.2d', [ANumber div 12, ANumber mod 12 + 1]);
end;

function DayIn(const AMonth: string; ADay: Integer): string;
begin
  var Last := DaysInAMonth(StrToInt(Copy(AMonth, 1, 4)), StrToInt(Copy(AMonth, 6, 2)));
  Result := AMonth + Format('-%.2d', [Min(ADay, Last)]);
end;

function RecurringsOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TRecurring>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, day, every_months, first_month, last_month, account_code, description, ' +
    'partner_name, amount, vat, evidence, payment, memo, COALESCE(sub_id, 0) AS sub_ref, ' +
    'COALESCE((SELECT s.name FROM sub_account s WHERE s.id = sub_id), '''') AS sub_name FROM recurring WHERE ledger_id = :ledger ORDER BY day, id',
    ['ledger', ALedgerId]);
  while not Query.Eof do
  begin
    var Recurring := Default(TRecurring);
    Recurring.Id := Query.Fields[0].AsLargeInt;
    Recurring.Day := Query.Fields[1].AsInteger;
    Recurring.EveryMonths := Query.Fields[2].AsInteger;
    Recurring.FirstMonth := Query.Fields[3].AsString;
    Recurring.LastMonth := Query.Fields[4].AsString;
    Recurring.Entry.LedgerId := ALedgerId;
    Recurring.Entry.AccountCode := Query.Fields[5].AsString;
    Recurring.Entry.Kind := AccountOf(Recurring.Entry.AccountCode).Kind;
    Recurring.Entry.Description := Query.Fields[6].AsString;
    Recurring.Entry.PartnerName := Query.Fields[7].AsString;
    Recurring.Entry.Amount := Query.Fields[8].AsLargeInt;
    Recurring.Entry.Vat := Query.Fields[9].AsLargeInt;
    Recurring.Entry.Evidence := TEvidence(Query.Fields[10].AsInteger);
    Recurring.Entry.Payment := TPayment(Query.Fields[11].AsInteger);
    Recurring.Entry.Memo := Query.Fields[12].AsString;
    Recurring.Entry.SubId := Query.Fields[13].AsLargeInt;
    Recurring.Entry.SubName := Query.Fields[14].AsString;
    Result := Result + [Recurring];
    Query.Next;
  end;
end;

function RecurringFrom(const AEntry: TEntry): TRecurring;
begin
  Result := Default(TRecurring);
  Result.Day := StrToInt(Copy(AEntry.EntryDate, 9, 2));
  Result.EveryMonths := 1;
  Result.FirstMonth := MonthText(MonthNumber(AEntry.EntryDate) + 1);
  Result.Entry := AEntry;
  Result.Entry.Id := 0;
end;

procedure SaveRecurring(AStore: TLedgerStore; var ARecurring: TRecurring);
begin
  var Day := '';
  for var Month in [ARecurring.FirstMonth, ARecurring.LastMonth] do
    if (Month <> '') and ((Length(Month) <> 7) or not TryParseDay(Month + '-01', Day)) then
      raise ELedgerError.Create('"' + Month + '"은 달이 아닙니다. 2026-01처럼 적으십시오.');
  if ARecurring.FirstMonth = '' then
    raise ELedgerError.Create('시작하는 달을 적으십시오.');
  if (ARecurring.LastMonth <> '') and (ARecurring.LastMonth < ARecurring.FirstMonth) then
    raise ELedgerError.Create('끝나는 달이 시작하는 달보다 빠릅니다.');
  if (ARecurring.Day < 1) or (ARecurring.Day > 31) then
    raise ELedgerError.Create('날은 1에서 31까지입니다.');
  ARecurring.Entry.Description := Trim(ARecurring.Entry.Description);
  if ARecurring.Entry.Description = '' then
    raise ELedgerError.Create('거래내용을 적으십시오.');
  if ARecurring.Entry.Amount = 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  if (ARecurring.Entry.AssetId <> 0) or not (AccountOf(ARecurring.Entry.AccountCode).Kind in [ekIncome, ekExpense]) or
    (ARecurring.Entry.AccountCode = DepreciationAccount) then
    raise ELedgerError.Create('사업용 자산과 감가상각비는 자산대장에서 적습니다.');

  if ARecurring.Id = 0 then
  begin
    AStore.Exec('INSERT INTO recurring (ledger_id, day, every_months, first_month, account_code, description, amount, ' +
      'evidence, payment) VALUES (:ledger, :day, :every, :first, :account, :description, :amount, 0, 0)',
      ['ledger', ARecurring.Entry.LedgerId, 'day', ARecurring.Day, 'every', ARecurring.EveryMonths,
      'first', ARecurring.FirstMonth, 'account', ARecurring.Entry.AccountCode, 'description', ARecurring.Entry.Description,
      'amount', ARecurring.Entry.Amount]);
    ARecurring.Id := AStore.LastId;
  end;
  var SubRef: Variant := Null;
  if ARecurring.Entry.SubId <> 0 then
    SubRef := ARecurring.Entry.SubId;
  AStore.Exec('UPDATE recurring SET day = :day, every_months = :every, first_month = :first, last_month = :last, ' +
    'account_code = :account, description = :description, partner_name = :partner, amount = :amount, vat = :vat, ' +
    'evidence = :evidence, payment = :payment, memo = :memo, sub_id = :sub WHERE id = :id',
    ['day', ARecurring.Day, 'every', ARecurring.EveryMonths, 'first', ARecurring.FirstMonth, 'last', ARecurring.LastMonth,
    'account', ARecurring.Entry.AccountCode, 'description', ARecurring.Entry.Description,
    'partner', Trim(ARecurring.Entry.PartnerName), 'amount', ARecurring.Entry.Amount, 'vat', ARecurring.Entry.Vat,
    'evidence', Ord(ARecurring.Entry.Evidence), 'payment', Ord(ARecurring.Entry.Payment),
    'memo', Trim(ARecurring.Entry.Memo), 'sub', SubRef, 'id', ARecurring.Id]);
end;

procedure DeleteRecurring(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Exec('DELETE FROM recurring WHERE id = :id', ['id', AId]);
end;

function DueEntries(AStore: TLedgerStore; ALedgerId: Int64; const AToday: string): TArray<TDueEntry>;
begin
  Result := nil;
  for var Recurring in RecurringsOf(AStore, ALedgerId) do
  begin
    var Last := MonthNumber(AToday);
    if Recurring.LastMonth <> '' then
      Last := Min(Last, MonthNumber(Recurring.LastMonth));
    var Number := MonthNumber(Recurring.FirstMonth);
    while Number <= Last do
    begin
      var Due: TDueEntry;
      Due.RecurringId := Recurring.Id;
      Due.Month := MonthText(Number);
      Due.Entry := Recurring.Entry;
      Due.Entry.EntryDate := DayIn(Due.Month, Recurring.Day);
      Inc(Number, Recurring.EveryMonths);
      if (Due.Entry.EntryDate > AToday) or AStore.IsClosed(ALedgerId, YearOf(Due.Entry.EntryDate)) or
        (AStore.Number('SELECT COUNT(*) FROM recurring_done WHERE recurring_id = :id AND month = :month',
        ['id', Recurring.Id, 'month', Due.Month]) > 0) then
        Continue;
      { the business may have become one that does not part the tax }
      if (Due.Entry.Vat <> 0) and
        (AStore.VatTypeOn(AStore.LedgerOf(ALedgerId).BusinessId, Due.Entry.EntryDate) <> vtGeneral) then
      begin
        Due.Entry.Amount := Due.Entry.Amount + Due.Entry.Vat;
        Due.Entry.Vat := 0;
      end;

      var Position := Length(Result);
      while (Position > 0) and (Result[Position - 1].Entry.EntryDate > Due.Entry.EntryDate) do
        Dec(Position);
      Result := Copy(Result, 0, Position) + [Due] + Copy(Result, Position, Length(Result));
    end;
  end;
end;

procedure MarkDone(AStore: TLedgerStore; const ADue: TDueEntry; AEntryId: Int64);
begin
  AStore.Exec('INSERT INTO recurring_done (recurring_id, month, entry_id) VALUES (:id, :month, :entry)',
    ['id', ADue.RecurringId, 'month', ADue.Month, 'entry', AEntryId]);
end;

function PostEntries(AStore: TLedgerStore; const ADue: TArray<TDueEntry>): Integer;
begin
  AStore.Atomic(procedure
    begin
      for var Due in ADue do
      begin
        var Entry := Due.Entry;
        Entry.Id := 0;
        AStore.SaveEntry(Entry);
        MarkDone(AStore, Due, Entry.Id);
      end;
    end);
  Result := Length(ADue);
end;

procedure SkipEntries(AStore: TLedgerStore; const ADue: TArray<TDueEntry>);
begin
  AStore.Atomic(procedure
    begin
      for var Due in ADue do
        AStore.Exec('INSERT INTO recurring_done (recurring_id, month) VALUES (:id, :month)',
          ['id', Due.RecurringId, 'month', Due.Month]);
    end);
end;

function RecurringSheet(const ARecurrings: TArray<TRecurring>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '반복 거래';
  Result.AddColumn('주기', 21, caCenter);
  Result.AddColumn('날', 12, caCenter);
  Result.AddColumn('계정과목', 24);
  Result.AddColumn('거래내용', 32);
  Result.AddColumn('금액', 21, caRight);
  Result.AddColumn('부가세', 17, caRight);
  Result.AddColumn('기간', 31);
  for var Recurring in ARecurrings do
    Result.AddRow([if Recurring.EveryMonths = 1 then '매달' else if Recurring.EveryMonths = 12 then '매년' else
      IntToStr(Recurring.EveryMonths) + '개월마다', if Recurring.Day = 31 then '말일' else IntToStr(Recurring.Day) + '일',
      Recurring.Entry.AccountCaption, Recurring.Entry.Description, Won(Recurring.Entry.Amount),
      WonOrBlank(Recurring.Entry.Vat), Recurring.FirstMonth + ' ~ ' + Recurring.LastMonth], rsNormal, Recurring.Id);
end;

function DueSheet(const ADue: TArray<TDueEntry>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '등록할 반복 거래';
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('계정과목', 26);
  Result.AddColumn('거래내용', 40);
  Result.AddColumn('금액', 23, caRight);
  Result.AddColumn('부가세', 18, caRight);
  Result.AddColumn('거래처', 29);
  for var Due in ADue do
    Result.AddRow([Due.Entry.EntryDate, Due.Entry.AccountCaption, Due.Entry.Description,
      Won(Due.Entry.Amount), WonOrBlank(Due.Entry.Vat), Due.Entry.PartnerName]);
end;

end.
