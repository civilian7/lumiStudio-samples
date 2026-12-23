unit Ledger.Statements;

{ The list of dealings a bank or a card company gives as a file. Each has its own columns; they are found by their headings,
  not by the company, or told by the user. The balances of a bank say whether a line is missing. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  TCells = TArray<TArray<string>>;

  { the numbers of these are in the file: new ones go at the end }
  TField = (sfDay, sfTime, sfOut, sfIn, sfAmount, sfBalance, sfCounterpart, sfNote, sfCardNo, sfForeign, sfCancelled, sfRegNo,
    sfVat, sfApproval);
  { from 0; -1 there is none }
  TColumns = array[TField] of Integer;

  { where the parts of a dealing are in a table }
  TLayout = record
    { of a card company; otherwise of a bank }
    OfCard: Boolean;
    { from 0; -1 the table has no headings }
    HeadingRow: Integer;
    Columns: TColumns;
  end;

  TStatementLine = record
    UsedOn: string;
    { 'hh:nn:ss' or 'hh:nn'; '' unknown }
    UsedAt: string;
    MoneyIn: Int64;
    { of a card: what was paid, or what is given back when it is Cancelled; 0 only known in another currency }
    MoneyOut: Int64;
    Balance: Int64;
    Counterpart: string;
    { what kind of dealing the bank calls it }
    Note: string;
    { the balance does not follow from the line before it in time }
    Broken: Boolean;
    Cancelled: Boolean;
    { the digits of the card that are shown at its end: '1234', '000*' }
    CardNo: string;
    ForeignSum: string;
    { ten digits; '' unknown }
    RegNo: string;
    { Unknown when the file does not say }
    Vat: Int64;
  end;

  TStatement = record
    OfCard: Boolean;
    { the oldest first }
    Lines: TArray<TStatementLine>;
    HasBalance: Boolean;
    { the digits of the account when the file says them }
    AccountNo: string;
    { the card company when the file or its name says it }
    Issuer: string;
    { lines under the headings that are no dealings: sums, notes }
    LeftOut: Integer;
    BrokenCount: Integer;
  end;

const
  BankFields = [sfDay, sfTime, sfOut, sfIn, sfAmount, sfBalance, sfCounterpart, sfNote];
  CardFields = [sfDay, sfTime, sfAmount, sfCounterpart, sfCardNo, sfForeign, sfCancelled, sfRegNo, sfVat, sfApproval];

{ the first sheet or the tables of a file, by what is in it: banks give files a wrong extension }
function ReadTable(const AFileName: string): TCells;
{ False when no line has the headings of a bank or a card company }
function FindLayout(const ACells: TCells; out ALayout: TLayout): Boolean;
{ what the headings of a line tell }
function LayoutOf(const ACells: TCells; AHeadingRow: Integer; AOfCard: Boolean): TLayout;
{ equal for the tables that have the same headings in that line; '' none }
function HeadingKey(const ACells: TCells; ARow: Integer): string;
function StatementWith(const ACells: TCells; const ALayout: TLayout): TStatement;
{ with the layout its headings tell }
function StatementOf(const ACells: TCells): TStatement;
function ReadStatement(const AFileName: string): TStatement;

function ReadCsv(const ABytes: TBytes): TCells;
{ the rows of all tables of a web page, or of an Excel file of 2003 in XML }
function ReadMarkup(const ABytes: TBytes): TCells;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.NetEncoding,
  System.Csv,
  Data.Excel.Xls.Book,
  Ledger.Types,
  Ledger.Exchange,
  Ledger.Messages;
{$ENDREGION}

const
  HeadingRows = 30;
  { without blanks, '(원)' and marks. For the counterpart the better names come first }
  BankHeadings: array[TField] of string = (
    '거래일시|거래일자|거래일|거래날짜|일시|일자|날짜',
    '거래시간|거래시각|시간|시각',
    '출금액|출금금액|출금|지급액|지급금액|지급|찾으신금액',
    '입금액|입금금액|입금|맡기신금액',
    '거래금액|금액',
    '거래후잔액|잔액|거래후잔고|잔고',
    '의뢰인수취인|거래기록사항|기재내용|상대계좌예금주명|보낸분받는분|내용|적요1|비고',
    '적요|거래종류|거래내용|거래구분|구분', '', '', '', '', '', '');
  { a bill has the whole sum and the part due this month: the whole sum is wanted }
  CardHeadings: array[TField] of string = (
    '이용일시|이용일자|이용일|승인일시|승인일자|승인일|사용일시|사용일자|사용일|거래일시|거래일자|거래일|매출일자|매출일|일시|일자|날짜',
    '이용시간|이용시각|승인시간|승인시각|거래시간|거래시각|사용시간|시간|시각',
    '', '',
    '국내이용금액|이용금액|승인금액|사용금액|거래금액|거래금액원화|매출금액|원화금액|이용총액|금액|결제금액|청구금액',
    '',
    '가맹점명|이용가맹점명|이용가맹점|이용하신곳|가맹점|이용처|사용처|가맹점사용처|매입가맹점|이용가맹점은행명|상호명|상호',
    '',
    '카드번호|이용카드번호|이용카드|이용카드명|카드명',
    '해외이용금액|해외이용금액$|현지이용금액|현지금액|외화금액|해외사용금액',
    '취소금액|승인취소금액|매입취소금액',
    '가맹점사업자번호|가맹점사업자등록번호|사업자번호|사업자등록번호',
    '부가세|부가가치세|부가세액|세액',
    '승인번호');
  { any of them may tell of a cancellation }
  StatusHeadings = '|취소여부|승인취소여부|승인취소|취소구분|승인구분|매출구분|매입구분|처리상태|승인상태|매입상태|상태|거래구분|구분|';

function PlainHeading(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '\((?:원|KRW)\)|[\s\x{3000}/·._:()]', '');
end;

function FindColumn(const ARow: TArray<string>; const ANames: string; AExcept: Integer = -1): Integer;
begin
  if ANames <> '' then
    for var Name in ANames.Split(['|']) do
      for var I := 0 to High(ARow) do
        if (I <> AExcept) and (PlainHeading(ARow[I]) = Name) then
          Exit(I);
  Result := -1;
end;

function LayoutOf(const ACells: TCells; AHeadingRow: Integer; AOfCard: Boolean): TLayout;
begin
  Result.OfCard := AOfCard;
  Result.HeadingRow := AHeadingRow;
  var Headings: TArray<string> := if (AHeadingRow >= 0) and (AHeadingRow <= High(ACells)) then ACells[AHeadingRow] else nil;
  for var Field := Low(TField) to High(TField) do
    Result.Columns[Field] := FindColumn(Headings, if AOfCard then CardHeadings[Field] else BankHeadings[Field]);
  { the same word is the name of the other side at one bank and the kind of dealing at another }
  if not AOfCard and (Result.Columns[sfCounterpart] < 0) then
  begin
    Result.Columns[sfCounterpart] := Result.Columns[sfNote];
    Result.Columns[sfNote] := FindColumn(Headings, BankHeadings[sfNote], Result.Columns[sfCounterpart]);
  end;
end;

function FindLayout(const ACells: TCells; out ALayout: TLayout): Boolean;
begin
  for var I := 0 to High(ACells) do
  begin
    if I >= HeadingRows then
      Break;
    ALayout := LayoutOf(ACells, I, False);
    var Columns := ALayout.Columns;
    if (Columns[sfDay] >= 0) and (Columns[sfOut] >= 0) and (Columns[sfIn] >= 0) then
      Exit(True);
    { a shop is only in the list of a card }
    var Card := LayoutOf(ACells, I, True);
    if (Card.Columns[sfDay] >= 0) and (Card.Columns[sfAmount] >= 0) and (Card.Columns[sfCounterpart] >= 0) and
      (Columns[sfBalance] < 0) then
    begin
      ALayout := Card;
      Exit(True);
    end;
    if (Columns[sfDay] >= 0) and (Columns[sfAmount] >= 0) then
      Exit(True);
  end;
  ALayout := LayoutOf(ACells, -1, False);
  Result := False;
end;

function HeadingKey(const ACells: TCells; ARow: Integer): string;
begin
  Result := '';
  if (ARow < 0) or (ARow > High(ACells)) then
    Exit;
  var Names: TArray<string> := nil;
  for var Cell in ACells[ARow] do
    Names := Names + [PlainHeading(Cell)];
  Result := string.Join('|', Names).TrimRight(['|']);
end;

function CellOf(const ARow: TArray<string>; AColumn: Integer): string;
begin
  Result := if (AColumn >= 0) and (AColumn <= High(ARow)) then
    Trim(TRegEx.Replace(ARow[AColumn], '[\s\x{3000}]+', ' ')) else '';
end;

{ '1,000', '1000.00', '+1,000', '' and '-' }
function MoneyOf(const AText: string): Int64;
begin
  Result := 0;
  var Plain := TRegEx.Replace(AText, '\.0+$|^\+|[₩\\]', '');
  if (Plain <> '') and (Plain <> '-') and not TryParseWon(Plain, Result) then
    raise ELedgerError.Create('금액을 읽을 수 없습니다: ' + AText);
end;

{ '2023-11-15 [02:11:15]', '2020.03.03 (15:36:43)', '26.01.05', '20260105', '20260105123000' }
function ReadDay(const AText, ATime: string; out ADay, AAt: string): Boolean;
begin
  ADay := '';
  AAt := '';
  var Found := TRegEx.Match(AText, '^\D{0,2}(\d{4}|\d{2})[-./년]\s*(\d{1,2})[-./월]\s*(\d{1,2})(?!\d)(.*)$');
  if not Found.Success then
    Found := TRegEx.Match(AText, '^(\d{4})(\d{2})(\d{2})(.*)$');
  var Century := if Found.Success and (Length(Found.Groups[1].Value) = 2) then '20' else '';
  if not Found.Success or not TryParseDay(Century + Found.Groups[1].Value + '-' + Found.Groups[2].Value + '-' + Found.Groups[3].Value,
    ADay) then
    Exit(False);
  var Rest := if ATime <> '' then ATime else Found.Groups[4].Value;
  var Clock := TRegEx.Match(Rest, '(\d{1,2}):(\d{2})(?::(\d{2}))?');
  if not Clock.Success then
    Clock := TRegEx.Match(Trim(Rest), '^(\d{2})(\d{2})(\d{2})$');
  if Clock.Success then
  begin
    AAt := Format('%.2d', [StrToInt(Clock.Groups[1].Value)]) + ':' + Clock.Groups[2].Value;
    if (Clock.Groups.Count > 3) and (Clock.Groups[3].Value <> '') then
      AAt := AAt + ':' + Clock.Groups[3].Value;
  end;
  Result := True;
end;

function IsBlankRow(const ARow: TArray<string>): Boolean;
begin
  for var Cell in ARow do
    if Trim(Cell) <> '' then
      Exit(False);
  Result := True;
end;

{ how many lines follow from the one before, read from the first or from the last }
function Following(const ALines: TArray<TStatementLine>; ANewestFirst: Boolean): Integer;
begin
  Result := 0;
  for var I := 1 to High(ALines) do
  begin
    var Older := ALines[if ANewestFirst then I else I - 1];
    var Newer := ALines[if ANewestFirst then I - 1 else I];
    if Older.Balance + Newer.MoneyIn - Newer.MoneyOut = Newer.Balance then
      Inc(Result);
  end;
end;

procedure PutOldestFirst(var AStatement: TStatement);
begin
  var Last := High(AStatement.Lines);
  if Last < 1 then
    Exit;
  var First := AStatement.Lines[0].UsedOn + ' ' + AStatement.Lines[0].UsedAt;
  var Final := AStatement.Lines[Last].UsedOn + ' ' + AStatement.Lines[Last].UsedAt;
  { within one day without a clock only the balances tell }
  var NewestFirst := if First <> Final then First > Final
    else AStatement.HasBalance and (Following(AStatement.Lines, True) > Following(AStatement.Lines, False));
  if NewestFirst then
    for var I := 0 to Last div 2 do
    begin
      var Line := AStatement.Lines[I];
      AStatement.Lines[I] := AStatement.Lines[Last - I];
      AStatement.Lines[Last - I] := Line;
    end;
end;

{ '1234-****-****-5678', '본인000*', '9410-XXXX-XXXX-895'; a name without digits tells nothing }
function CardEnding(const AText: string): string;
begin
  var Found := TRegEx.Match(AText.Replace('X', '*').Replace('x', '*'), '([\d*]{3,4})\D*$');
  Result := if Found.Success and (DigitsOf(Found.Groups[1].Value) <> '') then Found.Groups[1].Value else '';
end;

{ the word of a line for whether it stands, wherever the company puts it }
function StatusOf(const AHeadings, ARow: TArray<string>): string;
begin
  Result := '';
  for var I := 0 to High(AHeadings) do
  begin
    var Heading := PlainHeading(AHeadings[I]);
    if (Heading = '') or (Pos('|' + Heading + '|', StatusHeadings) = 0) then
      Continue;
    var Text := CellOf(ARow, I);
    if (Pos('취소', Heading) > 0) and TRegEx.IsMatch(Text, '^(?i:y|yes|예|o)$') then
      Text := '취소';
    Result := Result + ' ' + Text;
  end;
end;

{ one or two lines of a row: a payment and what was given back of it may stand in one }
procedure AddCardLines(const ARow, AHeadings: TArray<string>; const AColumns: TColumns; ALine: TStatementLine;
  var AStatement: TStatement);
begin
  var Status := StatusOf(AHeadings, ARow);
  var Amount := MoneyOf(CellOf(ARow, AColumns[sfAmount]));
  var GivenBack := Abs(MoneyOf(CellOf(ARow, AColumns[sfCancelled])));
  ALine.ForeignSum := CellOf(ARow, AColumns[sfForeign]);
  if TRegEx.IsMatch(ALine.ForeignSum, '^[-0.,\s]*$') then
    ALine.ForeignSum := '';
  if (Pos('거절', Status) > 0) or ((Amount = 0) and (GivenBack = 0) and (ALine.ForeignSum = '')) then
  begin
    Inc(AStatement.LeftOut);
    Exit;
  end;

  ALine.CardNo := CardEnding(CellOf(ARow, AColumns[sfCardNo]));
  ALine.Counterpart := CellOf(ARow, AColumns[sfCounterpart]);
  var Approval := CellOf(ARow, AColumns[sfApproval]);
  if Approval <> '' then
    ALine.Note := '승인번호 ' + Approval;
  ALine.RegNo := DigitsOf(CellOf(ARow, AColumns[sfRegNo]));
  if Length(ALine.RegNo) <> 10 then
    ALine.RegNo := '';
  var VatText := CellOf(ARow, AColumns[sfVat]);
  ALine.Vat := if VatText = '' then Unknown else Abs(MoneyOf(VatText));
  ALine.MoneyOut := Abs(Amount);

  if (GivenBack <> 0) and (Amount > 0) then
  begin
    AStatement.Lines := AStatement.Lines + [ALine];
    if GivenBack <> Amount then
      ALine.Vat := Unknown;
    ALine.MoneyOut := GivenBack;
    ALine.Cancelled := True;
  end
  else
  begin
    ALine.Cancelled := (Amount < 0) or TRegEx.IsMatch(Status, '취소|환불|반품');
    if Amount = 0 then
      ALine.MoneyOut := GivenBack;
  end;
  AStatement.Lines := AStatement.Lines + [ALine];
end;

{ False: the row is no dealing }
function AddBankLine(const ARow, AHeadings: TArray<string>; const AColumns: TColumns; ALine: TStatementLine;
  var AStatement: TStatement): Boolean;
begin
  if (AColumns[sfOut] >= 0) and (AColumns[sfIn] >= 0) then
  begin
    ALine.MoneyOut := Abs(MoneyOf(CellOf(ARow, AColumns[sfOut])));
    ALine.MoneyIn := Abs(MoneyOf(CellOf(ARow, AColumns[sfIn])));
  end
  else
  begin
    { one column of amounts: the sign says which way, or the kind of dealing }
    var Amount := MoneyOf(CellOf(ARow, AColumns[sfAmount]));
    if (Amount < 0) or TRegEx.IsMatch(CellOf(ARow, FindColumn(AHeadings, '구분|거래구분|입출금구분')), '출금|지급') then
      ALine.MoneyOut := Abs(Amount)
    else
      ALine.MoneyIn := Amount;
  end;
  ALine.Balance := MoneyOf(CellOf(ARow, AColumns[sfBalance]));
  { a line with both has their difference }
  Result := ALine.MoneyIn <> ALine.MoneyOut;
  if not Result then
    Exit;

  ALine.Counterpart := CellOf(ARow, AColumns[sfCounterpart]);
  ALine.Note := CellOf(ARow, AColumns[sfNote]);
  { the other side is in both columns: another one has the kind }
  if (ALine.Note = ALine.Counterpart) and (ALine.Note <> '') then
    ALine.Note := CellOf(ARow, FindColumn(AHeadings, '구분|거래구분'));
  if ALine.Counterpart = '' then
    ALine.Counterpart := ALine.Note;
  AStatement.Lines := AStatement.Lines + [ALine];
end;

function StatementWith(const ACells: TCells; const ALayout: TLayout): TStatement;
begin
  Result := Default(TStatement);
  Result.OfCard := ALayout.OfCard;
  var Columns := ALayout.Columns;
  if Columns[sfDay] < 0 then
    raise ELedgerError.Create('거래일자 열을 고르십시오.');
  if (Columns[sfAmount] < 0) and (ALayout.OfCard or (Columns[sfOut] < 0) or (Columns[sfIn] < 0)) then
    raise ELedgerError.Create(if ALayout.OfCard then '이용금액 열을 고르십시오.' else '출금액과 입금액, 또는 거래금액 열을 고르십시오.');
  Result.HasBalance := not ALayout.OfCard and (Columns[sfBalance] >= 0);

  for var I := 0 to ALayout.HeadingRow - 1 do
  begin
    var Text := string.Join(' ', ACells[I]);
    var Account := TRegEx.Match(Text, '(?:계좌번호|조회계좌)\s*:?\s*([\d-]{8,})');
    if Account.Success and (Result.AccountNo = '') then
      Result.AccountNo := DigitsOf(Account.Groups[1].Value);
    if Result.Issuer = '' then
      Result.Issuer := CardCompanyIn(Text);
  end;

  var Headings: TArray<string> := if ALayout.HeadingRow >= 0 then ACells[ALayout.HeadingRow] else nil;
  for var I := ALayout.HeadingRow + 1 to High(ACells) do
  begin
    var Row := ACells[I];
    if IsBlankRow(Row) then
      Continue;
    var Line := Default(TStatementLine);
    Line.Vat := Unknown;
    if not ReadDay(CellOf(Row, Columns[sfDay]), CellOf(Row, Columns[sfTime]), Line.UsedOn, Line.UsedAt) then
    begin
      Inc(Result.LeftOut);
      Continue;
    end;
    try
      if ALayout.OfCard then
        AddCardLines(Row, Headings, Columns, Line, Result)
      else if not AddBankLine(Row, Headings, Columns, Line, Result) then
        Inc(Result.LeftOut);
    except
      on E: ELedgerError do
        raise ELedgerError.Create(IntToStr(I + 1) + '번째 줄의 ' + E.Message);
    end;
  end;

  { a column of nothing but zeros does not say that there is no tax }
  var HasVat := False;
  for var Line in Result.Lines do
    HasVat := HasVat or (Line.Vat > 0);
  if not HasVat then
    for var I := 0 to High(Result.Lines) do
      Result.Lines[I].Vat := Unknown;

  PutOldestFirst(Result);
  if Result.HasBalance then
    for var I := 1 to High(Result.Lines) do
    begin
      var Line := Result.Lines[I];
      if Result.Lines[I - 1].Balance + Line.MoneyIn - Line.MoneyOut <> Line.Balance then
      begin
        Result.Lines[I].Broken := True;
        Inc(Result.BrokenCount);
      end;
    end;
end;

function StatementOf(const ACells: TCells): TStatement;
begin
  if not FindLayout(ACells, var Layout) then
    raise ELedgerError.Create('거래내역의 제목 줄을 찾지 못했습니다. 거래일자와 금액 열이 있어야 합니다.');
  Result := StatementWith(ACells, Layout);
end;

{ is it UTF-8? Korean text in code page 949 hardly ever looks like it }
function IsUtf8(const ABytes: TBytes): Boolean;
begin
  var More := 0;
  for var Value in ABytes do
    if More > 0 then
    begin
      if Value and $C0 <> $80 then
        Exit(False);
      Dec(More);
    end
    else if Value >= $80 then
      if (Value >= $C2) and (Value <= $DF) then
        More := 1
      else if Value and $F0 = $E0 then
        More := 2
      else if (Value >= $F0) and (Value <= $F4) then
        More := 3
      else
        Exit(False);
  Result := More = 0;
end;

{ by its mark, then by what it says of itself, then by what it looks like }
function TextOf(const ABytes: TBytes; const ACharset: string = ''): string;
begin
  if (Length(ABytes) >= 2) and (ABytes[0] = $FF) and (ABytes[1] = $FE) then
    Result := TEncoding.Unicode.GetString(ABytes, 2, Length(ABytes) - 2)
  else if (Length(ABytes) >= 3) and (ABytes[0] = $EF) and (ABytes[1] = $BB) and (ABytes[2] = $BF) then
    Result := TEncoding.UTF8.GetString(ABytes, 3, Length(ABytes) - 3)
  else if IsUtf8(ABytes) then
    Result := TEncoding.UTF8.GetString(ABytes)
  else
  begin
    var Korean := autofree TEncoding.GetEncoding(949);
    Result := Korean.GetString(ABytes);
  end;
end;

function ReadCsv(const ABytes: TBytes): TCells;
begin
  var Text := TextOf(ABytes);
  { a tab in the headings settles it; amounts have commas }
  var Options := TCsvOptions.Default;
  for var Line in Text.Split([#10]) do
    if TRegEx.IsMatch(Line, '거래|이용|승인') and (Length(Line.Split([#9])) > 3) then
    begin
      Options.Delimiter := #9;
      Break;
    end;
  Result := TCsv.ReadAll(Text, Options);
end;

function AttributeOf(const ATag, AName: string): Integer;
begin
  var Found := TRegEx.Match(ATag, '(?i)\b' + AName + '\s*=\s*["'']?(\d{1,4})');
  Result := if Found.Success then StrToInt(Found.Groups[1].Value) else 0;
end;

function ReadMarkup(const ABytes: TBytes): TCells;
begin
  var Rows: TCells := nil;
  var Text := TRegEx.Replace(TextOf(ABytes), '(?is)<!--.*?-->|<(script|style)\b.*?</\1\s*>', '');
  var InCell := False;
  var Row: TArray<string> := nil;
  { how many more rows a cell above reaches down into each column }
  var Reaching: TArray<Integer> := nil;
  var InRow := False;
  var Position := 1;

  var EndRow := procedure
    begin
      if InRow then
        Rows := Rows + [Row];
      InRow := False;
      InCell := False;
      Row := nil;
    end;
  { the next free column gets a blank cell }
  var SkipReached := procedure
    begin
      while (Length(Row) <= High(Reaching)) and (Reaching[Length(Row)] > 0) do
      begin
        Dec(Reaching[Length(Row)]);
        Row := Row + [''];
      end;
    end;

  for var Tag in TRegEx.Matches(Text, '<(/?)(?:\w+:)?(\w+)([^>]*)>') do
  begin
    if InCell then
      Row[High(Row)] := Row[High(Row)] + Copy(Text, Position, Tag.Index - Position);
    Position := Tag.Index + Tag.Length;
    var Closing := Tag.Groups[1].Value <> '';
    var Name := LowerCase(Tag.Groups[2].Value);
    if Name = 'table' then
    begin
      EndRow();
      Reaching := nil;
    end
    else if (Name = 'tr') or (Name = 'row') then
    begin
      EndRow();
      InRow := not Closing and not Tag.Groups[3].Value.EndsWith('/');
    end
    else if (Name = 'td') or (Name = 'th') or (Name = 'cell') then
    begin
      InCell := False;
      if Closing or not InRow then
        Continue;
      SkipReached();
      { a workbook in XML leaves blank cells out and numbers the next }
      var Number := AttributeOf(Tag.Groups[3].Value, 'Index');
      while (Name = 'cell') and (Length(Row) < Number - 1) and (Number <= 256) do
        Row := Row + [''];
      var Down := AttributeOf(Tag.Groups[3].Value, 'rowspan') - 1;
      var Across := AttributeOf(Tag.Groups[3].Value, 'colspan');
      if Across > 256 then
        Across := 256;
      var First := Length(Row);
      Row := Row + [''];
      { its text goes into the first of them }
      for var I := 2 to Across do
        Row := Row + [''];
      if Down > 0 then
      begin
        while Length(Reaching) < Length(Row) do
          Reaching := Reaching + [0];
        for var I := First to High(Row) do
          Reaching[I] := Down;
      end;
      InCell := (Across < 2) and not Tag.Groups[3].Value.EndsWith('/');
      if Across >= 2 then
      begin
        { up to the end of the cell }
        var Close := TRegEx.Match(Copy(Text, Position, MaxInt), '(?i)</(?:td|th)\s*>|<(?:td|th|tr|/tr|/table)\b');
        Row[First] := if Close.Success then Copy(Text, Position, Close.Index - 1) else '';
      end;
    end
    else if InCell and ((Name = 'br') or (Name = 'p') or (Name = 'div')) then
      Row[High(Row)] := Row[High(Row)] + ' ';
  end;
  EndRow();

  for var I := 0 to High(Rows) do
    for var J := 0 to High(Rows[I]) do
      Rows[I][J] := Trim(TRegEx.Replace(TNetEncoding.HTML.Decode(TRegEx.Replace(Rows[I][J], '<[^>]*>', ' ')),
        '[\s\x{A0}]+', ' '));
  Result := Rows;
end;

{ the first sheet of a workbook from before 2007 }
function ReadOldWorkbook(const AFileName: string): TCells;
begin
  Result := nil;
  try
    var Book := autofree TXlsBook.Open(AFileName);
    for var I := 0 to Book.SheetCount - 1 do
    begin
      var Sheet := Book.Sheet(I);
      if not Sheet.IsWorksheet then
        Continue;
      SetLength(Result, Sheet.MaxRow);
      for var J := 1 to Sheet.MaxRow do
      begin
        SetLength(Result[J - 1], Sheet.MaxCol);
        for var K := 1 to Sheet.MaxCol do
          Result[J - 1][K - 1] := Sheet.CellText(J, K);
      end;
      Exit;
    end;
  except
    on EXlsEncrypted do
      raise ELedgerError.Create('암호가 걸린 엑셀 파일입니다. 엑셀에서 열어 암호 없이 저장한 뒤 다시 여십시오.');
    on E: EXlsError do
      raise ELedgerError.Create('엑셀 파일을 읽지 못했습니다. 엑셀에서 열어 .xlsx로 저장한 뒤 다시 여십시오. ' + E.Message);
  end;
  raise ELedgerError.Create('시트가 없는 파일입니다.');
end;

function ReadTable(const AFileName: string): TCells;
begin
  var Bytes: TBytes;
  try
    Bytes := TFile.ReadAllBytes(AFileName);
  except
    on E: Exception do
      raise ELedgerError.Create('파일을 읽지 못했습니다. 엑셀에서 열려 있으면 닫으십시오. ' + E.Message);
  end;
  if Length(Bytes) < 4 then
    raise ELedgerError.Create('빈 파일입니다.');

  if (Bytes[0] = $50) and (Bytes[1] = $4B) then
    Result := ReadWorkbook(AFileName)
  else if (Bytes[0] = $D0) and (Bytes[1] = $CF) then
    Result := ReadOldWorkbook(AFileName)
  else
  begin
    var Start := TextOf(Copy(Bytes, 0, 4000));
    Result := if TRegEx.IsMatch(Start, '(?i)<(?:!doctype|html|table|meta|\?mso-application|(?:\w+:)?workbook)\b') then
      ReadMarkup(Bytes) else ReadCsv(Bytes);
  end;
end;

function ReadStatement(const AFileName: string): TStatement;
begin
  Result := StatementOf(ReadTable(AFileName));
  if Length(Result.Lines) = 0 then
    raise ELedgerError.Create('파일에 거래가 없습니다.');
end;

end.
