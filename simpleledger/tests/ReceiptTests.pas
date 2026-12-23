unit ReceiptTests;

{ Pictures of receipts, from the answer of a reader to the book. The receipts are made up; no reader is asked. }

interface

{$REGION 'uses'}
uses
  InboxTests;
{$ENDREGION}

procedure RunReceiptTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  Ledger.Types,
  Ledger.Store,
  Ledger.Attachments,
  Ledger.Checks,
  Ledger.Messages,
  Ledger.Statements,
  Ledger.Inbox,
  Ledger.Readings,
  Ledger.Receipts,
  Ledger.PhoneLink,
  Net.HttpRequest;
{$ENDREGION}

const
  AddedOn = '2026-12-23';
  { a number that is right, and one with a wrong check digit }
  ShopNo = '124-81-00998';

var
  Check: TCheckProc;
  Refused: TRefusedProc;
  Folder: string;
  PictureCount: Integer;

{ a card slip; AMore is put before the rest, and the first of two equal names counts }
function Answer(const ADay: string; ATotal, AVat: Int64; const AShop: string; const AMore: string = ''): string;
begin
  Result := '{"document":"card_slip","receipt_count":1,"shop":"' + AShop + '","reg_no":null,"date":"' + ADay +
    '","time":"12:30","total":' + IntToStr(ATotal) + ',"supply":' + IntToStr(ATotal - AVat) + ',"vat":' + IntToStr(AVat) +
    ',"tax_free":null,"cancelled":false,"paid":true,"card_company":"신한카드","card_tail":"1234","approval_no":null,' +
    '"cash_receipt_use":null,"summary":null,"account":null,"unclear":[]}';
  { APart: "name":value }
  for var Part in AMore.Split([';']) do
  begin
    if Part = '' then
      Continue;
    var Name := Copy(Part, 1, Pos(':', Part));
    var First := Pos(Name, Result);
    var Last := First + Length(Name);
    var InText := False;
    while InText or not (Result[Last] in [',', '}']) do
    begin
      if Result[Last] = '"' then
        InText := not InText;
      Inc(Last);
    end;
    Result := Copy(Result, 1, First - 1) + Part + Copy(Result, Last, MaxInt);
  end;
end;

function Read(const AAnswer: string): TReading;
begin
  if not ParseReading(AAnswer, AddedOn, Result) then
    Check(False, 'not read: ' + AAnswer);
end;

function Add(AStore: TLedgerStore; ALedgerId: Int64; const AAnswer: string): Int64;
begin
  Inc(PictureCount);
  Check(AddReceipt(AStore, ALedgerId, 'C:\사진\영수증' + IntToStr(PictureCount) + '.jpg',
    TEncoding.UTF8.GetBytes('picture ' + IntToStr(PictureCount))), 'a new picture');
  Result := AStore.LastId;
  if AAnswer <> '' then
    KeepReading(AStore, Result, AAnswer, 'claude-opus-5-6');
end;

{ among all that wait, as the page shows it }
function DraftFor(AStore: TLedgerStore; AReceiptId: Int64): TReceiptDraft;
begin
  var Receipts := ReceiptsOf(AStore, ReceiptOf(AStore, AReceiptId).LedgerId, rlWaiting);
  var Drafts := DraftsOf(AStore, Receipts);
  for var I := 0 to High(Receipts) do
    if Receipts[I].Id = AReceiptId then
      Exit(Drafts[I]);
  Check(False, 'the receipt does not wait');
  Result := Default(TReceiptDraft);
end;

function CheckOf(AStore: TLedgerStore; AReceiptId: Int64): TReceiptCheck;
begin
  Result := CheckDraft(AStore, ReceiptOf(AStore, AReceiptId), DraftFor(AStore, AReceiptId));
end;

function Confirm(AStore: TLedgerStore; AReceiptId: Int64; const AAccount: string = ''): Int64;
begin
  var Draft := DraftFor(AStore, AReceiptId);
  if AAccount <> '' then
    Draft.AccountCode := AAccount;
  Result := ConfirmReceipt(AStore, ReceiptOf(AStore, AReceiptId), Draft);
end;

function Entries(AStore: TLedgerStore): Int64;
begin
  Result := AStore.Number('SELECT COUNT(*) FROM entry', []);
end;

{ what the expenses of the book come to }
function Spent(AStore: TLedgerStore): Int64;
begin
  Result := AStore.Number('SELECT COALESCE(SUM(amount + vat), 0) FROM entry WHERE kind = 1', []);
end;

function NewEntry(AStore: TLedgerStore; ALedgerId: Int64; const ADay, APartner: string; AAmount, AVat: Int64): Int64;
begin
  var Entry := Default(TEntry);
  Entry.LedgerId := ALedgerId;
  Entry.EntryDate := ADay;
  Entry.AccountCode := 'supplies';
  Entry.Kind := ekExpense;
  Entry.Description := '소모품';
  Entry.PartnerName := APartner;
  Entry.Amount := AAmount;
  Entry.Vat := AVat;
  Entry.Evidence := evCard;
  Entry.Payment := pyCard;
  AStore.SaveEntry(Entry);
  Result := Entry.Id;
end;

procedure Message(AStore: TLedgerStore; ALedgerId: Int64; const ADay, AAmount, AShop: string; const ATail: string = '1234';
  const AWord: string = '승인');
begin
  var Text := '[Web발신] 신한카드(' + ATail + ')' + AWord + ' 홍*동 ' + AAmount + '원 ' + ADay + ' ' + AShop;
  Check(AddMessages(AStore, ALedgerId, Text, AddedOn).Added = 1, 'a message: ' + Text);
end;

procedure TestReadings;
var
  Reading: TReading;
begin
  Reading := Read(Answer('2026-12-20', 11000, 1000, '별다방', '"reg_no":"1248100998";"approval_no":"3012 3456"'));
  Check((Reading.Document = dcCardSlip) and (Reading.Day = '2026-12-20') and (Reading.Clock = '12:30') and
    (Reading.Total = 11000) and (Reading.Vat = 1000) and (Reading.TaxFree = Unknown) and (Reading.Shop = '별다방') and
    (Reading.RegNo = ShopNo) and (Reading.CardTail = '1234') and (Reading.ApprovalNo = '30123456') and Reading.Paid and
    (Reading.Unclear = []), 'an answer');
  var Again := Read(Reading.ToText);
  Check((Again.ToText = Reading.ToText) and (Again.TaxFree = Unknown) and (Again.RegNo = ShopNo), 'kept and read again');

  for var Broken in ['', 'null', '[]', '"text"', '{', '{"document":"passport"}', '{"total":1000}', '영수증을 읽을 수 없습니다.'] do
    Check(not ParseReading(Broken, AddedOn, Reading), 'no answer: ' + Broken);
  Reading := Read('{"document":"other"}');
  Check((Reading.Total = Unknown) and (Reading.Day = '') and (Reading.ReceiptCount = 1), 'an answer without anything');
  Reading := Read(Answer('2026-12-20', 11000, 1000, '별다방', '"total":null;"vat":0;"shop":null'));
  Check((Reading.Total = Unknown) and (Reading.Vat = 0) and (Reading.Shop = ''), 'null is not 0');
  Reading := Read(Answer('2026-12-20', 11000, 1000, '별다방', '"total":"11,000";"date":20261220;"card_tail":1234'));
  Check((Reading.Total = Unknown) and (Reading.Day = '') and (Reading.CardTail = ''), 'values of another kind');

  Check(Read(Answer('12-20', 1, 0, 'a')).Day = '2026-12-20', 'a day without its year');
  Check(Read(Answer('12-24', 1, 0, 'a')).Day = '2025-12-24', 'which would be tomorrow is of last year');
  Check(Read(Answer('02-29', 1, 0, 'a')).Day = '2024-02-29', 'the 29th of February');
  Check((Read(Answer('02-30', 1, 0, 'a')).Day = '') and (Read(Answer('어제', 1, 0, 'a')).Day = ''), 'no day');

  Check(Read(Answer('12-20', 1, 0, 'a', '"card_tail":"4567-12**-****-9876"')).CardTail = '9876', 'the end of a long number');
  Check(Pos('4567', Read(Answer('12-20', 1, 0, 'a', '"card_tail":"4567-1234-5678-9876"')).ToText) = 0, 'the rest is not kept');
  Check(Read(Answer('12-20', 1, 0, 'a', '"card_tail":"238*"')).CardTail = '', 'digits that are hidden');
  Reading := Read(Answer('12-20', 1, 0, 'a', '"reg_no":"124-81-00997"'));
  Check((Reading.RegNo = '') and (rfRegNo in Reading.Unclear), 'a number that was read wrong');
  Check(rfRegNo in Read(Reading.ToText).Unclear, 'which is remembered');

  Reading := Read(Answer('12-20', 11000, 1000, 'a', '"document":"simple_receipt";"approval_no":"123"'));
  Check(Reading.Document = dcCardSlip, 'approved by a card company it is a slip of a card');
  Reading := Read(Answer('12-20', 11000, 1000, 'a', '"document":"cash_receipt";"approval_no":"123";"card_company":null;' +
    '"cash_receipt_use":"business_expense"'));
  Check((Reading.Document = dcCashReceipt) and (Reading.CashUse = cuBusiness), 'a cash receipt has a number too');
  Reading := Read(Answer('12-20', -11000, -1000, 'a'));
  Check((Reading.Total = 11000) and (Reading.Vat = 1000) and Reading.Cancelled, 'sums below zero');
  Check((Read(Answer('12-20', 1, 0, 'a', '"account":"supplies"')).AccountCode = 'supplies') and
    (Read(Answer('12-20', 1, 0, 'a', '"account":"sales"')).AccountCode = '') and
    (Read(Answer('12-20', 1, 0, 'a', '"account":"depreciation"')).AccountCode = '') and
    (Read(Answer('12-20', 1, 0, 'a', '"account":"anything"')).AccountCode = ''), 'only accounts of expenses');
  Check(Read(Answer('12-20', 1, 0, 'a', '"unclear":["vat"]')).Unclear = [rfVat], 'unclear');
end;

procedure TestReceiptChecks;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptchecks', vtGeneral, LedgerId);
  var Business := Store.Businesses[0];
  Business.RegNo := '2208162517';
  Store.SaveBusiness(Business);
  var Fields := function(const AAnswer: string): TReceiptFields
    begin
      Result := CheckOf(Store, Add(Store, LedgerId, AAnswer)).Fields;
    end;
  var Obstacle := function(const AAnswer: string): string
    begin
      Result := CheckOf(Store, Add(Store, LedgerId, AAnswer)).Obstacle;
    end;

  var Clean := CheckOf(Store, Add(Store, LedgerId, Answer('2026-12-01', 11000, 1000, '가', '"account":"supplies"')));
  Check(Clean.IsClean, 'nothing to say: ' + string.Join(' ', Clean.Notices) + Clean.Obstacle);
  Check(Fields(Answer('2026-12-01', 12000, 1000, '나', '"account":"supplies";"supply":10000')) = [rfTotal, rfVat], 'the sum');
  Check(Fields(Answer('2026-12-01', 15000, 1000, '나', '"account":"supplies";"supply":10000;"tax_free":4000')) = [],
    'with goods free of tax');
  Check(Fields(Answer('2026-12-01', 13000, 3000, '다', '"account":"supplies"')) = [rfVat], 'the tax');
  Check(Fields(Answer('2026-12-01', 14000, 3000, '다', '"account":"supplies";"supply":null')) = [rfVat], 'too much tax');
  Check(Fields(Answer('2026-12-01', 16000, 1000, '라', '"account":"supplies";"vat":null')) = [rfVat], 'no tax is printed');
  Check(Fields(Answer('2099-12-01', 17000, 1545, '마', '"account":"supplies"')) = [rfDay], 'a day to come');
  Check(Fields(Answer('2019-12-01', 18000, 1636, '바', '"account":"supplies"')) = [rfDay], 'before the business');
  Check(Fields(Answer('2026-12-01', 19000, 1727, '사', '"account":"supplies";"unclear":["total","card_tail"]')) = [rfTotal],
    'the end of a card number is often hidden');
  Check(Fields(Answer('2026-12-01', 20000, 1818, '아')) = [rfAccount], 'no account');
  Check(Obstacle(Answer('2026-12-01', 20000, 1818, '아')) <> '', 'which has to be chosen');
  Check(Obstacle(Answer('2026-12-01', 20000, 1818, '자', '"account":"supplies";"total":null')) <> '', 'no sum');
  Check(Obstacle(Answer('어제', 20000, 1818, '자', '"account":"supplies"')) <> '', 'no day');
  Check(Obstacle(Answer('2026-12-01', 20000, 1818, '자', '"account":"supplies";"document":"order_or_estimate";"card_company":null'))
    <> '', 'a paid order is no evidence of its own');
  Check(Obstacle(Answer('2026-12-01', 21000, 1909, '차', '"account":"supplies";"reg_no":"220-81-62517"')) <> '', 'my own receipt');
  Check(Length(CheckOf(Store, Add(Store, LedgerId, Answer('2026-12-01', 22000, 2000, '카', '"account":"supplies";"receipt_count":2'))).Notices) = 1,
    'two receipts');

  var Estimate := Add(Store, LedgerId, Answer('2026-12-01', 22000, 2000, '타', '"document":"order_or_estimate";"paid":false'));
  Check((DraftFor(Store, Estimate).Total = Unknown) and (CheckOf(Store, Estimate).Obstacle <> ''), 'an estimate proposes nothing');
  var Paper := Add(Store, LedgerId, Answer('2026-12-01', 22000, 2000, '타', '"document":"not_a_receipt"'));
  Check(DraftFor(Store, Paper).Day = '', 'neither does another picture');

  { what the user writes is no longer unclear }
  var Unclear := Add(Store, LedgerId, Answer('2026-12-02', 23000, 2091, '파', '"account":"supplies";"unclear":["shop"]'));
  var Draft := DraftFor(Store, Unclear);
  Check(CheckDraft(Store, ReceiptOf(Store, Unclear), Draft).Fields = [rfShop], 'unclear is pointed out');
  Draft.Shop := '파도';
  Check(CheckDraft(Store, ReceiptOf(Store, Unclear), Draft).IsClean, 'until it is written');

  { the name the book has for the number }
  var Partner := Default(TPartner);
  Partner.PartnerName := '별다방 시청점';
  Partner.RegNo := ShopNo;
  Store.SavePartner(Partner);
  Check(DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-03', 5000, 455, 'STAR', '"reg_no":"' + ShopNo + '"'))).Shop =
    '별다방 시청점', 'a partner by its number');

  Store.CloseYear(LedgerId, 2025, True);
  Check(Pos('마감', Obstacle(Answer('2025-12-03', 5000, 455, '하', '"account":"supplies"'))) > 0, 'a closed year');
end;

procedure TestReceiptTax;
var
  LedgerId: Int64;
begin
  var Cash := '"card_company":null;"card_tail":null;"account":"supplies";"document":"cash_receipt";"cash_receipt_use":';
  begin
    var Store := autofree NewBook('receipttax', vtGeneral, LedgerId);
    { evidence|tax }
    var Tax := function(const AMore: string): string
      begin
        var Draft := DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-01', 11000, 1000, '문구점', AMore)));
        Result := (if Draft.Evidence = Unknown then '' else EvidenceNames[TEvidence(Draft.Evidence)]) + '|' + IntToStr(Draft.Vat);
      end;
    Check(Tax('"account":"supplies"') = '신용카드|1000', 'a card');
    Check(Tax('"account":"entertainment"') = '신용카드|0', 'entertainment gives no deduction');
    Check(Tax('"account":"vehicle"') = '신용카드|0', 'nor does a car');
    Check(Tax(Cash + '"business_expense"') = '현금영수증|1000', 'a cash receipt of the business');
    Check(Tax(Cash + '"income_deduction"') = '현금영수증|0', 'one of a person');
    Check(Tax(Cash + 'null') = '현금영수증|0', 'one that does not tell');
    Check(Tax('"document":"simple_receipt";"card_company":null') = '간이영수증|0', 'a simple receipt');
    Check(Tax('"document":"tax_invoice"') = '세금계산서|1000', 'a tax invoice');
    Check(Tax('"document":"invoice";"vat":null') = '계산서|0', 'an invoice');
    Check(Tax('"document":"order_or_estimate";"card_company":null') = '|0', 'an order leaves the evidence open');
    Check(Tax('"vat":null') = '신용카드|0', 'a tax that is not printed is not reckoned');
  end;
  for var VatType in [vtSimple, vtExempt] do
  begin
    var Store := autofree NewBook('receipttax2', VatType, LedgerId);
    var Id := Add(Store, LedgerId, Answer('2026-12-01', 11000, 1000, '문구점', '"account":"supplies"'));
    Check(CheckOf(Store, Id).IsClean, 'nothing is wrong with it');
    var Entry := Store.EntryOf(Confirm(Store, Id));
    Check((Entry.Amount = 11000) and (Entry.Vat = 0), 'no tax apart for ' + VatTypeNames[VatType]);
  end;
end;

procedure TestReceiptBooking;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receipts', vtGeneral, LedgerId);
  var Content := TEncoding.UTF8.GetBytes('the picture');
  Check(AddReceipt(Store, LedgerId, 'a.jpg', Content) and not AddReceipt(Store, LedgerId, 'b.jpg', Content), 'the same picture twice');
  var First := Store.Number('SELECT MAX(id) FROM receipt', []);
  Refused('an empty picture', procedure begin AddReceipt(Store, LedgerId, 'c.jpg', nil); end);
  TFile.WriteAllBytes(Folder + 'slip.pdf', Content);
  Refused('a file that is no picture', procedure begin AddReceiptFile(Store, LedgerId, Folder + 'slip.pdf'); end);
  Check((WaitingReceipts(Store, LedgerId) = 1) and (ReceiptOf(Store, First).State = rsUnread), 'it waits');
  KeepReading(Store, First, 'I cannot read this.', 'claude-opus-5-6');
  Check(ReceiptOf(Store, First).State = rsUnreadable, 'it could not be read');

  { by hand }
  var Draft := DraftFor(Store, First);
  Refused('an empty draft', procedure begin ConfirmReceipt(Store, ReceiptOf(Store, First), Draft); end);
  Draft.Day := '2026-12-10';
  Draft.Shop := '철물점';
  Draft.Total := 7000;
  Draft.Evidence := Ord(evReceipt);
  Draft.AccountCode := 'supplies';
  Draft.Payment := pyCash;
  var EntryId := ConfirmReceipt(Store, ReceiptOf(Store, First), Draft);
  var Entry := Store.EntryOf(EntryId);
  Check((Entry.Amount = 7000) and (Entry.PartnerName = '철물점') and (Entry.Evidence = evReceipt) and (Entry.Payment = pyCash) and
    (Entry.EntryDate = '2026-12-10'), 'written by hand');
  var Files := AttachmentsOf(Store, EntryId);
  Check((Length(Files) = 1) and (Files[0].FileName = 'a.jpg') and (Files[0].Size = Length(Content)) and
    (TEncoding.UTF8.GetString(PictureOf(Store, First)) = 'the picture') and
    (Store.Number('SELECT COUNT(*) FROM receipt WHERE content IS NOT NULL', []) = 0), 'the picture is with the entry, once');
  Refused('confirming twice', procedure begin ConfirmReceipt(Store, ReceiptOf(Store, First), Draft); end);

  { the next one of the shop }
  var Second := Add(Store, LedgerId, Answer('2026-12-11', 3000, 0, '철물점', '"document":"simple_receipt";"card_company":null;' +
    '"reg_no":"' + ShopNo + '";"summary":"나사못";"account":"other_expense"'));
  Draft := DraftFor(Store, Second);
  Check((Draft.AccountCode = 'supplies') and (Draft.AccountOrigin = aoRule), 'the account of the shop before the reader''s');
  Entry := Store.EntryOf(Confirm(Store, Second));
  Check((Entry.Description = '나사못') and (RegNoText(Store.Partners[0].RegNo) = ShopNo), 'what was bought, and the number of the shop');
  Store.Exec('DELETE FROM rule', []);
  Draft := DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-12', 3100, 282, '철물점')));
  Check((Draft.AccountCode = 'supplies') and (Draft.AccountOrigin = aoLastEntry), 'the account of the last entry');
  Draft := DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-12', 3200, 291, '새 가게', '"account":"other_expense"')));
  Check((Draft.AccountCode = 'other_expense') and (Draft.AccountOrigin = aoReader), 'the account of the reader');

  { opened as an entry, which the user changed }
  var Third := Add(Store, LedgerId, Answer('2026-12-13', 5500, 500, '분식집'));
  Entry := EntryOfDraft(Store, ReceiptOf(Store, Third), DraftFor(Store, Third));
  Entry.AccountCode := 'supplies';
  Entry.PartnerName := '분식집 본점';
  Store.SaveEntry(Entry);
  LinkReceipt(Store, ReceiptOf(Store, Third), DraftFor(Store, Third), Entry.Id);
  Check((ReceiptOf(Store, Third).State = rsBooked) and (ReceiptOf(Store, Third).EntryId = Entry.Id), 'opened as an entry');
  Check(DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-14', 5600, 509, '분식집'))).AccountCode = 'supplies', 'and remembered');

  { an old one }
  Store.Exec('UPDATE receipt SET decided_at = datetime(''now'', ''-2 years'') WHERE id = :id', ['id', Third]);
  var Thrown := Add(Store, LedgerId, '');
  DiscardReceipt(Store, Thrown);
  Check(ReceiptOf(Store, Thrown).State = rsDiscarded, 'thrown away');
  Check(AddReceipt(Store, LedgerId, 'again.jpg', PictureOf(Store, Thrown)) and (ReceiptOf(Store, Thrown).State = rsUnread),
    'the same picture brings it back');
  DiscardReceipt(Store, Thrown);
  Store.Exec('UPDATE receipt SET decided_at = datetime(''now'', ''-31 days'') WHERE id = :id', ['id', Thrown]);
  Add(Store, LedgerId, '');
  Check(Store.Number('SELECT COUNT(*) FROM receipt WHERE id = :id AND state = 4', ['id', Thrown]) = 0, 'a thrown picture goes');
  Check(not ReceiptOf(Store, Third).HasReading, 'the words of an old one go');
  Check(Length(PictureOf(Store, Third)) > 0, 'but not its picture');

  var Found := False;
  for var Finding in FindingsOf(Store, LedgerId, 2026) do
    if Finding.Code = 'receipts' then
      Found := True;
  Check(Found, 'the check before the return tells of those that wait');
  for var List := Low(TReceiptList) to High(TReceiptList) do
  begin
    var Receipts := ReceiptsOf(Store, LedgerId, List);
    var Sheet := PictureSheet(Store, Receipts, DraftsOf(Store, if List = rlWaiting then Receipts else nil), List);
    Check(Length(Sheet.Rows) = Length(Receipts), 'a row for each');
  end;
end;

procedure TestReceiptMatching;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptmatch', vtGeneral, LedgerId);
  { a message waits: one expense }
  Message(Store, LedgerId, '12/01 12:31', '11,000', '별다방시청');
  var Id := Add(Store, LedgerId, Answer('2026-12-01', 11000, 900, '별다방', '"reg_no":"' + ShopNo + '";"supply":9000;"tax_free":1100'));
  var Draft := DraftFor(Store, Id);
  Check((Draft.Same.Kind = mkReceived) and Draft.Linked, 'the message of the same payment');
  var EntryId := Confirm(Store, Id, 'supplies');
  Check((Entries(Store) = 1) and (WaitingCount(Store, LedgerId) = 0) and (WaitingReceipts(Store, LedgerId) = 0), 'both are booked, once');
  var Entry := Store.EntryOf(EntryId);
  Check((Entry.Vat = 900) and (Entry.PartnerName = '별다방') and (RegNoText(Store.Partners[0].RegNo) = ShopNo), 'as the receipt has it');
  { the same slip photographed again }
  TakeBackReceipt(Store, ReceiptOf(Store, Id));
  Check((Entries(Store) = 0) and (WaitingCount(Store, LedgerId) = 1) and (WaitingReceipts(Store, LedgerId) = 1), 'both wait again');

  { the entry comes first }
  Decide(Store, InboxItems(Store, LedgerId, isWaiting, '', '')[0], BookAs(InboxItems(Store, LedgerId, isWaiting, '', '')[0], 'supplies'));
  Draft := DraftFor(Store, Id);
  Check((Draft.Same.Kind = mkEntry) and Draft.Linked and (Draft.Vat = 900), 'the entry of the same payment');
  Check(VatOfReceipt(Store, ReceiptOf(Store, Id), Draft) = 900, 'the tax was reckoned');
  EntryId := Confirm(Store, Id);
  CorrectEntryVat(Store, EntryId, 900);
  Entry := Store.EntryOf(EntryId);
  Check((Entries(Store) = 1) and (Entry.Vat = 900) and (Entry.Amount = 10100) and (Length(AttachmentsOf(Store, EntryId)) = 1),
    'the picture goes to it');

  { the receipt first, and then the message }
  Id := Add(Store, LedgerId, Answer('2026-12-05', 8800, 800, '김밥집', '"approval_no":"777"'));
  Confirm(Store, Id, 'supplies');
  Message(Store, LedgerId, '12/05 12:31', '8,800', '김밥집');
  var Item := InboxItems(Store, LedgerId, isWaiting, '', '')[0];
  Check(Item.HasProposal and (Item.Proposal.EntryId = ReceiptOf(Store, Id).EntryId), 'the message finds the entry of the receipt');
  Decide(Store, Item, Item.Proposal);
  Check(Entries(Store) = 2, 'and adds none');
  Check(DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-05', 8800, 800, '김밥집', '"approval_no":"777"'))).Same.Kind = mkReceipt,
    'the same slip in another picture');

  { twice the same at the same shop }
  Message(Store, LedgerId, '12/08 12:00', '6,600', '국수집');
  Message(Store, LedgerId, '12/09 12:00', '6,600', '국수집');
  var Later := Add(Store, LedgerId, Answer('2026-12-09', 6600, 600, '국수집'));
  var Earlier := Add(Store, LedgerId, Answer('2026-12-08', 6600, 600, '국수집'));
  var LaterDraft := DraftFor(Store, Later);
  var EarlierDraft := DraftFor(Store, Earlier);
  Check((LaterDraft.Same.Kind = mkReceived) and (EarlierDraft.Same.Kind = mkReceived) and
    (Pos('12-09', LaterDraft.Same.Caption) > 0) and (Pos('12-08', EarlierDraft.Same.Caption) > 0), 'each has its own');
  Confirm(Store, Later, 'supplies');
  Check(DraftFor(Store, Earlier).Same.Kind = mkReceived, 'the entry of the other is not taken for it');
  Confirm(Store, Earlier);
  Check((Entries(Store) = 4) and (WaitingCount(Store, LedgerId) = 0), 'two payments, two entries');

  { something else of the same sum }
  NewEntry(Store, LedgerId, '2026-12-14', '주차장', 5000, 0);
  Id := Add(Store, LedgerId, Answer('2026-12-15', 5000, 455, '꽃집', '"account":"supplies"'));
  Draft := DraftFor(Store, Id);
  Check((Draft.Same.Kind = mkEntry) and not Draft.Linked and not CheckOf(Store, Id).IsClean, 'only like it');
  Confirm(Store, Id);
  Check(Entries(Store) = 6, 'and booked on its own');
  { with another card }
  Message(Store, LedgerId, '12/17 12:00', '9,900', '책방', '5678');
  Check(DraftFor(Store, Add(Store, LedgerId, Answer('2026-12-17', 9900, 900, '책방'))).Same.Kind = mkNone, 'another card');
end;

procedure TestReceiptCheckCard;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptcheckcard', vtGeneral, LedgerId);
  Check(AddMessages(Store, LedgerId, '[Web발신] 카카오뱅크 체크카드 승인 홍*동 3,300원 12/04 07:50 씨유역삼점', AddedOn).Added = 1, 'a check card');
  var Bank := Default(TPaymentSource);
  Bank.LedgerId := LedgerId;
  Bank.Kind := skAccount;
  Bank.SourceName := '통장';
  SaveSource(Store, Bank);
  var Line := Default(TStatementLine);
  Line.UsedOn := '2026-12-04';
  Line.MoneyOut := 3300;
  Line.Counterpart := '씨유역삼점';
  Line.Vat := Unknown;
  var Statement := Default(TStatement);
  Statement.Lines := [Line];
  Check(AddStatement(Store, Bank, Statement).Added = 1, 'and its withdrawal');
  Check(WaitingCount(Store, LedgerId) = 2, 'two wait');
  Confirm(Store, Add(Store, LedgerId, Answer('2026-12-04', 3300, 300, '씨유 역삼점', '"card_tail":null')), 'supplies');
  Check((Entries(Store) = 1) and (WaitingCount(Store, LedgerId) = 0) and (Spent(Store) = 3300), 'one expense for the three');
end;

procedure TestReceiptCancelled;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptcancel', vtGeneral, LedgerId);
  var Slip := Add(Store, LedgerId, Answer('2026-12-01', 11000, 1000, '문구점', '"approval_no":"42"'));
  var Return := Add(Store, LedgerId, Answer('2026-12-06', 11000, 1000, '문구점', '"approval_no":"42";"cancelled":true'));
  Check(CheckOf(Store, Return).Obstacle <> '', 'a cancellation of nothing');
  Refused('booking it', procedure begin Confirm(Store, Return, 'supplies'); end);
  Confirm(Store, Slip, 'supplies');
  var Draft := DraftFor(Store, Return);
  Check((Draft.Same.Kind = mkOriginal) and (CheckOf(Store, Return).Obstacle = ''), 'the entry it takes back');
  var Entry := Store.EntryOf(Confirm(Store, Return));
  Check((Entry.Amount = -10000) and (Entry.Vat = -1000) and (Entry.AccountCode = 'supplies') and (Entry.EntryDate = '2026-12-06') and
    (Spent(Store) = 0), 'on its own day');
end;

procedure TestReceiptUndo;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptundo', vtGeneral, LedgerId);
  var Existing := NewEntry(Store, LedgerId, '2026-12-01', '문구점', 10000, 1000);
  var Id := Add(Store, LedgerId, Answer('2026-12-01', 11000, 1000, '문구점'));
  var Picture := TEncoding.UTF8.GetString(PictureOf(Store, Id));
  Check(Confirm(Store, Id) = Existing, 'put to what was there');
  TakeBackReceipt(Store, ReceiptOf(Store, Id));
  Check((Entries(Store) = 1) and (Length(AttachmentsOf(Store, Existing)) = 0) and (ReceiptOf(Store, Id).State = rsRead) and
    (TEncoding.UTF8.GetString(PictureOf(Store, Id)) = Picture), 'taken back, the entry stays');

  Confirm(Store, Id);
  Store.DeleteEntry(Existing);
  Check((ReceiptOf(Store, Id).State = rsRead) and (TEncoding.UTF8.GetString(PictureOf(Store, Id)) = Picture) and
    (Store.Number('SELECT COUNT(*) FROM attachment', []) = 0), 'the entry was deleted, the picture waits');

  var EntryId := Confirm(Store, Id, 'supplies');
  Store.CloseYear(LedgerId, 2026, True);
  Refused('taking back in a closed year', procedure begin TakeBackReceipt(Store, ReceiptOf(Store, Id)); end);
  Check((ReceiptOf(Store, Id).State = rsBooked) and (Length(PictureOf(Store, Id)) > 0), 'and nothing is lost');
  Store.CloseYear(LedgerId, 2026, False);
  DeleteAttachment(Store, AttachmentsOf(Store, EntryId)[0].Id);
  Check((Store.Number('SELECT COUNT(*) FROM receipt', []) = 0) and (Entries(Store) = 1), 'a picture deleted from its entry is gone');
end;

procedure TestManyReceipts;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptmany', vtGeneral, LedgerId);
  for var I := 0 to 299 do
  begin
    var Day := Format('2026-%.2d-%.2d', [1 + I div 28, 1 + I mod 28]);
    if I mod 2 = 0 then
      Message(Store, LedgerId, Copy(Day, 6, 2) + '/' + Copy(Day, 9, 2) + ' 12:00', IntToStr(1100 + I * 11), '가게' + IntToStr(I mod 20));
    Add(Store, LedgerId, Answer(Day, 1100 + I * 11, 100 + I, '가게' + IntToStr(I mod 20), '"account":"supplies"'));
  end;
  var Started := GetTickCount64;
  var Receipts := ReceiptsOf(Store, LedgerId, rlWaiting);
  var Drafts := DraftsOf(Store, Receipts);
  var Found := GetTickCount64;
  PictureSheet(Store, Receipts, Drafts, rlWaiting);
  WriteLn(Length(Receipts), ' receipts: drafts in ', Found - Started, ' ms, shown in ', GetTickCount64 - Found, ' ms');
  var Matched := 0;
  for var Draft in Drafts do
    if Draft.Same.Kind = mkReceived then
      Inc(Matched);
  Check(Matched = 150, 'each finds its message: ' + IntToStr(Matched));
end;

{ over 127.0.0.1, so that nothing is opened to the network }
procedure TestPhone;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('receiptphone', vtGeneral, LedgerId);
  var OnMain := True;
  var Link := TPhoneLink.Create('127.0.0.1', function(const AContent: TBytes; const AExtension: string): string
    begin
      OnMain := OnMain and (TThread.CurrentThread.ThreadID = MainThreadID);
      if Length(AContent) = 5 then
        raise ELedgerError.Create('받지 않습니다.');
      Result := if AddReceipt(Store, LedgerId, 'phone' + AExtension, AContent) then 'new' else 'known';
    end);
  { the main thread serves the pictures meanwhile, as the loop of a window does }
  var Ask := function(const AMethod, AUrl: string; const ABody: TBytes): IHttpReply
    begin
      var Reply: IHttpReply := nil;
      var Request := THttpRequest.New(AMethod, AUrl);
      if ABody <> nil then
        Request.ContentType('application/octet-stream').BodyBytes(ABody);
      Request.SendAsync(procedure(const AReply: IHttpReply)
        begin
          Reply := AReply;
        end);
      var Started := GetTickCount64;
      while not Assigned(Reply) and (GetTickCount64 - Started < 10000) do
        CheckSynchronize(10);
      Result := Reply;
    end;
  var Url := Link.Url;
  try
    var Page := Ask('GET', Url, nil);
    Check((Page.StatusCode = 200) and Page.Body.Contains('영수증 보내기'), 'the page for the phone');
    Check(Page.Headers['Content-Security-Policy'].StartsWith('default-src'), 'the page loads nothing from elsewhere');
    Check(Ask('GET', Url.Substring(0, Url.Length - 1), nil).StatusCode = 404, 'no page without the whole address');
    Check(Ask('GET', Url.Substring(0, Url.IndexOf('/r/') + 1), nil).StatusCode = 404, 'nothing at the root');
    Check(Ask('POST', Url + '0', [$FF, $D8, $FF, 1]).StatusCode = 404, 'nothing is taken at another address');

    var Large: TBytes := [$FF, $D8, $FF, $E0];
    SetLength(Large, 3000000);
    var Reply := Ask('POST', Url, Large);
    Check((Reply.StatusCode = 200) and (Reply.Body = 'new'), 'a picture of 3 MB: ' + Reply.Body);
    Check(Ask('POST', Url, Large).Body = 'known', 'the same picture again');
    var Kept := ReceiptsOf(Store, LedgerId, rlWaiting);
    Check((Length(Kept) = 1) and (Kept[0].FileName = 'phone.jpg') and (Length(PictureOf(Store, Kept[0].Id)) = 3000000), 'it waits, whole');
    Check(Ask('POST', Url, TEncoding.UTF8.GetBytes('<html>')).StatusCode = 415, 'what is no picture is refused');
    Reply := Ask('POST', Url, [$FF, $D8, $FF, $E0, 1]);
    Check((Reply.StatusCode = 422) and (Reply.Body = '받지 않습니다.'), 'the phone is told why');
    SetLength(Large, LargestFile + 1);
    Check(Ask('POST', Url, Large).StatusCode <> 200, 'a picture over the limit is refused');
    Check(OnMain, 'the ledger is written on the main thread');

    { closed while a picture waits for the main thread }
    var Answered := False;
    THttpRequest.New('POST', Url).ContentType('application/octet-stream').BodyBytes([$FF, $D8, $FF, $E0, 1, 2]).SendAsync(
      procedure(const AReply: IHttpReply)
      begin
        Answered := AReply.StatusCode <> 200;
      end);
    Sleep(300);
    var Started := GetTickCount64;
    FreeAndNil(Link);
    Check(GetTickCount64 - Started < 3000, 'closing does not hang');
    Started := GetTickCount64;
    while not Answered and (GetTickCount64 - Started < 5000) do
      CheckSynchronize(10);
    Check(Answered and (Length(ReceiptsOf(Store, LedgerId, rlWaiting)) = 1), 'nothing is kept after closing');
    Check(Ask('GET', Url, nil).StatusCode = 0, 'closed');
  finally
    Link.Free;
  end;
  Check((ExtensionOf([$89, $50, $4E, $47, 0]) = '.png') and (ExtensionOf([$FF, $D8]) = '') and
    (ExtensionOf(TEncoding.ANSI.GetBytes('....ftypheic')) = '.heic'), 'kinds of pictures');
end;

procedure RunReceiptTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);
begin
  Folder := AFolder;
  Check := ACheck;
  Refused := ARefused;
  TestReadings;
  TestReceiptChecks;
  TestReceiptTax;
  TestReceiptBooking;
  TestReceiptMatching;
  TestReceiptCheckCard;
  TestReceiptCancelled;
  TestReceiptUndo;
  TestManyReceipts;
  TestPhone;
end;

end.
