unit Ledger.Credits;

{ Dealings on credit: what is left of them, when it is due, and what was paid. The book has them on the day of the dealing;
  a payment is no entry of its own. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  TCredit = record
    EntryId: Int64;
    LedgerId: Int64;
    EntryDate: string;
    { to be received; otherwise to be paid }
    Incoming: Boolean;
    PartnerName: string;
    Description: string;
    { with the tax }
    Total: Int64;
    { of which paid, or taken back by a return to the same partner }
    Paid: Int64;
    { by what was agreed with the partner; '' not known }
    DueOn: string;
    { by what the user said of this one in the plan; '' nothing }
    GivenDay: string;
    { from before the plan begins, and not named by the user: taken as paid }
    Old: Boolean;
    function Left: Int64;
  end;

  TCreditPayment = record
    Id: Int64;
    PaidOn: string;
    Amount: Int64;
    { found among what the bank's file brought: it is undone there }
    ByBank: Boolean;
  end;

{ those with something left, the oldest first. ALedgerId 0: of every ledger }
function CreditsOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TCredit>;
{ False when nothing is left of it, or it is no such dealing }
function FindCredit(AStore: TLedgerStore; AEntryId: Int64; out ACredit: TCredit): Boolean;
{ '' when nothing was agreed }
function DueDayOf(const APartner: TPartner; const ADay: string): string;

{ the same money told by the user and by the bank is there once, as the bank's }
function PaymentsOfCredit(AStore: TLedgerStore; AEntryId: Int64): TArray<TCreditPayment>;
procedure AddCreditPayment(AStore: TLedgerStore; const ACredit: TCredit; const APaidOn: string; AAmount: Int64;
  const AToday: string);
procedure DeleteCreditPayment(AStore: TLedgerStore; AId: Int64);

{ what is to be received first; the old ones are not in the sums }
function CreditSheet(const ACredits: TArray<TCredit>): TSheet;
function CreditPaymentSheet(const APayments: TArray<TCreditPayment>): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.Generics.Collections,
  Ledger.Vouchers;
{$ENDREGION}

function TCredit.Left: Int64;
begin
  Result := Total - Paid;
end;

function DueDayOf(const APartner: TPartner; const ADay: string): string;
begin
  if (APartner.PayMonths = 0) and (APartner.PayDay = 0) then
    Exit('');
  Result := if APartner.PayMonths = 0 then DayText(DayValue(ADay) + APartner.PayDay)
    else DayIn(MonthText(MonthNumber(ADay) + APartner.PayMonths), APartner.PayDay);
end;

function PaymentsOfCredit(AStore: TLedgerStore; AEntryId: Int64): TArray<TCreditPayment>;
begin
  Result := nil;
  var ByBank := autofree AStore.Open('SELECT id, used_on, amount FROM received WHERE settles = :entry AND state = 2 ' +
    'AND amount IS NOT NULL ORDER BY used_on, id', ['entry', AEntryId]);
  while not ByBank.Eof do
  begin
    var Payment: TCreditPayment;
    Payment.Id := ByBank.Fields[0].AsLargeInt;
    Payment.PaidOn := ByBank.Fields[1].AsString;
    Payment.Amount := ByBank.Fields[2].AsLargeInt;
    Payment.ByBank := True;
    Result := Result + [Payment];
    ByBank.Next;
  end;

  var Unmatched: TArray<Int64> := nil;
  for var Payment in Result do
    Unmatched := Unmatched + [Payment.Amount];
  var Told := autofree AStore.Open('SELECT id, paid_on, amount FROM credit_payment WHERE entry_id = :entry ORDER BY paid_on, id',
    ['entry', AEntryId]);
  while not Told.Eof do
  begin
    var Payment: TCreditPayment;
    Payment.Id := Told.Fields[0].AsLargeInt;
    Payment.PaidOn := Told.Fields[1].AsString;
    Payment.Amount := Told.Fields[2].AsLargeInt;
    Payment.ByBank := False;
    Told.Next;
    var Same := -1;
    for var I := 0 to High(Unmatched) do
      if (Same < 0) and (Unmatched[I] = Payment.Amount) then
        Same := I;
    if Same >= 0 then
      Unmatched[Same] := 0
    else
      Result := Result + [Payment];
  end;
end;

function CreditsOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TCredit>;
begin
  var StartsOn := '';
  var Setting := autofree AStore.Open('SELECT starts_on FROM cash_setting', []);
  if not Setting.Eof then
    StartsOn := Setting.Fields[0].AsString;

  { most have none, and are not asked about }
  var WithPayment := autofree TDictionary<Int64, Boolean>.Create;
  var Payments := autofree AStore.Open('SELECT settles FROM received WHERE settles IS NOT NULL ' +
    'UNION SELECT entry_id FROM credit_payment', []);
  while not Payments.Eof do
  begin
    WithPayment.AddOrSetValue(Payments.Fields[0].AsLargeInt, True);
    Payments.Next;
  end;
  var Partners := autofree TDictionary<string, TPartner>.Create;
  for var Partner in AStore.Partners do
    Partners.AddOrSetValue(Partner.PartnerName, Partner);

  var Found: TArray<TCredit> := nil;
  var Returns: TArray<TCredit> := nil;
  var Query := autofree AStore.Open('''
    SELECT e.id, e.ledger_id, e.entry_date, e.kind, e.partner_name, e.description, e.amount + e.vat AS total, c.day
    FROM entry e LEFT JOIN cash_change c ON c.origin = 1 AND c.item_key = CAST(e.id AS TEXT)
    WHERE e.payment = 1 AND e.amount <> 0 AND e.account_code <> 'depreciation' AND (:every = 0 OR e.ledger_id = :ledger)
    ORDER BY e.entry_date, e.id
    ''', ['every', ALedgerId, 'ledger', ALedgerId]);
  while not Query.Eof do
  begin
    var Credit := Default(TCredit);
    Credit.EntryId := Query.Fields[0].AsLargeInt;
    Credit.LedgerId := Query.Fields[1].AsLargeInt;
    Credit.EntryDate := Query.Fields[2].AsString;
    Credit.Incoming := TEntryKind(Query.Fields[3].AsInteger) in [ekIncome, ekAssetSell];
    Credit.PartnerName := Query.Fields[4].AsString;
    Credit.Description := Query.Fields[5].AsString;
    Credit.Total := Query.Fields[6].AsLargeInt;
    Credit.GivenDay := Query.Fields[7].AsString;
    Credit.Old := (Credit.EntryDate < StartsOn) and (Credit.GivenDay = '');
    Query.Next;
    if Credit.Total < 0 then
    begin
      Returns := Returns + [Credit];
      Continue;
    end;
    if WithPayment.ContainsKey(Credit.EntryId) then
      for var Payment in PaymentsOfCredit(AStore, Credit.EntryId) do
        Credit.Paid := Credit.Paid + Payment.Amount;
    Credit.Paid := Min(Credit.Paid, Credit.Total);
    if Partners.TryGetValue(Credit.PartnerName, var Partner) then
      Credit.DueOn := DueDayOf(Partner, Credit.EntryDate);
    Found := Found + [Credit];
  end;

  { goods sent back: less to pay to the same partner, of the oldest first }
  for var Return in Returns do
  begin
    var Rest := -Return.Total;
    for var I := 0 to High(Found) do
      if (Rest > 0) and (Found[I].LedgerId = Return.LedgerId) and (Found[I].Incoming = Return.Incoming) and
        (Found[I].PartnerName = Return.PartnerName) then
      begin
        var Part := Min(Rest, Found[I].Left);
        Found[I].Paid := Found[I].Paid + Part;
        Rest := Rest - Part;
      end;
  end;

  Result := nil;
  for var Credit in Found do
    if Credit.Left > 0 then
      Result := Result + [Credit];
end;

function FindCredit(AStore: TLedgerStore; AEntryId: Int64; out ACredit: TCredit): Boolean;
begin
  ACredit := Default(TCredit);
  for var Credit in CreditsOf(AStore, 0) do
    if Credit.EntryId = AEntryId then
    begin
      ACredit := Credit;
      Exit(True);
    end;
  Result := False;
end;

procedure AddCreditPayment(AStore: TLedgerStore; const ACredit: TCredit; const APaidOn: string; AAmount: Int64;
  const AToday: string);
begin
  if AAmount <= 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  if AAmount > ACredit.Left then
    raise ELedgerError.Create('남은 금액 ' + Won(ACredit.Left) + '원보다 많습니다.');
  if APaidOn = '' then
    raise ELedgerError.Create('날짜를 적으십시오.');
  if APaidOn < ACredit.EntryDate then
    raise ELedgerError.Create('거래한 날(' + ACredit.EntryDate + ')보다 빠릅니다.');
  if APaidOn > AToday then
    raise ELedgerError.Create('아직 오지 않은 날입니다.');
  AStore.Exec('INSERT INTO credit_payment (entry_id, paid_on, amount) VALUES (:entry, :day, :amount)',
    ['entry', ACredit.EntryId, 'day', APaidOn, 'amount', AAmount]);
end;

procedure DeleteCreditPayment(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Exec('DELETE FROM credit_payment WHERE id = :id', ['id', AId]);
end;

function CreditSheet(const ACredits: TArray<TCredit>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '외상 잔액';
  Result.AddColumn('구분', 20, caCenter);
  Result.AddColumn('일자', 22, caCenter);
  Result.AddColumn('거래처', 34);
  Result.AddColumn('거래내용', 40);
  Result.AddColumn('금액', 24, caRight);
  Result.AddColumn('갚은 금액', 24, caRight);
  Result.AddColumn('남은 금액', 24, caRight);
  Result.AddColumn('예정일', 40, caLeft);
  for var Incoming := True downto False do
  begin
    var Sum: Int64 := 0;
    var Count := 0;
    for var Credit in ACredits do
      if Credit.Incoming = Incoming then
      begin
        Result.AddRow([if Incoming then '받을 돈' else '줄 돈', Credit.EntryDate, Credit.PartnerName, Credit.Description,
          Won(Credit.Total), WonOrBlank(Credit.Paid), Won(Credit.Left),
          if Credit.Old then '시작일 전, 갚은 것으로 봄' else if Credit.GivenDay <> '' then Credit.GivenDay
          else if Credit.DueOn <> '' then Credit.DueOn else '날짜 없음'], if Credit.Old then rsMuted else rsNormal, Credit.EntryId);
        if not Credit.Old then
        begin
          Sum := Sum + Credit.Left;
          Inc(Count);
        end;
      end;
    if Count > 0 then
      Result.AddRow([if Incoming then '받을 돈' else '줄 돈', '', '합계', IntToStr(Count) + '건', '', '', Won(Sum), ''], rsTotal);
  end;
end;

function CreditPaymentSheet(const APayments: TArray<TCreditPayment>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '갚은 기록';
  Result.AddColumn('일자', 24, caCenter);
  Result.AddColumn('금액', 28, caRight);
  Result.AddColumn('출처', 60);
  for var Payment in APayments do
    Result.AddRow([Payment.PaidOn, Won(Payment.Amount), if Payment.ByBank then '은행 내역' else '직접 적음'], rsNormal, Payment.Id);
end;

end.
