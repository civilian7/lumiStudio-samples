unit Ledger.Inbox;

{ What a phone or a bank says was paid, before it is in the book. Nothing gets there by itself: each item waits until it is
  booked as an entry or left out for a reason, and either can be taken back. What was decided for a name is proposed the
  next time the name comes. The design is in docs/import-design.md. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Exchange,
  Ledger.Messages,
  Ledger.Statements;
{$ENDREGION}

type
  { the numbers of these are in the file: new ones go at the end }
  TSourceKind = (skCreditCard, skCheckCard, skAccount);
  TRoute = (rtPasted, rtPhone, rtFile);
  TInboxState = (isWaiting, isBooked, isExcluded);
  TExcludeReason = (erCardBill, erOwnTransfer, erLoan, erPrivate, erCardSales, erIncomeTax, erCancelled, erSettled, erOther);
  { usual: by the evidence and the account }
  TVatChoice = (vcUsual, vcSplit, vcWhole);

const
  { any kind of source, for a rule }
  AnySource = 3;

type

  { a card or a bank account }
  TPaymentSource = record
    Id: Int64;
    LedgerId: Int64;
    Kind: TSourceKind;
    SourceName: string;
    Issuer: string;
    { the digits that are shown of its number; the whole number is not kept }
    Tail: string;
    { not of the business: left out unless the user says otherwise }
    Personal: Boolean;
  end;

  { what is to become of an item }
  TDecision = record
    Excluded: Boolean;
    Reason: TExcludeReason;
    Kind: TEntryKind;
    AccountCode: string;
    { of the user's below it; 0 none }
    SubId: Int64;
    SubName: string;
    PartnerName: string;
    Evidence: TEvidence;
    Vat: TVatChoice;
    { the entry of the book this is, or with erSettled the one it pays; 0 none }
    EntryId: Int64;
  end;

  { what the entry of an item is made with; another item of the same payment may tell it }
  TPaymentFacts = record
    ByCard: Boolean;
    UsedOn: string;
    Shop: string;
    RegNo: string;
    { Unknown when nobody says }
    Vat: Int64;
  end;

  TInboxItem = record
    Id: Int64;
    LedgerId: Int64;
    Source: TPaymentSource;
    Route: TRoute;
    UsedOn: string;
    UsedAt: string;
    { to the business; a cancelled payment is too }
    Incoming: Boolean;
    Cancelled: Boolean;
    { 0: only known in another currency }
    Amount: Int64;
    ForeignSum: string;
    Counterpart: string;
    Note: string;
    Original: string;
    State: TInboxState;
    { when it is excluded }
    Reason: TExcludeReason;
    { when it is booked }
    EntryId: Int64;
    HasProposal: Boolean;
    Proposal: TDecision;
    { the approval of this cancellation, or the other way round; of a transfer between accounts the other half; 0 none }
    PairId: Int64;
    { another item that waits and tells of the same payment; 0 none }
    TwinId: Int64;
    { an item that was left out and tells of the same payment, or is the other half of the transfer; 0 none }
    SameAsId: Int64;
    { all that go with it when it is left out as cancelled }
    Fate: TArray<Int64>;
    Facts: TPaymentFacts;
    { what the user should know of it; '' nothing }
    Notice: string;
  end;

  TMessageStatus = (msNew, msKnown, msUnreadable);

  TMessagePreview = record
    Status: TMessageStatus;
    Message: TCardMessage;
  end;

  { what is proposed for a name: remembered from the last decision, or written by the user for all names with a word in them }
  TRule = record
    Id: Int64;
    LedgerId: Int64;
    { of TSourceKind, or AnySource }
    SourceKind: Integer;
    Incoming: Boolean;
    Pattern: string;
    { the pattern is the whole name, not a part of it }
    Whole: Boolean;
    { of a decision; a rule the user wrote takes what the source gives }
    HasEvidence: Boolean;
    Decision: TDecision;
  end;

const
  SourceKindNames: array[TSourceKind] of string = ('신용카드', '체크카드', '은행 계좌');
  InboxStateNames: array[TInboxState] of string = ('기다림', '확정', '제외');
  ExcludeReasonNames: array[TExcludeReason] of string = ('카드대금', '내 계좌 사이 이체', '대출 원금', '개인 사용', '카드 매출 입금',
    '소득세·부가가치세 납부', '취소됨', '외상값의 결제', '그 밖');
  VatChoiceNames: array[TVatChoice] of string = ('자동', '공제 (부가세 나눔)', '불공제 (모두 비용)');
  MessageStatusNames: array[TMessageStatus] of string = ('새 내역', '이미 받음', '읽지 못함');

function SourcesOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TPaymentSource>;
procedure SaveSource(AStore: TLedgerStore; var ASource: TPaymentSource);
{ refused when something was received from it }
procedure DeleteSource(AStore: TLedgerStore; AId: Int64);
{ the account a file is of, by the end of its number; Id 0 when there is none }
function AccountEnding(AStore: TLedgerStore; ALedgerId: Int64; const AAccountNo: string): TPaymentSource;

{ what taking in the text would do }
function PreviewMessages(AStore: TLedgerStore; ALedgerId: Int64; const AText, AReceivedOn: string): TArray<TMessagePreview>;
{ a card that was not known is added to the sources. Added, Skipped: already received, Failed: not readable }
function AddMessages(AStore: TLedgerStore; ALedgerId: Int64; const AText, AReceivedOn: string): TImportResult;

{ the number of a shop, for its partner when that has none and no other has it }
procedure FillRegNo(AStore: TLedgerStore; const APartnerName, ARegNo: string);

{ '1234' and '1*3*' }
function TailsAgree(const ATail, AOther: string): Boolean;
{ how the user placed the columns of a table with these headings before; otherwise what the headings tell }
function LayoutFor(AStore: TLedgerStore; const ACells: TCells; out ALayout: TLayout): Boolean;
procedure KeepLayout(AStore: TLedgerStore; const ACells: TCells; const ALayout: TLayout);

{ ASource: the account of a bank. In the list of a card company each line may name its card; the others are of ASource, and
  a card that is not known has its company }
function KnownLines(AStore: TLedgerStore; const ASource: TPaymentSource; const AStatement: TStatement): Integer;
{ the file begins after the last line received, and its first balance does not follow from there }
function HasGapBefore(AStore: TLedgerStore; ASourceId: Int64; const AStatement: TStatement): Boolean;
{ saves the sources that are new }
function AddStatement(AStore: TLedgerStore; const ASource: TPaymentSource; const AStatement: TStatement): TImportResult;

{ of the days, '' all; those that wait have their proposals }
function InboxItems(AStore: TLedgerStore; ALedgerId: Int64; AState: TInboxState; const AFrom, AUntil: string): TArray<TInboxItem>;
function WaitingCount(AStore: TLedgerStore; ALedgerId: Int64; const AFrom: string = ''; const AUntil: string = ''): Integer;
function StillWaits(AStore: TLedgerStore; AId: Int64): Boolean;
{ an entry of the same amount and direction within three days that was not told by the same list: maybe this very payment;
  0 none }
function SimilarEntry(AStore: TLedgerStore; const AItem: TInboxItem): Int64;

{ the usual decision for an account of the book }
function BookAs(const AItem: TInboxItem; const AAccountCode: string): TDecision;
function LeaveOut(AReason: TExcludeReason): TDecision;
{ the entry the decision makes, not saved }
function EntryFor(AStore: TLedgerStore; const AItem: TInboxItem; const ADecision: TDecision): TEntry;
{ books the item or leaves it out, and remembers the decision for its name }
procedure Decide(AStore: TLedgerStore; const AItem: TInboxItem; const ADecision: TDecision);
{ the item is the entry the user saved, which may differ from what was proposed }
procedure LinkEntry(AStore: TLedgerStore; const AItem: TInboxItem; AEntryId: Int64);
{ without the item that tells the same: they are two payments }
function Separated(const AItem: TInboxItem): TInboxItem;
{ back to waiting; the entry that was made of it goes }
procedure TakeBack(AStore: TLedgerStore; const AItem: TInboxItem);

function RulesOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TRule>;
procedure SaveRule(AStore: TLedgerStore; var ARule: TRule);
{ as it is; one for the same name goes }
procedure WriteRule(AStore: TLedgerStore; const ARule: TRule);
procedure DeleteRule(AStore: TLedgerStore; AId: Int64);
{ what was decided for the name before, or a rule for a part of it }
function FindRule(const ARules: TArray<TRule>; const AItem: TInboxItem; out ADecision: TDecision): Boolean;
{ a name as the rules have it: blanks and case do not count }
function NameKey(const AName: string): string;
function DecisionText(const ADecision: TDecision): string;
{ what the user may choose: the accounts of income and expense, then the reasons }
function Treatments(AStore: TLedgerStore; AWithHidden: Boolean = False): TArray<TDecision>;
function TreatmentNames(const ATreatments: TArray<TDecision>): TArray<string>;

{ in the order of AItems, whose ids are the keys of the rows }
function InboxSheet(AStore: TLedgerStore; const AItems: TArray<TInboxItem>; AState: TInboxState): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Variants,
  System.Hash,
  System.RegularExpressions,
  Data.Sql.Components,
  Ledger.Matching;
{$ENDREGION}

{ ---- sources ---- }

function SourcesOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TPaymentSource>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, ledger_id, kind, name, issuer, tail, personal FROM source ' +
    'WHERE ledger_id = :ledger ORDER BY kind, name', ['ledger', ALedgerId]);
  while not Query.Eof do
  begin
    var Source: TPaymentSource;
    Source.Id := Query.Fields[0].AsLargeInt;
    Source.LedgerId := Query.Fields[1].AsLargeInt;
    Source.Kind := TSourceKind(Query.Fields[2].AsInteger);
    Source.SourceName := Query.Fields[3].AsString;
    Source.Issuer := Query.Fields[4].AsString;
    Source.Tail := Query.Fields[5].AsString;
    Source.Personal := Query.Fields[6].AsInteger = 1;
    Result := Result + [Source];
    Query.Next;
  end;
end;

procedure SaveSource(AStore: TLedgerStore; var ASource: TPaymentSource);
begin
  ASource.SourceName := Trim(ASource.SourceName);
  ASource.Issuer := Trim(ASource.Issuer);
  ASource.Tail := Trim(ASource.Tail);
  if ASource.SourceName = '' then
    raise ELedgerError.Create('결제수단의 이름을 적으십시오.');
  if Length(ASource.Tail) > 4 then
    raise ELedgerError.Create('번호는 끝 네 자리만 적으십시오.');
  if ASource.Id = 0 then
  begin
    AStore.Exec('INSERT INTO source (ledger_id, kind, name, issuer, tail, personal) ' +
      'VALUES (:ledger, :kind, :name, :issuer, :tail, :personal)', ['ledger', ASource.LedgerId, 'kind', Ord(ASource.Kind),
      'name', ASource.SourceName, 'issuer', ASource.Issuer, 'tail', ASource.Tail, 'personal', Ord(ASource.Personal)]);
    ASource.Id := AStore.LastId;
  end
  else
    AStore.Exec('UPDATE source SET kind = :kind, name = :name, issuer = :issuer, tail = :tail, personal = :personal ' +
      'WHERE id = :id', ['kind', Ord(ASource.Kind), 'name', ASource.SourceName, 'issuer', ASource.Issuer,
      'tail', ASource.Tail, 'personal', Ord(ASource.Personal), 'id', ASource.Id]);
end;

procedure DeleteSource(AStore: TLedgerStore; AId: Int64);
begin
  if AStore.Number('SELECT COUNT(*) FROM received WHERE source_id = :id', ['id', AId]) > 0 then
    raise ELedgerError.Create('받은 내역이 있는 결제수단은 지울 수 없습니다.');
  AStore.Exec('DELETE FROM source WHERE id = :id', ['id', AId]);
end;

function AccountEnding(AStore: TLedgerStore; ALedgerId: Int64; const AAccountNo: string): TPaymentSource;
begin
  if AAccountNo <> '' then
    for var Source in SourcesOf(AStore, ALedgerId) do
      if (Source.Kind = skAccount) and (Source.Tail <> '') and AAccountNo.EndsWith(Source.Tail) then
        Exit(Source);
  Result := Default(TPaymentSource);
end;

function TailsAgree(const ATail, AOther: string): Boolean;
begin
  if Length(ATail) <> Length(AOther) then
    Exit(False);
  for var I := 1 to Length(ATail) do
    if (ATail[I] <> AOther[I]) and (ATail[I] <> '*') and (AOther[I] <> '*') then
      Exit(False);
  Result := True;
end;

{ the card of a message; Id 0 and what is known of it when it is new }
function CardOf(AStore: TLedgerStore; ALedgerId: Int64; const AMessage: TCardMessage): TPaymentSource;
begin
  for var Source in SourcesOf(AStore, ALedgerId) do
    if (Source.Kind <> skAccount) and (Source.Issuer = AMessage.Issuer) and TailsAgree(Source.Tail, AMessage.Tail) then
      Exit(Source);
  Result := Default(TPaymentSource);
  Result.LedgerId := ALedgerId;
  Result.Kind := if AMessage.CheckCard then skCheckCard else skCreditCard;
  Result.Issuer := AMessage.Issuer;
  Result.Tail := AMessage.Tail;
  Result.SourceName := Trim((if AMessage.Issuer = '' then '카드' else AMessage.Issuer) + ' ' + AMessage.Tail);
end;

{ ---- receiving ---- }

function DigestOf(const AText: string): string;
begin
  Result := THashSHA2.GetHashString(AText);
end;

function MessageDigest(const AMessage: TCardMessage): string;
begin
  { a message copied in another way has its line ends elsewhere }
  var Plain := TRegEx.Replace(AMessage.Original, '\[(?:Web|국제|국외)발신\]|\s+', '');
  Result := DigestOf(Plain + '|' + AMessage.UsedOn);
end;

function LineDigest(const ALine: TStatementLine; AOfCard: Boolean): string;
begin
  var Text := string.Join('|', [ALine.UsedOn, ALine.UsedAt, IntToStr(ALine.MoneyIn), IntToStr(ALine.MoneyOut),
    IntToStr(ALine.Balance), ALine.Counterpart]);
  if AOfCard then
    Text := Text + '|' + string.Join('|', [ALine.CardNo, ALine.ForeignSum, ALine.Note, BoolToStr(ALine.Cancelled, True)]);
  Result := DigestOf(Text);
end;

function IsKnown(AStore: TLedgerStore; ASourceId: Int64; const ADigest: string; ARepeatNo: Integer): Boolean;
begin
  Result := AStore.Number('SELECT COUNT(*) FROM received WHERE source_id = :source AND digest = :digest ' +
    'AND repeat_no = :no', ['source', ASourceId, 'digest', ADigest, 'no', ARepeatNo]) > 0;
end;

function PreviewMessages(AStore: TLedgerStore; ALedgerId: Int64; const AText, AReceivedOn: string): TArray<TMessagePreview>;
begin
  Result := nil;
  var Seen: TArray<string> := nil;
  for var Piece in SplitMessages(AText) do
  begin
    var Preview := Default(TMessagePreview);
    if not ParseCardMessage(Piece, AReceivedOn, Preview.Message) then
      Preview.Status := msUnreadable
    else
    begin
      var Digest := MessageDigest(Preview.Message);
      var Source := CardOf(AStore, ALedgerId, Preview.Message);
      Preview.Status := if (Source.Id <> 0) and IsKnown(AStore, Source.Id, Digest, 1) then msKnown else msNew;
      { twice in the same text }
      for var Other in Seen do
        if Other = Digest then
          Preview.Status := msKnown;
      Seen := Seen + [Digest];
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Preview;
  end;
end;

{ the words of a message are of no use a year after it was dealt with; its digest stays }
procedure ForgetOldTexts(AStore: TLedgerStore);
begin
  AStore.Exec('UPDATE received SET original = '''' WHERE state <> 0 AND original <> '''' ' +
    'AND received_at < datetime(''now'', ''localtime'', ''-1 year'')', []);
end;

function AddMessages(AStore: TLedgerStore; ALedgerId: Int64; const AText, AReceivedOn: string): TImportResult;
begin
  var Counts := Default(TImportResult);
  AStore.Atomic(procedure
    begin
      for var Preview in PreviewMessages(AStore, ALedgerId, AText, AReceivedOn) do
        case Preview.Status of
          msUnreadable: Inc(Counts.Failed);
          msKnown: Inc(Counts.Skipped);
        else
          var Message := Preview.Message;
          var Source := CardOf(AStore, ALedgerId, Message);
          if Source.Id = 0 then
            SaveSource(AStore, Source);
          var Amount: Variant := Null;
          if Message.Amount > 0 then
            Amount := Message.Amount;
          AStore.Exec('''
            INSERT INTO received (source_id, route, used_on, used_at, direction, cancelled, amount, foreign_sum, counterpart,
              original, digest)
            VALUES (:source, :route, :day, :clock, 1, :cancelled, :amount, :foreign_sum, :shop, :original, :digest)
            ''', ['source', Source.Id, 'route', Ord(rtPasted), 'day', Message.UsedOn, 'clock', Message.UsedAt,
            'cancelled', Ord(Message.Cancelled), 'amount', Amount, 'foreign_sum', Message.ForeignSum, 'shop', Message.Shop,
            'original', Message.Original, 'digest', MessageDigest(Message)]);
          Inc(Counts.Added);
        end;
      ForgetOldTexts(AStore);
    end);
  Result := Counts;
end;

{ equal lines of one file are counted, so that the same file again adds none of them and a longer one only the new }
function RepeatNumbers(const AStatement: TStatement; out ADigests: TArray<string>): TArray<Integer>;
begin
  SetLength(Result, Length(AStatement.Lines));
  SetLength(ADigests, Length(AStatement.Lines));
  for var I := 0 to High(AStatement.Lines) do
  begin
    ADigests[I] := LineDigest(AStatement.Lines[I], AStatement.OfCard);
    Result[I] := 1;
    { equal lines are of the same day, and the lines are in its order }
    var J := I - 1;
    while (J >= 0) and (AStatement.Lines[J].UsedOn = AStatement.Lines[I].UsedOn) do
    begin
      if ADigests[J] = ADigests[I] then
      begin
        Result[I] := Result[J] + 1;
        Break;
      end;
      Dec(J);
    end;
  end;
end;

{ the card of a line; Id 0 and what is known of it when it is new }
function CardOfLine(const ASources: TArray<TPaymentSource>; const ASource: TPaymentSource; const ALine: TStatementLine): TPaymentSource;
begin
  if (ALine.CardNo = '') or TailsAgree(ASource.Tail, ALine.CardNo) then
    Exit(ASource);
  for var Source in ASources do
    if (Source.Kind <> skAccount) and TailsAgree(Source.Tail, ALine.CardNo) and
      ((Source.Issuer = ASource.Issuer) or (Source.Issuer = '') or (ASource.Issuer = '')) then
      Exit(Source);
  Result := ASource;
  Result.Id := 0;
  Result.Tail := ALine.CardNo;
  Result.SourceName := Trim((if ASource.Issuer = '' then '카드' else ASource.Issuer) + ' ' + ALine.CardNo);
end;

function KnownLines(AStore: TLedgerStore; const ASource: TPaymentSource; const AStatement: TStatement): Integer;
begin
  Result := 0;
  var Digests: TArray<string>;
  var Repeats := RepeatNumbers(AStatement, Digests);
  var Sources := SourcesOf(AStore, ASource.LedgerId);
  for var I := 0 to High(Digests) do
  begin
    var Source := if AStatement.OfCard then CardOfLine(Sources, ASource, AStatement.Lines[I]) else ASource;
    if (Source.Id <> 0) and IsKnown(AStore, Source.Id, Digests[I], Repeats[I]) then
      Inc(Result);
  end;
end;

function HasGapBefore(AStore: TLedgerStore; ASourceId: Int64; const AStatement: TStatement): Boolean;
begin
  if (ASourceId = 0) or not AStatement.HasBalance or (Length(AStatement.Lines) = 0) or
    IsKnown(AStore, ASourceId, LineDigest(AStatement.Lines[0], False), 1) then
    Exit(False);
  var First := AStatement.Lines[0];
  var Query := autofree AStore.Open('SELECT MAX(used_on) AS last_day FROM received WHERE source_id = :source ' +
    'AND used_on < :day AND balance IS NOT NULL', ['source', ASourceId, 'day', First.UsedOn]);
  if Query.Fields[0].IsNull then
    Exit(False);
  { the last line of that day may be any of it, when the bank gives no clock }
  Result := AStore.Number('SELECT COUNT(*) FROM received WHERE source_id = :source AND used_on = :day ' +
    'AND balance = :balance', ['source', ASourceId, 'day', Query.Fields[0].AsString,
    'balance', First.Balance - First.MoneyIn + First.MoneyOut]) = 0;
end;

function AddStatement(AStore: TLedgerStore; const ASource: TPaymentSource; const AStatement: TStatement): TImportResult;
begin
  var Counts := Default(TImportResult);
  var Digests: TArray<string>;
  var Repeats := RepeatNumbers(AStatement, Digests);
  AStore.Atomic(procedure
    begin
      var Sources := SourcesOf(AStore, ASource.LedgerId);
      for var I := 0 to High(AStatement.Lines) do
      begin
        var Line := AStatement.Lines[I];
        var Source := if AStatement.OfCard then CardOfLine(Sources, ASource, Line) else ASource;
        if Source.Id = 0 then
        begin
          SaveSource(AStore, Source);
          Sources := Sources + [Source];
        end;
        if IsKnown(AStore, Source.Id, Digests[I], Repeats[I]) then
        begin
          Inc(Counts.Skipped);
          Continue;
        end;
        var Balance: Variant := Null;
        if AStatement.HasBalance then
          Balance := Line.Balance;
        { a line with both has their difference }
        var Money := Line.MoneyIn - Line.MoneyOut;
        var Amount: Variant := Null;
        if Money <> 0 then
          Amount := Abs(Money);
        var Vat: Variant := Null;
        if AStatement.OfCard and (Line.Vat <> Unknown) then
          Vat := Line.Vat;
        AStore.Exec('''
          INSERT INTO received (source_id, route, used_on, used_at, direction, cancelled, amount, foreign_sum, balance,
            counterpart, note, reg_no, vat, digest, repeat_no)
          VALUES (:source, :route, :day, :clock, :direction, :cancelled, :amount, :foreign_sum, :balance, :counterpart, :note,
            :reg_no, :vat, :digest, :no)
          ''', ['source', Source.Id, 'route', Ord(rtFile), 'day', Line.UsedOn, 'clock', Line.UsedAt,
          'direction', if Money > 0 then 0 else 1, 'cancelled', Ord(Line.Cancelled), 'amount', Amount,
          'foreign_sum', Line.ForeignSum, 'balance', Balance, 'counterpart', Line.Counterpart, 'note', Line.Note,
          'reg_no', Line.RegNo, 'vat', Vat, 'digest', Digests[I], 'no', Repeats[I]]);
        Inc(Counts.Added);
      end;
      ForgetOldTexts(AStore);
    end);
  Result := Counts;
end;

{ ---- the columns of a file ---- }

function LayoutFor(AStore: TLedgerStore; const ACells: TCells; out ALayout: TLayout): Boolean;
begin
  for var I := 0 to High(ACells) do
  begin
    var Key := HeadingKey(ACells, I);
    if (I >= 60) or (Length(Key.Split(['|'])) < 2) then
      Continue;
    var Query := autofree AStore.Open('SELECT of_card, columns FROM layout WHERE headings = :key', ['key', Key]);
    if Query.IsEmpty then
      Continue;
    ALayout := LayoutOf(nil, I, Query.Fields[0].AsInteger = 1);
    var Places := Query.Fields[1].AsString.Split([',']);
    for var Field := Low(TField) to High(TField) do
      if Ord(Field) <= High(Places) then
        ALayout.Columns[Field] := StrToIntDef(Places[Ord(Field)], -1);
    Exit(True);
  end;
  Result := FindLayout(ACells, ALayout);
end;

procedure KeepLayout(AStore: TLedgerStore; const ACells: TCells; const ALayout: TLayout);
begin
  var Key := HeadingKey(ACells, ALayout.HeadingRow);
  if Length(Key.Split(['|'])) < 2 then
    Exit;
  var Places: TArray<string> := nil;
  for var Field := Low(TField) to High(TField) do
    Places := Places + [IntToStr(ALayout.Columns[Field])];
  AStore.Exec('INSERT OR REPLACE INTO layout (headings, of_card, columns) VALUES (:key, :of_card, :columns)',
    ['key', Key, 'of_card', Ord(ALayout.OfCard), 'columns', string.Join(',', Places)]);
end;

{ ---- the items and what is proposed for them ---- }

function NameKey(const AName: string): string;
begin
  Result := AnsiUpperCase(TRegEx.Replace(AName, '[\s\x{3000}]+', ''));
end;

function LeaveOut(AReason: TExcludeReason): TDecision;
begin
  Result := Default(TDecision);
  Result.Excluded := True;
  Result.Reason := AReason;
end;

function BookAs(const AItem: TInboxItem; const AAccountCode: string): TDecision;
begin
  Result := Default(TDecision);
  Result.AccountCode := AAccountCode;
  Result.Kind := AccountOf(AAccountCode).Kind;
  Result.PartnerName := AItem.Facts.Shop;
  Result.Evidence := if AItem.Facts.ByCard then evCard else evNone;
end;

{ ---- rules ---- }

const
  RuleColumns = 'reason, kind, account_code, partner_name, evidence, deductible, COALESCE(sub_id, 0) AS sub_ref, ' +
    'COALESCE((SELECT s.name FROM sub_account s WHERE s.id = sub_id), '''') AS sub_name';

{ from the columns above, which begin at AFirst }
function ReadDecision(AQuery: TQuery; AFirst: Integer): TDecision;
begin
  if not AQuery.Fields[AFirst].IsNull then
    Exit(LeaveOut(TExcludeReason(AQuery.Fields[AFirst].AsInteger)));
  Result := Default(TDecision);
  Result.Kind := TEntryKind(AQuery.Fields[AFirst + 1].AsInteger);
  Result.AccountCode := AQuery.Fields[AFirst + 2].AsString;
  Result.PartnerName := AQuery.Fields[AFirst + 3].AsString;
  Result.Evidence := if AQuery.Fields[AFirst + 4].IsNull then evNone else TEvidence(AQuery.Fields[AFirst + 4].AsInteger);
  if not AQuery.Fields[AFirst + 5].IsNull then
    Result.Vat := if AQuery.Fields[AFirst + 5].AsInteger = 1 then vcSplit else vcWhole;
  Result.SubId := AQuery.Fields[AFirst + 6].AsLargeInt;
  Result.SubName := AQuery.Fields[AFirst + 7].AsString;
end;

{ money that comes back by a cancellation is under the name of the payment }
function RuleDirection(const AItem: TInboxItem): Integer;
begin
  Result := if AItem.Incoming and not AItem.Cancelled then 0 else 1;
end;

function FindRule(const ARules: TArray<TRule>; const AItem: TInboxItem; out ADecision: TDecision): Boolean;
begin
  var Name := NameKey(AItem.Counterpart);
  var Incoming := RuleDirection(AItem) = 0;
  { the whole name before a part of it, the longer part before the shorter, and a kind of source before any }
  var Best := -1;
  var BestRank := 0;
  for var I := 0 to High(ARules) do
  begin
    if (ARules[I].Incoming <> Incoming) or not (ARules[I].SourceKind in [Ord(AItem.Source.Kind), AnySource]) then
      Continue;
    var Fits := if ARules[I].Whole then ARules[I].Pattern = Name else Pos(ARules[I].Pattern, Name) > 0;
    if not Fits then
      Continue;
    var Rank := (if ARules[I].Whole then 100000 else Length(ARules[I].Pattern) * 2) + (if ARules[I].SourceKind = AnySource then 0 else 1);
    if (Best >= 0) and (Rank <= BestRank) then
      Continue;
    Best := I;
    BestRank := Rank;
  end;
  Result := Best >= 0;
  if not Result then
    Exit;
  ADecision := ARules[Best].Decision;
  if ADecision.Excluded then
    Exit;
  var Usual := BookAs(AItem, ADecision.AccountCode);
  if ADecision.PartnerName = '' then
    ADecision.PartnerName := Usual.PartnerName;
  if not ARules[Best].HasEvidence then
    ADecision.Evidence := Usual.Evidence;
end;

function RulesOf(AStore: TLedgerStore; ALedgerId: Int64): TArray<TRule>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, source_kind, direction, pattern, whole, ' + RuleColumns +
    ' FROM rule WHERE ledger_id = :ledger ORDER BY whole, pattern, source_kind, direction', ['ledger', ALedgerId]);
  while not Query.Eof do
  begin
    var Rule: TRule;
    Rule.Id := Query.Fields[0].AsLargeInt;
    Rule.LedgerId := ALedgerId;
    Rule.SourceKind := Query.Fields[1].AsInteger;
    Rule.Incoming := Query.Fields[2].AsInteger = 0;
    Rule.Pattern := Query.Fields[3].AsString;
    Rule.Whole := Query.Fields[4].AsInteger = 1;
    Rule.Decision := ReadDecision(Query, 5);
    Rule.HasEvidence := not Query.Fields[9].IsNull;
    Result := Result + [Rule];
    Query.Next;
  end;
end;

procedure WriteRule(AStore: TLedgerStore; const ARule: TRule);
begin
  var Reason: Variant := Null;
  var Kind: Variant := Null;
  var Evidence: Variant := Null;
  var Deductible: Variant := Null;
  var SubRef: Variant := Null;
  if ARule.Decision.Excluded then
    Reason := Ord(ARule.Decision.Reason)
  else
  begin
    Kind := Ord(ARule.Decision.Kind);
    if ARule.Decision.SubId <> 0 then
      SubRef := ARule.Decision.SubId;
    if ARule.HasEvidence then
      Evidence := Ord(ARule.Decision.Evidence);
    if ARule.Decision.Vat <> vcUsual then
      Deductible := if ARule.Decision.Vat = vcSplit then 1 else 0;
  end;
  AStore.Exec('''
    INSERT OR REPLACE INTO rule (ledger_id, source_kind, direction, pattern, whole, reason, kind, account_code, partner_name,
      evidence, deductible, sub_id)
    VALUES (:ledger, :source_kind, :direction, :pattern, :whole, :reason, :kind, :account, :partner, :evidence, :deductible,
      :sub)
    ''', ['ledger', ARule.LedgerId, 'source_kind', ARule.SourceKind, 'direction', if ARule.Incoming then 0 else 1,
    'pattern', NameKey(ARule.Pattern), 'whole', Ord(ARule.Whole), 'reason', Reason, 'kind', Kind,
    'account', ARule.Decision.AccountCode, 'partner', ARule.Decision.PartnerName, 'evidence', Evidence,
    'deductible', Deductible, 'sub', SubRef]);
end;

procedure SaveRule(AStore: TLedgerStore; var ARule: TRule);
begin
  if NameKey(ARule.Pattern) = '' then
    raise ELedgerError.Create('이름에 있는 글자를 적으십시오.');
  if ARule.Decision.Excluded and (ARule.Decision.Reason in [erCancelled, erSettled]) then
    raise ELedgerError.Create('"' + ExcludeReasonNames[ARule.Decision.Reason] + '"은 거래마다 정해지므로 규칙으로 둘 수 없습니다.');
  var Rule := ARule;
  Rule.HasEvidence := False;
  AStore.Atomic(procedure
    begin
      if Rule.Id <> 0 then
        DeleteRule(AStore, Rule.Id);
      WriteRule(AStore, Rule);
      Rule.Id := AStore.LastId;
    end);
  ARule := Rule;
end;

procedure DeleteRule(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Exec('DELETE FROM rule WHERE id = :id', ['id', AId]);
end;

{ ---- the items ---- }

function InboxItems(AStore: TLedgerStore; ALedgerId: Int64; AState: TInboxState; const AFrom, AUntil: string): TArray<TInboxItem>;
begin
  Result := nil;
  { one that waits may belong to another outside of the period: all are matched, and then those of the period kept }
  var LastWanted := if AUntil = '' then '9999-12-31' else AUntil;
  var First := if AState = isWaiting then '' else AFrom;
  var Last := if AState = isWaiting then '9999-12-31' else LastWanted;
  var Query := autofree AStore.Open('''
    SELECT r.id, r.source_id, s.kind, s.name, s.issuer, s.tail, s.personal, r.used_on, r.used_at, r.direction, r.cancelled,
      COALESCE(r.amount, 0) AS won, r.foreign_sum, r.counterpart, r.note, r.original, COALESCE(r.reason, 0) AS why,
      COALESCE((SELECT MIN(x.entry_id) FROM received_entry x WHERE x.received_id = r.id), r.settles, 0) AS entry_ref,
      r.route, r.reg_no, r.vat
    FROM received r JOIN source s ON s.id = r.source_id
    WHERE s.ledger_id = :ledger AND r.state = :state AND r.used_on BETWEEN :first AND :last
    ORDER BY r.used_on, r.used_at, r.id
    ''', ['ledger', ALedgerId, 'state', Ord(AState), 'first', First, 'last', Last]);
  while not Query.Eof do
  begin
    var Item := Default(TInboxItem);
    Item.Id := Query.Fields[0].AsLargeInt;
    Item.LedgerId := ALedgerId;
    Item.Source.Id := Query.Fields[1].AsLargeInt;
    Item.Source.LedgerId := ALedgerId;
    Item.Source.Kind := TSourceKind(Query.Fields[2].AsInteger);
    Item.Source.SourceName := Query.Fields[3].AsString;
    Item.Source.Issuer := Query.Fields[4].AsString;
    Item.Source.Tail := Query.Fields[5].AsString;
    Item.Source.Personal := Query.Fields[6].AsInteger = 1;
    Item.UsedOn := Query.Fields[7].AsString;
    Item.UsedAt := Query.Fields[8].AsString;
    Item.Cancelled := Query.Fields[10].AsInteger = 1;
    Item.Incoming := (Query.Fields[9].AsInteger = 0) or Item.Cancelled;
    Item.Amount := Query.Fields[11].AsLargeInt;
    Item.ForeignSum := Query.Fields[12].AsString;
    Item.Counterpart := Query.Fields[13].AsString;
    Item.Note := Query.Fields[14].AsString;
    Item.Original := Query.Fields[15].AsString;
    Item.State := AState;
    Item.Reason := TExcludeReason(Query.Fields[16].AsInteger);
    Item.EntryId := Query.Fields[17].AsLargeInt;
    Item.Route := TRoute(Query.Fields[18].AsInteger);
    Item.Facts.ByCard := Item.Source.Kind <> skAccount;
    Item.Facts.UsedOn := Item.UsedOn;
    Item.Facts.Shop := Item.Counterpart;
    Item.Facts.RegNo := Query.Fields[19].AsString;
    Item.Facts.Vat := if Query.Fields[20].IsNull then Unknown else Query.Fields[20].AsLargeInt;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Item;
    Query.Next;
  end;
  if AState <> isWaiting then
    Exit;
  ProposeAll(AStore, ALedgerId, Result);
  var Count := 0;
  for var I := 0 to High(Result) do
    if (Result[I].UsedOn >= AFrom) and (Result[I].UsedOn <= LastWanted) then
    begin
      if Count < I then
        Result[Count] := Result[I];
      Inc(Count);
    end;
  SetLength(Result, Count);
end;

function WaitingCount(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): Integer;
begin
  Result := AStore.Number('SELECT COUNT(*) FROM received r JOIN source s ON s.id = r.source_id ' +
    'WHERE s.ledger_id = :ledger AND r.state = 0 AND r.used_on BETWEEN :first AND :last',
    ['ledger', ALedgerId, 'first', AFrom, 'last', if AUntil = '' then '9999-12-31' else AUntil]);
end;

function StillWaits(AStore: TLedgerStore; AId: Int64): Boolean;
begin
  Result := AStore.Number('SELECT COUNT(*) FROM received WHERE id = :id AND state = 0', ['id', AId]) > 0;
end;

function Separated(const AItem: TInboxItem): TInboxItem;
begin
  Result := AItem;
  Result.TwinId := 0;
  Result.Fate := nil;
  if AItem.PairId <> 0 then
    Result.Fate := [AItem.PairId];
  Result.Facts.ByCard := AItem.Source.Kind <> skAccount;
  Result.Facts.UsedOn := AItem.UsedOn;
  Result.Facts.Shop := AItem.Counterpart;
end;

function SimilarEntry(AStore: TLedgerStore; const AItem: TInboxItem): Int64;
begin
  if AItem.Amount = 0 then
    Exit(0);
  Result := AStore.Number('''
    SELECT e.id FROM entry e WHERE e.ledger_id = :ledger AND e.entry_date BETWEEN date(:day, '-3 days') AND date(:day, '+3 days')
      AND CASE WHEN e.kind IN (0, 3) THEN e.amount + e.vat ELSE -e.amount - e.vat END = :amount
      AND NOT EXISTS (SELECT 1 FROM received_entry x JOIN received r ON r.id = x.received_id
        WHERE x.entry_id = e.id AND r.source_id = :source AND r.route = :route)
    ORDER BY ABS(julianday(e.entry_date) - julianday(:near)), e.id LIMIT 1
    ''', ['ledger', AItem.LedgerId, 'day', AItem.UsedOn, 'amount', if AItem.Incoming then AItem.Amount else -AItem.Amount,
    'source', AItem.Source.Id, 'route', Ord(AItem.Route), 'near', AItem.UsedOn]);
end;

{ ---- deciding ---- }

function EntryFor(AStore: TLedgerStore; const AItem: TInboxItem; const ADecision: TDecision): TEntry;
begin
  Result := Default(TEntry);
  Result.LedgerId := AItem.LedgerId;
  Result.EntryDate := AItem.Facts.UsedOn;
  Result.Kind := ADecision.Kind;
  Result.AccountCode := ADecision.AccountCode;
  Result.SubId := ADecision.SubId;
  Result.SubName := ADecision.SubName;
  Result.Description := if AItem.Facts.Shop <> '' then AItem.Facts.Shop
    else if AItem.Note <> '' then AItem.Note else AItem.Source.SourceName;
  if AItem.Cancelled then
    Result.Description := Result.Description + ' 취소';
  Result.Evidence := ADecision.Evidence;
  Result.Payment := if AItem.Facts.ByCard then pyCard else pyTransfer;

  { money that comes back lowers the expense, money that is given back the income }
  var Total := if AItem.Incoming = (ADecision.Kind = ekIncome) then AItem.Amount else -AItem.Amount;
  Result.Amount := Total;
  Result.PartnerName := ADecision.PartnerName;
  var VatType := AStore.VatTypeOn(AStore.LedgerOf(AItem.LedgerId).BusinessId, AItem.UsedOn);
  var Split := case ADecision.Vat of
    vcSplit: VatType = vtGeneral;
    vcWhole: False;
  else
    { any amount will do to ask whether the tax is separate; entertainment and passenger cars give no deduction }
    (UsualVat(VatType, ADecision.Kind, ADecision.Evidence, 1000) <> 0) and (ADecision.AccountCode <> 'entertainment') and
      (ADecision.AccountCode <> 'vehicle');
  if not Split then
    Exit;
  { what the card company says of the tax: none at a shop that sells free of it }
  if (AItem.Facts.Vat <> Unknown) and (AItem.Facts.Vat < AItem.Amount) and ((AItem.Facts.Vat > 0) or (ADecision.Vat = vcUsual)) then
  begin
    Result.Vat := if Total < 0 then -AItem.Facts.Vat else AItem.Facts.Vat;
    Result.Amount := Total - Result.Vat;
  end
  else
    SplitGross(Total, Result.Amount, Result.Vat);
end;

procedure RequireWaiting(AStore: TLedgerStore; const AItem: TInboxItem);
begin
  if not StillWaits(AStore, AItem.Id) then
    raise ELedgerError.Create('이미 확정했거나 제외한 내역입니다.');
end;

procedure Remember(AStore: TLedgerStore; const AItem: TInboxItem; const ADecision: TDecision);
begin
  { of the one payment, not of the name }
  if (NameKey(AItem.Counterpart) = '') or (ADecision.Excluded and ((ADecision.Reason in [erCancelled, erSettled]) or
    AItem.Source.Personal)) then
    Exit;
  var Rule: TRule;
  Rule.LedgerId := AItem.LedgerId;
  Rule.SourceKind := Ord(AItem.Source.Kind);
  Rule.Incoming := RuleDirection(AItem) = 0;
  Rule.Pattern := AItem.Counterpart;
  Rule.Whole := True;
  Rule.HasEvidence := True;
  Rule.Decision := ADecision;
  if NameKey(ADecision.PartnerName) = NameKey(AItem.Counterpart) then
    Rule.Decision.PartnerName := '';
  WriteRule(AStore, Rule);
end;

procedure Link(AStore: TLedgerStore; AItemId, AEntryId: Int64; AMade: Boolean);
begin
  AStore.Exec('INSERT INTO received_entry (received_id, entry_id, created) VALUES (:item, :entry, :made)',
    ['item', AItemId, 'entry', AEntryId, 'made', Ord(AMade)]);
end;

procedure MarkSame(AStore: TLedgerStore; AItemId, ASameAsId: Int64);
begin
  AStore.Exec('UPDATE received SET same_as = :same WHERE id = :id', ['same', ASameAsId, 'id', AItemId]);
end;

procedure FillRegNo(AStore: TLedgerStore; const APartnerName, ARegNo: string);
begin
  if (APartnerName <> '') and IsRegNo(ARegNo) then
    AStore.Exec('UPDATE partner SET reg_no = :reg_no WHERE name = :name AND reg_no = '''' ' +
      'AND NOT EXISTS (SELECT 1 FROM partner p WHERE p.reg_no = :same)', ['reg_no', DigitsOf(ARegNo),
      'name', APartnerName, 'same', DigitsOf(ARegNo)]);
end;

{ an entry made of a message has a tax that was reckoned; the list of the company has the tax itself }
procedure CorrectVat(AStore: TLedgerStore; const AItem: TInboxItem; AEntryId: Int64);
begin
  var Entry := AStore.EntryOf(AEntryId);
  if (AItem.Facts.Vat = Unknown) or (Entry.Vat = 0) or (Abs(Entry.Vat) = AItem.Facts.Vat) or (AItem.Facts.Vat >= AItem.Amount) or
    AStore.IsClosed(Entry.LedgerId, YearOf(Entry.EntryDate)) or
    (AStore.Number('SELECT COUNT(*) FROM received_entry WHERE entry_id = :id AND created = 1', ['id', AEntryId]) = 0) then
    Exit;
  var Total := Entry.Amount + Entry.Vat;
  Entry.Vat := if Total < 0 then -AItem.Facts.Vat else AItem.Facts.Vat;
  Entry.Amount := Total - Entry.Vat;
  AStore.SaveEntry(Entry);
end;

procedure LeaveItemOut(AStore: TLedgerStore; AItemId: Int64; const ADecision: TDecision);
begin
  var Settles: Variant := Null;
  if (ADecision.Reason = erSettled) and (ADecision.EntryId <> 0) then
    Settles := ADecision.EntryId;
  AStore.Exec('UPDATE received SET state = 2, reason = :reason, settles = :settles WHERE id = :id AND state = 0',
    ['reason', Ord(ADecision.Reason), 'settles', Settles, 'id', AItemId]);
end;

procedure Decide(AStore: TLedgerStore; const AItem: TInboxItem; const ADecision: TDecision);
begin
  var Item := AItem;
  var Decision := ADecision;
  AStore.Atomic(procedure
    begin
      RequireWaiting(AStore, Item);
      if Decision.Excluded then
      begin
        LeaveItemOut(AStore, Item.Id, Decision);
        if Item.SameAsId <> 0 then
          MarkSame(AStore, Item.Id, Item.SameAsId);
        if Item.TwinId <> 0 then
        begin
          LeaveItemOut(AStore, Item.TwinId, Decision);
          MarkSame(AStore, Item.TwinId, Item.Id);
        end;
        case Decision.Reason of
          { the approval goes with its cancellation, and what else tells of them }
          erCancelled:
            for var Id in Item.Fate do
              LeaveItemOut(AStore, Id, Decision);
          { both halves; when the user calls something else a transfer there is no pair }
          erOwnTransfer:
            if Item.PairId <> 0 then
            begin
              LeaveItemOut(AStore, Item.PairId, Decision);
              MarkSame(AStore, Item.PairId, Item.Id);
            end;
        end;
      end
      else if Decision.EntryId <> 0 then
      begin
        Link(AStore, Item.Id, Decision.EntryId, False);
        CorrectVat(AStore, Item, Decision.EntryId);
        FillRegNo(AStore, AStore.EntryOf(Decision.EntryId).PartnerName, Item.Facts.RegNo);
        if Item.TwinId <> 0 then
          Link(AStore, Item.TwinId, Decision.EntryId, False);
        Exit;
      end
      else
      begin
        if Item.Amount = 0 then
          raise ELedgerError.Create('원화 금액을 알 수 없는 내역입니다. 거래로 열어 금액을 적으십시오.');
        var Entry := EntryFor(AStore, Item, Decision);
        AStore.SaveEntry(Entry);
        Link(AStore, Item.Id, Entry.Id, True);
        if Item.TwinId <> 0 then
          Link(AStore, Item.TwinId, Entry.Id, False);
        FillRegNo(AStore, Entry.PartnerName, Item.Facts.RegNo);
      end;
      Remember(AStore, Item, Decision);
    end);
end;

procedure LinkEntry(AStore: TLedgerStore; const AItem: TInboxItem; AEntryId: Int64);
begin
  var Item := AItem;
  AStore.Atomic(procedure
    begin
      RequireWaiting(AStore, Item);
      Link(AStore, Item.Id, AEntryId, True);
      if Item.TwinId <> 0 then
        Link(AStore, Item.TwinId, AEntryId, False);

      var Entry := AStore.EntryOf(AEntryId);
      FillRegNo(AStore, Entry.PartnerName, Item.Facts.RegNo);
      var Decision := BookAs(Item, Entry.AccountCode);
      Decision.SubId := Entry.SubId;
      Decision.SubName := Entry.SubName;
      Decision.PartnerName := Entry.PartnerName;
      Decision.Evidence := Entry.Evidence;
      { only what differs from the usual is worth remembering }
      var Usual := EntryFor(AStore, Item, Decision);
      if (Item.Amount <> 0) and ((Usual.Vat <> 0) <> (Entry.Vat <> 0)) then
        Decision.Vat := if Entry.Vat <> 0 then vcSplit else vcWhole;
      Remember(AStore, Item, Decision);
    end);
end;

procedure TakeBack(AStore: TLedgerStore; const AItem: TInboxItem);
begin
  var Item := AItem;
  AStore.Atomic(procedure
    begin
      if Item.State = isExcluded then
      begin
        AStore.Exec('UPDATE received SET state = 0, reason = NULL, settles = NULL, same_as = NULL WHERE id = :id AND state = 2',
          ['id', Item.Id]);
        Exit;
      end;
      { the trigger puts the item back when the entry goes, and with it the others that tell of it }
      var Made: TArray<Int64> := nil;
      begin
        var Query := autofree AStore.Open('SELECT entry_id FROM received_entry WHERE received_id = :id AND created = 1',
          ['id', Item.Id]);
        while not Query.Eof do
        begin
          Made := Made + [Query.Fields[0].AsLargeInt];
          Query.Next;
        end;
      end;
      for var EntryId in Made do
        AStore.DeleteEntry(EntryId);
      AStore.Exec('DELETE FROM received_entry WHERE received_id = :id', ['id', Item.Id]);
    end);
end;

{ ---- the list ---- }

function DecisionText(const ADecision: TDecision): string;
begin
  Result := if ADecision.Excluded then '제외: ' + ExcludeReasonNames[ADecision.Reason]
    else if ADecision.EntryId <> 0 then '장부의 거래와 연결'
    else if ADecision.SubId <> 0 then ADecision.SubName else AccountOf(ADecision.AccountCode).Caption;
end;

function Treatments(AStore: TLedgerStore; AWithHidden: Boolean): TArray<TDecision>;
begin
  Result := nil;
  for var Choice in EveryAccount(AStore) do
    if CanHaveSubs(AccountOf(Choice.AccountCode)) and (AWithHidden or not Choice.Hidden) then
    begin
      var Decision := Default(TDecision);
      Decision.Kind := Choice.Kind;
      Decision.AccountCode := Choice.AccountCode;
      Decision.SubId := Choice.SubId;
      Decision.SubName := Choice.SubName;
      Result := Result + [Decision];
    end;
  for var Reason := Low(TExcludeReason) to High(TExcludeReason) do
    Result := Result + [LeaveOut(Reason)];
end;

function TreatmentNames(const ATreatments: TArray<TDecision>): TArray<string>;
begin
  Result := nil;
  for var Decision in ATreatments do
    Result := Result + [(if Decision.Excluded then '' else EntryKindNames[Decision.Kind] + ': ') + DecisionText(Decision)];
end;

function EntryText(AStore: TLedgerStore; AEntryId: Int64): string;
begin
  var Entry := AStore.EntryOf(AEntryId);
  Result := Copy(Entry.EntryDate, 6, 5) + ' ' + Entry.Description;
end;

{ of one that waits }
function NoticeOf(AStore: TLedgerStore; const AItem: TInboxItem): string;
begin
  if AItem.HasProposal and (AItem.Proposal.EntryId <> 0) then
    Exit((if AItem.Proposal.Excluded then '외상 거래: ' else '같은 거래: ') + EntryText(AStore, AItem.Proposal.EntryId));
  if AItem.TwinId <> 0 then
    Exit(AItem.Notice);
  if AItem.Amount = 0 then
    Exit('원화 금액 없음: ' + AItem.ForeignSum);
  if (AItem.PairId <> 0) or (AItem.SameAsId <> 0) then
    Exit('');
  var Similar := SimilarEntry(AStore, AItem);
  Result := if Similar <> 0 then '장부에 비슷한 거래: ' + EntryText(AStore, Similar)
    else if AItem.Notice <> '' then AItem.Notice
    else if AItem.Cancelled then '취소' else '';
end;

function InboxSheet(AStore: TLedgerStore; const AItems: TArray<TInboxItem>; AState: TInboxState): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '받은 내역 (' + InboxStateNames[AState] + ')';
  Result.Landscape := True;
  Result.AddColumn('일자', 24, caCenter);
  Result.AddColumn('시각', 16, caCenter);
  Result.AddColumn('결제수단', 40);
  Result.AddColumn('상대', 56);
  Result.AddColumn('입금', 26, caRight);
  Result.AddColumn('출금', 26, caRight);
  Result.AddColumn(if AState = isWaiting then '제안' else '처리', 44);
  Result.AddColumn('알림', 60);
  for var Item in AItems do
  begin
    var Treatment := '';
    var Notice := '';
    case AState of
      isWaiting:
        begin
          if Item.HasProposal then
            Treatment := DecisionText(Item.Proposal);
          Notice := NoticeOf(AStore, Item);
        end;
      isBooked:
        begin
          var Entry := AStore.EntryOf(Item.EntryId);
          Treatment := Entry.AccountCaption;
          if Entry.Vat <> 0 then
            Notice := '부가세 ' + Won(Entry.Vat);
        end;
    else
      Treatment := ExcludeReasonNames[Item.Reason];
      if Item.EntryId <> 0 then
        Notice := '외상 거래: ' + EntryText(AStore, Item.EntryId);
    end;
    Result.AddRow([Item.UsedOn, Copy(Item.UsedAt, 1, 5), Item.Source.SourceName,
      if Item.Counterpart = '' then Item.Note else Item.Counterpart,
      if Item.Incoming then WonOrBlank(Item.Amount) else '', if Item.Incoming then '' else WonOrBlank(Item.Amount),
      Treatment, Notice], rsNormal, Item.Id);
  end;
end;

end.
