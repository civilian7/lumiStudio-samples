unit InboxTests;

{ What comes from phones and banks. The names and numbers are made up; the headings are those of the files the banks give.
  No card company publishes its messages: the forms here are those seen in public projects. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  TCheckProc = procedure(AOk: Boolean; const AWhat: string);
  TRefusedProc = procedure(const AWhat: string; const AWork: TProc);

procedure RunInboxTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);

function NewBook(const AName: string; AVatType: TVatType; out ALedgerId: Int64): TLedgerStore;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  Data.Excel.Xlsx.Book,
  Ledger.Schema,
  Ledger.Checks,
  Ledger.Exchange,
  Ledger.Messages,
  Ledger.Statements,
  Ledger.Inbox;
{$ENDREGION}

var
  Check: TCheckProc;
  Refused: TRefusedProc;
  Folder: string;

{ ---- messages ---- }

type
  TMessageCase = record
    Text: string;
    { issuer|tail|day|time|amount|shop, and what else; '' no use of a card }
    Wanted: string;
  end;

const
  Received = '2026-11-05';
  MessageCases: array[0..27] of TMessageCase = (
    (Text: '신한카드(1234)승인 홍*동 12,000원(일시불)10/28 14:30 별다방 누적1,234,567원';
      Wanted: '신한카드|1234|2026-10-28|14:30|12000|별다방'),
    (Text: '삼성카드 승인'#10'7,000원'#10'08/13 12:00'#10'햄버거 강남점'; Wanted: '삼성카드||2026-08-13|12:00|7000|햄버거 강남점'),
    (Text: 'KB국민카드6009승인'#10'김*형님'#10'65,000원 일시불'#10'10/18 10:48'#10'새마을 하남점'#10'누적 1,000,000원';
      Wanted: 'KB국민카드|6009|2026-10-18|10:48|65000|새마을 하남점'),
    (Text: '[Web발신] KB국민카드1*2*승인 홍*동 4,500원 일시불 10/28 09:12 GS25역삼점 누적 523,000원';
      Wanted: 'KB국민카드|1*2*|2026-10-28|09:12|4500|GS25역삼점'),
    (Text: '[Web발신] [KB국민카드] 승인 홍*동 2,300원 일시불 03/07 12:00 이마트24 누적800,000원';
      Wanted: 'KB국민카드||2026-03-07|12:00|2300|이마트24'),
    (Text: '[현대카드] 승인 홍*동님 240,000원 6개월 03/06 15:20 하이마트'; Wanted: '현대카드||2026-03-06|15:20|240000|하이마트'),
    (Text: '[Web발신] 롯데카드(1234) 승인취소 홍*동 12,500원 03/01 12:30 별다방';
      Wanted: '롯데카드|1234|2026-03-01|12:30|12500|별다방|취소'),
    (Text: '[Web발신] 롯데카드(1234) 해외승인 홍*동 USD 12.34 03/03 09:15 AMAZON.COM';
      Wanted: '롯데카드|1234|2026-03-03|09:15|0|AMAZON.COM|USD 12.34'),
    (Text: '신한(1234)해외승인 홍*동 10달러 AMAZON 01/05 10:00'; Wanted: '신한카드|1234|2026-01-05|10:00|0|AMAZON|10달러'),
    (Text: '[Web발신] NH농협카드 1234 해외승인 홍*동 12,205엔 (JP) 03/02 09:10 LAWSON';
      Wanted: 'NH농협카드|1234|2026-03-02|09:10|0|LAWSON|12,205엔'),
    (Text: '[Web발신] NH농협카드 1234 승인 홍*동 9,800원 일시불 03/02 09:10 GS25 누적500,000원';
      Wanted: 'NH농협카드|1234|2026-03-02|09:10|9800|GS25'),
    (Text: '[Web발신] BC카드(1234)승인 홍*동 4,500원 일시불 03/03 18:20 파리빵집 누적300,000원';
      Wanted: 'BC카드|1234|2026-03-03|18:20|4500|파리빵집'),
    (Text: '[Web발신] 카카오뱅크 체크카드 승인 홍*동 3,200원 03/04 07:50 CU편의점';
      Wanted: '카카오뱅크||2026-03-04|07:50|3200|CU편의점|체크'),
    (Text: '[Web발신] 토스뱅크 체크카드 승인 홍*동 5,500원 03/05 20:15 배달의민족';
      Wanted: '토스뱅크||2026-03-05|20:15|5500|배달의민족|체크'),
    (Text: '현대카드 승인'#10'9,000원'#10'현대백화점'; Wanted: '현대카드||2026-11-05||9000|현대백화점'),
    (Text: '[Web발신]'#10'하나카드'#10'금액 8,000원'#10'카드 하나****'#10'사용처 OO약국'#10'거래시간 10/19';
      Wanted: '하나카드||2026-10-19||8000|OO약국'),
    (Text: '현대카드 결제 15,000원 잔액 2,000,000원'; Wanted: '현대카드||2026-11-05||15000|'),
    { a day after the message came is of last year }
    (Text: '신한카드(1234)승인 홍*동 1,000원 12/30 23:59 야식집'; Wanted: '신한카드|1234|2025-12-30|23:59|1000|야식집'),
    (Text: '우리카드(4025) 승인 홍*동 1,234,500원 일시불 11/05 09:00 사무가구'; Wanted: '우리카드|4025|2026-11-05|09:00|1234500|사무가구'),
    (Text: '[Web발신] 토스뱅크 입금 50,000원 홍*동 03/05 20:15 잔액 100,000원'; Wanted: ''),
    (Text: '[Web발신] 누적1,234,567원'; Wanted: ''),
    (Text: '[Web발신] [신한카드] 본인확인 인증번호 [123456]를 입력하세요. 결제 12,000원'; Wanted: ''),
    (Text: '(광고) 삼성카드 결제하면 5,000원 할인'; Wanted: ''),
    (Text: '현대카드 11/25 결제예정금액 1,250,000원'; Wanted: ''),
    (Text: '롯데카드(1234) 승인거절 12,000원 한도초과'; Wanted: ''),
    (Text: '오늘 저녁 7시에 만나요'; Wanted: ''),
    (Text: '신한카드(1234)승인 홍*동 12,000원 02/31 10:00 없는날'; Wanted: ''),
    (Text: ''; Wanted: ''));

procedure TestMessages;
begin
  for var I := 0 to High(MessageCases) do
  begin
    var Got := '';
    if ParseCardMessage(MessageCases[I].Text, Received, var Message) then
    begin
      Got := string.Join('|', [Message.Issuer, Message.Tail, Message.UsedOn, Message.UsedAt, IntToStr(Message.Amount), Message.Shop]);
      if Message.ForeignSum <> '' then
        Got := Got + '|' + Message.ForeignSum;
      if Message.Cancelled then
        Got := Got + '|취소';
      if Message.CheckCard then
        Got := Got + '|체크';
    end;
    Check(Got = MessageCases[I].Wanted, 'message ' + IntToStr(I) + ': got ' + Got + ', wanted ' + MessageCases[I].Wanted);
  end;

  Check(ParseCardMessage('신한카드(1)승인 1,000원 02/29 10:00 가게', '2026-03-05', var Leap) and (Leap.UsedOn = '2024-02-29'),
    '29 February is of the last leap year');

  var Marked := MessageCases[3].Text + #13#10 + '[Web발신]'#13#10'KB국민카드6009승인'#13#10'65,000원'#13#10'10/18 10:48'#13#10'가게';
  Check(Length(SplitMessages(Marked)) = 2, 'messages are parted by their marks');
  Check(Length(SplitMessages(MessageCases[1].Text + #10#10 + MessageCases[14].Text)) = 2, 'or by an empty line');
  Check(Length(SplitMessages(MessageCases[0].Text + #10 + MessageCases[17].Text)) = 2, 'or are a line each');
  Check(Length(SplitMessages(MessageCases[2].Text)) = 1, 'one message on several lines stays one');
  Check(Length(SplitMessages(#10' '#10)) = 0, 'nothing is no message');
end;

{ ---- statements ---- }

{ rows parted by a line end, cells by | }
function Cells(const AText: string): TArray<TArray<string>>;
begin
  Result := nil;
  for var Line in AText.Split([#10]) do
    Result := Result + [Line.Split(['|'])];
end;

type
  TBankCase = record
    Bank: string;
    Text: string;
  end;

const
  { each has 1,000,000 at first, then 50,000 out to 가나상사 and 200,000 in from 다라상사 }
  BankCases: array[0..10] of TBankCase = (
    (Bank: '신한 개인'; Text: '거래내역조회'#10#10'계좌번호|110-123-456789'#10'조회기간|최근'#10'거래일자|거래시간|적요|출금(원)|입금(원)|내용|잔액(원)|거래점'#10 +
      '2026-03-05|18:12:56|모바일|0|200,000|다라상사|1,150,000|본점'#10'2026-03-04|09:10:11|BZ뱅크|50,000|0|가나상사|950,000|본점'),
    (Bank: '신한 기업'; Text: '거래일시|적요|입금액|출금액|내용|잔액|거래점명|입금인코드'#10'2026.03.05 18:12:56|BZ뱅크|200000|0|다라상사|1150000|본점|'#10 +
      '2026.03.04 09:10:11|신한체|0|50000|가나상사|950000|본점|'),
    (Bank: '국민 기업'; Text: '계좌번호 : 110123-45-456789|최초대출일 : '#10'No|거래일시|의뢰인/수취인|출금액(원)|입금액(원)|잔액(원)|출금계좌메모|적요|처리점|구분'#10 +
      '1|2026.03.05 18:12:56|다라상사|0|200000|1150000||인터넷입금이체|서울|'#10'2|2026.03.04 09:10:11|가나상사|50000|0|950000||스마트출금|서울|'),
    (Bank: '우리 기업'; Text: '최근거래내역조회'#10'계좌번호 : 1002-123-456789          예금주 : 길동상사'#10 +
      'No.|거래일시|적요|기재내용|지급(원)|입금(원)|거래후 잔액(원)|취급점|수표·어음·증권금액(원)'#10 +
      '1|2026.03.05 (18:12:56)|인터넷|다라상사|0|200000|1150000|본점|0'#10'2|2026.03.04 (09:10:11)|인터넷|가나상사|50000|0|950000|본점|0'),
    (Bank: '하나 기업'; Text: '거래내역'#10'계좌번호 : 123-456789-456789'#10'거래일시|적요|의뢰인/수취인|입금|출금|거래후잔액|구분|거래점|거래특이사항'#10 +
      '2026-03-05 18:12:56|다라상사|다라상사|200000||1150000|타행이체|본점|'#10'2026-03-04 09:10:11|가나상사|가나상사||50000|950000|타행이체|본점|'),
    (Bank: '기업 기업'; Text: '수시입출예금 입출금내역'#10#10#10'거래일자|은행|계좌번호|적요1|입금|출금|잔액|비고|연동계좌|취급지점'#10 +
      '2026-03-05|기업|07300000456789|다라상사|200000|0|1,150,000|||'#10'2026-03-04|기업|07300000456789|가나상사|0|50000|950,000|||'#10'합계||||200000|50000||||'),
    (Bank: '농협 개인'; Text: '입출금거래내역'#10'계좌번호|123-4556-4567-89|예금종류|저축예금'#10 +
      '순번|거래일시|출금금액|입금금액|거래후잔액|거래내용|거래기록사항|거래점|이체메모'#10 +
      '1|2026/03/05'#13'18:12:56||200000|1150000|NH|다라상사|농협|'#10'2|2026/03/04'#13'09:10:11|50000||950000|NH|가나상사|농협|'),
    (Bank: '농협 기업'; Text: '구분|거래일자|출금금액(원)|입금금액(원)|거래 후 잔액(원)|거래내용|거래기록사항|거래점|거래시간|이체메모'#10 +
      '1|2026/03/04|50000||950000|NH|가나상사|농협|09:10:11|'#10'2|2026/03/05||200000|1150000|NH|다라상사|농협|18:12:56|'),
    (Bank: '대구 개인'; Text: 'NO|거래일시|거래종류|출금금액|입금금액|거래후잔액|비고|메모|거래점'#10 +
      '1|2026-03-05 [18:12:56]|대체|0|200000|1150000|다라상사　　||전자금융'#10'2|2026-03-04 [09:10:11]|자동이체|50000|0|950000|가나상사||전자금융'#10'합계|||50000|200000||||'),
    (Bank: '경남 개인'; Text: '번호|거래일시|거래종류|입지구분|출금금액|입금금액|거래후잔액|적요|취급점|메모내용'#10 +
      '1|2026-03-05 18:12|인터넷|입금||200000|1,150,000|다라상사|본점|'#10'2|2026-03-04 09:10|인터넷|지급|50000||950,000|가나상사|본점|'),
    (Bank: 'one column of amounts'; Text: '거래일시|구분|거래금액|거래 후 잔액|거래구분|내용|메모'#10 +
      '2026.03.05 18:12:56|입금|200,000|1,150,000|일반입금|다라상사|'#10'2026.03.04 09:10:11|출금|-50,000|950,000|일반이체|가나상사|'));

procedure TestStatements;
begin
  for var Bank in BankCases do
  begin
    var Statement := StatementOf(Cells(Bank.Text));
    var Lines := Statement.Lines;
    Check(Length(Lines) = 2, Bank.Bank + ': two lines, got ' + IntToStr(Length(Lines)));
    if Length(Lines) <> 2 then
      Continue;
    Check((Lines[0].UsedOn = '2026-03-04') and (Lines[1].UsedOn = '2026-03-05'), Bank.Bank + ': the oldest first');
    Check((Lines[0].MoneyOut = 50000) and (Lines[0].MoneyIn = 0) and (Lines[1].MoneyIn = 200000) and (Lines[1].MoneyOut = 0),
      Bank.Bank + ': the amounts');
    Check((Lines[0].Counterpart = '가나상사') and (Lines[1].Counterpart = '다라상사'), Bank.Bank + ': the other side: ' +
      Lines[0].Counterpart);
    Check(Statement.HasBalance and (Lines[1].Balance = 1150000) and (Statement.BrokenCount = 0), Bank.Bank + ': the balances');
    Check((Bank.Bank = '기업 기업') or (Copy(Lines[0].UsedAt, 1, 5) = '09:10'), Bank.Bank + ': the clock: ' + Lines[0].UsedAt);
  end;
  Check(StatementOf(Cells(BankCases[2].Text)).AccountNo.EndsWith('456789'), 'the number of the account');
  Check(StatementOf(Cells(BankCases[5].Text)).LeftOut = 1, 'the line of the sums is left out');

  var Broken := StatementOf(Cells('거래일자|출금액|입금액|잔액|내용'#10'20260301|0|100|1100|가'#10'20260302|0|100|1200|나'#10'20260303|0|100|1500|다'));
  Check((Broken.BrokenCount = 1) and Broken.Lines[2].Broken, 'a balance that does not follow is marked');
  { one day, no clock: the balances tell the order }
  var SameDay := StatementOf(Cells('거래일자|출금액|입금액|잔액|내용'#10'2026-03-01|0|300|1600|다'#10'2026-03-01|0|200|1300|나'#10'2026-03-01|0|100|1100|가'));
  Check((SameDay.Lines[0].Counterpart = '가') and (SameDay.BrokenCount = 0), 'the order within a day');

  Refused('a table without the headings', procedure
    begin
      StatementOf(Cells('이름|주소'#10'가|나'));
    end);
  Refused('an amount that is none', procedure
    begin
      StatementOf(Cells('거래일자|출금액|입금액|잔액'#10'2026-03-01|많이|0|0'));
    end);

  var Csv := '거래일시,적요,출금액,입금액,잔액,내용'#13#10'2026-03-04 09:10:11,이체,"50,000",0,"950,000","가나, 상사"'#13#10;
  var Korean := autofree TEncoding.GetEncoding(949);
  for var I := 0 to 3 do
  begin
    var FileName := Folder + 'bank' + IntToStr(I) + '.csv';
    var Bytes: TBytes;
    case I of
      0: Bytes := Korean.GetBytes(Csv);
      1: Bytes := TEncoding.UTF8.GetBytes(Csv);
      2: Bytes := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Csv);
    else
      { saved by Excel as Unicode text }
      Bytes := TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(Csv.Replace('"50,000"', '50000').Replace('"950,000"', '950000')
        .Replace('"가나, 상사"', '가나; 상사').Replace(',', #9).Replace(';', ','));
    end;
    TFile.WriteAllBytes(FileName, Bytes);
    var Statement := ReadStatement(FileName);
    Check((Length(Statement.Lines) = 1) and (Statement.Lines[0].MoneyOut = 50000) and
      (Statement.Lines[0].Counterpart = '가나, 상사'), 'encoding ' + IntToStr(I));
  end;

  var BookFile := Folder + 'bank.xlsx';
  begin
    var Book := autofree TXlsxBook.CreateNew(BookFile);
    var Rows := Cells(BankCases[1].Text);
    for var I := 0 to High(Rows) do
      for var J := 0 to High(Rows[I]) do
      begin
        var Cell := Book.Sheet(0).CellForWrite(I + 1, J + 1);
        if (I > 0) and (J in [2, 3, 5]) then
        begin
          Cell.Kind := xckFloat;
          Cell.Num := StrToInt(Rows[I][J]);
        end
        else
        begin
          Cell.Kind := xckStr;
          Cell.Str := Rows[I][J];
        end;
      end;
    Book.Save;
  end;
  var FromBook := ReadStatement(BookFile);
  Check((Length(FromBook.Lines) = 2) and (FromBook.Lines[1].Balance = 1150000) and (FromBook.BrokenCount = 0), 'a workbook');

  for var Content in ['<html><table><tr><td>거래일자</td></tr></table></html>', #$D0#$CF, ''] do
  begin
    var Bytes: TBytes := if Content = #$D0#$CF then TBytes([$D0, $CF, $11, $E0, 0, 0]) else TEncoding.UTF8.GetBytes(Content);
    TFile.WriteAllBytes(Folder + 'odd.xls', Bytes);
    Refused('a file that is no list', procedure
      begin
        ReadStatement(Folder + 'odd.xls');
      end);
  end;
end;

{ ---- the inbox ---- }

function NewBook(const AName: string; AVatType: TVatType; out ALedgerId: Int64): TLedgerStore;
begin
  var FileName := Folder + AName + '.db';
  if FileExists(FileName) then
    TFile.Delete(FileName);
  Result := TLedgerStore.Create(FileName);
  var Business := Default(TBusiness);
  Business.TradeName := '시험상회';
  Business.OpenedOn := '2020-01-01';
  Business.VatType := AVatType;
  Result.SaveBusiness(Business);
  var Ledger := Default(TLedger);
  Ledger.BusinessId := Business.Id;
  Ledger.IncomeType := 40;
  Result.SaveLedger(Ledger);
  ALedgerId := Ledger.Id;
end;

function NewSource(AStore: TLedgerStore; ALedgerId: Int64; AKind: TSourceKind; const AName, AIssuer, ATail: string): TPaymentSource;
begin
  Result := Default(TPaymentSource);
  Result.LedgerId := ALedgerId;
  Result.Kind := AKind;
  Result.SourceName := AName;
  Result.Issuer := AIssuer;
  Result.Tail := ATail;
  SaveSource(AStore, Result);
end;

function CardText(const ADay, AAmount, AShop: string; ACancelled: Boolean = False): string;
begin
  Result := '[Web발신] 신한카드(1234)승인' + (if ACancelled then '취소' else '') + ' 홍*동 ' + AAmount + '원 ' + ADay + ' ' + AShop + #10;
end;

function HasFinding(const AFindings: TArray<TFinding>): Boolean;
begin
  for var Finding in AFindings do
    if Finding.Code = 'inbox' then
      Exit(True);
  Result := False;
end;

procedure TestInbox;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('inbox', vtGeneral, LedgerId);
  var Waiting := function: TArray<TInboxItem>
    begin
      Result := InboxItems(Store, LedgerId, isWaiting, '', '');
    end;
  var EntryCount := function: Int64
    begin
      Result := Store.Number('SELECT COUNT(*) FROM entry', []);
    end;

  { receiving, and again }
  var Text := CardText('10/28 14:30', '11,000', '별다방') + CardText('10/29 09:00', '5,500', '문구점') + '[Web발신] 인증번호 1234';
  var First := AddMessages(Store, LedgerId, Text, Received);
  Check((First.Added = 2) and (First.Skipped = 0) and (First.Failed = 1), 'messages are received');
  var Again := AddMessages(Store, LedgerId, Text.Replace('[Web발신] ', '[Web발신]'#13#10), Received);
  Check((Again.Added = 0) and (Again.Skipped = 2), 'the same messages add nothing, however they are copied');
  Check(AddMessages(Store, LedgerId, CardText('10/30 09:00', '700', '가') + CardText('10/30 09:00', '700', '가'), Received).Added = 1,
    'twice in one text is once');
  Check((Length(SourcesOf(Store, LedgerId)) = 1) and (SourcesOf(Store, LedgerId)[0].SourceName = '신한카드 1234'),
    'the card is among the sources');
  Check(EntryCount() = 0, 'nothing is booked by itself');
  Check(not Waiting()[0].HasProposal, 'nothing is known of a new name');

  { booking }
  Decide(Store, Waiting()[0], BookAs(Waiting()[0], 'welfare'));
  var Booked := InboxItems(Store, LedgerId, isBooked, '', '');
  var Entry := Store.EntryOf(Booked[0].EntryId);
  Check((Entry.EntryDate = '2026-10-28') and (Entry.Amount = 10000) and (Entry.Vat = 1000) and (Entry.Evidence = evCard) and
    (Entry.Payment = pyCard) and (Entry.PartnerName = '별다방') and (Entry.AccountCode = 'welfare'), 'the entry of a message');
  Refused('booking twice', procedure
    begin
      Decide(Store, Booked[0], BookAs(Booked[0], 'welfare'));
    end);
  Check(EntryCount() = 1, 'nothing was left of the refused booking');

  { the next time it is proposed, with the choice about the tax }
  AddMessages(Store, LedgerId, CardText('11/01 08:00', '4,400', '별 다방'), Received);
  var Next := Waiting();
  Check(Next[High(Next)].HasProposal and (Next[High(Next)].Proposal.AccountCode = 'welfare'), 'the name is remembered');
  var Whole := BookAs(Next[High(Next)], 'welfare');
  Whole.Vat := vcWhole;
  Decide(Store, Next[High(Next)], Whole);
  AddMessages(Store, LedgerId, CardText('11/02 08:00', '3,300', '별다방'), Received);
  Next := Waiting();
  var Made := EntryFor(Store, Next[High(Next)], Next[High(Next)].Proposal);
  Check((Made.Amount = 3300) and (Made.Vat = 0), 'no deduction is remembered');
  Check(EntryFor(Store, Next[High(Next)], BookAs(Next[High(Next)], 'entertainment')).Vat = 0, 'entertainment has no deduction');

  { taking back }
  TakeBack(Store, Booked[0]);
  Check((EntryCount() = 1) and (Waiting()[0].Counterpart = '별다방'), 'taken back: the entry goes and the item waits');
  Decide(Store, Waiting()[0], Waiting()[0].Proposal);
  Booked := InboxItems(Store, LedgerId, isBooked, '', '');
  Store.DeleteEntry(Booked[0].EntryId);
  Check(Waiting()[0].Counterpart = '별다방', 'an entry deleted in the book puts its item back');

  { leaving out }
  var Item := Waiting()[1];
  Decide(Store, Item, LeaveOut(erPrivate));
  var Excluded := InboxItems(Store, LedgerId, isExcluded, '', '');
  Check((Length(Excluded) = 1) and (Excluded[0].Reason = erPrivate) and (EntryCount() = 1), 'left out with its reason');
  AddMessages(Store, LedgerId, CardText('11/03 09:00', '900', '문구점'), Received);
  Next := Waiting();
  Check(Next[High(Next)].Proposal.Excluded and (Next[High(Next)].Proposal.Reason = erPrivate), 'the reason is proposed');
  TakeBack(Store, Excluded[0]);
  Check(Length(InboxItems(Store, LedgerId, isExcluded, '', '')) = 0, 'and is taken back');

  { a closed year }
  Store.CloseYear(LedgerId, 2026, True);
  Refused('booking in a closed year', procedure
    begin
      Decide(Store, Waiting()[0], BookAs(Waiting()[0], 'supplies'));
    end);
  Store.CloseYear(LedgerId, 2026, False);

  Check(HasFinding(FindingsOf(Store, LedgerId, 2026)), 'the check before the return tells of the inbox');
  Refused('deleting a source in use', procedure
    begin
      DeleteSource(Store, SourcesOf(Store, LedgerId)[0].Id);
    end);
  var Twin := Default(TPaymentSource);
  Twin.LedgerId := LedgerId;
  Twin.SourceName := '신한카드 1234';
  Refused('two sources of a name', procedure
    begin
      SaveSource(Store, Twin);
    end);

  { the sheet has a row for each item }
  Check(Length(InboxSheet(Store, Waiting(), isWaiting).Rows) = Length(Waiting()), 'the sheet');
  Check(Store.CheckFile = '', 'the file is sound');
end;

procedure TestCancellations;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('cancelled', vtGeneral, LedgerId);
  { two of the same, one of them cancelled }
  AddMessages(Store, LedgerId, CardText('10/01 10:00', '11,000', '가게') + CardText('10/02 10:00', '11,000', '가게') +
    CardText('10/03 10:00', '11,000', '가게', True), Received);
  var Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Check((Items[0].PairId = 0) and (Items[1].PairId = Items[2].Id) and (Items[2].PairId = Items[1].Id),
    'a cancellation takes the last approval only');
  Decide(Store, Items[2], Items[2].Proposal);
  Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Check((Length(Items) = 1) and (Items[0].UsedOn = '2026-10-01') and not Items[0].HasProposal, 'both go, and are no rule');

  { cancelled after it was booked: the expense comes down }
  Decide(Store, Items[0], BookAs(Items[0], 'supplies'));
  AddMessages(Store, LedgerId, CardText('10/05 10:00', '11,000', '가게', True), Received);
  Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Check(Items[0].Incoming and (Items[0].Proposal.AccountCode = 'supplies'), 'the account of the approval is proposed');
  Decide(Store, Items[0], Items[0].Proposal);
  Check((Store.AccountTotal(LedgerId, 2026, 'supplies') = 0) and (Store.Number('SELECT SUM(vat) FROM entry', []) = 0),
    'nothing is left of it in the sums');

  { abroad: no won, so not without the user }
  AddMessages(Store, LedgerId, '[Web발신] 롯데카드(1234) 해외승인 홍*동 USD 12.34 10/03 09:15 AMAZON.COM', Received);
  Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Refused('booking without won', procedure
    begin
      Decide(Store, Items[0], BookAs(Items[0], 'fee'));
    end);
  var Entry := EntryFor(Store, Items[0], BookAs(Items[0], 'fee'));
  Entry.Amount := 17000;
  Store.SaveEntry(Entry);
  LinkEntry(Store, Items[0], Entry.Id);
  Check(Length(InboxItems(Store, LedgerId, isWaiting, '', '')) = 0, 'an entry the user wrote is linked');
end;

procedure TestAccounts;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('account', vtGeneral, LedgerId);
  var Account := NewSource(Store, LedgerId, skAccount, '신한 6789', '', '6789');
  Check(AccountEnding(Store, LedgerId, '110123456789').Id = Account.Id, 'the account of a file is found by its number');
  Check(AccountEnding(Store, LedgerId, '').Id = 0, 'and not without one');

  var March := '거래일자|출금액|입금액|잔액|내용'#10'2026-03-01|0|1100|2100|손님'#10'2026-03-01|500|0|1600|이체료'#10'2026-03-02|500|0|1100|이체료'#10 +
    '2026-03-02|500|0|600|이체료';
  Check(AddStatement(Store, Account, StatementOf(Cells(March))).Added = 4, 'a statement is received');
  Check(AddStatement(Store, Account, StatementOf(Cells(March))).Added = 0, 'and adds nothing the second time');
  var Longer := StatementOf(Cells(March + #10'2026-03-03|100|0|500|이체료'));
  Check((KnownLines(Store, Account, Longer) = 4) and (AddStatement(Store, Account, Longer).Added = 1), 'a longer one adds the new line');

  { two lines equal in everything }
  var Twins := StatementOf(Cells('거래일자|출금액|입금액|내용'#10'2026-04-01|0|700|손님'#10'2026-04-01|0|700|손님'));
  Check(AddStatement(Store, Account, Twins).Added = 2, 'equal lines are both received');
  Check(AddStatement(Store, Account, Twins).Added = 0, 'and known again');

  var Follows := StatementOf(Cells('거래일자|출금액|입금액|잔액|내용'#10'2026-05-01|0|100|600|손님'));
  var Gap := StatementOf(Cells('거래일자|출금액|입금액|잔액|내용'#10'2026-05-01|0|100|9600|손님'));
  Check(not HasGapBefore(Store, Account.Id, Follows) and HasGapBefore(Store, Account.Id, Gap), 'missing days are seen by the balance');

  var Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Decide(Store, Items[0], BookAs(Items[0], 'sales'));
  var Entry := Store.EntryOf(InboxItems(Store, LedgerId, isBooked, '', '')[0].EntryId);
  Check((Entry.Kind = ekIncome) and (Entry.Amount = 1000) and (Entry.Vat = 100) and (Entry.Payment = pyTransfer) and
    (Entry.Evidence = evNone), 'money in is income with its tax');
  Decide(Store, Items[1], BookAs(Items[1], 'fee'));
  Check(Store.AccountTotal(LedgerId, 2026, 'fee') = 500, 'money out without a tax invoice is all expense');

  { the same payment entered by hand: told, but not of the same source }
  var ByHand := Default(TEntry);
  ByHand.LedgerId := LedgerId;
  ByHand.EntryDate := '2026-03-30';
  ByHand.Kind := ekIncome;
  ByHand.AccountCode := 'sales';
  ByHand.Description := '손으로 적음';
  ByHand.Amount := 700;
  Store.SaveEntry(ByHand);
  Items := InboxItems(Store, LedgerId, isWaiting, '2026-04-01', '2026-04-30');
  Check((Length(Items) = 2) and (SimilarEntry(Store, Items[0]) = ByHand.Id), 'a like entry is told');
  Store.DeleteEntry(ByHand.Id);
  Decide(Store, Items[0], BookAs(Items[0], 'sales'));
  Check(SimilarEntry(Store, Items[1]) = 0, 'one of the same source is another payment');

  { a private account }
  var Source := SourcesOf(Store, LedgerId)[0];
  Source.Personal := True;
  SaveSource(Store, Source);
  Items := InboxItems(Store, LedgerId, isWaiting, '', '');
  Check(Items[0].Proposal.Excluded and (Items[0].Proposal.Reason = erPrivate), 'a private account is left out');
end;

{ a simple taxpayer has no tax apart; a file of version 1 goes on }
procedure TestOldFile;
var
  LedgerId: Int64;
begin
  begin
    var Store := autofree NewBook('version1', vtSimple, LedgerId);
    AddMessages(Store, LedgerId, CardText('10/28 14:30', '11,000', '별다방'), Received);
    var Items := InboxItems(Store, LedgerId, isWaiting, '', '');
    var Split := BookAs(Items[0], 'supplies');
    Split.Vat := vcSplit;
    Check(EntryFor(Store, Items[0], Split).Vat = 0, 'a simple taxpayer has no tax apart');
    Decide(Store, Items[0], Split);
    { as version 1 left it }
    Store.Exec('CREATE TABLE taxpayer (id INTEGER PRIMARY KEY, full_name TEXT)', []);
    for var Added in ['credit_payment', 'cash_change', 'cash_item', 'cash_balance', 'cash_setting'] do
      Store.Exec('DROP TABLE ' + Added, []);
    Store.Exec('ALTER TABLE partner DROP COLUMN pay_months', []);
    Store.Exec('ALTER TABLE partner DROP COLUMN pay_day', []);
    Store.Exec('ALTER TABLE business DROP COLUMN closed_on_holidays', []);
    Store.Exec('ALTER TABLE business DROP COLUMN withholding', []);
    Store.Exec('ALTER TABLE partner ADD COLUMN phone TEXT NOT NULL DEFAULT ''''', []);
    Store.Exec('DROP INDEX entry_by_sub', []);
    Store.Exec('ALTER TABLE entry DROP COLUMN sub_id', []);
    Store.Exec('ALTER TABLE account DROP COLUMN hidden', []);
    Store.Exec('DROP TRIGGER receipt_entry_deleted', []);
    for var Table in ['receipt', 'reading_cost', 'recurring_done', 'recurring', 'attachment', 'received_entry', 'received', 'rule', 'source', 'layout', 'tax_plan', 'tax_day', 'holiday', 'shop_week', 'shop_days', 'sub_account'] do
      Store.Exec('DROP TABLE ' + Table, []);
    Store.Exec('DROP TRIGGER settled_entry_deleted', []);
    Store.Exec('PRAGMA user_version = 1', []);
  end;
  var Opened := autofree TLedgerStore.Create(Folder + 'version1.db');
  Check((Opened.Number('PRAGMA user_version', []) = SchemaVersion) and (Opened.Number('SELECT COUNT(*) FROM entry', []) = 1),
    'a file of version 1 is brought up and keeps its entries');
  Check(AddMessages(Opened, LedgerId, CardText('10/28 14:30', '11,000', '별다방'), Received).Added = 1, 'and receives');
end;

{ ---- web pages, lists of cards, columns ---- }

procedure TestMarkup;
begin
  { as banks give it with the name of an Excel file }
  var Page := '<html><head><meta charset="euc-kr"><style>td {x: "<td>"}</style></head><body><!-- <tr><td>x</td></tr> -->' +
    '<table><tr><td colspan=3>계좌번호 : 110-123-456789</td></tr></table><table border=1><thead>' +
    '<TR><TH rowspan="2">거래일자<TH>출금액</TH><th>입금액</th><th>잔액</th><th>내용</th></TR>'#13#10'<tr><td>&nbsp;</td><td></td><td/><td></td></tr></thead>' +
    '<tr><td>2026-03-04</td><td align="right"><b>50,000</b></td><td>0</td><td>950,000</td><td>가나&amp;다라<br>상사</td></tr>' +
    '<tr><td>2026-03-05</td><td>0</td><td>200,000</td><td>1,150,000</td><td><a href="x">마바</a></td></tr></table></body></html>';
  var Korean := autofree TEncoding.GetEncoding(949);
  for var I := 0 to 1 do
  begin
    TFile.WriteAllBytes(Folder + 'page.xls', if I = 0 then Korean.GetBytes(Page) else TEncoding.UTF8.GetBytes(Page));
    var Statement := ReadStatement(Folder + 'page.xls');
    Check((Length(Statement.Lines) = 2) and (Statement.BrokenCount = 0) and (Statement.AccountNo = '110123456789'),
      'the table of a web page');
    if Length(Statement.Lines) = 2 then
      Check((Statement.Lines[0].Counterpart = '가나&다라 상사') and (Statement.Lines[0].MoneyOut = 50000) and
        (Statement.Lines[1].Counterpart = '마바'), 'its cells: ' + Statement.Lines[0].Counterpart);
  end;

  var Spans := ReadMarkup(TEncoding.UTF8.GetBytes('<table><tr><td rowspan=2>가</td><td colspan=2>나</td></tr><tr><td>다</td><td>라</td></tr></table>'));
  Check((Length(Spans) = 2) and (string.Join('|', Spans[0]) = '가|나|') and (string.Join('|', Spans[1]) = '|다|라'),
    'cells over several rows and columns');
  var Xml := ReadMarkup(TEncoding.UTF8.GetBytes('<?xml version="1.0"?><Workbook><Worksheet><Table><Row><Cell><Data ss:Type="String">가</Data></Cell>' +
    '<Cell ss:Index="3"><Data>나</Data></Cell></Row><ss:Row><ss:Cell/><ss:Cell><ss:Data>다</ss:Data></ss:Cell></ss:Row></Table></Worksheet></Workbook>'));
  Check((Length(Xml) = 2) and (string.Join('|', Xml[0]) = '가||나') and (string.Join('|', Xml[1]) = '|다'), 'a workbook in XML');
  Check(Length(ReadMarkup(TEncoding.UTF8.GetBytes('<table><tr><td>끝나지 않음'))) = 1, 'a page cut short');
end;

type
  TCardCase = record
    Company: string;
    Text: string;
  end;

const
  { headings seen in public projects that read these files. Each has 11,000 to 별다방, then 5,500 to 문구점 taken back }
  CardCases: array[0..4] of TCardCase = (
    (Company: '신한카드'; Text: '신한카드 이용내역'#10'거래일|카드구분|이용카드|가맹점명|업종|승인번호|금액|매입구분|이용구분|거래통화'#10 +
      '2026.10.29 09:00|신용|본인123*|문구점||00120003|5500|매입취소|일시불|'#10'2026.10.28 14:30|신용|본인123*|별다방|커피|00120002|11000|매입|일시불|'),
    (Company: '하나카드'; Text: '이용일|이용시간|이용카드|승인번호|가맹점명|승인금액|포인트사용|이용구분|할부기간|매입|매입금액|매입할인금액|매입취소금액|상태'#10 +
      '2026.10.28|14:30:00|1234|00120002|별다방|11,000|0|일시불||매입|11,000|0|0|정상'#10'2026.10.29|09:00:00|1234|00120003|문구점|-5,500|0|일시불||취소|0|0|0|취소'),
    (Company: '롯데카드'; Text: '이용일자|이용시간|이용카드|이용가맹점|업종|이용금액|이용구분|할부개월|취소여부|승인번호|사업자번호'#10 +
      '2026-10-28|14:30|1234|별다방|커피|11,000|일시불||N|00120002|1234567891'#10'2026-10-29|09:00|1234|문구점|문구|5,500|일시불||Y|00120003|'),
    (Company: '삼성카드'; Text: '카드번호|본인구분|승인일자|승인시각|가맹점명|승인금액(원)|일시불할부구분|승인번호|취소여부|부가세'#10 +
      '1234-****-****-1234|본인|2026-10-28|14:30|별다방|11,000|일시불|00120002|-|1,000'#10'1234-****-****-1234|본인|2026-10-29|09:00|문구점|5,500|일시불|00120003|승인취소|500'),
    (Company: 'IBK기업은행 카드'; Text: '승인일시|카드번호|이용가맹점명|승인금액|승인구분|승인번호|가맹점사업자번호'#10 +
      '2026-10-28 14:30:11|9410-XXXX-XXXX-1234|별다방|11,000|승인|00120002|123-45-67891'#10'2026-10-29 09:00:01|9410-XXXX-XXXX-1234|문구점|5,500|취소|00120003|'));

procedure TestCardLists;
begin
  for var Card in CardCases do
  begin
    var Statement := StatementOf(Cells(Card.Text));
    var Lines := Statement.Lines;
    Check(Statement.OfCard and (Length(Lines) = 2), Card.Company + ': two lines, got ' + IntToStr(Length(Lines)));
    if Length(Lines) <> 2 then
      Continue;
    Check((Lines[0].UsedOn = '2026-10-28') and (Copy(Lines[0].UsedAt, 1, 5) = '14:30') and (Lines[0].MoneyOut = 11000) and
      (Lines[0].Counterpart = '별다방') and not Lines[0].Cancelled, Card.Company + ': the payment');
    Check((Lines[1].MoneyOut = 5500) and Lines[1].Cancelled, Card.Company + ': the cancellation');
    Check((Lines[0].CardNo = '1234') or (Lines[0].CardNo = '123*'), Card.Company + ': the card: ' + Lines[0].CardNo);
  end;
  Check(StatementOf(Cells(CardCases[0].Text)).Issuer = '신한카드', 'the company of a list');
  Check((StatementOf(Cells(CardCases[3].Text)).Lines[0].Vat = 1000) and (StatementOf(Cells(CardCases[2].Text)).Lines[0].Vat = Unknown),
    'the tax of a list');
  Check(StatementOf(Cells(CardCases[4].Text)).Lines[0].RegNo = '1234567891', 'the number of the shop');

  { the headings of KB have line ends; a payment abroad has no won }
  var Abroad := StatementOf([['이용일', '이용'#10'시간', '이용카드명', '이용하신곳', '국내이용'#10'금액'#10'(원)', '해외이용'#10'금액'#10'($)', '상태'],
    ['26.10.28', '14:30', 'KB 카드', 'AMAZON', '0', '12.34', '승인'], ['26.10.28', '14:31', 'KB 카드', '별다방', '700', '', '승인거절']]);
  Check((Length(Abroad.Lines) = 1) and (Abroad.Lines[0].ForeignSum = '12.34') and (Abroad.Lines[0].MoneyOut = 0) and
    (Abroad.Lines[0].CardNo = '') and (Abroad.LeftOut = 1), 'abroad, and what was refused');

  { a payment and what was given back of it in one row }
  var InOne := StatementOf(Cells('이용일|카드번호|가맹점명|승인금액|승인취소금액'#10'2026-10-28|1234|가구점|100,000|30,000'));
  Check((Length(InOne.Lines) = 2) and not InOne.Lines[0].Cancelled and (InOne.Lines[0].MoneyOut = 100000) and
    InOne.Lines[1].Cancelled and (InOne.Lines[1].MoneyOut = 30000), 'given back in part');

  Check((CardCompanyIn('(주)하나카드', True) = '하나카드') and (CardCompanyIn('KB카드출금', True) = 'KB국민카드') and
    (CardCompanyIn('신한은행', True) = '') and (CardCompanyIn('홍길동 신한카드', True) = '') and
    (CardCompanyIn('이용내역_삼성카드_10월.xls') = '삼성카드'), 'the names of card companies');
end;

procedure TestLayouts;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('layout', vtGeneral, LedgerId);
  var Strange := Cells('우리 가게 통장'#10'언제|얼마|누구'#10'2026-03-04|-500|이체료'#10'2026-03-05|700|손님');
  Check(not LayoutFor(Store, Strange, var Layout), 'headings nobody knows');
  Layout := LayoutOf(Strange, 1, False);
  Refused('no column for the day', procedure
    begin
      StatementWith(Strange, Layout);
    end);
  Layout.Columns[sfDay] := 0;
  Refused('no column for the amount', procedure
    begin
      StatementWith(Strange, Layout);
    end);
  Layout.Columns[sfAmount] := 1;
  Layout.Columns[sfCounterpart] := 2;
  var Statement := StatementWith(Strange, Layout);
  Check((Length(Statement.Lines) = 2) and (Statement.Lines[0].MoneyOut = 500) and (Statement.Lines[1].Counterpart = '손님'),
    'columns placed by the user');
  KeepLayout(Store, Strange, Layout);
  var Later := Cells('언제|얼마|누구'#10'2026-04-04|900|손님');
  Check(LayoutFor(Store, Later, var Kept) and (Kept.HeadingRow = 0) and (Length(StatementWith(Later, Kept).Lines) = 1),
    'and known again wherever the headings are');

  Layout.HeadingRow := -1;
  Check(Length(StatementWith(Cells('2026-03-04|-500|이체료'), Layout).Lines) = 1, 'a table without headings');
  { a list where the user says otherwise than the headings }
  var Bank := Cells(BankCases[1].Text);
  FindLayout(Bank, var Usual);
  Usual.Columns[sfCounterpart] := 1;
  KeepLayout(Store, Bank, Usual);
  Check(LayoutFor(Store, Bank, var Changed) and (StatementWith(Bank, Changed).Lines[0].Counterpart = '신한체'), 'what the user placed goes first');
end;

{ ---- the same payment told twice ---- }

function Waiting(AStore: TLedgerStore; ALedgerId: Int64): TArray<TInboxItem>;
begin
  Result := InboxItems(AStore, ALedgerId, isWaiting, '', '');
end;

{ those of a route; a list without a clock is before the messages of its day }
function OfRoute(const AItems: TArray<TInboxItem>; ARoute: TRoute): TArray<TInboxItem>;
begin
  Result := nil;
  for var Item in AItems do
    if Item.Route = ARoute then
      Result := Result + [Item];
end;

function NewEntry(AStore: TLedgerStore; ALedgerId: Int64; const ADay, AAccount, APartner: string; AAmount: Int64; APayment: TPayment): Int64;
begin
  var Entry := Default(TEntry);
  Entry.LedgerId := ALedgerId;
  Entry.EntryDate := ADay;
  Entry.AccountCode := AAccount;
  Entry.Kind := AccountOf(AAccount).Kind;
  Entry.Description := APartner;
  Entry.PartnerName := APartner;
  Entry.Amount := AAmount;
  Entry.Payment := APayment;
  AStore.SaveEntry(Entry);
  Result := Entry.Id;
end;

const
  CardHeading = '이용일|카드번호|가맹점명|이용금액|취소여부|사업자번호|부가세'#10;
  BankHeading = '거래일자|출금액|입금액|내용|적요'#10;

procedure TestMatching;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('matching', vtGeneral, LedgerId);
  var EntryCount := function: Int64
    begin
      Result := Store.Number('SELECT COUNT(*) FROM entry', []);
    end;
  var Partner := Default(TPartner);
  Partner.PartnerName := '별다방';
  Store.SavePartner(Partner);

  { two equal coffees by message; the list of the company has both, one without tax }
  AddMessages(Store, LedgerId, CardText('10/28 14:30', '11,000', '별다방') + CardText('10/28 15:30', '11,000', '별다방'), Received);
  var Card := SourcesOf(Store, LedgerId)[0];
  var List := StatementOf(Cells(CardHeading + '2026-10-28|1234|별다방 본점|11,000|N|1208147521|990'#10'2026-10-28|1234|별다방 본점|11,000|N|1208147521|990'));
  Check(AddStatement(Store, Card, List).Added = 2, 'the list of the card is received');
  Check((AddStatement(Store, Card, List).Added = 0) and (KnownLines(Store, Card, List) = 2), 'and adds nothing the second time');
  Check(Length(SourcesOf(Store, LedgerId)) = 1, 'it is of the card of the messages');
  var Items := Waiting(Store, LedgerId);
  Check(Length(Items) = 4, 'four wait');
  Items := OfRoute(Items, rtPasted);
  Check((Length(Items) = 2) and (Items[0].TwinId <> 0) and (Items[1].TwinId <> 0) and (Items[0].TwinId <> Items[1].TwinId),
    'each message finds its own line');
  Decide(Store, Items[0], BookAs(Items[0], 'welfare'));
  Check((EntryCount() = 1) and (Length(Waiting(Store, LedgerId)) = 2), 'one entry of the two, and both are done');
  var Entry := Store.EntryOf(InboxItems(Store, LedgerId, isBooked, '', '')[0].EntryId);
  Check((Entry.Vat = 990) and (Entry.Amount = 10010), 'the tax is that of the list');
  Check(Store.Partners[0].RegNo = '1208147521', 'and the partner gets its number: ' + Store.Partners[0].RegNo);

  { the message first, the list later }
  Items := Waiting(Store, LedgerId);
  for var Item in Items do
    if Item.Route = rtPasted then
      Decide(Store, Separated(Item), BookAs(Item, 'welfare'));
  Items := Waiting(Store, LedgerId);
  Check((Length(Items) = 1) and (Items[0].Proposal.EntryId <> 0) and not Items[0].Proposal.Excluded, 'the line is proposed for the entry');
  Check(SimilarEntry(Store, Items[0]) = Items[0].Proposal.EntryId, 'and not for the one that has its line');
  Decide(Store, Items[0], Items[0].Proposal);
  Check((EntryCount() = 2) and (Store.Number('SELECT SUM(vat) FROM entry', []) = 1980) and
    (Store.Number('SELECT SUM(amount + vat) FROM entry', []) = 22000), 'linked, with the tax put right');

  { taking back a line that is only linked leaves the entry; taking back what made it takes both }
  for var Item in InboxItems(Store, LedgerId, isBooked, '', '') do
    if Item.Id = Items[0].Id then
      TakeBack(Store, Item);
  Check((EntryCount() = 2) and (Length(Waiting(Store, LedgerId)) = 1), 'only the link goes');
  Items := Waiting(Store, LedgerId);
  Decide(Store, Items[0], Items[0].Proposal);
  for var Item in InboxItems(Store, LedgerId, isBooked, '', '') do
    if (Item.Route = rtPasted) and (Item.State = isBooked) then
      TakeBack(Store, Item);
  Check((EntryCount() = 0) and (Length(Waiting(Store, LedgerId)) = 4), 'the entries go and all wait again');

  { left out by the message, so is its line }
  Items := OfRoute(Waiting(Store, LedgerId), rtPasted);
  Decide(Store, Separated(Items[0]), LeaveOut(erPrivate));
  Decide(Store, Separated(Items[1]), LeaveOut(erPrivate));
  Items := Waiting(Store, LedgerId);
  Check(Items[0].Proposal.Excluded and (Items[0].SameAsId <> 0) and (Items[1].SameAsId <> Items[0].SameAsId), 'left out as its message was');
  Decide(Store, Items[0], Items[0].Proposal);
  Decide(Store, Items[1], Items[1].Proposal);
  var Third := StatementOf(Cells(CardHeading + '2026-10-29|1234|별다방 본점|11,000|N||'));
  AddStatement(Store, Card, Third);
  Check(Waiting(Store, LedgerId)[0].SameAsId = 0, 'one more is another payment');
  Check(Store.CheckFile = '', 'the file is sound');
end;

procedure TestMatchedCancellations;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('matchcancel', vtGeneral, LedgerId);
  { told by both, and cancelled in both }
  AddMessages(Store, LedgerId, CardText('10/01 10:00', '11,000', '가게') + CardText('10/02 10:00', '11,000', '가게', True), Received);
  var Card := SourcesOf(Store, LedgerId)[0];
  AddStatement(Store, Card, StatementOf(Cells(CardHeading + '2026-10-01|1234|가게|11,000|N||'#10'2026-10-02|1234|가게|11,000|Y||')));
  var Items := Waiting(Store, LedgerId);
  Check((Length(Items) = 4) and (Length(Items[0].Fate) = 3), 'four tell of one that was cancelled');
  for var Item in Items do
    Check(Item.HasProposal and Item.Proposal.Excluded and (Item.Proposal.Reason = erCancelled), 'all are cancelled');
  Decide(Store, Items[0], Items[0].Proposal);
  Check(Length(Waiting(Store, LedgerId)) = 0, 'and go together');

  { the cancellation only in the list }
  AddMessages(Store, LedgerId, CardText('10/11 10:00', '22,000', '가게'), Received);
  AddStatement(Store, Card, StatementOf(Cells(CardHeading + '2026-10-11|1234|가게|22,000|N||'#10'2026-10-12|1234|가게|22,000|Y||')));
  Items := Waiting(Store, LedgerId);
  Check((Length(Items) = 3) and (Items[0].Proposal.Reason = erCancelled), 'three of them');
  Decide(Store, Items[0], Items[0].Proposal);
  Check(Length(Waiting(Store, LedgerId)) = 0, 'three go together');

  { booked by its message; the list has the payment and the cancellation }
  AddMessages(Store, LedgerId, CardText('10/21 10:00', '33,000', '가게'), Received);
  Items := Waiting(Store, LedgerId);
  Decide(Store, Items[0], BookAs(Items[0], 'supplies'));
  AddStatement(Store, Card, StatementOf(Cells(CardHeading + '2026-10-21|1234|가게|33,000|N||'#10'2026-10-22|1234|가게|33,000|Y||')));
  Items := Waiting(Store, LedgerId);
  Check((Length(Items) = 2) and (Items[0].Proposal.EntryId <> 0) and (Items[1].Proposal.AccountCode = 'supplies'),
    'the payment is the entry, and the cancellation takes it down');
  for var Item in Items do
    Decide(Store, Item, Item.Proposal);
  Check(Store.AccountTotal(LedgerId, 2026, 'supplies') = 0, 'nothing is left of it');

  { a cancellation without its payment }
  AddStatement(Store, Card, StatementOf(Cells(CardHeading + '2026-10-25|1234|딴가게|44,000|Y||')));
  Items := Waiting(Store, LedgerId);
  Check(not Items[0].HasProposal and (Items[0].Notice <> ''), 'a cancellation of nothing known is for the user');
end;

procedure TestBankMatching;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('bankmatch', vtGeneral, LedgerId);
  var Account := NewSource(Store, LedgerId, skAccount, '신한 6789', '', '6789');
  var Second := NewSource(Store, LedgerId, skAccount, '국민 1111', '', '1111');

  { the bill of a card is left out only when its payments are received }
  AddStatement(Store, Account, StatementOf(Cells(BankHeading + '2026-10-14|300,000|0|신한카드|자동이체'#10'2026-10-14|0|97,000|KB카드1234|입금')));
  var Items := Waiting(Store, LedgerId);
  Check(not Items[0].HasProposal and (Items[0].Notice <> ''), 'a bill of a card nobody told of');
  Check(Items[1].Proposal.Excluded and (Items[1].Proposal.Reason = erCardSales), 'money from a card company is of sales by card');
  AddMessages(Store, LedgerId, CardText('10/01 10:00', '300,000', '가구점'), Received);
  Items := Waiting(Store, LedgerId);
  Check((Items[1].Source.Kind = skAccount) and (Items[1].Proposal.Reason = erCardBill) and Items[1].Proposal.Excluded, 'the bill of a known card');
  Decide(Store, Items[0], BookAs(Items[0], 'supplies'));
  for var Item in Waiting(Store, LedgerId) do
    Decide(Store, Item, Item.Proposal);
  Check(Store.Number('SELECT SUM(amount + vat) FROM entry', []) = 300000, 'the payments by card are expense once');

  { from one account to the other }
  AddStatement(Store, Account, StatementOf(Cells(BankHeading + '2026-10-15|500,000|0|홍길동|이체')));
  Check(not Waiting(Store, LedgerId)[0].HasProposal, 'one half says nothing');
  AddStatement(Store, Second, StatementOf(Cells(BankHeading + '2026-10-15|0|500,000|홍길동|이체'#10'2026-10-15|0|500,000|손님|이체')));
  Items := Waiting(Store, LedgerId);
  Check((Items[0].PairId <> 0) and (Items[0].Proposal.Reason = erOwnTransfer), 'both halves are a transfer');
  Decide(Store, Items[0], Items[0].Proposal);
  Check((Length(Waiting(Store, LedgerId)) = 1) and not Waiting(Store, LedgerId)[0].HasProposal, 'and go together, and only once');
  Decide(Store, Waiting(Store, LedgerId)[0], LeaveOut(erOther));

  { sold on credit, twice the same }
  var Sold := NewEntry(Store, LedgerId, '2026-09-01', 'sales', '(주)가나상사', 700000, pyCredit);
  NewEntry(Store, LedgerId, '2026-10-01', 'sales', '(주)가나상사', 700000, pyCredit);
  AddStatement(Store, Account, StatementOf(Cells(BankHeading + '2026-10-20|0|700,000|가나상사|이체'#10'2026-10-21|0|700,000|가나상사|이체'#10 +
    '2026-10-22|0|700,000|가나상사|이체')));
  Items := Waiting(Store, LedgerId);
  Check((Items[0].Proposal.EntryId = Sold) and (Items[0].Proposal.Reason = erSettled) and
    (Items[1].Proposal.Reason = erSettled) and (Items[1].Proposal.EntryId <> Sold), 'the oldest is paid first');
  Check(not Items[2].HasProposal, 'and what is over is something new');
  Decide(Store, Items[0], Items[0].Proposal);
  Items := Waiting(Store, LedgerId);
  Check((Items[0].Proposal.EntryId <> Sold) and (InboxItems(Store, LedgerId, isExcluded, '2026-10-20', '')[0].EntryId = Sold),
    'what is paid is not paid again');
  Store.DeleteEntry(Sold);
  Check(Length(Waiting(Store, LedgerId)) = 3, 'the sale is deleted: its money waits again');
  for var Item in Waiting(Store, LedgerId) do
    Decide(Store, Item, LeaveOut(erOther));

  { a check card: the message has the shop, the bank the money }
  var ByCheck := '[Web발신] 신한카드(5678) 체크카드 승인 홍*동 8,800원 10/25 12:00 국밥집';
  AddMessages(Store, LedgerId, ByCheck, Received);
  AddStatement(Store, Account, StatementOf(Cells(BankHeading + '2026-10-26|8,800|0|국밥집|체크카드'#10'2026-10-25|8,800|0|김철수|이체')));
  Items := Waiting(Store, LedgerId);
  var OfBank: TInboxItem;
  for var Item in Items do
    if Item.Counterpart = '김철수' then
      Check(Item.TwinId = 0, 'the same sum to another is another payment')
    else if Item.Source.Kind = skAccount then
      OfBank := Item;
  Check(OfBank.TwinId <> 0, 'the bank tells of the check card');
  Decide(Store, OfBank, BookAs(OfBank, 'welfare'));
  var Entry := Store.EntryOf(InboxItems(Store, LedgerId, isBooked, '2026-10-26', '')[0].EntryId);
  Check((Entry.EntryDate = '2026-10-25') and (Entry.Evidence = evCard) and (Entry.Payment = pyCard) and (Entry.Vat = 800),
    'the entry is that of the card');
  Check(Length(Waiting(Store, LedgerId)) = 1, 'and the message is done with it');

  { written by hand before the statement came }
  var Fee := NewEntry(Store, LedgerId, '2026-10-29', 'fee', '세무법인 다라', 110000, pyTransfer);
  AddStatement(Store, Account, StatementOf(Cells(BankHeading + '2026-10-30|110,000|0|다라|이체'#10'2026-10-30|0|110,000|다라|이체')));
  for var Item in Waiting(Store, LedgerId) do
    if Item.Amount = 110000 then
      Check(if Item.Incoming then not Item.HasProposal and (SimilarEntry(Store, Item) = 0) else Item.Proposal.EntryId = Fee,
        'written by hand: only for the money that goes the same way');
  Check(Store.CheckFile = '', 'the file is sound');
end;

procedure TestAbroad;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('abroad', vtGeneral, LedgerId);
  AddMessages(Store, LedgerId, '[Web발신] 롯데카드(1234) 해외승인 홍*동 USD 12.34 10/03 09:15 AMAZON.COM', Received);
  AddStatement(Store, SourcesOf(Store, LedgerId)[0], StatementOf(Cells('이용일|카드번호|가맹점명|이용금액'#10'2026-10-04|1234|AMAZON.COM US|17,250')));
  var Items := Waiting(Store, LedgerId);
  Check((Items[0].Amount = 17250) and (Items[0].TwinId = Items[1].Id), 'the list has the won of a payment abroad');
  Decide(Store, Items[0], BookAs(Items[0], 'fee'));
  Check((Length(Waiting(Store, LedgerId)) = 0) and (Store.Number('SELECT SUM(amount + vat) FROM entry', []) = 17250), 'and it is booked with them');
end;

procedure TestRules;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('namerules', vtGeneral, LedgerId);
  var Rule := Default(TRule);
  Rule.LedgerId := LedgerId;
  Rule.SourceKind := AnySource;
  Refused('a rule for nothing', procedure
    begin
      SaveRule(Store, Rule);
    end);
  Rule.Pattern := '주 유소';
  Rule.Decision.Kind := ekExpense;
  Rule.Decision.AccountCode := 'vehicle';
  SaveRule(Store, Rule);
  var Longer := Rule;
  Longer.Id := 0;
  Longer.Pattern := '한강주유소';
  Longer.Decision := LeaveOut(erPrivate);
  SaveRule(Store, Longer);
  Check(Length(RulesOf(Store, LedgerId)) = 2, 'two rules');

  AddMessages(Store, LedgerId, CardText('10/01 10:00', '50,000', '남산주유소') + CardText('10/02 10:00', '60,000', '한강주유소 1호점'), Received);
  var Items := Waiting(Store, LedgerId);
  Check((Items[0].Proposal.AccountCode = 'vehicle') and (Items[0].Proposal.Evidence = evCard) and
    (Items[0].Proposal.PartnerName = '남산주유소'), 'a rule for a part of the name');
  Check(Items[1].Proposal.Excluded, 'the longer part goes first');
  Decide(Store, Items[0], BookAs(Items[0], 'supplies'));
  AddMessages(Store, LedgerId, CardText('10/03 10:00', '50,000', '남산주유소'), Received);
  Items := Waiting(Store, LedgerId);
  Check(Items[High(Items)].Proposal.AccountCode = 'supplies', 'what was decided for the whole name goes first');

  Rule.Decision.AccountCode := 'fee';
  SaveRule(Store, Rule);
  Check((Length(RulesOf(Store, LedgerId)) = 3) and (RulesOf(Store, LedgerId)[0].Decision.AccountCode = 'fee'), 'a rule is changed');
  Refused('a rule for what is of one payment', procedure
    begin
      var Cancelling := Longer;
      Cancelling.Decision := LeaveOut(erCancelled);
      SaveRule(Store, Cancelling);
    end);
  Check(Length(RulesOf(Store, LedgerId)) = 3, 'the refused one changed nothing');
  DeleteRule(Store, Longer.Id);
  Check(Length(RulesOf(Store, LedgerId)) = 2, 'a rule is deleted');
end;

procedure TestPeriods;
var
  LedgerId: Int64;
begin
  var First: string;
  var Last: string;
  PeriodDays(2028, 2, First, Last);
  Check((First = '2028-02-01') and (Last = '2028-02-29'), 'a month');
  PeriodDays(2026, 16, First, Last);
  Check((First = '2026-10-01') and (Last = '2026-12-31'), 'a quarter');
  PeriodDays(2026, 17, First, Last);
  Check((First = '2026-01-01') and (Last = '2026-06-30'), 'a half');
  PeriodDays(2026, 0, First, Last);
  Check((First = '2026-01-01') and (Last = '2026-12-31'), 'a year');
  for var I := 0 to High(PeriodNames) do
  begin
    PeriodDays(2026, I, First, Last);
    Check(PeriodHolding(First, Last) = I, 'the period of its days: ' + PeriodNames[I]);
  end;
  Check(PeriodHolding('2026-03-31', '2026-04-01') = 17, 'two quarters are a half');

  { told on both sides of the end of a month }
  var Store := autofree NewBook('periods', vtGeneral, LedgerId);
  AddMessages(Store, LedgerId, '[Web발신] 신한카드(1234)승인 홍*동 11,000원 10/31 23:50 별다방', Received);
  AddStatement(Store, SourcesOf(Store, LedgerId)[0], StatementOf(Cells(CardHeading + '2026-11-01|1234|별다방|11000|N||'#10)));
  var Items := InboxItems(Store, LedgerId, isWaiting, '2026-10-01', '2026-10-31');
  Check((Length(Items) = 1) and (Items[0].TwinId <> 0), 'the partner of another month is found');
end;

{ a year of a busy card, told by its messages and its list, and nothing decided yet }
procedure TestMany;
const
  PaymentCount = 1500;
var
  LedgerId: Int64;
begin
  var Store := autofree NewBook('many', vtGeneral, LedgerId);
  var Text := '';
  var List := CardHeading;
  for var I := 0 to PaymentCount - 1 do
  begin
    var Day := EncodeDate(2026, 1, 1) + I div 5;
    var Amount := IntToStr(1000 + (I * 7919) mod 90000);
    Text := Text + '[Web발신] 신한카드(1234)승인 홍*동 ' + Amount + '원 ' + FormatDateTime('mm"/"dd', Day) +
      Format(' %.2d:%.2d 가게%d'#10, [8 + I mod 12, I mod 60, I mod 40]);
    List := List + FormatDateTime('yyyy"-"mm"-"dd', Day) + '|1234|가게' + IntToStr(I mod 40) + '|' + Amount + '|N||'#10;
  end;
  AddMessages(Store, LedgerId, Text, Received);
  AddStatement(Store, SourcesOf(Store, LedgerId)[0], StatementOf(Cells(List)));
  var Started := GetTickCount64;
  var Items := Waiting(Store, LedgerId);
  var Found := GetTickCount64;
  InboxSheet(Store, Items, isWaiting);
  WriteLn(Length(Items), ' waiting: found in ', Found - Started, ' ms, shown in ', GetTickCount64 - Found, ' ms');
  var Twins := 0;
  for var Item in Items do
    if Item.TwinId <> 0 then
      Inc(Twins);
  { the partner of the last day of a month is of the next one }
  Check(Length(InboxItems(Store, LedgerId, isWaiting, '2026-02-01', '2026-02-28')) = 28 * 10, 'those of a month');
  Check((Length(Items) = PaymentCount * 2) and (Twins = PaymentCount * 2), 'each of many finds its partner: ' + IntToStr(Twins));
end;

procedure RunInboxTests(const AFolder: string; ACheck: TCheckProc; ARefused: TRefusedProc);
begin
  Folder := AFolder;
  Check := ACheck;
  Refused := ARefused;
  TestMessages;
  TestStatements;
  TestInbox;
  TestCancellations;
  TestAccounts;
  TestOldFile;
  TestMarkup;
  TestCardLists;
  TestLayouts;
  TestMatching;
  TestMatchedCancellations;
  TestBankMatching;
  TestAbroad;
  TestRules;
  TestPeriods;
  TestMany;
end;

end.
