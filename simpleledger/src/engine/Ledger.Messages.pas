unit Ledger.Messages;

{ The text messages a card company sends for each use of a card. No company publishes their format, so they are read by what
  they have in common: an amount in won, a day without its year, and the shop beside the day, under a label or under the
  amount. The unit knows neither files nor the store. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  TCardMessage = record
    Original: string;
    { '신한카드'; '' when the message does not say }
    Issuer: string;
    { the digits of the card that are shown: '1234', '1*2*' }
    Tail: string;
    CheckCard: Boolean;
    Cancelled: Boolean;
    UsedOn: string;
    { 'hh:nn'; '' unknown }
    UsedAt: string;
    { in won; 0 when it was paid in another currency }
    Amount: Int64;
    { 'USD 12.34' }
    ForeignSum: string;
    Shop: string;
  end;

{ one message; False when it is not about the use of a card. AReceivedOn gives the year the message leaves out: the last
  such day that is not after it }
function ParseCardMessage(const AText, AReceivedOn: string; out AMessage: TCardMessage): Boolean;

{ '신한카드' when the text has the name of a card company: '신한카드 1234', '(주)하나카드', 'KB카드출금'; '' none }
function CardCompanyIn(const AText: string; AAtStart: Boolean = False): string;

{ the names it may give, each once }
function CardCompanies: TArray<string>;

{ what was copied from a phone, a message in each piece }
function SplitMessages(const AText: string): TArray<string>;

implementation

{$REGION 'uses'}
uses
  System.Generics.Collections,
  System.RegularExpressions,
  Ledger.Types;
{$ENDREGION}

const
  WebMark = '\[(?:Web|국제|국외)발신\]';

  { longer names first: 카카오뱅크 before 뱅크, NH농협 before 농협 }
  Issuers: array[0..21, 0..1] of string = (('카카오뱅크', '카카오뱅크'), ('토스뱅크', '토스뱅크'), ('케이뱅크', '케이뱅크'),
    ('KB국민', 'KB국민카드'), ('국민', 'KB국민카드'), ('NH농협', 'NH농협카드'), ('농협', 'NH농협카드'), ('NH', 'NH농협카드'),
    ('신한', '신한카드'), ('삼성', '삼성카드'), ('현대', '현대카드'), ('롯데', '롯데카드'), ('하나', '하나카드'), ('우리', '우리카드'),
    ('BC', 'BC카드'), ('비씨', 'BC카드'), ('IBK', 'IBK기업은행 카드'), ('기업', 'IBK기업은행 카드'), ('씨티', '씨티카드'),
    ('수협', '수협카드'), ('신협', '신협카드'), ('KB', 'KB국민카드'));

function OneLine(const AText: string): string;
begin
  Result := Trim(TRegEx.Replace(AText, '\s+', ' '));
end;

function CardCompanyIn(const AText: string; AAtStart: Boolean): string;
begin
  var Plain := TRegEx.Replace(AText, '\s+', '');
  var Before := if AAtStart then '^(?:\(주\)|㈜|주식회사)?' else '';
  for var I := 0 to High(Issuers) do
    if TRegEx.IsMatch(Plain, Before + '(?:NH|KB|IBK)?' + Issuers[I, 0] + '(?:은행|SOL|BC|비씨)?(?:체크|신용)?카드') then
      Exit(Issuers[I, 1]);
  Result := '';
end;

function CardCompanies: TArray<string>;
begin
  Result := nil;
  for var I := 0 to High(Issuers) do
    if TArray.IndexOf<string>(Result, Issuers[I, 1]) < 0 then
      Result := Result + [Issuers[I, 1]];
  TArray.Sort<string>(Result);
end;

{ the company stands at the start, before the word for what happened }
procedure FindCard(const AText: string; var AMessage: TCardMessage);
begin
  var Head := AText;
  var Event := TRegEx.Match(AText, '승인|결제|사용(?!처)|취소');
  if Event.Success and (Event.Index > 1) then
    Head := Copy(AText, 1, Event.Index - 1);
  { some have the card on a line of its own }
  var Labelled := TRegEx.Match(AText, '카드\s*:?\s+([^\n]+)');
  for var Text in [Head, if Labelled.Success then Labelled.Groups[1].Value else ''] do
    for var I := 0 to High(Issuers) do
      if (AMessage.Issuer = '') and (Pos(Issuers[I, 0], Text) > 0) then
        AMessage.Issuer := Issuers[I, 1];

  var Digits := TRegEx.Match(Head, '\(([\d*]{3,4})\)|(?:카드|체크|신용)\s*([\d*]{4})(?![\d*,])');
  if Digits.Success then
    AMessage.Tail := if Digits.Groups[1].Value <> '' then Digits.Groups[1].Value else Digits.Groups[2].Value;
  AMessage.CheckCard := Pos('체크', Head) > 0;
end;

{ '10/28' in the year that makes it the last one not after AReceivedOn }
function DayWithYear(AMonth, ADay: Integer; const AReceivedOn: string; out AFound: string): Boolean;
begin
  { 29 February may be four years back, or eight }
  for var I := 0 to 8 do
    if TryParseDay(Format('%d-%d-%d', [YearOf(AReceivedOn) - I, AMonth, ADay]), AFound) and (AFound <= AReceivedOn) then
      Exit(True);
  Result := False;
end;

function CleanShop(const AText: string): string;
begin
  Result := OneLine(AText);
  { what some companies write after the name }
  Result := Trim(TRegEx.Replace(Result, '\s*(?:에서)?\s*(?:사용|승인|결제)(?:되었습니다|완료|됨)?\.?$', ''));
  { 'ㅇㅇ님' and the way of paying are not a shop }
  if TRegEx.IsMatch(Result, '^\S*\*\S*님?$|^\S{2,5}님$|^(?:일시불|할부|\d+개월)$|^[\d-]+$') then
    Result := '';
end;

function FindShop(const AText: string; AAmountEnd: Integer; const ADay: TMatch): string;
begin
  var Labelled := TRegEx.Match(AText, '(?:사용처|가맹점명?|이용처|사용가맹점)\s*:?\s*([^\n]+)');
  if Labelled.Success then
    Exit(CleanShop(Labelled.Groups[1].Value));

  Result := '';
  if ADay.Success then
    for var Line in Copy(AText, ADay.Index + ADay.Length, MaxInt).Split([#10]) do
    begin
      Result := CleanShop(Line);
      if Result <> '' then
        Exit;
    end;

  { no day, or nothing after it: the lines under the amount }
  if AAmountEnd > 0 then
    for var Line in Copy(AText, AAmountEnd, MaxInt).Split([#10]) do
    begin
      var Rest := TRegEx.Replace(Line, '^\s*\(?(?:일시불|할부|\d+\s*개월)\)?|\d{1,2}[/.]\d{1,2}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?', '');
      Result := CleanShop(Rest);
      if Result <> '' then
        Exit;
    end;
end;

function ParseCardMessage(const AText, AReceivedOn: string; out AMessage: TCardMessage): Boolean;
begin
  AMessage := Default(TCardMessage);
  AMessage.Original := Trim(AText.Replace(#13#10, #10).Replace(#13, #10));
  var Text := Trim(TRegEx.Replace(AMessage.Original, WebMark, ''));

  { money in, codes, bills and refusals are no use of a card }
  if TRegEx.IsMatch(Text, '인증번호|입금|\(광고\)|\[광고\]|결제\s*예정|출금\s*예정|청구|명세서|결제일|승인\s*(?:거절|불가|실패)|한도\s*초과') or
    not TRegEx.IsMatch(Text, '승인|결제|사용|취소') then
    Exit(False);
  AMessage.Cancelled := Pos('취소', Text) > 0;

  { the sum of the month and what is left stand beside the amount, and look like it }
  Text := TRegEx.Replace(Text, '(?:누적|잔액|한도|잔여|(?:이용|사용)\s*가능)\S{0,4}?\s*:?\s*-?[\d,]+\s*원?', '');
  FindCard(Text, AMessage);

  var AmountAt := 0;
  var AmountEnd := 0;
  var Won := TRegEx.Match(Text, '(\d[\d,]*)\s*원');
  if Won.Success and TryParseWon(Won.Groups[1].Value, AMessage.Amount) and (AMessage.Amount > 0) then
  begin
    AmountAt := Won.Index;
    AmountEnd := Won.Index + Won.Length;
  end
  else
  begin
    AMessage.Amount := 0;
    var Abroad := TRegEx.Match(Text, '\b([A-Z]{3})\s?(\d[\d,]*(?:\.\d+)?)|(\d[\d,]*(?:\.\d+)?)\s?(달러|엔|유로|위안|USD|JPY|EUR|CNY)');
    if not Abroad.Success then
      Exit(False);
    AMessage.ForeignSum := OneLine(Abroad.Value);
    AmountAt := Abroad.Index;
    AmountEnd := Abroad.Index + Abroad.Length;
  end;

  AMessage.UsedOn := AReceivedOn;
  { 'USD 12.34' has the look of a day }
  var Rest := Copy(Text, 1, AmountAt - 1) + StringOfChar(' ', AmountEnd - AmountAt) + Copy(Text, AmountEnd, MaxInt);
  var Day := TRegEx.Match(Rest, '(?<![\d/.,])(?:(20\d\d)[/.-])?(\d{1,2})[/.-](\d{1,2})(?![\d,]|\s*원)(?:일)?(?:\s*\(?[월화수목금토일]\)?)?(?:\s+(\d{1,2}:\d{2})(?::\d{2})?)?');
  if Day.Success then
  begin
    var Found := '';
    var Known: Boolean;
    if Day.Groups[1].Value <> '' then
      Known := TryParseDay(Day.Groups[1].Value + '-' + Day.Groups[2].Value + '-' + Day.Groups[3].Value, Found)
    else
      Known := DayWithYear(StrToInt(Day.Groups[2].Value), StrToInt(Day.Groups[3].Value), AReceivedOn, Found);
    if not Known then
      Exit(False);
    AMessage.UsedOn := Found;
    if Day.Groups.Count > 4 then
      AMessage.UsedAt := Day.Groups[4].Value;
    if Length(AMessage.UsedAt) = 4 then
      AMessage.UsedAt := '0' + AMessage.UsedAt;
  end;

  AMessage.Shop := FindShop(Text, AmountEnd, Day);
  Result := True;
end;

function SplitMessages(const AText: string): TArray<string>;
begin
  Result := nil;
  var Text := AText.Replace(#13#10, #10).Replace(#13, #10);
  var Marked := TRegEx.Replace(Text, '(' + WebMark + ')', #1'$1');
  { without the marks an empty line parts them }
  if Pos(#1, Marked) = 0 then
    Marked := TRegEx.Replace(Text, '\n[ \t]*\n', #1);
  for var Piece in Marked.Split([#1]) do
  begin
    { a message on each line, or one on several }
    var Lines: TArray<string> := nil;
    var Whole := True;
    for var Line in Piece.Split([#10]) do
      if Trim(Line) <> '' then
      begin
        Lines := Lines + [Trim(Line)];
        Whole := Whole and TRegEx.IsMatch(Line, '승인|결제|사용|취소') and TRegEx.IsMatch(Line, '\d\s*원|\d{1,2}/\d{1,2}');
      end;
    if Length(Lines) = 0 then
      Continue;
    if Whole then
      Result := Result + Lines
    else
      Result := Result + [string.Join(#10, Lines)];
  end;
end;

end.
