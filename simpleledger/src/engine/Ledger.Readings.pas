unit Ledger.Readings;

{ What was read on the picture of a receipt. The reader is not trusted: what has not the form it should have counts as not
  read, and what does not add up is pointed out in Ledger.Receipts. The design is in docs/receipt-design.md. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types;
{$ENDREGION}

type
  TDocument = (dcCardSlip, dcCashReceipt, dcSimpleReceipt, dcTaxInvoice, dcInvoice, dcOrder, dcOther, dcNotReceipt);
  { a cash receipt is made out for the expenses of a business or for the income tax of a person }
  TCashUse = (cuUnknown, cuBusiness, cuPerson);
  TReceiptField = (rfShop, rfRegNo, rfDay, rfTotal, rfVat, rfCardTail, rfEvidence, rfAccount);
  TReceiptFields = set of TReceiptField;

  TReading = record
    Document: TDocument;
    { on the picture }
    ReceiptCount: Integer;
    Shop: string;
    { ten digits with their dashes; '' also when its check digit is wrong }
    RegNo: string;
    { 'yyyy-mm-dd'; '' unknown }
    Day: string;
    { 'hh:mm' }
    Clock: string;
    { what was paid; Unknown when it was not read. So are the three below, as they are printed }
    Total: Int64;
    Supply: Int64;
    Vat: Int64;
    TaxFree: Int64;
    Cancelled: Boolean;
    { an order or an estimate may not be }
    Paid: Boolean;
    CardCompany: string;
    { four digits or '' }
    CardTail: string;
    ApprovalNo: string;
    CashUse: TCashUse;
    { what was bought }
    Summary: string;
    { an account of expenses that the reader proposes; '' none }
    AccountCode: string;
    { what the reader was not sure of }
    Unclear: TReceiptFields;
    class function Nothing: TReading; static;
    { as the reader answers, and as the ledger keeps it }
    function ToText: string;
  end;

{ AAddedOn: the day the picture came, which tells the year when none is printed. False when it is no answer at all }
function ParseReading(const AText, AAddedOn: string; out AReading: TReading): Boolean;

implementation

{$REGION 'uses'}
uses
  System.Json,
  System.RegularExpressions,
  Ledger.Accounts;
{$ENDREGION}

const
  { the words of the answer }
  DocumentWords: array[TDocument] of string = ('card_slip', 'cash_receipt', 'simple_receipt', 'tax_invoice', 'invoice',
    'order_or_estimate', 'other', 'not_a_receipt');
  CashUseWords: array[TCashUse] of string = ('', 'business_expense', 'income_deduction');
  FieldWords: array[TReceiptField] of string = ('shop', 'reg_no', 'date', 'total', 'vat', 'card_tail', '', '');
  { a sum above it was not read right }
  LargestSum = 100000000000;

class function TReading.Nothing: TReading;
begin
  Result := Default(TReading);
  Result.Document := dcOther;
  Result.ReceiptCount := 1;
  Result.Total := Unknown;
  Result.Supply := Unknown;
  Result.Vat := Unknown;
  Result.TaxFree := Unknown;
  Result.Paid := True;
end;

{ '' for null and for what is not a text }
function TextOf(AAnswer: TJsonObject; const AName: string; ALongest: Integer): string;
begin
  if AAnswer.Types[AName] <> jdtString then
    Exit('');
  Result := Copy(Trim(TRegEx.Replace(AAnswer.S[AName], '[\s\x00-\x1F]+', ' ')), 1, ALongest);
end;

{ below zero on the slip of a cancellation }
function SumOf(AAnswer: TJsonObject; const AName: string; out AIsNegative: Boolean): Int64;
begin
  AIsNegative := False;
  if not (AAnswer.Types[AName] in [jdtInt, jdtLong]) then
    Exit(Unknown);
  Result := AAnswer.L[AName];
  AIsNegative := Result < 0;
  Result := Abs(Result);
  if Result > LargestSum then
    Result := Unknown;
end;

{ '12-20' is of the last year in which it was not after the day the picture came }
function DayWithYear(const AText, AAddedOn: string): string;
begin
  var Day := '';
  if TryParseDay(AText, Day) then
    Exit(Day);
  var Parts := TRegEx.Match(AText, '^(\d{1,2})[-./](\d{1,2})$');
  if not Parts.Success then
    Exit('');
  var Tail := Format('-%.2d-%.2d', [StrToInt(Parts.Groups[1].Value), StrToInt(Parts.Groups[2].Value)]);
  { four years back, for the 29th of February; eight over the end of a century }
  for var I := 0 to 8 do
    if TryParseDay(IntToStr(YearOf(AAddedOn) - I) + Tail, Day) and (Day <= AAddedOn) then
      Exit(Day);
  Result := '';
end;

function ParseReading(const AText, AAddedOn: string; out AReading: TReading): Boolean;
begin
  AReading := TReading.Nothing;
  var Parsed: TJsonBaseObject := nil;
  try
    Parsed := TJsonBaseObject.Parse(AText);
  except
    on EJsonException do
      Exit(False);
  end;
  var Answer := autofree Parsed;
  if not (Answer is TJsonObject) then
    Exit(False);
  var Fields := TJsonObject(Answer);

  var Document := TextOf(Fields, 'document', 40);
  var Known := False;
  for var Kind := Low(TDocument) to High(TDocument) do
    if DocumentWords[Kind] = Document then
    begin
      AReading.Document := Kind;
      Known := True;
    end;
  if not Known then
    Exit(False);

  if Fields.Types['receipt_count'] = jdtInt then
    AReading.ReceiptCount := Fields.I['receipt_count'];
  AReading.Shop := TextOf(Fields, 'shop', 60);
  var RegNo := TextOf(Fields, 'reg_no', 20);
  if IsRegNo(RegNo) then
    AReading.RegNo := RegNoText(RegNo)
  else if RegNo <> '' then
    Include(AReading.Unclear, rfRegNo);
  AReading.Day := DayWithYear(TextOf(Fields, 'date', 20), AAddedOn);
  var Clock := TRegEx.Match(TextOf(Fields, 'time', 8), '^([01]?\d|2[0-3]):([0-5]\d)');
  if Clock.Success then
    AReading.Clock := Format('%.2d:%s', [StrToInt(Clock.Groups[1].Value), Clock.Groups[2].Value]);

  var IsNegative: Boolean;
  AReading.Supply := SumOf(Fields, 'supply', IsNegative);
  AReading.Vat := SumOf(Fields, 'vat', IsNegative);
  AReading.TaxFree := SumOf(Fields, 'tax_free', IsNegative);
  AReading.Total := SumOf(Fields, 'total', IsNegative);
  if AReading.Total = 0 then
    AReading.Total := Unknown;
  AReading.Cancelled := IsNegative or Fields.B['cancelled'];
  AReading.Paid := if Fields.Types['paid'] = jdtBool then Fields.B['paid'] else AReading.Document <> dcOrder;

  AReading.CardCompany := TextOf(Fields, 'card_company', 20);
  { a longer number is not kept; '238*' is of no use to tell a card }
  var Card := TRegEx.Match(TextOf(Fields, 'card_tail', 40), '(\d{4})$');
  if Card.Success then
    AReading.CardTail := Card.Groups[1].Value;
  AReading.ApprovalNo := TRegEx.Replace(TextOf(Fields, 'approval_no', 20), '[^0-9A-Za-z]', '');
  for var CashUse := cuBusiness to cuPerson do
    if CashUseWords[CashUse] = TextOf(Fields, 'cash_receipt_use', 40) then
      AReading.CashUse := CashUse;
  AReading.Summary := TextOf(Fields, 'summary', 40);

  var Account: TAccount;
  if FindAccount(TextOf(Fields, 'account', 40), Account) and (Account.Kind = ekExpense) and CanHaveSubs(Account) then
    AReading.AccountCode := Account.Code;
  if Fields.Types['unclear'] = jdtArray then
    for var I := 0 to Fields.A['unclear'].Count - 1 do
      for var Field := rfShop to rfCardTail do
        if Fields.A['unclear'].Types[I] = jdtString then
          if Fields.A['unclear'].S[I] = FieldWords[Field] then
            Include(AReading.Unclear, Field);

  { a slip of a card is often taken for a simple receipt, and the evidence would be another }
  if (AReading.Document in [dcCashReceipt, dcSimpleReceipt, dcOrder, dcOther]) and (AReading.ApprovalNo <> '') and
    (AReading.CardCompany <> '') then
  begin
    AReading.Document := dcCardSlip;
    AReading.Paid := True;
  end;
  Result := True;
end;

function TReading.ToText: string;
begin
  var Answer := autofree TJsonObject.Create;
  { what is unknown is left out, and read as such }
  var AddText := procedure(const AName, AValue: string)
    begin
      if AValue <> '' then
        Answer.S[AName] := AValue;
    end;
  var AddSum := procedure(const AName: string; AValue: Int64)
    begin
      if AValue <> Unknown then
        Answer.L[AName] := AValue;
    end;
  Answer.S['document'] := DocumentWords[Document];
  Answer.I['receipt_count'] := ReceiptCount;
  AddText('shop', Shop);
  AddText('reg_no', RegNo);
  AddText('date', Day);
  AddText('time', Clock);
  AddSum('total', Total);
  AddSum('supply', Supply);
  AddSum('vat', Vat);
  AddSum('tax_free', TaxFree);
  Answer.B['cancelled'] := Cancelled;
  Answer.B['paid'] := Paid;
  AddText('card_company', CardCompany);
  AddText('card_tail', CardTail);
  AddText('approval_no', ApprovalNo);
  AddText('cash_receipt_use', CashUseWords[CashUse]);
  AddText('summary', Summary);
  AddText('account', AccountCode);
  for var Field := rfShop to rfCardTail do
    if Field in Unclear then
      Answer.A['unclear'].Add(FieldWords[Field]);
  Result := Answer.ToJSON;
end;

end.
