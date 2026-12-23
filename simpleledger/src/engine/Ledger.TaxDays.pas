unit Ledger.TaxDays;

{ The calendar the National Tax Service publishes each January as a CSV file (data.go.kr, 15101035): taken in as it is,
  and what of it concerns a business. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Statements;
{$ENDREGION}

type
  TTaxDay = record
    Day: string;
    { the service's own words }
    Caption: string;
    Period: string;
  end;

  { the income tax kept from wages is handed in; stored as a number }
  TWithholding = (whNone, whMonthly, whHalfYearly);

  TTaxDayKind = (tkOther, tkVat, tkExempt, tkIncomeTax, tkWithholding, tkWithholdingHalf, tkPayments);

const
  WithholdingNames: array[TWithholding] of string = ('신고하지 않음', '매달', '반기마다');
  TaxDaysPage = 'https://www.data.go.kr/data/15101035/fileData.do';

{ in the order of the days }
function TaxDaysOf(AStore: TLedgerStore): TArray<TTaxDay>;
{ those of the days the file covers are replaced; how many it had }
function ImportTaxDays(AStore: TLedgerStore; const AFileName: string): Integer;

function WithholdingOf(AStore: TLedgerStore; ABusinessId: Int64): TWithholding;
procedure SaveWithholding(AStore: TLedgerStore; ABusinessId: Int64; AWithholding: TWithholding);

function KindOf(const ATaxDay: TTaxDay): TTaxDayKind;
{ those that concern a business }
function TaxDaysFor(const ATaxDays: TArray<TTaxDay>; AVatType: TVatType; AWithholding: TWithholding): TArray<TTaxDay>;
{ when the service says a return is due that is by law on ADay, or '' }
function PublishedDay(const ATaxDays: TArray<TTaxDay>; AKind: TTaxDayKind; const ADay: string): string;
{ whose payments a statement of payments is about: '일용' }
function PaymentsOf(const ATaxDay: TTaxDay): string;

implementation

function TaxDaysOf(AStore: TLedgerStore): TArray<TTaxDay>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT day, caption, period FROM tax_day ORDER BY day, id', []);
  while not Query.Eof do
  begin
    var TaxDay: TTaxDay;
    TaxDay.Day := Query.Fields[0].AsString;
    TaxDay.Caption := Query.Fields[1].AsString;
    TaxDay.Period := Query.Fields[2].AsString;
    Result := Result + [TaxDay];
    Query.Next;
  end;
end;

function ReadTaxDays(const AFileName: string): TArray<TTaxDay>;
begin
  Result := nil;
  var CaptionAt := -1;
  var PeriodAt := -1;
  var DayAt := -1;
  for var Row in ReadTable(AFileName) do
  begin
    if DayAt < 0 then
    begin
      for var I := 0 to High(Row) do
      begin
        var Heading := Trim(Row[I]);
        if Heading = '세무내용' then
          CaptionAt := I
        else if Heading = '비고' then
          PeriodAt := I
        else if Heading.StartsWith('세무일정') then
          DayAt := I;
      end;
      if CaptionAt < 0 then
        DayAt := -1;
      Continue;
    end;
    if (CaptionAt > High(Row)) or (DayAt > High(Row)) or (Trim(Row[CaptionAt]) = '') then
      Continue;
    var TaxDay: TTaxDay;
    TaxDay.Caption := Trim(Row[CaptionAt]);
    TaxDay.Period := if (PeriodAt >= 0) and (PeriodAt <= High(Row)) then Trim(Row[PeriodAt]) else '';
    if not TryParseDay(Row[DayAt], TaxDay.Day) then
      raise ELedgerError.Create('"' + TaxDay.Caption + '"의 날짜를 읽을 수 없습니다: ' + Row[DayAt]);
    Result := Result + [TaxDay];
  end;
  if Length(Result) = 0 then
    raise ELedgerError.Create('국세청 세무일정 파일이 아닙니다.');
end;

function ImportTaxDays(AStore: TLedgerStore; const AFileName: string): Integer;
begin
  var TaxDays := ReadTaxDays(AFileName);
  var First := TaxDays[0].Day;
  var Last := First;
  for var TaxDay in TaxDays do
  begin
    if TaxDay.Day < First then
      First := TaxDay.Day;
    if TaxDay.Day > Last then
      Last := TaxDay.Day;
  end;
  AStore.Atomic(procedure
    begin
      AStore.Exec('DELETE FROM tax_day WHERE day BETWEEN :first AND :last', ['first', First, 'last', Last]);
      for var TaxDay in TaxDays do
        AStore.Exec('INSERT INTO tax_day (day, caption, period) VALUES (:day, :caption, :period)',
          ['day', TaxDay.Day, 'caption', TaxDay.Caption, 'period', TaxDay.Period]);
    end);
  Result := Length(TaxDays);
end;

function WithholdingOf(AStore: TLedgerStore; ABusinessId: Int64): TWithholding;
begin
  Result := TWithholding(AStore.Number('SELECT withholding FROM business WHERE id = :id', ['id', ABusinessId]));
end;

procedure SaveWithholding(AStore: TLedgerStore; ABusinessId: Int64; AWithholding: TWithholding);
begin
  AStore.Exec('UPDATE business SET withholding = :withholding WHERE id = :id',
    ['withholding', Ord(AWithholding), 'id', ABusinessId]);
end;

function KindOf(const ATaxDay: TTaxDay): TTaxDayKind;
begin
  var Caption := ATaxDay.Caption;
  { before the VAT, whose name is in it }
  if Caption.Contains('사업장 현황신고') then
    Result := tkExempt
  else if Caption.Contains('부가가치세 확정신고') then
    Result := tkVat
  { those whose return is confirmed by an accountant keep double entry books }
  else if Caption.Contains('종합소득세 확정신고 납부') and not Caption.Contains('성실신고') then
    Result := tkIncomeTax
  else if Caption.StartsWith('원천세') and Caption.Contains('신고 납부기한') then
    Result := if Caption.Contains('반기납 포함') then tkWithholdingHalf else tkWithholding
  else if Caption.Contains('지급명세서') then
    Result := tkPayments
  else
    Result := tkOther;
end;

function TaxDaysFor(const ATaxDays: TArray<TTaxDay>; AVatType: TVatType; AWithholding: TWithholding): TArray<TTaxDay>;
begin
  Result := nil;
  for var TaxDay in ATaxDays do
  begin
    var Concerned := case KindOf(TaxDay) of
      tkIncomeTax: True;
      { a simple taxpayer's year ends with the second half }
      tkVat: (AVatType = vtGeneral) or ((AVatType = vtSimple) and (Copy(TaxDay.Day, 6, 2) <= '02'));
      tkExempt: AVatType = vtExempt;
      tkWithholding: AWithholding = whMonthly;
      tkWithholdingHalf, tkPayments: AWithholding <> whNone;
    else False;
    if Concerned then
      Result := Result + [TaxDay];
  end;
end;

function PublishedDay(const ATaxDays: TArray<TTaxDay>; AKind: TTaxDayKind; const ADay: string): string;
begin
  Result := '';
  var Latest := DayText(DayValue(ADay) + 31);
  for var TaxDay in ATaxDays do
    if (TaxDay.Day >= ADay) and (TaxDay.Day <= Latest) and (KindOf(TaxDay) = AKind) then
      Exit(TaxDay.Day);
end;

function PaymentsOf(const ATaxDay: TTaxDay): string;
begin
  if ATaxDay.Caption.StartsWith('일용근로') then
    Result := '일용'
  else if not ATaxDay.Caption.StartsWith('간이') then
    Result := '연간'
  else if ATaxDay.Caption.Contains('사업소득') then
    Result := '사업'
  else if ATaxDay.Caption.Contains('기타소득') then
    Result := '기타'
  else
    Result := '근로';
end;

end.
