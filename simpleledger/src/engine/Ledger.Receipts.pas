unit Ledger.Receipts;

{ Pictures of receipts that wait until they are in the book. What was read on one makes a draft; the same payment may already
  be in the book or wait in the inbox, and then it is counted once. Nothing is booked by itself, and all of it can be taken
  back. The design is in docs/receipt-design.md. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Readings;
{$ENDREGION}

type
  { the numbers of these are in the file }
  TReceiptState = (rsUnread, rsRead, rsUnreadable, rsBooked, rsDiscarded);
  TReceiptList = (rlWaiting, rlBooked, rlDiscarded);

  TReceipt = record
    Id: Int64;
    LedgerId: Int64;
    FileName: string;
    State: TReceiptState;
    HasReading: Boolean;
    Reading: TReading;
    { a day }
    AddedOn: string;
    { when it is booked }
    EntryId: Int64;
    { the entry was made of it, and goes when it is taken back }
    Made: Boolean;
  end;

  TMatchKind = (mkNone, mkReceipt, mkEntry, mkReceived, mkOriginal);

  { where else the same payment is }
  TReceiptMatch = record
    { mkReceipt: this one is there twice; mkOriginal: the entry that a cancellation takes back }
    Kind: TMatchKind;
    Id: Int64;
    { mkReceived: the other item that tells of it; 0 none }
    TwinId: Int64;
    { the day and more than the sum agree }
    Sure: Boolean;
    Caption: string;
  end;

  TAccountOrigin = (aoNone, aoRule, aoLastEntry, aoReader);

  { what is to be booked; the user may change it before }
  TReceiptDraft = record
    Day: string;
    Shop: string;
    RegNo: string;
    { Unknown until it is written }
    Total: Int64;
    Vat: Int64;
    { of TEvidence; Unknown until it is chosen }
    Evidence: Integer;
    Payment: TPayment;
    { '' until it is chosen }
    AccountCode: string;
    SubId: Int64;
    SubName: string;
    AccountOrigin: TAccountOrigin;
    Cancelled: Boolean;
    Same: TReceiptMatch;
    { it is the payment of Same, not another one }
    Linked: Boolean;
  end;

  TReceiptCheck = record
    { what the user should look at }
    Fields: TReceiptFields;
    Notices: TArray<string>;
    { why it cannot be confirmed as it is; '' it can }
    Obstacle: string;
    { it may be confirmed together with others }
    function IsClean: Boolean;
  end;

const
  AccountOriginNames: array[TAccountOrigin] of string = ('', '전에 고른 계정', '지난 거래의 계정', 'AI 제안');

{ False when the same file is there already; one that was thrown away comes back }
function AddReceipt(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string; const AContent: TBytes): Boolean;
function AddReceiptFile(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): Boolean;
function ReceiptsOf(AStore: TLedgerStore; ALedgerId: Int64; AList: TReceiptList): TArray<TReceipt>;
function ReceiptOf(AStore: TLedgerStore; AId: Int64): TReceipt;
function PictureOf(AStore: TLedgerStore; AReceiptId: Int64): TBytes;
{ all that wait; with a year, those that are of it or do not tell }
function WaitingReceipts(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer = 0): Integer;

{ the answer of a reader; '' it could not read it. Nothing happens to one that no longer waits }
procedure KeepReading(AStore: TLedgerStore; AReceiptId: Int64; const AAnswer, AModel: string);

{ in the order of AReceipts, which are all that wait: two of them do not take the same payment }
function DraftsOf(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>): TArray<TReceiptDraft>;
{ again, after the user has written another day, sum or name }
procedure MatchDrafts(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>; var ADrafts: TArray<TReceiptDraft>);
{ the draft of a receipt that has been read, with what the user had written into it before }
function DraftWithReading(AStore: TLedgerStore; const AReceipt: TReceipt; const AEdited: TReceiptDraft): TReceiptDraft;
{ the account and the tax for the shop as it is now }
procedure ProposeAccount(AStore: TLedgerStore; const AReceipt: TReceipt; var ADraft: TReceiptDraft);
{ of the draft as it is now }
function CheckDraft(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TReceiptCheck;
{ the tax to be deducted when the draft has this evidence and account }
function DraftVat(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
{ the entry the draft makes, not saved }
function EntryOfDraft(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TEntry;

{ the entry it is in afterwards }
function ConfirmReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
{ the receipt is of the entry the user saved, which may differ from the draft }
procedure LinkReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft; AEntryId: Int64);
{ the entry has another tax than the receipt it is linked with: what the receipt says, or Unknown when there is nothing to
  correct }
function VatOfReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
procedure CorrectEntryVat(AStore: TLedgerStore; AEntryId, AVat: Int64);
{ back to waiting; the entry that was made of it goes }
procedure TakeBackReceipt(AStore: TLedgerStore; const AReceipt: TReceipt);
{ its picture goes after thirty days }
procedure DiscardReceipt(AStore: TLedgerStore; AReceiptId: Int64);

{ in the order of AReceipts, whose ids are the keys of the rows; ADrafts of those that wait }
function PictureSheet(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>; const ADrafts: TArray<TReceiptDraft>;
  AList: TReceiptList): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  Data.Sql.Components,
  Ledger.Accounts,
  Ledger.Attachments,
  Ledger.Inbox,
  Ledger.Matching;
{$ENDREGION}

function TReceiptCheck.IsClean: Boolean;
begin
  Result := (Obstacle = '') and (Fields = []) and (Length(Notices) = 0);
end;

{ ---- the pictures ---- }

{ what was read is of no use a year after it was booked, and a picture that was thrown away for a month }
procedure ForgetOldReceipts(AStore: TLedgerStore);
begin
  AStore.Exec('UPDATE receipt SET reading = '''' WHERE state = 3 AND reading <> '''' ' +
    'AND decided_at < datetime(''now'', ''localtime'', ''-1 year'')', []);
  AStore.Exec('DELETE FROM receipt WHERE state = 4 AND decided_at < datetime(''now'', ''localtime'', ''-30 days'')', []);
end;

function AddReceipt(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string; const AContent: TBytes): Boolean;
begin
  if Length(AContent) = 0 then
    raise ELedgerError.Create('"' + ExtractFileName(AFileName) + '"은 빈 파일입니다.');
  var Stream := autofree TBytesStream.Create(AContent);
  var Digest := THashSHA2.GetHashString(Stream);
  var IsNew := False;
  AStore.Atomic(procedure
    begin
      ForgetOldReceipts(AStore);
      if AStore.Number('SELECT COUNT(*) FROM receipt WHERE ledger_id = :ledger AND digest = :digest',
        ['ledger', ALedgerId, 'digest', Digest]) = 0 then
      begin
        AStore.ExecWithBytes('INSERT INTO receipt (ledger_id, name, digest, content) VALUES (:ledger, :name, :digest, :content)',
          ['ledger', ALedgerId, 'name', ExtractFileName(AFileName), 'digest', Digest], 'content', AContent);
        IsNew := True;
      end
      else
        IsNew := AStore.Exec('UPDATE receipt SET state = CASE WHEN reading = '''' THEN 0 ELSE 1 END, decided_at = '''' ' +
          'WHERE ledger_id = :ledger AND digest = :digest AND state = 4', ['ledger', ALedgerId, 'digest', Digest]) > 0;
    end);
  Result := IsNew;
end;

function AddReceiptFile(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): Boolean;
begin
  CheckFile(AFileName);
  if not IsPictureName(AFileName) then
    raise ELedgerError.Create('"' + ExtractFileName(AFileName) + '"은 사진이 아닙니다.');
  Result := AddReceipt(AStore, ALedgerId, AFileName, TFile.ReadAllBytes(AFileName));
end;

const
  ReceiptColumns = 'SELECT r.id, r.ledger_id, r.name, r.state, r.reading, date(r.added_at), r.created, ' +
    'COALESCE(a.entry_id, 0) FROM receipt r LEFT JOIN attachment a ON a.id = r.attachment_id ';
  ListStates: array[TReceiptList] of string = ('0, 1, 2', '3', '4');

function ReadReceipt(AQuery: TQuery): TReceipt;
begin
  Result := Default(TReceipt);
  Result.Id := AQuery.Fields[0].AsLargeInt;
  Result.LedgerId := AQuery.Fields[1].AsLargeInt;
  Result.FileName := AQuery.Fields[2].AsString;
  Result.State := TReceiptState(AQuery.Fields[3].AsInteger);
  Result.AddedOn := AQuery.Fields[5].AsString;
  Result.HasReading := ParseReading(AQuery.Fields[4].AsString, Result.AddedOn, Result.Reading);
  Result.Made := AQuery.Fields[6].AsInteger = 1;
  Result.EntryId := AQuery.Fields[7].AsLargeInt;
end;

function ReceiptsOf(AStore: TLedgerStore; ALedgerId: Int64; AList: TReceiptList): TArray<TReceipt>;
begin
  Result := nil;
  var Query := autofree AStore.Open(ReceiptColumns + 'WHERE r.ledger_id = :ledger AND r.state IN (' + ListStates[AList] +
    ') ORDER BY r.id', ['ledger', ALedgerId]);
  while not Query.Eof do
  begin
    Result := Result + [ReadReceipt(Query)];
    Query.Next;
  end;
end;

function ReceiptOf(AStore: TLedgerStore; AId: Int64): TReceipt;
begin
  var Query := autofree AStore.Open(ReceiptColumns + 'WHERE r.id = :id', ['id', AId]);
  if Query.IsEmpty then
    raise ELedgerError.Create('없는 영수증입니다.');
  Result := ReadReceipt(Query);
end;

function PictureOf(AStore: TLedgerStore; AReceiptId: Int64): TBytes;
begin
  var Query := autofree AStore.Open('SELECT COALESCE(r.content, a.content) FROM receipt r ' +
    'LEFT JOIN attachment a ON a.id = r.attachment_id WHERE r.id = :id', ['id', AReceiptId]);
  if Query.IsEmpty then
    raise ELedgerError.Create('없는 영수증입니다.');
  Result := Query.Fields[0].AsBytes;
end;

function WaitingReceipts(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): Integer;
begin
  if AYear = 0 then
    Exit(AStore.Number('SELECT COUNT(*) FROM receipt WHERE ledger_id = :ledger AND state < 3', ['ledger', ALedgerId]));
  Result := 0;
  for var Receipt in ReceiptsOf(AStore, ALedgerId, rlWaiting) do
    if (Receipt.Reading.Day = '') or (YearOf(Receipt.Reading.Day) = AYear) then
      Inc(Result);
end;

procedure KeepReading(AStore: TLedgerStore; AReceiptId: Int64; const AAnswer, AModel: string);
begin
  var Receipt := ReceiptOf(AStore, AReceiptId);
  var Reading: TReading;
  { only what is asked for is kept, whatever else the answer has }
  if ParseReading(AAnswer, Receipt.AddedOn, Reading) then
    AStore.Exec('UPDATE receipt SET state = 1, reading = :reading, model = :model, approval_no = :approval ' +
      'WHERE id = :id AND state < 3', ['reading', Reading.ToText, 'model', AModel, 'approval', Reading.ApprovalNo,
      'id', AReceiptId])
  else
    AStore.Exec('UPDATE receipt SET state = 2, reading = '''', model = :model, approval_no = '''' ' +
      'WHERE id = :id AND state < 3', ['model', AModel, 'id', AReceiptId]);
end;

{ ---- the same payment elsewhere ---- }

type
  TCandidate = record
    ReceiptIndex: Integer;
    Same: TReceiptMatch;
    { the lower the likelier }
    Rank: Integer;
  end;

function DaysBetween(const ADay, AOther: string): Integer;
begin
  Result := Abs(Round(DayValue(ADay) - DayValue(AOther)));
end;

{ to the business above zero, as the entries of the book }
function MoneyOf(const ADraft: TReceiptDraft): Int64;
begin
  Result := if ADraft.Cancelled then ADraft.Total else -ADraft.Total;
end;

function EntryCaption(const ADay, ADescription: string): string;
begin
  Result := Copy(ADay, 6, 5) + ' ' + ADescription;
end;

{ another picture of the same slip }
function SameSlip(AStore: TLedgerStore; const AReceipt: TReceipt): TReceiptMatch;
begin
  Result := Default(TReceiptMatch);
  if (AReceipt.Reading.ApprovalNo = '') or (AReceipt.Reading.Total = Unknown) then
    Exit;
  var Query := autofree AStore.Open(ReceiptColumns + 'WHERE r.ledger_id = :ledger AND r.approval_no = :approval ' +
    'AND r.state <> 4 AND (r.state = 3 OR r.id < :id) AND r.id <> :self ORDER BY r.state DESC, r.id',
    ['ledger', AReceipt.LedgerId, 'approval', AReceipt.Reading.ApprovalNo, 'id', AReceipt.Id, 'self', AReceipt.Id]);
  while not Query.Eof do
  begin
    var Other := ReadReceipt(Query);
    { the words of one that was booked long ago are gone, but its entry has the sum }
    var Total := Other.Reading.Total;
    var Cancelled := Other.Reading.Cancelled;
    if Other.EntryId <> 0 then
    begin
      var Entry := AStore.EntryOf(Other.EntryId);
      Total := Abs(Entry.Amount + Entry.Vat);
      Cancelled := Entry.Amount < 0;
    end;
    if (Total = AReceipt.Reading.Total) and (Cancelled = AReceipt.Reading.Cancelled) then
    begin
      Result.Kind := mkReceipt;
      Result.Id := Other.Id;
      Result.Sure := True;
      Result.Caption := '이미 넣은 영수증: ' + Other.FileName;
      Exit;
    end;
    Query.Next;
  end;
end;

{ entries of the sum within three days that have no receipt of their own }
procedure AddEntries(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft; AIndex: Integer;
  var ACandidates: TArray<TCandidate>);
begin
  var Query := autofree AStore.Open('''
    SELECT e.id, e.entry_date, e.partner_name, e.description,
      COALESCE((SELECT MAX(s.tail) FROM received_entry x JOIN received v ON v.id = x.received_id
        JOIN source s ON s.id = v.source_id WHERE x.entry_id = e.id AND s.kind <> 2), '') AS tail
    FROM entry e
    WHERE e.ledger_id = :ledger AND e.entry_date BETWEEN date(:first, '-3 days') AND date(:last, '+3 days')
      AND CASE WHEN e.kind IN (0, 3) THEN e.amount + e.vat ELSE -e.amount - e.vat END = :money
      AND e.account_code <> 'depreciation'
      AND NOT EXISTS (SELECT 1 FROM attachment a JOIN receipt r ON r.attachment_id = a.id WHERE a.entry_id = e.id)
    ORDER BY e.id
    ''', ['ledger', AReceipt.LedgerId, 'first', ADraft.Day, 'last', ADraft.Day, 'money', MoneyOf(ADraft)]);
  while not Query.Eof do
  begin
    var Tail := Query.Fields[4].AsString;
    var CanCompare := (Length(Tail) = 4) and (AReceipt.Reading.CardTail <> '');
    var SameCard := CanCompare and TailsAgree(Tail, AReceipt.Reading.CardTail);
    { paid with another card it is another payment }
    if SameCard or not CanCompare then
    begin
      var Candidate := Default(TCandidate);
      Candidate.ReceiptIndex := AIndex;
      Candidate.Same.Kind := mkEntry;
      Candidate.Same.Id := Query.Fields[0].AsLargeInt;
      Candidate.Same.Sure := SameCard or NamesAgree(ADraft.Shop, Query.Fields[2].AsString) or
        NamesAgree(ADraft.Shop, Query.Fields[3].AsString);
      Candidate.Same.Caption := (if Candidate.Same.Sure then '장부의 거래: ' else '장부에 비슷한 거래: ') +
        EntryCaption(Query.Fields[1].AsString, Query.Fields[3].AsString);
      Candidate.Rank := DaysBetween(ADraft.Day, Query.Fields[1].AsString) * 2 + (if Candidate.Same.Sure then 0 else 100);
      ACandidates := ACandidates + [Candidate];
    end;
    Query.Next;
  end;
end;

{ payments that wait in the inbox }
procedure AddReceived(const AItems: TArray<TInboxItem>; const AReceipt: TReceipt; const ADraft: TReceiptDraft; AIndex: Integer;
  var ACandidates: TArray<TCandidate>);
begin
  for var Item in AItems do
  begin
    if (Item.Amount <> ADraft.Total) or (Item.Cancelled <> ADraft.Cancelled) or (Item.Incoming <> ADraft.Cancelled) or
      (DaysBetween(ADraft.Day, Item.UsedOn) > 1) then
      Continue;
    { it is in the book already, or no payment of its own }
    if Item.HasProposal and ((Item.Proposal.EntryId <> 0) or (Item.Proposal.Excluded and
      (Item.Proposal.Reason in [erCardBill, erOwnTransfer, erCancelled, erSettled]))) then
      Continue;
    var CanCompare := (Item.Source.Kind <> skAccount) and (Length(Item.Source.Tail) = 4) and (AReceipt.Reading.CardTail <> '');
    var SameCard := CanCompare and TailsAgree(Item.Source.Tail, AReceipt.Reading.CardTail);
    if (CanCompare and not SameCard) or not (SameCard or NamesAgree(ADraft.Shop, Item.Counterpart)) then
      Continue;
    var Candidate := Default(TCandidate);
    Candidate.ReceiptIndex := AIndex;
    Candidate.Same.Kind := mkReceived;
    Candidate.Same.Id := Item.Id;
    { a check card's payment waits twice, as the message and as the withdrawal }
    Candidate.Same.TwinId := Item.TwinId;
    Candidate.Same.Sure := True;
    Candidate.Same.Caption := '받은 내역: ' + EntryCaption(Item.UsedOn, Item.Source.SourceName + ' ' + Item.Counterpart);
    { an entry of the same day goes first, and of a check card the message before the withdrawal }
    Candidate.Rank := DaysBetween(ADraft.Day, Item.UsedOn) * 2 + 1 + (if Item.Source.Kind = skAccount then 1 else 0);
    ACandidates := ACandidates + [Candidate];
  end;
end;

{ what a cancellation takes back }
function OriginalOf(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TReceiptMatch;
begin
  Result := Default(TReceiptMatch);
  var Query := autofree AStore.Open('''
    SELECT e.id, e.entry_date, e.description, e.partner_name FROM entry e
    WHERE e.ledger_id = :ledger AND e.kind = 1 AND e.amount + e.vat = :total
      AND e.entry_date BETWEEN date(:first, '-1 year') AND :last
    ORDER BY e.entry_date DESC, e.id DESC
    ''', ['ledger', AReceipt.LedgerId, 'total', ADraft.Total, 'first', ADraft.Day, 'last', ADraft.Day]);
  while not Query.Eof do
  begin
    if NamesAgree(ADraft.Shop, Query.Fields[3].AsString) or NamesAgree(ADraft.Shop, Query.Fields[2].AsString) then
    begin
      Result.Kind := mkOriginal;
      Result.Id := Query.Fields[0].AsLargeInt;
      Result.Sure := True;
      Result.Caption := '취소한 거래: ' + EntryCaption(Query.Fields[1].AsString, Query.Fields[2].AsString);
      Exit;
    end;
    Query.Next;
  end;
end;

procedure MatchDrafts(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>; var ADrafts: TArray<TReceiptDraft>);
begin
  var Items: TArray<TInboxItem> := nil;
  if Length(AReceipts) > 0 then
    Items := InboxItems(AStore, AReceipts[0].LedgerId, isWaiting, '', '');
  var Candidates: TArray<TCandidate> := nil;
  for var I := 0 to High(AReceipts) do
  begin
    ADrafts[I].Same := SameSlip(AStore, AReceipts[I]);
    ADrafts[I].Linked := False;
    if (ADrafts[I].Same.Kind <> mkNone) or (ADrafts[I].Day = '') or (ADrafts[I].Total <= 0) then
      Continue;
    AddEntries(AStore, AReceipts[I], ADrafts[I], I, Candidates);
    AddReceived(Items, AReceipts[I], ADrafts[I], I, Candidates);
  end;

  { the likeliest pair first, each payment once }
  while True do
  begin
    var Best := -1;
    for var I := 0 to High(Candidates) do
      if (Candidates[I].Rank >= 0) and ((Best < 0) or (Candidates[I].Rank < Candidates[Best].Rank)) then
        Best := I;
    if Best < 0 then
      Break;
    var Chosen := Candidates[Best];
    ADrafts[Chosen.ReceiptIndex].Same := Chosen.Same;
    ADrafts[Chosen.ReceiptIndex].Linked := Chosen.Same.Sure;
    for var I := 0 to High(Candidates) do
      if (Candidates[I].ReceiptIndex = Chosen.ReceiptIndex) or (Candidates[I].Same.Kind = Chosen.Same.Kind) and
        ((Candidates[I].Same.Id = Chosen.Same.Id) or (Chosen.Same.TwinId <> 0) and (Candidates[I].Same.Id = Chosen.Same.TwinId)) then
        Candidates[I].Rank := -1;
  end;

  for var I := 0 to High(ADrafts) do
    if ADrafts[I].Cancelled and (ADrafts[I].Same.Kind = mkNone) and (ADrafts[I].Day <> '') and (ADrafts[I].Total > 0) then
    begin
      ADrafts[I].Same := OriginalOf(AStore, AReceipts[I], ADrafts[I]);
      ADrafts[I].Linked := ADrafts[I].Same.Kind = mkOriginal;
    end;
end;

{ ---- drafts ---- }

{ the receipt as a payment with a card or from an account, for the rules }
function AsPayment(const AReceipt: TReceipt; const ADraft: TReceiptDraft; AKind: TSourceKind): TInboxItem;
begin
  Result := Default(TInboxItem);
  Result.LedgerId := AReceipt.LedgerId;
  Result.Source.Kind := AKind;
  Result.Counterpart := ADraft.Shop;
  Result.Amount := ADraft.Total;
  Result.UsedOn := ADraft.Day;
  Result.Cancelled := ADraft.Cancelled;
  Result.Incoming := ADraft.Cancelled;
  Result.Facts.ByCard := AKind <> skAccount;
  Result.Facts.Shop := ADraft.Shop;
  Result.Facts.UsedOn := ADraft.Day;
  Result.Facts.Vat := Unknown;
end;

function RuleFor(const ARules: TArray<TRule>; const AReceipt: TReceipt; const ADraft: TReceiptDraft;
  out ADecision: TDecision): Boolean;
begin
  if ADraft.Shop = '' then
    Exit(False);
  var Kinds: TArray<TSourceKind> := if ADraft.Payment = pyCard then [skCreditCard, skCheckCard, skAccount]
    else [skAccount, skCreditCard, skCheckCard];
  for var Kind in Kinds do
    if FindRule(ARules, AsPayment(AReceipt, ADraft, Kind), ADecision) and not ADecision.Excluded and
      (ADecision.Kind = ekExpense) then
      Exit(True);
  Result := False;
end;

{ by what was chosen for the shop before, and only then by what the reader thinks }
procedure ChooseAccount(AStore: TLedgerStore; const ARules: TArray<TRule>; const AReceipt: TReceipt; var ADraft: TReceiptDraft);
begin
  var Decision: TDecision;
  if RuleFor(ARules, AReceipt, ADraft, Decision) then
  begin
    ADraft.AccountCode := Decision.AccountCode;
    ADraft.SubId := Decision.SubId;
    ADraft.SubName := Decision.SubName;
    ADraft.AccountOrigin := aoRule;
    Exit;
  end;
  if ADraft.Shop <> '' then
  begin
    var LastId := AStore.Number('SELECT id FROM entry WHERE ledger_id = :ledger AND partner_name = :partner AND kind = 1 ' +
      'AND account_code <> ''depreciation'' ORDER BY entry_date DESC, id DESC LIMIT 1',
      ['ledger', AReceipt.LedgerId, 'partner', ADraft.Shop]);
    if LastId <> 0 then
    begin
      var Entry := AStore.EntryOf(LastId);
      ADraft.AccountCode := Entry.AccountCode;
      ADraft.SubId := Entry.SubId;
      ADraft.SubName := Entry.SubName;
      ADraft.AccountOrigin := aoLastEntry;
      Exit;
    end;
  end;
  if AReceipt.Reading.AccountCode <> '' then
  begin
    ADraft.AccountCode := AReceipt.Reading.AccountCode;
    ADraft.AccountOrigin := aoReader;
  end;
end;

{ an estimate, an order that is not paid, or a picture of something else }
function IsNoPayment(const AReading: TReading): Boolean;
begin
  Result := (AReading.Document = dcNotReceipt) or not AReading.Paid;
end;

function VatTypeOf(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TVatType;
begin
  Result := AStore.VatTypeOn(AStore.LedgerOf(AReceipt.LedgerId).BusinessId,
    if ADraft.Day = '' then AReceipt.AddedOn else ADraft.Day);
end;

{ whether a tax that is printed on it is deducted }
function IsDeductible(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Boolean;
begin
  if (ADraft.Evidence = Unknown) or
    (UsualVat(VatTypeOf(AStore, AReceipt, ADraft), ekExpense, TEvidence(ADraft.Evidence), 1000) = 0) or
    (ADraft.AccountCode = 'entertainment') or (ADraft.AccountCode = 'vehicle') then
    Exit(False);
  { one that was made out to a person is no evidence for the tax of the business }
  Result := not (AReceipt.HasReading and (AReceipt.Reading.Document = dcCashReceipt) and
    (ADraft.Evidence = Ord(evCashReceipt)) and (AReceipt.Reading.CashUse <> cuBusiness));
end;

function DraftVat(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
begin
  Result := 0;
  if (AReceipt.Reading.Vat <> Unknown) and ((ADraft.Total = Unknown) or (AReceipt.Reading.Vat < ADraft.Total)) and
    IsDeductible(AStore, AReceipt, ADraft) then
    Result := AReceipt.Reading.Vat;
end;

procedure ProposeAccount(AStore: TLedgerStore; const AReceipt: TReceipt; var ADraft: TReceiptDraft);
begin
  ChooseAccount(AStore, RulesOf(AStore, AReceipt.LedgerId), AReceipt, ADraft);
  ADraft.Vat := DraftVat(AStore, AReceipt, ADraft);
end;

function DraftOf(AStore: TLedgerStore; const ARules: TArray<TRule>; const APartners: TArray<TPartner>;
  const AReceipt: TReceipt): TReceiptDraft;
begin
  Result := Default(TReceiptDraft);
  Result.Total := Unknown;
  Result.Evidence := Unknown;
  if not AReceipt.HasReading or IsNoPayment(AReceipt.Reading) then
    Exit;
  var Reading := AReceipt.Reading;
  Result.Day := Reading.Day;
  Result.Shop := Reading.Shop;
  Result.RegNo := Reading.RegNo;
  Result.Total := Reading.Total;
  Result.Cancelled := Reading.Cancelled;
  { the user's own name for the shop }
  if Reading.RegNo <> '' then
    for var Partner in APartners do
      if DigitsOf(Partner.RegNo) = DigitsOf(Reading.RegNo) then
        Result.Shop := Partner.PartnerName;
  Result.Payment := pyCard;
  case Reading.Document of
    dcCardSlip: Result.Evidence := Ord(evCard);
    dcCashReceipt:
      begin
        Result.Evidence := Ord(evCashReceipt);
        Result.Payment := pyCash;
      end;
    dcSimpleReceipt:
      begin
        Result.Evidence := Ord(evReceipt);
        Result.Payment := pyCash;
      end;
    dcTaxInvoice:
      begin
        Result.Evidence := Ord(evTaxInvoice);
        Result.Payment := pyTransfer;
      end;
    dcInvoice:
      begin
        Result.Evidence := Ord(evInvoice);
        Result.Payment := pyTransfer;
      end;
  end;
  ChooseAccount(AStore, ARules, AReceipt, Result);
  Result.Vat := DraftVat(AStore, AReceipt, Result);
end;

function DraftsOf(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>): TArray<TReceiptDraft>;
begin
  Result := nil;
  if Length(AReceipts) = 0 then
    Exit;
  var Rules := RulesOf(AStore, AReceipts[0].LedgerId);
  var Partners := AStore.Partners;
  SetLength(Result, Length(AReceipts));
  for var I := 0 to High(AReceipts) do
    Result[I] := DraftOf(AStore, Rules, Partners, AReceipts[I]);
  MatchDrafts(AStore, AReceipts, Result);
end;

function DraftWithReading(AStore: TLedgerStore; const AReceipt: TReceipt; const AEdited: TReceiptDraft): TReceiptDraft;
begin
  { what differs from the draft without a reading is the user's }
  var Unread := AReceipt;
  Unread.State := rsUnread;
  Unread.HasReading := False;
  Unread.Reading := TReading.Nothing;
  var Before := DraftsOf(AStore, [Unread])[0];
  Result := DraftsOf(AStore, [AReceipt])[0];
  if AEdited.Day <> Before.Day then
    Result.Day := AEdited.Day;
  if AEdited.Total <> Before.Total then
    Result.Total := AEdited.Total;
  if AEdited.Evidence <> Before.Evidence then
  begin
    Result.Evidence := AEdited.Evidence;
    Result.Payment := AEdited.Payment;
  end;
  var OwnAccount := (AEdited.AccountCode <> '') and (AEdited.AccountOrigin = aoNone);
  if AEdited.Shop <> Before.Shop then
  begin
    Result.Shop := AEdited.Shop;
    if not OwnAccount then
      ProposeAccount(AStore, AReceipt, Result);
  end;
  if OwnAccount then
  begin
    Result.AccountCode := AEdited.AccountCode;
    Result.SubId := AEdited.SubId;
    Result.SubName := AEdited.SubName;
    Result.AccountOrigin := aoNone;
  end;
  Result.Vat := if AEdited.Vat <> Before.Vat then AEdited.Vat else DraftVat(AStore, AReceipt, Result);
end;

function IsOwnNumber(AStore: TLedgerStore; const ARegNo: string): Boolean;
begin
  if ARegNo <> '' then
    for var Business in AStore.Businesses do
      if DigitsOf(Business.RegNo) = DigitsOf(ARegNo) then
        Exit(True);
  Result := False;
end;

{ ---- what does not add up ---- }

function CheckDraft(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TReceiptCheck;
begin
  var Check := Default(TReceiptCheck);
  var Point := procedure(AFields: TReceiptFields; const AText: string)
    begin
      Check.Fields := Check.Fields + AFields;
      if AText <> '' then
        Check.Notices := Check.Notices + [AText];
    end;
  { the first of them is told }
  var Stop := procedure(const AText: string)
    begin
      if Check.Obstacle = '' then
        Check.Obstacle := AText;
    end;
  var Reading := AReceipt.Reading;

  if AReceipt.HasReading then
  begin
    if Reading.Document = dcNotReceipt then
      Point([], '영수증이 아닙니다.')
    else if not Reading.Paid then
      Point([], '결제한 표시가 없습니다.')
    else if Reading.ReceiptCount <> 1 then
      Point([], '영수증이 여러 장 보입니다. 한 장씩 나누어 찍으십시오.');
    if IsOwnNumber(AStore, Reading.RegNo) then
    begin
      Point([rfRegNo], '판매자가 내 사업장입니다.');
      Stop('내가 발행한 영수증은 비용으로 적을 수 없습니다.');
    end;
    { what the user has changed is no longer unclear }
    if (rfShop in Reading.Unclear) and (ADraft.Shop = Reading.Shop) then
      Point([rfShop], '상호가 뚜렷하지 않습니다.');
    if (rfDay in Reading.Unclear) and (ADraft.Day = Reading.Day) then
      Point([rfDay], '일자가 뚜렷하지 않습니다.');
    if (rfTotal in Reading.Unclear) and (ADraft.Total = Reading.Total) then
      Point([rfTotal], '합계가 뚜렷하지 않습니다.');
    if rfRegNo in Reading.Unclear then
      Point([rfRegNo], if Reading.RegNo = '' then '사업자등록번호를 읽지 못했습니다.' else '사업자등록번호가 뚜렷하지 않습니다.');
  end;

  if ADraft.Day = '' then
  begin
    Point([rfDay], '');
    Stop('일자를 적으십시오.');
  end
  else
  begin
    if ADraft.Day > DayText(Date) then
      Point([rfDay], '일자가 오늘보다 뒤입니다.');
    if ADraft.Day < AStore.BusinessOf(AStore.LedgerOf(AReceipt.LedgerId).BusinessId).OpenedOn then
      Point([rfDay], '일자가 개업일보다 앞입니다.');
    if AStore.IsClosed(AReceipt.LedgerId, YearOf(ADraft.Day)) then
      Stop(IntToStr(YearOf(ADraft.Day)) + '년은 마감했습니다.');
  end;
  if ADraft.Total <= 0 then
  begin
    Point([rfTotal], '');
    Stop('합계를 적으십시오.');
  end
  else if AReceipt.HasReading then
  begin
    { a tip or a discount may be the reason }
    if (Reading.Supply <> Unknown) and (Reading.Vat <> Unknown) and
      (Reading.Supply + Reading.Vat + (if Reading.TaxFree = Unknown then 0 else Reading.TaxFree) <> ADraft.Total) then
      Point([rfTotal, rfVat], '공급가액과 부가세를 더한 값이 합계와 다릅니다.');
    if (Reading.Supply <> Unknown) and (Reading.Vat <> Unknown) and (ADraft.Vat = Reading.Vat) and
      (Abs(Reading.Vat * 10 - Reading.Supply) > 100) then
      Point([rfVat], '부가세가 공급가액의 10%가 아닙니다.')
    else if (Reading.Supply = Unknown) and (ADraft.Vat > ADraft.Total div 11 + 10) then
      Point([rfVat], '부가세가 합계에 견주어 많습니다.');
  end;
  if (ADraft.Vat < 0) or (ADraft.Vat > 0) and (ADraft.Vat >= ADraft.Total) then
    Stop('부가세가 합계보다 작아야 합니다.');
  if (ADraft.Vat <> 0) and (VatTypeOf(AStore, AReceipt, ADraft) <> vtGeneral) then
    Stop('간이과세자와 면세사업자는 부가세를 나누지 않습니다.');

  if ADraft.Evidence = Unknown then
  begin
    Point([rfEvidence], '');
    Stop('증빙을 고르십시오.');
  end
  else if AReceipt.HasReading then
  begin
    if (ADraft.Vat = 0) and IsDeductible(AStore, AReceipt, ADraft) and (Reading.Vat = Unknown) then
      Point([rfVat], '부가세가 인쇄되어 있지 않아 나누지 않았습니다.')
    else if (rfVat in Reading.Unclear) and (ADraft.Vat = Reading.Vat) then
      Point([rfVat], '부가세가 뚜렷하지 않습니다.');
    if (ADraft.Evidence = Ord(evCashReceipt)) and (Reading.Document = dcCashReceipt) and (Reading.CashUse <> cuBusiness) then
      Point([rfEvidence], if Reading.CashUse = cuPerson then '소득공제용이라 부가세를 나누지 않았습니다.'
        else '지출증빙용인지 알 수 없어 부가세를 나누지 않았습니다.');
  end;
  if (ADraft.AccountCode = '') and not (ADraft.Linked and (ADraft.Same.Kind in [mkEntry, mkOriginal])) then
  begin
    Point([rfAccount], '');
    Stop('계정과목을 고르십시오.');
  end;

  case ADraft.Same.Kind of
    mkReceipt:
      begin
        Point([], ADraft.Same.Caption);
        Stop(ADraft.Same.Caption);
      end;
    mkEntry:
      if not ADraft.Same.Sure then
        Point([], ADraft.Same.Caption);
  else
    if ADraft.Cancelled and (ADraft.Same.Kind = mkNone) then
    begin
      Point([], '취소 전표인데 취소한 거래를 찾지 못했습니다.');
      Stop('취소 전표인데 취소한 거래를 찾지 못했습니다.');
    end;
  end;
  if ADraft.Shop = '' then
    Point([rfShop], '');
  Result := Check;
end;

{ ---- booking ---- }

function EntryOfDraft(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): TEntry;
begin
  Result := Default(TEntry);
  Result.LedgerId := AReceipt.LedgerId;
  Result.EntryDate := if ADraft.Day = '' then AReceipt.AddedOn else ADraft.Day;
  Result.Kind := ekExpense;
  Result.AccountCode := ADraft.AccountCode;
  Result.SubId := ADraft.SubId;
  Result.SubName := ADraft.SubName;
  Result.PartnerName := ADraft.Shop;
  Result.Description := if AReceipt.HasReading and (AReceipt.Reading.Summary <> '') then AReceipt.Reading.Summary
    else if ADraft.Shop <> '' then ADraft.Shop else '영수증';
  Result.Evidence := if ADraft.Evidence = Unknown then evNone else TEvidence(ADraft.Evidence);
  Result.Payment := ADraft.Payment;
  if ADraft.Total = Unknown then
    Exit;
  Result.Vat := ADraft.Vat;
  Result.Amount := ADraft.Total - ADraft.Vat;
  if not ADraft.Cancelled then
    Exit;

  { it takes back what was booked, as it was booked }
  Result.Description := Result.Description + ' 취소';
  if ADraft.Linked and (ADraft.Same.Kind = mkOriginal) then
  begin
    var Original := AStore.EntryOf(ADraft.Same.Id);
    Result.AccountCode := Original.AccountCode;
    Result.SubId := Original.SubId;
    Result.SubName := Original.SubName;
    Result.PartnerName := Original.PartnerName;
    Result.Description := Original.Description + ' 취소';
    Result.Evidence := Original.Evidence;
    Result.Payment := Original.Payment;
    Result.Vat := Original.Vat;
    Result.Amount := Original.Amount;
  end;
  Result.Vat := -Result.Vat;
  Result.Amount := -Result.Amount;
end;

procedure RequireWaiting(AStore: TLedgerStore; const AReceipt: TReceipt);
begin
  if AStore.Number('SELECT COUNT(*) FROM receipt WHERE id = :id AND state < 3', ['id', AReceipt.Id]) = 0 then
    raise ELedgerError.Create('이미 확정했거나 버린 영수증입니다.');
end;

{ the picture goes over to the entry }
procedure MovePicture(AStore: TLedgerStore; AReceiptId, AEntryId: Int64; AMade: Boolean);
begin
  AStore.Exec('INSERT INTO attachment (entry_id, name, size, content) ' +
    'SELECT :entry, name, length(content), content FROM receipt WHERE id = :id', ['entry', AEntryId, 'id', AReceiptId]);
  AStore.Exec('UPDATE receipt SET content = NULL, attachment_id = :attachment, created = :made, state = 3, ' +
    'decided_at = datetime(''now'', ''localtime'') WHERE id = :id', ['attachment', AStore.LastId, 'made', Ord(AMade),
    'id', AReceiptId]);
end;

{ the tax return names the sellers by their numbers, and the next receipt is known by it }
procedure KeepPartner(AStore: TLedgerStore; const APartnerName, ARegNo: string);
begin
  if (APartnerName = '') or not IsRegNo(ARegNo) then
    Exit;
  FillRegNo(AStore, APartnerName, ARegNo);
  if AStore.Number('SELECT COUNT(*) FROM partner WHERE name = :name OR reg_no = :reg_no',
    ['name', APartnerName, 'reg_no', DigitsOf(ARegNo)]) > 0 then
    Exit;
  var Partner := Default(TPartner);
  Partner.PartnerName := APartnerName;
  Partner.RegNo := ARegNo;
  AStore.SavePartner(Partner);
end;

{ the account that was chosen, for the next receipt of the shop. A payment with a card is under the rules of the cards, with
  its evidence; what else the shop was paid with has any }
procedure Remember(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft; const AEntry: TEntry);
begin
  if (NameKey(ADraft.Shop) = '') or ADraft.Cancelled or (AEntry.Kind <> ekExpense) then
    Exit;
  var Rule := Default(TRule);
  Rule.LedgerId := AReceipt.LedgerId;
  Rule.Pattern := ADraft.Shop;
  Rule.Whole := True;
  Rule.SourceKind := if AEntry.Payment = pyCard then Ord(skCreditCard) else AnySource;
  Rule.HasEvidence := AEntry.Payment = pyCard;
  Rule.Decision.Kind := AEntry.Kind;
  Rule.Decision.AccountCode := AEntry.AccountCode;
  Rule.Decision.SubId := AEntry.SubId;
  Rule.Decision.Evidence := AEntry.Evidence;
  if NameKey(AEntry.PartnerName) <> NameKey(ADraft.Shop) then
    Rule.Decision.PartnerName := AEntry.PartnerName;
  WriteRule(AStore, Rule);
end;

{ also the payment that waits in the inbox }
procedure BookWith(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft; AEntryId: Int64);
begin
  MovePicture(AStore, AReceipt.Id, AEntryId, True);
  if ADraft.Linked and (ADraft.Same.Kind = mkReceived) then
    for var Item in InboxItems(AStore, AReceipt.LedgerId, isWaiting, '', '') do
      if Item.Id = ADraft.Same.Id then
      begin
        { with the entry in the book they are no longer seen as a pair }
        var Payment := Item;
        Payment.TwinId := if (ADraft.Same.TwinId <> 0) and StillWaits(AStore, ADraft.Same.TwinId) then ADraft.Same.TwinId else 0;
        LinkEntry(AStore, Payment, AEntryId);
      end;
  var Entry := AStore.EntryOf(AEntryId);
  if NamesAgree(Entry.PartnerName, ADraft.Shop) then
    KeepPartner(AStore, Entry.PartnerName, ADraft.RegNo);
  Remember(AStore, AReceipt, ADraft, Entry);
end;

function ConfirmReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
begin
  var Receipt := AReceipt;
  var Draft := ADraft;
  var EntryId: Int64 := 0;
  AStore.Atomic(procedure
    begin
      RequireWaiting(AStore, Receipt);
      var Obstacle := CheckDraft(AStore, Receipt, Draft).Obstacle;
      if Obstacle <> '' then
        raise ELedgerError.Create(Obstacle);
      if Draft.Linked and (Draft.Same.Kind = mkEntry) then
      begin
        EntryId := Draft.Same.Id;
        MovePicture(AStore, Receipt.Id, EntryId, False);
        KeepPartner(AStore, AStore.EntryOf(EntryId).PartnerName, Draft.RegNo);
        Exit;
      end;
      if Draft.Linked and (Draft.Same.Kind = mkReceived) and not StillWaits(AStore, Draft.Same.Id) then
        raise ELedgerError.Create('같은 결제인 받은 내역을 이미 확정했거나 제외했습니다.');
      var Entry := EntryOfDraft(AStore, Receipt, Draft);
      if not Draft.Cancelled then
        KeepPartner(AStore, Entry.PartnerName, Draft.RegNo);
      AStore.SaveEntry(Entry);
      EntryId := Entry.Id;
      BookWith(AStore, Receipt, Draft, EntryId);
    end);
  Result := EntryId;
end;

procedure LinkReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft; AEntryId: Int64);
begin
  var Receipt := AReceipt;
  var Draft := ADraft;
  AStore.Atomic(procedure
    begin
      RequireWaiting(AStore, Receipt);
      BookWith(AStore, Receipt, Draft, AEntryId);
    end);
end;

function VatOfReceipt(AStore: TLedgerStore; const AReceipt: TReceipt; const ADraft: TReceiptDraft): Int64;
begin
  Result := Unknown;
  if not ADraft.Linked or (ADraft.Same.Kind <> mkEntry) or not AReceipt.HasReading or (AReceipt.Reading.Vat = Unknown) then
    Exit;
  var Entry := AStore.EntryOf(ADraft.Same.Id);
  { an entry without a tax may be so on purpose }
  if (Entry.Vat <> 0) and (Abs(Entry.Vat) <> AReceipt.Reading.Vat) and (AReceipt.Reading.Vat < ADraft.Total) and
    not AStore.IsClosed(Entry.LedgerId, YearOf(Entry.EntryDate)) then
    Result := AReceipt.Reading.Vat;
end;

procedure CorrectEntryVat(AStore: TLedgerStore; AEntryId, AVat: Int64);
begin
  var Entry := AStore.EntryOf(AEntryId);
  var Total := Entry.Amount + Entry.Vat;
  Entry.Vat := if Total < 0 then -AVat else AVat;
  Entry.Amount := Total - Entry.Vat;
  AStore.SaveEntry(Entry);
end;

procedure TakeBackReceipt(AStore: TLedgerStore; const AReceipt: TReceipt);
begin
  var Receipt := AReceipt;
  AStore.Atomic(procedure
    begin
      case Receipt.State of
        rsDiscarded:
          AStore.Exec('UPDATE receipt SET state = CASE WHEN reading = '''' THEN 0 ELSE 1 END, decided_at = '''' ' +
            'WHERE id = :id AND state = 4', ['id', Receipt.Id]);
        rsBooked:
          { the trigger brings the picture back when the entry goes }
          if Receipt.Made then
            AStore.DeleteEntry(Receipt.EntryId)
          else
          begin
            var AttachmentId := AStore.Number('SELECT attachment_id FROM receipt WHERE id = :id AND state = 3', ['id', Receipt.Id]);
            AStore.Exec('UPDATE receipt SET content = (SELECT a.content FROM attachment a WHERE a.id = receipt.attachment_id), ' +
              'attachment_id = NULL, created = 0, decided_at = '''', state = CASE WHEN reading = '''' THEN 0 ELSE 1 END ' +
              'WHERE id = :id AND state = 3', ['id', Receipt.Id]);
            DeleteAttachment(AStore, AttachmentId);
          end;
      end;
    end);
end;

procedure DiscardReceipt(AStore: TLedgerStore; AReceiptId: Int64);
begin
  AStore.Exec('UPDATE receipt SET state = 4, decided_at = datetime(''now'', ''localtime'') WHERE id = :id AND state < 3',
    ['id', AReceiptId]);
end;

{ ---- the list ---- }

function PictureSheet(AStore: TLedgerStore; const AReceipts: TArray<TReceipt>; const ADrafts: TArray<TReceiptDraft>;
  AList: TReceiptList): TSheet;
const
  Titles: array[TReceiptList] of string = ('기다림', '확정', '버림');
begin
  Result := Default(TSheet);
  Result.Title := '영수증 (' + Titles[AList] + ')';
  Result.AddColumn('상태', 17, caCenter);
  Result.AddColumn('일자', 20, caCenter);
  Result.AddColumn('상호', 30);
  Result.AddColumn('합계', 18, caRight);
  Result.AddColumn('계정과목', 22);
  Result.AddColumn('알림', 40);
  for var I := 0 to High(AReceipts) do
  begin
    var Receipt := AReceipts[I];
    if AList = rlBooked then
    begin
      var Entry := AStore.EntryOf(Receipt.EntryId);
      Result.AddRow([if Receipt.Made then '새 거래' else '붙임', Entry.EntryDate,
        if Entry.PartnerName = '' then Entry.Description else Entry.PartnerName, Won(Entry.Amount + Entry.Vat),
        Entry.AccountCaption, Receipt.FileName], rsNormal, Receipt.Id);
      Continue;
    end;
    if AList = rlDiscarded then
    begin
      Result.AddRow(['버림', Receipt.Reading.Day, Receipt.Reading.Shop,
        if Receipt.Reading.Total = Unknown then '' else Won(Receipt.Reading.Total), '', Receipt.FileName], rsMuted, Receipt.Id);
      Continue;
    end;
    var Draft := ADrafts[I];
    var Check := CheckDraft(AStore, Receipt, Draft);
    var Notice := if (Draft.Same.Kind <> mkNone) and Draft.Same.Sure then Draft.Same.Caption
      else if Length(Check.Notices) > 0 then Check.Notices[0]
      else if Receipt.State = rsRead then Check.Obstacle else Receipt.FileName;
    var Account := if Draft.SubId <> 0 then Draft.SubName
      else if Draft.AccountCode = '' then '' else AccountOf(Draft.AccountCode).Caption;
    Result.AddRow([if Receipt.State = rsUnread then '읽기 전' else if Receipt.State = rsUnreadable then '읽지 못함'
      else if Check.IsClean then '확인' else '살펴볼 것', Draft.Day, Draft.Shop,
      if Draft.Total = Unknown then '' else Won(if Draft.Cancelled then -Draft.Total else Draft.Total), Account, Notice],
      rsNormal, Receipt.Id);
  end;
end;

end.
