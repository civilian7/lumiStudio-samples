unit Ledger.Accounts;

{ The user's own accounts. Each belongs to an account of the notice, by which the forms count it, so that whatever is added
  here a sum of a form stays right. An account that is not used can be hidden from the choices. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

const
  { before the name of a line that is a part of the one above }
  PartMark = '- ';

type
  TSubAccount = record
    Id: Int64;
    { of the notice }
    AccountCode: string;
    SubName: string;
    Hidden: Boolean;
  end;

  { what a list of accounts offers: an account of the notice, or one of the user's below it }
  TAccountChoice = record
    AccountCode: string;
    { 0 the account of the notice itself }
    SubId: Int64;
    SubName: string;
    Kind: TEntryKind;
    { one of the user's as a part of the one above it }
    Caption: string;
    Hidden: Boolean;
  end;

  { a line of the list that is managed }
  TAccountLine = record
    Choice: TAccountChoice;
    { how many entries of all ledgers }
    Entries: Integer;
  end;

function SubAccounts(AStore: TLedgerStore): TArray<TSubAccount>;
{ the entries of it follow a new name; it can go to another account only while it has none }
procedure SaveSubAccount(AStore: TLedgerStore; var ASub: TSubAccount);
{ one with entries is only hidden. What was to be booked under it by a rule or every month goes under its account }
procedure DeleteSubAccount(AStore: TLedgerStore; AId: Int64);
procedure HideAccount(AStore: TLedgerStore; const AChoice: TAccountChoice; AHidden: Boolean);
{ depreciation comes from the assets, and those of the assets from there }
function CanHaveSubs(const AAccount: TAccount): Boolean;

{ in the order of the notice, those of the user below theirs }
function EveryAccount(AStore: TLedgerStore): TArray<TAccountChoice>;
{ without the hidden ones, but with the one that is chosen now }
function AccountChoices(AStore: TLedgerStore; const AKinds: TEntryKinds; const AChosenCode: string = '';
  AChosenSubId: Int64 = 0): TArray<TAccountChoice>;
{ 0 when it is not among them }
function IndexOfAccount(const AChoices: TArray<TAccountChoice>; const ACode: string; ASubId: Int64): Integer;
function AccountCaptions(const AChoices: TArray<TAccountChoice>): TArray<string>;
{ by the name of either kind }
function ChoiceNamed(AStore: TLedgerStore; const AName: string; AKind: TEntryKind; out AChoice: TAccountChoice): Boolean;

{ every account of income and expense, the hidden ones too }
function AccountLines(AStore: TLedgerStore): TArray<TAccountLine>;
function AccountListSheet(const ALines: TArray<TAccountLine>): TSheet;

implementation

function CanHaveSubs(const AAccount: TAccount): Boolean;
begin
  Result := (AAccount.Kind in [ekIncome, ekExpense]) and (AAccount.Code <> DepreciationAccount);
end;

function SubAccounts(AStore: TLedgerStore): TArray<TSubAccount>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, account_code, name, hidden FROM sub_account ORDER BY name', []);
  while not Query.Eof do
  begin
    var Sub: TSubAccount;
    Sub.Id := Query.Fields[0].AsLargeInt;
    Sub.AccountCode := Query.Fields[1].AsString;
    Sub.SubName := Query.Fields[2].AsString;
    Sub.Hidden := Query.Fields[3].AsInteger = 1;
    Result := Result + [Sub];
    Query.Next;
  end;
end;

function EntriesOfSub(AStore: TLedgerStore; AId: Int64): Int64;
begin
  Result := AStore.Number('SELECT COUNT(*) FROM entry WHERE sub_id = :id', ['id', AId]);
end;

procedure SaveSubAccount(AStore: TLedgerStore; var ASub: TSubAccount);
begin
  var Sub := ASub;
  Sub.SubName := Trim(Sub.SubName);
  if Sub.SubName = '' then
    raise ELedgerError.Create('계정 이름을 적으십시오.');
  if Pos('|', Sub.SubName) > 0 then
    raise ELedgerError.Create('계정 이름에 |를 쓸 수 없습니다.');
  if not CanHaveSubs(AccountOf(Sub.AccountCode)) then
    raise ELedgerError.Create('이 계정에는 세부 계정을 둘 수 없습니다.');
  { a name tells the account when a workbook is read }
  for var Kind in [ekIncome, ekExpense] do
    if AccountNamed(Sub.SubName, Kind, var Standard) then
      raise ELedgerError.Create('"' + Sub.SubName + '"은 기본 계정의 이름입니다.');

  if Sub.Id = 0 then
  begin
    AStore.Exec('INSERT INTO sub_account (account_code, name) VALUES (:account, :name)',
      ['account', Sub.AccountCode, 'name', Sub.SubName]);
    Sub.Id := AStore.LastId;
  end
  else
    AStore.Atomic(procedure
      begin
        var Moves := AStore.Number('SELECT COUNT(*) FROM sub_account WHERE id = :id AND account_code <> :account',
          ['id', Sub.Id, 'account', Sub.AccountCode]) > 0;
        if Moves and (EntriesOfSub(AStore, Sub.Id) > 0) then
          raise ELedgerError.Create('이 계정으로 적은 거래가 있어 상위 계정을 바꿀 수 없습니다.');
        AStore.Exec('UPDATE sub_account SET account_code = :account, name = :name WHERE id = :id',
          ['account', Sub.AccountCode, 'name', Sub.SubName, 'id', Sub.Id]);
        if Moves then
          for var Table in ['recurring', 'rule'] do
            AStore.Exec('UPDATE ' + Table + ' SET account_code = :account WHERE sub_id = :id',
              ['account', Sub.AccountCode, 'id', Sub.Id]);
      end);
  ASub := Sub;
end;

procedure DeleteSubAccount(AStore: TLedgerStore; AId: Int64);
begin
  if EntriesOfSub(AStore, AId) > 0 then
    raise ELedgerError.Create('이 계정으로 적은 거래가 있어 지울 수 없습니다. 쓰지 않으려면 숨기십시오.');
  AStore.Exec('DELETE FROM sub_account WHERE id = :id', ['id', AId]);
end;

procedure HideAccount(AStore: TLedgerStore; const AChoice: TAccountChoice; AHidden: Boolean);
begin
  if AChoice.SubId <> 0 then
    AStore.Exec('UPDATE sub_account SET hidden = :hidden WHERE id = :id', ['hidden', Ord(AHidden), 'id', AChoice.SubId])
  else
    AStore.Exec('UPDATE account SET hidden = :hidden WHERE code = :code',
      ['hidden', Ord(AHidden), 'code', AChoice.AccountCode]);
end;

function StandardChoice(const AAccount: TAccount): TAccountChoice;
begin
  Result := Default(TAccountChoice);
  Result.AccountCode := AAccount.Code;
  Result.Kind := AAccount.Kind;
  Result.Caption := AAccount.Caption;
end;

function SubChoice(const AAccount: TAccount; const ASub: TSubAccount): TAccountChoice;
begin
  Result := StandardChoice(AAccount);
  Result.SubId := ASub.Id;
  Result.SubName := ASub.SubName;
  Result.Caption := PartMark + ASub.SubName;
  Result.Hidden := ASub.Hidden;
end;

function EveryAccount(AStore: TLedgerStore): TArray<TAccountChoice>;
begin
  Result := nil;
  { the codes with | around them }
  var HiddenCodes := '|';
  var Query := autofree AStore.Open('SELECT code FROM account WHERE hidden = 1', []);
  while not Query.Eof do
  begin
    HiddenCodes := HiddenCodes + Query.Fields[0].AsString + '|';
    Query.Next;
  end;
  var Subs := SubAccounts(AStore);
  for var Account in Accounts do
  begin
    var Standard := StandardChoice(Account);
    Standard.Hidden := Pos('|' + Account.Code + '|', HiddenCodes) > 0;
    Result := Result + [Standard];
    for var Sub in Subs do
      if Sub.AccountCode = Account.Code then
        Result := Result + [SubChoice(Account, Sub)];
  end;
end;

function AccountChoices(AStore: TLedgerStore; const AKinds: TEntryKinds; const AChosenCode: string;
  AChosenSubId: Int64): TArray<TAccountChoice>;
begin
  Result := nil;
  for var Choice in EveryAccount(AStore) do
    if (Choice.Kind in AKinds) and (Choice.AccountCode <> DepreciationAccount) and
      (not Choice.Hidden or ((Choice.AccountCode = AChosenCode) and (Choice.SubId = AChosenSubId))) then
      Result := Result + [Choice];
end;

function IndexOfAccount(const AChoices: TArray<TAccountChoice>; const ACode: string; ASubId: Int64): Integer;
begin
  for var I := 0 to High(AChoices) do
    if (AChoices[I].AccountCode = ACode) and (AChoices[I].SubId = ASubId) then
      Exit(I);
  Result := 0;
end;

function AccountCaptions(const AChoices: TArray<TAccountChoice>): TArray<string>;
begin
  Result := nil;
  for var Choice in AChoices do
    Result := Result + [Choice.Caption];
end;

function ChoiceNamed(AStore: TLedgerStore; const AName: string; AKind: TEntryKind; out AChoice: TAccountChoice): Boolean;
begin
  Result := AccountNamed(AName, AKind, var Account);
  if Result then
  begin
    AChoice := StandardChoice(Account);
    Exit;
  end;
  var Wanted := AName.Replace(' ', '');
  for var Sub in SubAccounts(AStore) do
    if (Sub.SubName.Replace(' ', '') = Wanted) and (AccountOf(Sub.AccountCode).Kind = AKind) then
    begin
      AChoice := SubChoice(AccountOf(Sub.AccountCode), Sub);
      Exit(True);
    end;
end;

function AccountLines(AStore: TLedgerStore): TArray<TAccountLine>;
begin
  Result := nil;
  for var Choice in EveryAccount(AStore) do
  begin
    if not CanHaveSubs(AccountOf(Choice.AccountCode)) then
      Continue;
    var Line: TAccountLine;
    Line.Choice := Choice;
    Line.Entries := if Choice.SubId <> 0 then EntriesOfSub(AStore, Choice.SubId) else
      AStore.Number('SELECT COUNT(*) FROM entry WHERE account_code = :account', ['account', Choice.AccountCode]);
    Result := Result + [Line];
  end;
end;

function AccountListSheet(const ALines: TArray<TAccountLine>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '계정과목';
  Result.AddColumn('구분', 16, caCenter);
  Result.AddColumn('계정과목', 62);
  Result.AddColumn('거래', 20, caRight);
  Result.AddColumn('숨김', 16, caCenter);
  for var Line in ALines do
    Result.AddRow([EntryKindNames[Line.Choice.Kind],
      if Line.Choice.SubId = 0 then Line.Choice.Caption else PartMark + Line.Choice.SubName,
      WonOrBlank(Line.Entries), if Line.Choice.Hidden then '숨김' else ''], if Line.Choice.Hidden then rsMuted else rsNormal);
end;

end.
