unit Ledger.Types;

{ What the simplified ledger is made of: the accounts of the National Tax Service's notice (2024-19), the records of the
  store, and the sheet every report, form and list is made as (shown, printed and exported alike). Amounts are whole won. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  { a rule of the ledger was broken; the message is for the user }
  ELedgerError = class(Exception);

  TEntryKind = (ekIncome, ekExpense, ekAssetBuy, ekAssetSell);
  TEntryKinds = set of TEntryKind;
  TVatType = (vtGeneral, vtSimple, vtExempt);
  { tax invoice, invoice, card, cash receipt, other receipt, none }
  TEvidence = (evTaxInvoice, evInvoice, evCard, evCashReceipt, evReceipt, evNone);
  TPayment = (pyCash, pyCredit, pyCard, pyTransfer);
  TAssetKind = (akBuilding, akVehicle, akFixture, akMachine, akIntangible, akLand, akOther);
  TDepreciationMethod = (dmNone, dmStraightLine, dmDecliningBalance);
  TAdjustmentKind = (ajIncomeExclude, ajIncomeAdd, ajExpenseExclude, ajExpenseAdd, ajDonationOver, ajDonationCarry);
  { the groups of the income limits: article 208 (5) 2 of the decree }
  TScaleGroup = (sgTrade, sgIndustry, sgService);

  TAccount = record
    Code: string;
    Kind: TEntryKind;
    Caption: string;
    { what the Tax Service's program and case books call it, for imports }
    OtherNames: string;
    { the line of the statement of income and expenses; 0 none }
    FormLine: Integer;
    { a receipt over 30,000 won needs legal evidence }
    NeedsEvidence: Boolean;
  end;

  TBusiness = record
    Id: Int64;
    TradeName: string;
    RegNo: string;
    Address: string;
    OpenedOn: string;
    { '' still open }
    ClosedOn: string;
    SmallBusiness: Boolean;
    { since OpenedOn; later changes are in the VAT periods }
    VatType: TVatType;
  end;

  { one book: a place of business and a kind of income }
  TLedger = record
    Id: Int64;
    BusinessId: Int64;
    TradeName: string;
    { 30 letting of real estate, 40 other business }
    IncomeType: Integer;
    Industry: string;
    IndustryCode: string;
    ScaleGroup: TScaleGroup;
    Professional: Boolean;
    function Caption: string;
  end;

  TPartner = record
    Id: Int64;
    PartnerName: string;
    RegNo: string;
    { when what is on credit is paid: PayDay days after it, or on that day (31 the last) PayMonths later; both 0 not known }
    PayMonths: Integer;
    PayDay: Integer;
  end;

  TEntry = record
    Id: Int64;
    LedgerId: Int64;
    EntryDate: string;
    Kind: TEntryKind;
    { by which the forms count it }
    AccountCode: string;
    { the user's own account below that one; 0 none }
    SubId: Int64;
    { as the store read it }
    SubName: string;
    Description: string;
    PartnerName: string;
    Amount: Int64;
    Vat: Int64;
    Evidence: TEvidence;
    Payment: TPayment;
    { sales of a day in one line: how many; 0 a single sale }
    SalesCount: Integer;
    Memo: string;
    { 0 none }
    AssetId: Int64;
    { the finer name when there is one }
    function AccountCaption: string;
  end;

  TAsset = record
    Id: Int64;
    LedgerId: Int64;
    Kind: TAssetKind;
    AssetName: string;
    AcquiredOn: string;
    Cost: Int64;
    Method: TDepreciationMethod;
    LifeYears: Integer;
    { bought before this ledger was kept: depreciated until the end of the year before OpeningYear; 0 it is in the book }
    OpeningYear: Integer;
    OpeningAccumulated: Int64;
    { '' still used }
    DisposedOn: string;
    DisposedAmount: Int64;
  end;

  { the purchase or the sale of an asset as the book has it }
  TAssetDeal = record
    PartnerName: string;
    Vat: Int64;
    Evidence: TEvidence;
    Payment: TPayment;
    Memo: string;
  end;

  { the stock at the start and the end of a year; -1 not counted }
  TInventory = record
    GoodsOpening: Int64;
    GoodsClosing: Int64;
    MaterialOpening: Int64;
    MaterialClosing: Int64;
  end;

  TAdjustment = record
    Id: Int64;
    Kind: TAdjustmentKind;
    Reason: string;
    Amount: Int64;
  end;

  TCellAlign = (caLeft, caCenter, caRight);
  TRowStyle = (rsNormal, rsTotal, rsMuted, rsWarning);

  TSheetColumn = record
    { the header above several columns; '' none }
    Group: string;
    Caption: string;
    { in millimetres at full size }
    Width: Integer;
    Align: TCellAlign;
    { what a double click in it leads to, together with the row's: 'account:rent', 'account:rent/7/its name', 'period:3';
      '' nothing }
    Drill: string;
  end;

  TSheetRow = record
    Cells: TArray<string>;
    Style: TRowStyle;
    { the record behind the row; 0 none }
    Key: Int64;
    { as of the column }
    Drill: string;
  end;

  { a table with its title: what a page shows, prints and exports }
  { which entries of a period are wanted }
  TEntryFilter = record
    { [] all }
    Kinds: TEntryKinds;
    { '' all }
    AccountCode: string;
    { of the user's below it; 0 all }
    SubId: Int64;
    SubName: string;
    { -1 all }
    Evidence: Integer;
    Payment: Integer;
    { part of the name; '' all }
    PartnerName: string;
    { with the tax; Unknown no limit }
    LowAmount: Int64;
    HighAmount: Int64;
    WithoutFile: Boolean;
    { anywhere in the line }
    Words: string;
    class function Everything: TEntryFilter; static;
    { without the words, which are typed beside the list }
    function IsEverything: Boolean;
    function Caption: string;
  end;

  { where a number of a table leads: the entries behind it }
  TDrill = record
    Filter: TEntryFilter;
    { as of PeriodNames; -1 stays }
    Period: Integer;
    { '' none }
    First: string;
    Last: string;
    { to the book of a partner }
    PartnerName: string;
    { the marks of a row and a column with | between them; False when they lead nowhere }
    class function Read(const AText: string; out ADrill: TDrill): Boolean; static;
  end;

  TSheet = record
    Title: string;
    HeadLines: TArray<string>;
    FootLines: TArray<string>;
    Columns: TArray<TSheetColumn>;
    Rows: TArray<TSheetRow>;
    { equal cells one under the other in the first columns are one cell }
    MergedColumns: Integer;
    Landscape: Boolean;
    procedure AddColumn(const ACaption: string; AWidth: Integer; AAlign: TCellAlign = caLeft; const AGroup: string = '');
    procedure AddRow(const ACells: array of string; AStyle: TRowStyle = rsNormal; AKey: Int64 = 0);
  end;

const
  Unknown = -1;
  DepreciationAccount = 'depreciation';
  AssetBuyAccount = 'asset_buy';
  AssetImproveAccount = 'asset_improve';
  AssetSellAccount = 'asset_sell';

  EntryKindNames: array[TEntryKind] of string = ('수입', '비용', '사업용 자산 매입', '사업용 자산 매도');
  VatTypeNames: array[TVatType] of string = ('일반과세자', '간이과세자', '면세사업자');
  EvidenceNames: array[TEvidence] of string = ('세금계산서', '계산서', '신용카드', '현금영수증', '간이영수증', '기타');
  { the short forms of the notice }
  EvidenceMarks: array[TEvidence] of string = ('세계', '계', '카드', '현영', '영', '');
  PaymentNames: array[TPayment] of string = ('현금', '외상', '카드', '계좌이체');
  AssetKindNames: array[TAssetKind] of string =
    ('건물 및 구축물', '차량운반구', '비품', '기계장치', '무형자산', '토지', '기타');
  MethodNames: array[TDepreciationMethod] of string = ('상각 안 함', '정액법', '정률법');
  AdjustmentNames: array[TAdjustmentKind] of string = ('⑫ 수입금액에서 제외할 금액', '⑬ 수입금액에 가산할 금액',
    '⑯ 필요경비에서 제외할 금액', '⑰ 필요경비에 가산할 금액', '⑳ 기부금 한도초과액', '㉑ 기부금이월액 중 필요경비 산입액');
  ScaleGroupNames: array[TScaleGroup] of string = ('직전연도 수입 3억원 미만 (도·소매업, 농림어업 등)',
    '직전연도 수입 1억 5천만원 미만 (제조업, 음식·숙박업, 건설업 등)',
    '직전연도 수입 7천 5백만원 미만 (임대업, 서비스업, 교육업 등)');
  ScaleLimits: array[TScaleGroup] of Int64 = (300000000, 150000000, 75000000);

{ the accounts in the order of the notice }
function Accounts: TArray<TAccount>;
function FindAccount(const ACode: string; out AAccount: TAccount): Boolean;
function AccountOf(const ACode: string): TAccount;
{ by its name in the notice, the Tax Service's program or the case books }
function AccountNamed(const AName: string; AKind: TEntryKind; out AAccount: TAccount): Boolean;

{ 1234567 -> 1,234,567; less than zero has the mark of the forms: △1,234 }
function Won(AAmount: Int64): string;
{ '' for zero }
function WonOrBlank(AAmount: Int64): string;
{ '1,234', '△1,234' and '-1234'; False when it is not a whole amount }
function TryParseWon(const AText: string; out AAmount: Int64): Boolean;

{ a price with the tax in it: the supply is ten elevenths, rounded, and the rest is the tax }
procedure SplitGross(AGross: Int64; out ASupply, AVat: Int64);
{ the tax the evidence stands for }
function UsualVat(AVatType: TVatType; AKind: TEntryKind; AEvidence: TEvidence; AAmount: Int64): Int64;

{ 'yyyy-mm-dd', also from 20260105 and 2026.1.5; False when there is no such day. ADay may be AText itself, so it is not
  an out parameter, which would be empty before it is read }
function TryParseDay(const AText: string; var ADay: string): Boolean;
function DayText(ADate: TDateTime): string;
function DayValue(const ADay: string): TDateTime;
function YearOf(const ADay: string): Integer;
function MonthOf(const ADay: string): Integer;

{ the digits of a registration number with its dashes; the text itself when it has not ten digits }
function RegNoText(const ARegNo: string): string;
function IsRegNo(const ARegNo: string): Boolean;
function DigitsOf(const AText: string): string;

implementation

const
  AccountTable: array[0..23] of TAccount = (
    (Code: 'sales'; Kind: ekIncome; Caption: '매출액'; OtherNames: '매출'; FormLine: 11; NeedsEvidence: False),
    (Code: 'other_income'; Kind: ekIncome; Caption: '기타수입금액'; OtherNames: '기타(수입)|기타'; FormLine: 12;
      NeedsEvidence: False),
    (Code: 'goods'; Kind: ekExpense; Caption: '상품매입'; OtherNames: '상품|상품매입액'; FormLine: 15; NeedsEvidence: True),
    (Code: 'material'; Kind: ekExpense; Caption: '재료비매입'; OtherNames: '재료매입|재료비'; FormLine: 19;
      NeedsEvidence: True),
    (Code: 'mfg_labor'; Kind: ekExpense; Caption: '제조노무비'; OtherNames: '노무비'; FormLine: 22; NeedsEvidence: False),
    (Code: 'mfg_expense'; Kind: ekExpense; Caption: '제조경비'; OtherNames: '경비'; FormLine: 23; NeedsEvidence: True),
    (Code: 'salary'; Kind: ekExpense; Caption: '급료'; OtherNames: '급여'; FormLine: 25; NeedsEvidence: False),
    (Code: 'tax'; Kind: ekExpense; Caption: '제세공과금'; OtherNames: ''; FormLine: 26; NeedsEvidence: False),
    (Code: 'rent'; Kind: ekExpense; Caption: '임차료'; OtherNames: ''; FormLine: 27; NeedsEvidence: True),
    (Code: 'interest'; Kind: ekExpense; Caption: '지급이자'; OtherNames: ''; FormLine: 28; NeedsEvidence: False),
    (Code: 'entertainment'; Kind: ekExpense; Caption: '기업업무추진비'; OtherNames: '접대비'; FormLine: 29;
      NeedsEvidence: True),
    (Code: 'donation'; Kind: ekExpense; Caption: '기부금'; OtherNames: ''; FormLine: 30; NeedsEvidence: False),
    (Code: DepreciationAccount; Kind: ekExpense; Caption: '감가상각비'; OtherNames: ''; FormLine: 31;
      NeedsEvidence: False),
    (Code: 'vehicle'; Kind: ekExpense; Caption: '차량유지비'; OtherNames: ''; FormLine: 32; NeedsEvidence: True),
    (Code: 'fee'; Kind: ekExpense; Caption: '지급수수료'; OtherNames: ''; FormLine: 33; NeedsEvidence: True),
    (Code: 'supplies'; Kind: ekExpense; Caption: '소모품비'; OtherNames: ''; FormLine: 34; NeedsEvidence: True),
    (Code: 'welfare'; Kind: ekExpense; Caption: '복리후생비'; OtherNames: ''; FormLine: 35; NeedsEvidence: True),
    (Code: 'freight'; Kind: ekExpense; Caption: '운반비'; OtherNames: ''; FormLine: 36; NeedsEvidence: True),
    (Code: 'advertising'; Kind: ekExpense; Caption: '광고선전비'; OtherNames: ''; FormLine: 37; NeedsEvidence: True),
    (Code: 'travel'; Kind: ekExpense; Caption: '여비교통비'; OtherNames: ''; FormLine: 38; NeedsEvidence: True),
    (Code: 'other_expense'; Kind: ekExpense; Caption: '기타비용'; OtherNames: '기타(비용)|기타'; FormLine: 39;
      NeedsEvidence: True),
    (Code: AssetBuyAccount; Kind: ekAssetBuy; Caption: '사업용 자산 매입'; OtherNames: ''; FormLine: 0; NeedsEvidence: True),
    (Code: AssetImproveAccount; Kind: ekAssetBuy; Caption: '자본적 지출'; OtherNames: ''; FormLine: 0; NeedsEvidence: True),
    (Code: AssetSellAccount; Kind: ekAssetSell; Caption: '사업용 자산 매도'; OtherNames: ''; FormLine: 0;
      NeedsEvidence: False));

function TLedger.Caption: string;
begin
  Result := TradeName + (if IncomeType = 30 then ' (부동산임대)' else ' (사업소득)');
end;

class function TEntryFilter.Everything: TEntryFilter;
begin
  Result := Default(TEntryFilter);
  Result.Evidence := -1;
  Result.Payment := -1;
  Result.LowAmount := Unknown;
  Result.HighAmount := Unknown;
end;

function TEntry.AccountCaption: string;
begin
  Result := if SubName <> '' then SubName else AccountOf(AccountCode).Caption;
end;

function TEntryFilter.IsEverything: Boolean;
begin
  Result := Caption = '';
end;

function TEntryFilter.Caption: string;
var
  Text: string;

  procedure Add(const APart: string);
  begin
    Text := Text + (if Text = '' then '' else ', ') + APart;
  end;

begin
  Text := '';
  for var Kind in Kinds do
    Add(EntryKindNames[Kind]);
  if AccountCode <> '' then
    Add(if SubId <> 0 then SubName else AccountOf(AccountCode).Caption);
  if Evidence >= 0 then
    Add('증빙 ' + EvidenceNames[TEvidence(Evidence)]);
  if Payment >= 0 then
    Add('결제 ' + PaymentNames[TPayment(Payment)]);
  if PartnerName <> '' then
    Add('거래처 ' + PartnerName);
  if LowAmount <> Unknown then
    Add(Won(LowAmount) + '원 이상');
  if HighAmount <> Unknown then
    Add(Won(HighAmount) + '원 이하');
  if WithoutFile then
    Add('첨부 없음');
  Result := Text;
end;

class function TDrill.Read(const AText: string; out ADrill: TDrill): Boolean;
begin
  ADrill := Default(TDrill);
  ADrill.Filter := TEntryFilter.Everything;
  ADrill.Period := -1;
  Result := False;
  for var Mark in AText.Split(['|']) do
  begin
    var Colon := Pos(':', Mark);
    if Colon = 0 then
      Continue;
    var Name := Copy(Mark, 1, Colon - 1);
    var Value := Copy(Mark, Colon + 1, Length(Mark));
    Result := True;
    if Name = 'period' then
      ADrill.Period := StrToInt(Value)
    else if Name = 'days' then
    begin
      ADrill.First := Copy(Value, 1, 10);
      ADrill.Last := Copy(Value, 12, 10);
    end
    else if Name = 'account' then
    begin
      var Slash := Pos('/', Value);
      ADrill.Filter.AccountCode := if Slash = 0 then Value else Copy(Value, 1, Slash - 1);
      if Slash > 0 then
      begin
        Value := Copy(Value, Slash + 1, Length(Value));
        Slash := Pos('/', Value);
        ADrill.Filter.SubId := StrToInt64(Copy(Value, 1, Slash - 1));
        ADrill.Filter.SubName := Copy(Value, Slash + 1, Length(Value));
      end;
    end
    else if Name = 'evidence' then
      ADrill.Filter.Evidence := StrToInt(Value)
    else if Name = 'partner' then
      ADrill.PartnerName := Value
    else if Name = 'kinds' then
      for var I := 1 to Length(Value) do
        Include(ADrill.Filter.Kinds, TEntryKind(Ord(Value[I]) - Ord('0')));
  end;
end;

procedure TSheet.AddColumn(const ACaption: string; AWidth: Integer; AAlign: TCellAlign; const AGroup: string);
begin
  var Column: TSheetColumn;
  Column.Group := AGroup;
  Column.Caption := ACaption;
  Column.Width := AWidth;
  Column.Align := AAlign;
  Column.Drill := '';
  Columns := Columns + [Column];
end;

procedure TSheet.AddRow(const ACells: array of string; AStyle: TRowStyle; AKey: Int64);
begin
  var Row: TSheetRow;
  Row.Style := AStyle;
  Row.Key := AKey;
  Row.Drill := '';
  SetLength(Row.Cells, Length(Columns));
  for var I := 0 to High(ACells) do
    if I <= High(Row.Cells) then
      Row.Cells[I] := ACells[I];

  { a year has thousands of rows: grown by itself, not copied into a new array }
  SetLength(Rows, Length(Rows) + 1);
  Rows[High(Rows)] := Row;
end;

function Accounts: TArray<TAccount>;
begin
  SetLength(Result, Length(AccountTable));
  for var I := 0 to High(AccountTable) do
    Result[I] := AccountTable[I];
end;

function FindAccount(const ACode: string; out AAccount: TAccount): Boolean;
begin
  for var I := 0 to High(AccountTable) do
    if AccountTable[I].Code = ACode then
    begin
      AAccount := AccountTable[I];
      Exit(True);
    end;
  Result := False;
end;

function AccountOf(const ACode: string): TAccount;
begin
  if not FindAccount(ACode, Result) then
    raise ELedgerError.Create('없는 계정과목입니다: ' + ACode);
end;

function AccountNamed(const AName: string; AKind: TEntryKind; out AAccount: TAccount): Boolean;
begin
  var Wanted := AName.Replace(' ', '');
  if Wanted <> '' then
    for var I := 0 to High(AccountTable) do
      if (AccountTable[I].Kind = AKind) and ((AccountTable[I].Caption.Replace(' ', '') = Wanted) or
        (Pos('|' + Wanted + '|', '|' + AccountTable[I].OtherNames + '|') > 0)) then
      begin
        AAccount := AccountTable[I];
        Exit(True);
      end;
  Result := False;
end;

function Won(AAmount: Int64): string;
begin
  Result := IntToStr(Abs(AAmount));
  var Position := Length(Result) - 2;
  while Position > 1 do
  begin
    Insert(',', Result, Position);
    Dec(Position, 3);
  end;
  if AAmount < 0 then
    Result := '△' + Result;
end;

function WonOrBlank(AAmount: Int64): string;
begin
  Result := if AAmount = 0 then '' else Won(AAmount);
end;

function TryParseWon(const AText: string; out AAmount: Int64): Boolean;
begin
  var Plain := AText.Replace(',', '').Replace(' ', '').Replace('원', '').Replace('△', '-');
  Result := TryStrToInt64(Plain, AAmount);
end;

procedure SplitGross(AGross: Int64; out ASupply, AVat: Int64);
begin
  { gross * 10 / 11 to the nearest won }
  var Size := Abs(AGross);
  ASupply := (Size * 20 + 11) div 22;
  if AGross < 0 then
    ASupply := -ASupply;
  AVat := AGross - ASupply;
end;

function UsualVat(AVatType: TVatType; AKind: TEntryKind; AEvidence: TEvidence; AAmount: Int64): Int64;
begin
  var Taxed: Boolean;
  if AVatType <> vtGeneral then
    Taxed := False
  else if AKind in [ekIncome, ekAssetSell] then
    { what a general taxpayer sells is taxed whatever the receipt; an invoice without tax is for exempt goods }
    Taxed := AEvidence <> evInvoice
  else
    Taxed := AEvidence in [evTaxInvoice, evCard, evCashReceipt];
  Result := if Taxed then AAmount div 10 else 0;
end;

function DigitsOf(const AText: string): string;
begin
  Result := '';
  for var I := 1 to Length(AText) do
    if (AText[I] >= '0') and (AText[I] <= '9') then
      Result := Result + AText[I];
end;

function TryParseDay(const AText: string; var ADay: string): Boolean;
begin
  var Plain := Trim(AText).Replace('.', '-').Replace('/', '-').Replace(' ', '');
  while Plain.EndsWith('-') do
    Plain := Copy(Plain, 1, Length(Plain) - 1);
  if (Length(Plain) = 8) and (DigitsOf(Plain) = Plain) then
    Plain := Copy(Plain, 1, 4) + '-' + Copy(Plain, 5, 2) + '-' + Copy(Plain, 7, 2);

  var Parts := Plain.Split(['-']);
  Result := (Length(Parts) = 3) and TryStrToInt(Parts[0], var Year) and TryStrToInt(Parts[1], var Month) and
    TryStrToInt(Parts[2], var Day) and (Year >= 1900) and (Year <= 9999) and (Month >= 1) and (Day >= 1) and
    TryEncodeDate(Year, Month, Day, var Date);
  if Result then
    ADay := DayText(Date);
end;

function DayText(ADate: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', ADate);
end;

function DayValue(const ADay: string): TDateTime;
begin
  Result := EncodeDate(StrToInt(Copy(ADay, 1, 4)), StrToInt(Copy(ADay, 6, 2)), StrToInt(Copy(ADay, 9, 2)));
end;

function YearOf(const ADay: string): Integer;
begin
  Result := StrToIntDef(Copy(ADay, 1, 4), 0);
end;

function MonthOf(const ADay: string): Integer;
begin
  Result := StrToIntDef(Copy(ADay, 6, 2), 0);
end;

function RegNoText(const ARegNo: string): string;
begin
  var Digits := DigitsOf(ARegNo);
  Result := if Length(Digits) = 10 then
    Copy(Digits, 1, 3) + '-' + Copy(Digits, 4, 2) + '-' + Copy(Digits, 6, 5) else ARegNo;
end;

function IsRegNo(const ARegNo: string): Boolean;
const
  Weights: array[1..9] of Integer = (1, 3, 7, 1, 3, 7, 1, 3, 5);
begin
  var Digits := DigitsOf(ARegNo);
  if Length(Digits) <> 10 then
    Exit(False);

  var Sum := 0;
  for var I := 1 to 9 do
    Sum := Sum + (Ord(Digits[I]) - Ord('0')) * Weights[I];
  Sum := Sum + (Ord(Digits[9]) - Ord('0')) * 5 div 10;
  Result := (10 - Sum mod 10) mod 10 = Ord(Digits[10]) - Ord('0');
end;

end.
