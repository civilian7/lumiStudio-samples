unit CashTests;

{ The money ahead and the dealings on credit. The numbers of TestExample are those of docs/cash-plan-design.md. }

interface

{$REGION 'uses'}
uses
  InboxTests;
{$ENDREGION}

procedure RunCashTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Vouchers,
  Ledger.Inbox,
  Ledger.Reports,
  Ledger.Credits,
  Ledger.CashPlan,
  Ledger.Exchange,
  Data.Excel.Xlsx.Book;
{$ENDREGION}

const
  Today = '2027-03-02';

var
  Check: TCheckProc;
  Refused: TRefusedProc;
  Folder: string;

procedure Same(AGot, AWanted: Int64; const AWhat: string);
begin
  Check(AGot = AWanted, AWhat + ': got ' + IntToStr(AGot) + ', wanted ' + IntToStr(AWanted));
end;

procedure SameText(const AGot, AWanted, AWhat: string);
begin
  Check(AGot = AWanted, AWhat + ': got ' + AGot + ', wanted ' + AWanted);
end;

function NewStore(const AName: string; out ALedgerId: Int64): TLedgerStore;
begin
  var FileName := Folder + AName + '.db';
  for var Ending in ['', '-wal', '-shm'] do
    DeleteFile(FileName + Ending);
  Result := TLedgerStore.Create(FileName);
  var Business := Default(TBusiness);
  Business.TradeName := '자금';
  Business.OpenedOn := '2025-01-02';
  Business.SmallBusiness := True;
  Result.SaveBusiness(Business);
  var Ledger := Default(TLedger);
  Ledger.BusinessId := Business.Id;
  Ledger.IncomeType := 40;
  Result.SaveLedger(Ledger);
  ALedgerId := Ledger.Id;
end;

function Post(AStore: TLedgerStore; ALedgerId: Int64; const ADay, AAccount: string; AAmount, AVat: Int64; APayment: TPayment;
  const APartner: string = ''): Int64;
begin
  var Entry := Default(TEntry);
  Entry.LedgerId := ALedgerId;
  Entry.EntryDate := ADay;
  Entry.AccountCode := AAccount;
  Entry.Kind := AccountOf(AAccount).Kind;
  Entry.Description := AccountOf(AAccount).Caption;
  Entry.PartnerName := APartner;
  Entry.Amount := AAmount;
  Entry.Vat := AVat;
  Entry.Evidence := if AVat <> 0 then evTaxInvoice else evNone;
  Entry.Payment := APayment;
  AStore.SaveEntry(Entry);
  Result := Entry.Id;
end;

procedure AddPartner(AStore: TLedgerStore; const AName: string; AMonths, ADay: Integer);
begin
  var Partner := Default(TPartner);
  Partner.PartnerName := AName;
  Partner.PayMonths := AMonths;
  Partner.PayDay := ADay;
  AStore.SavePartner(Partner);
end;

function AddRecurring(AStore: TLedgerStore; ALedgerId: Int64; ADay: Integer; const AFirst, AAccount: string; AAmount, AVat: Int64;
  APayment: TPayment): Int64;
begin
  var Recurring := Default(TRecurring);
  Recurring.Day := ADay;
  Recurring.EveryMonths := 1;
  Recurring.FirstMonth := AFirst;
  Recurring.Entry.LedgerId := ALedgerId;
  Recurring.Entry.AccountCode := AAccount;
  Recurring.Entry.Kind := AccountOf(AAccount).Kind;
  Recurring.Entry.Description := AccountOf(AAccount).Caption;
  Recurring.Entry.Amount := AAmount;
  Recurring.Entry.Vat := AVat;
  Recurring.Entry.Evidence := if AVat <> 0 then evTaxInvoice else evNone;
  Recurring.Entry.Payment := APayment;
  SaveRecurring(AStore, Recurring);
  Result := Recurring.Id;
end;

function AddItem(AStore: TLedgerStore; const ADay, ACaption: string; AAmount: Int64; AEvery: Integer = 0;
  const ALast: string = ''; AKind: TCashKind = ckOther): Int64;
begin
  var Item := Default(TCashItem);
  Item.Day := ADay;
  Item.Caption := ACaption;
  Item.Amount := AAmount;
  Item.EveryMonths := AEvery;
  Item.LastMonth := ALast;
  Item.Kind := AKind;
  SaveCashItem(AStore, Item);
  Result := Item.Id;
end;

procedure Start(AStore: TLedgerStore; const AFrom, ABalanceDay: string; ABalance: Int64);
begin
  var Setting := Default(TCashSetting);
  Setting.StartsOn := AFrom;
  SaveCashSetting(AStore, Setting);
  if ABalanceDay <> '' then
    SaveBalance(AStore, CashPlaces(AStore)[0], ABalanceDay, ABalance, Today);
end;

{ what is there now, with what is counted, is what is there at the end }
procedure CheckSum(const APlan: TCashPlan; const AWhat: string);
begin
  var Sum := APlan.Now;
  for var Line in APlan.Lines do
    if Line.Counted then
      Sum := Sum + Line.Amount;
  Same(APlan.Days[High(APlan.Days)].Amount, Sum, AWhat + ' adds up');
end;

function LineOf(const APlan: TCashPlan; const ACaption: string): TCashLine;
begin
  for var Line in APlan.Lines do
    if Pos(ACaption, Line.Caption) > 0 then
      Exit(Line);
  Result := Default(TCashLine);
end;

procedure TestExample;
begin
  var Store := autofree NewStore('cash-example', var Ledger);
  Check(not CashPlanOf(Store, Today, '2027-03-31').InUse, 'not used until it is begun');
  AddPartner(Store, '단골', 0, 30);
  Post(Store, Ledger, '2027-02-08', 'sales', 1500000, 150000, pyCredit, '단골');
  Post(Store, Ledger, '2027-03-01', 'sales', 800000, 80000, pyCredit, '단골');
  AddRecurring(Store, Ledger, 5, '2027-03', 'rent', 1000000, 100000, pyTransfer);
  AddRecurring(Store, Ledger, 25, '2027-03', 'salary', 2600000, 0, pyTransfer);
  { a Sunday }
  AddItem(Store, '2027-03-14', '카드대금', -2380000, 0, '', ckCardBill);
  var Form := IncomeStatementOf(Store, Ledger, 2027).Lines[22];

  Start(Store, '2027-01-01', '', 0);
  Check(not CashPlanOf(Store, Today, '2027-03-31').HasBalance, 'nothing without a balance');
  SaveBalance(Store, CashPlaces(Store)[0], Today, 4200000, Today);
  var Plan := CashPlanOf(Store, Today, '2027-03-31');
  Same(Plan.Now, 4200000, 'money now');
  Same(Length(Plan.Lines), 5, 'lines');
  var Days := ['2027-03-05', '2027-03-10', '2027-03-15', '2027-03-25', '2027-03-31'];
  var Balances: TArray<Int64> := [3100000, 4750000, 2370000, -230000, 650000];
  for var I := 0 to High(Plan.Lines) do
  begin
    SameText(Plan.Lines[I].Day, Days[I], 'day ' + IntToStr(I));
    Same(Plan.Lines[I].Balance, Balances[I], 'balance ' + IntToStr(I));
  end;
  SameText(Plan.LowestDay, '2027-03-25', 'lowest day');
  Same(Plan.Lowest, -230000, 'lowest');
  SameText(Plan.ShortDay, '2027-03-25', 'short on');
  Same(Plan.ComingIn, 2530000, 'coming in');
  Same(Plan.GoingOut, 6080000, 'going out');
  Same(Length(Plan.Days), 30, 'every day');
  CheckSum(Plan, 'example');
  Same(IncomeStatementOf(Store, Ledger, 2027).Lines[22], Form, 'the forms are as they were');

  { the tables }
  var ByDay := CashSheet(Plan, cgDay);
  Same(Length(ByDay.Rows), 5, 'a row for each line');
  SameText(ByDay.Rows[3].Cells[5], '△230,000', 'less than nothing');
  SameText(ByDay.Rows[3].Cells[6], '모자람', 'said in words');
  var ByMonth := CashSheet(Plan, cgMonth);
  Same(Length(ByMonth.Rows), 1, 'one month');
  SameText(ByMonth.Rows[0].Cells[3] + ' ' + ByMonth.Rows[0].Cells[4], '650,000 △230,000', 'its end and its lowest');
  var ByWeek := CashSheet(Plan, cgWeek);
  SameText(ByWeek.Rows[0].Cells[0], '2027-03-02 ~ 03-07', 'to the Sunday');
  Same(Length(ByWeek.Rows), 5, 'weeks');

  { the same numbers in Excel: a title, two lines, a blank one and the headings are before them }
  ExportSheets([ByDay], Folder + 'cash.xlsx');
  var Exported := autofree TXlsxBook.Open(Folder + 'cash.xlsx');
  Exported.Sheet(0).Load;
  for var I := 0 to High(Balances) do
    Same(Exported.Sheet(0).FindCell(6 + I, 6).Int, Balances[I], 'exported balance ' + IntToStr(I));

  SameText(ShortageText(Plan), '3월 25일에 230,000원이 모자랍니다.', 'what the dashboard says');

  { a warning before nothing is left }
  Plan.Setting.Keep := 3000000;
  SaveCashSetting(Store, Plan.Setting);
  SameText(CashPlanOf(Store, Today, '2027-03-31').ShortDay, '2027-03-15', 'less than is to be kept');
end;

procedure TestLines;
begin
  var Store := autofree NewStore('cash-lines', var Ledger);
  Start(Store, '2027-01-01', Today, 1000000);
  Refused('an item without a name', procedure begin AddItem(Store, Today, ' ', -1); end);
  Refused('an item of nothing', procedure begin AddItem(Store, Today, 'a', 0); end);
  Refused('an end before the start', procedure begin AddItem(Store, Today, 'a', -1, 1, '2027-01'); end);
  Refused('a balance of tomorrow', procedure begin SaveBalance(Store, CashPlaces(Store)[0], '2027-03-03', 1, Today); end);

  { every month on the last day; one that is not a working day moves on }
  AddItem(Store, '2027-01-31', '대출', -100000, 1, '2027-05', ckLoan);
  var Plan := CashPlanOf(Store, Today, '2027-08-31');
  var Days: TArray<string> := nil;
  for var Line in Plan.Lines do
    Days := Days + [Line.Day];
  SameText(string.Join(' ', Days), '2027-02-01 2027-03-02 2027-03-31 2027-04-30 2027-05-31', 'last days');
  Check(Plan.Lines[0].Late and Plan.Lines[0].Counted, 'late to pay is still to be paid');
  Same(Plan.Lines[0].Balance, 900000, 'and is taken off');
  CheckSum(Plan, 'last days');

  { done: the balance knows of it already, as it is of today }
  FinishLines(Store, [Plan.Lines[0], Plan.Lines[1]], Today);
  Plan := CashPlanOf(Store, Today, '2027-08-31');
  Same(Plan.Now, 1000000, 'done on the day of the balance');
  Check((Plan.Lines[0].Status = csDone) and not Plan.Lines[0].Counted, 'shown as done');
  CheckSum(Plan, 'done');
  { an older balance does not }
  RestoreLine(Store, Plan.Lines[1]);
  Plan := CashPlanOf(Store, '2027-03-04', '2027-08-31');
  FinishLines(Store, [Plan.Lines[1]], '2027-03-04');
  Store.Exec('UPDATE cash_balance SET day = ''2027-03-01''', []);
  Plan := CashPlanOf(Store, '2027-03-04', '2027-08-31');
  Same(Plan.Now, 900000, 'done after the day of the balance');

  { one time another day and amount, then as it was }
  var April := Plan.Lines[3];
  SameText(April.Day, '2027-04-30', 'April');
  ChangeLine(Store, April, '2027-05-03', -70000);
  Plan := CashPlanOf(Store, Today, '2027-08-31');
  Check(Plan.Lines[3].Changed and (Plan.Lines[3].Day = '2027-05-03') and (Plan.Lines[3].Amount = -70000), 'changed');
  Same(Plan.Lines[4].Amount, -100000, 'the next is not');
  RestoreLine(Store, Plan.Lines[3]);
  Plan := CashPlanOf(Store, Today, '2027-08-31');
  Check(not Plan.Lines[3].Changed and (Plan.Lines[3].Day = '2027-04-30'), 'as it was');
  LeaveOutLine(Store, Plan.Lines[3]);
  Plan := CashPlanOf(Store, Today, '2027-08-31');
  Check((Plan.Lines[3].Status = csLeftOut) and (Plan.Lines[3].Balance = Plan.Lines[2].Balance), 'left out');
  CheckSum(Plan, 'left out');

  { late to come in is not money }
  AddItem(Store, '2027-02-26', '보증금', 500000);
  Plan := CashPlanOf(Store, Today, '2027-03-31');
  var Deposit := LineOf(Plan, '보증금');
  Check(Deposit.Late and not Deposit.Counted, 'late to come in');
  Same(Plan.LateInCount, 1, 'told');
  DeleteCashItem(Store, Deposit.RecordId);
  Same(CashPlanOf(Store, Today, '2027-03-31').LateInCount, 0, 'deleted');
end;

{ the same money is there once }
procedure TestOnce;
begin
  var Store := autofree NewStore('cash-once', var Ledger);
  Start(Store, '2027-01-01', '2027-02-20', 1000000);
  SaveBalance(Store, CashPlaces(Store)[1], '2027-02-25', 50000, Today);
  { in the balance, after it, and to come }
  Post(Store, Ledger, '2027-02-20', 'sales', 10000, 0, pyTransfer);
  Post(Store, Ledger, '2027-02-21', 'sales', 20000, 2000, pyTransfer);
  Post(Store, Ledger, '2027-02-25', 'supplies', 1000, 0, pyCash);
  Post(Store, Ledger, '2027-02-26', 'supplies', 3000, 0, pyCash);
  Post(Store, Ledger, '2027-02-26', 'supplies', 70000, 0, pyCard);
  var Ahead := Post(Store, Ledger, '2027-03-10', 'supplies', 5000, 0, pyTransfer);
  var Plan := CashPlanOf(Store, Today, '2027-03-31');
  Same(Plan.Now, 1000000 + 22000 + 50000 - 3000, 'what was entered after the balances');
  SameText(Plan.BalanceDay, '2027-02-20', 'the older balance');
  Check((Length(Plan.Lines) = 1) and (Plan.Lines[0].RecordId = Ahead) and (Plan.Lines[0].Amount = -5000), 'entered ahead');
  Refused('changing an entry here', procedure begin LeaveOutLine(Store, Plan.Lines[0]); end);
  Store.DeleteEntry(Ahead);

  { a recurring one is a line until it is in the book }
  AddRecurring(Store, Ledger, 1, '2027-03', 'rent', 100000, 10000, pyTransfer);
  Plan := CashPlanOf(Store, Today, '2027-03-31');
  var Before := Plan.Days[High(Plan.Days)].Amount;
  Check(Plan.Lines[0].Amount = -110000, 'with its tax');
  { the first of March is a holiday }
  SameText(Plan.Lines[0].Day, Today, 'on a working day');
  FinishLines(Store, [Plan.Lines[0]], Today);
  Plan := CashPlanOf(Store, Today, '2027-03-31');
  Same(Length(Plan.Lines), 0, 'entered');
  Same(Plan.Days[High(Plan.Days)].Amount, Before, 'the same money');
  Same(Store.Number('SELECT COUNT(*) FROM entry WHERE account_code = ''rent'' AND vat = 10000', []), 1, 'in the book once');

  { with another amount }
  Plan := CashPlanOf(Store, Today, '2027-04-30');
  ChangeLine(Store, Plan.Lines[0], '2027-04-02', -220000);
  Plan := CashPlanOf(Store, '2027-04-02', '2027-04-30');
  FinishLines(Store, [Plan.Lines[0]], '2027-04-02');
  Same(Store.Number('SELECT COUNT(*) FROM entry WHERE entry_date = ''2027-04-02'' AND amount = 200000 AND vat = 20000', []), 1,
    'as it was paid');
  Same(Store.Number('SELECT COUNT(*) FROM cash_change', []), 0, 'nothing is left of the change');

  { by card it goes out with the bill }
  AddRecurring(Store, Ledger, 10, '2027-03', 'other_expense', 30000, 0, pyCard);
  Plan := CashPlanOf(Store, Today, '2027-04-30');
  Same(Plan.CardCount, 1, 'by card');
  Check(LineOf(Plan, '기타비용').Amount = 0, 'is no line');

  { an account by its file: the last line of the last day }
  var Source := Default(TPaymentSource);
  Source.LedgerId := Ledger;
  Source.Kind := skAccount;
  Source.SourceName := '주거래';
  SaveSource(Store, Source);
  for var I := 1 to 3 do
    Store.Exec('INSERT INTO received (source_id, route, used_on, direction, amount, balance, digest) VALUES (:source, 2, :day, 0, 1, :balance, :digest)',
      ['source', Source.Id, 'day', if I = 1 then '2027-02-27' else '2027-02-28', 'balance', I * 100, 'digest', 'd' + IntToStr(I)]);
  var Places := CashPlaces(Store);
  Same(Length(Places), 2, 'the account and the cash');
  Check(Places[0].ByBank and (Places[0].Amount = 300) and (Places[0].Day = '2027-02-28'), 'by its file');
  SaveBalance(Store, Places[0], '2027-02-27', 999, Today);
  Check(CashPlaces(Store)[0].ByBank, 'an older one does not count');
  SaveBalance(Store, Places[0], '2027-02-28', 777, Today);
  Check(not CashPlaces(Store)[0].ByBank and (CashPlaces(Store)[0].Amount = 777), 'what the user says of the same day');
  IncludePlace(Store, Places[0], False);
  Check(not CashPlaces(Store)[0].Included, 'left out');
end;

procedure TestCredits;
begin
  var Store := autofree NewStore('cash-credits', var Ledger);
  AddPartner(Store, '다음달말', 1, 31);
  AddPartner(Store, '보름', 0, 15);
  var Old := Post(Store, Ledger, '2026-05-01', 'sales', 1000, 0, pyCredit, '누구');
  var Sale := Post(Store, Ledger, '2027-02-10', 'sales', 100000, 10000, pyCredit, '다음달말');
  var Purchase := Post(Store, Ledger, '2027-02-20', 'goods', 200000, 20000, pyCredit, '보름');
  var Unknown := Post(Store, Ledger, '2027-02-21', 'goods', 5000, 0, pyCredit, '누구');
  Same(Length(CreditsOf(Store, Ledger)), 4, 'all of them');
  Start(Store, '2027-01-01', '2027-02-28', 1000000);
  var Plan := CashPlanOf(Store, Today, '2027-04-30');
  Same(Length(Plan.Lines), 2, 'those with a day');
  SameText(LineOf(Plan, '다음달말').Day, '2027-03-31', 'the end of the next month');
  { fifteen days after the 20th is a Sunday }
  SameText(LineOf(Plan, '보름').Day, '2027-03-08', 'fifteen days');
  Check((Plan.UndatedCount = 1) and (Plan.UndatedOut = 5000), 'without a day; the old one is taken as paid');
  Same(Plan.OldCount, 1, 'and told');

  { a day of its own }
  var Dated := Default(TCashLine);
  Dated.Origin := coCredit;
  Dated.Key := IntToStr(Unknown);
  Dated.Amount := -5000;
  ChangeLine(Store, Dated, '2027-03-20', -5000);
  Plan := CashPlanOf(Store, Today, '2027-04-30');
  Check((Plan.UndatedCount = 0) and (LineOf(Plan, '누구').Day = '2027-03-20'), 'given a day');

  { in parts }
  Check(FindCredit(Store, Purchase, var Credit), 'the purchase');
  Refused('more than is left', procedure begin AddCreditPayment(Store, Credit, Today, 220001, Today); end);
  Refused('before the dealing', procedure begin AddCreditPayment(Store, Credit, '2027-02-19', 1, Today); end);
  Refused('a payment of tomorrow', procedure begin AddCreditPayment(Store, Credit, '2027-03-03', 1, Today); end);
  AddCreditPayment(Store, Credit, '2027-03-01', 50000, Today);
  Plan := CashPlanOf(Store, Today, '2027-04-30');
  Same(LineOf(Plan, '보름').Amount, -170000, 'what is left');
  Same(Plan.Now, 950000, 'and the money is gone');
  CheckSum(Plan, 'in parts');
  { sent back }
  Post(Store, Ledger, '2027-03-02', 'goods', -20000, -2000, pyCredit, '보름');
  Same(LineOf(CashPlanOf(Store, Today, '2027-04-30'), '보름').Amount, -148000, 'less what was sent back');

  { the bank tells of what the user told before }
  Check(FindCredit(Store, Sale, Credit), 'the sale');
  AddCreditPayment(Store, Credit, '2027-03-02', 40000, Today);
  Same(CashPlanOf(Store, Today, '2027-04-30').Now, 990000, 'told by the user');
  var Source := Default(TPaymentSource);
  Source.LedgerId := Ledger;
  Source.Kind := skAccount;
  Source.SourceName := '주거래';
  SaveSource(Store, Source);
  Store.Exec('INSERT INTO received (source_id, route, used_on, direction, amount, balance, digest, state, reason, settles) ' +
    'VALUES (:source, 2, ''2027-03-02'', 0, 40000, 990000, ''x'', 2, 7, :entry)', ['source', Source.Id, 'entry', Sale]);
  FindCredit(Store, Sale, Credit);
  Same(Credit.Left, 70000, 'counted once');
  Same(Length(PaymentsOfCredit(Store, Sale)), 1, 'shown once');
  Same(CashPlanOf(Store, Today, '2027-04-30').Now, 990000, 'and once in the money');

  { all of it }
  Plan := CashPlanOf(Store, Today, '2027-04-30');
  var Before := Plan.Days[High(Plan.Days)].Amount;
  FinishLines(Store, [LineOf(Plan, '다음달말')], Today);
  Check(not FindCredit(Store, Sale, Credit), 'paid');
  var Sheet := CreditSheet(CreditsOf(Store, Ledger));
  Same(Length(Sheet.Rows), 4, 'an old one to come in, two to go out and their sum');
  Check(Sheet.Rows[0].Style = rsMuted, 'the old one is not in a sum');
  SameText(Sheet.Rows[3].Cells[6], '153,000', 'to be paid');
  { deleted with its entry }
  Store.DeleteEntry(Purchase);
  Same(Store.Number('SELECT COUNT(*) FROM credit_payment WHERE entry_id = :id', ['id', Purchase]), 0, 'no payment without its entry');
  { the old one is not paid after all }
  Dated.Key := IntToStr(Old);
  ChangeLine(Store, Dated, '2027-04-01', 1000);
  Same(LineOf(CashPlanOf(Store, Today, '2027-04-30'), '누구').Amount, -5000, 'the first of the partner');
  Same(CreditsOf(Store, Ledger)[0].Left, 1000, 'left');
  Check(not CreditsOf(Store, Ledger)[0].Old, 'named by the user');
  { a closed year has payments too }
  Store.CloseYear(Ledger, 2026, True);
  AddCreditPayment(Store, CreditsOf(Store, Ledger)[0], Today, 1000, Today);
  Same(Length(CreditsOf(Store, Ledger)), 1, 'paid after its year was closed');
  Check(Before > 0, 'there was some');
end;

procedure RunCashTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);
begin
  Folder := AFolder;
  Check := ACheck;
  Refused := ARefused;
  TestExample;
  TestLines;
  TestOnce;
  TestCredits;
end;

end.
