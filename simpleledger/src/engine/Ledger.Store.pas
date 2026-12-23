unit Ledger.Store;

{ The ledger file: a SQLite database and the rules every change of it goes by. The windows and the imports both write
  through here, so that a rule holds for all of them. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Variants,
  Data.DB,
  Data.Sql.Components,
  Ledger.Types,
  Ledger.Depreciation;
{$ENDREGION}

type
  TAssetYear = record
    Asset: TAsset;
    { the cost with what was added to it, to the end of the year }
    Cost: Int64;
    { of which this year }
    Added: Int64;
    AccumulatedBefore: Int64;
    WriteOff: TWriteOff;
    { booked this year; 0 not yet }
    Amount: Int64;
    function Accumulated: Int64;
    function BookValue: Int64;
  end;

  { the file is encrypted and the password is not its own }
  ELedgerLocked = class(ELedgerError);

  TLedgerStore = class
  private
    FDatabase: TDatabase;
    FFileName: string;
    FPassword: string;
    FDepth: Integer;
    procedure Connect;
    procedure Upgrade;
    procedure UpgradeTo(AVersion: Integer);
    procedure Fill(AQuery: TQuery; const AArguments: array of Variant);
    function Translated(E: Exception): Exception;
    function ReadEntry(AQuery: TQuery): TEntry;
    function ReadAsset(AQuery: TQuery): TAsset;
    function PartnerIdOf(const AName: string): Variant;
    procedure WriteEntry(var AEntry: TEntry);
    procedure CheckEntry(const AEntry: TEntry);
    procedure RequireOpenYears(ALedgerId: Int64; AFirstYear: Integer);
    procedure CheckAsset(const AAsset: TAsset);
    procedure WriteDeal(const AAsset: TAsset; const ADeal: TAssetDeal; ASale: Boolean);
    function LastDepreciationYear(AAssetId: Int64): Integer;
  public
    constructor Create(const AFileName: string; const APassword: string = '');
    destructor Destroy; override;

    { the named parameters and their values, in pairs; the caller frees it }
    function Open(const ASql: string; const AArguments: array of Variant): TQuery;
    function Exec(const ASql: string; const AArguments: array of Variant): Integer;
    function Number(const ASql: string; const AArguments: array of Variant): Int64;
    { one more parameter, of bytes }
    procedure ExecWithBytes(const ASql: string; const AArguments: array of Variant; const AName: string;
      const ABytes: TBytes);
    { of the row inserted last }
    function LastId: Int64;
    { all of it or nothing; may be nested }
    procedure Atomic(const AWork: TProc);
    { a whole copy, also while the file is in use }
    procedure BackupTo(const AFileName: string);
    { the file is encrypted with it, and '' takes that away; what fails leaves the file as it was }
    procedure ChangePassword(const APassword: string);
    function IsPassword(const APassword: string): Boolean;
    function IsProtected: Boolean;
    { '' when the file is sound }
    function CheckFile: string;
    function FileName: string;

    function Businesses: TArray<TBusiness>;
    function BusinessOf(AId: Int64): TBusiness;
    procedure SaveBusiness(var ABusiness: TBusiness);
    { a general taxpayer became a simple one, or the other way }
    procedure ChangeVatType(ABusinessId: Int64; const AFrom: string; AVatType: TVatType);
    function VatTypeOn(ABusinessId: Int64; const ADay: string): TVatType;

    { letting first, as the forms want it }
    function Ledgers: TArray<TLedger>;
    function LedgerOf(AId: Int64): TLedger;
    procedure SaveLedger(var ALedger: TLedger);

    function Partners: TArray<TPartner>;
    procedure SavePartner(var APartner: TPartner);
    procedure DeletePartner(AId: Int64);

    function EntryOf(AId: Int64): TEntry;
    function Entries(ALedgerId: Int64; const AFrom, AUntil: string): TArray<TEntry>;
    procedure SaveEntry(var AEntry: TEntry);
    procedure DeleteEntry(AId: Int64);
    { the same day, account, partner and amount are in the book }
    function HasEntryLike(const AEntry: TEntry): Boolean;

    function Assets(ALedgerId: Int64): TArray<TAsset>;
    function AssetOf(AId: Int64): TAsset;
    { the purchase is written in the book unless the asset is older than it }
    procedure SaveAsset(var AAsset: TAsset; const ADeal: TAssetDeal);
    function DealOf(AAssetId: Int64; ASale: Boolean): TAssetDeal;
    procedure DeleteAsset(AId: Int64);
    { sold, or scrapped with an amount of 0 }
    procedure DisposeAsset(AId: Int64; const ADay: string; AAmount: Int64; const ADeal: TAssetDeal);
    procedure UndoDisposal(AId: Int64);
    { spending that lengthens its life or raises its value: part of the cost }
    procedure ImproveAsset(AId: Int64; const ADay: string; AAmount: Int64; const ADescription: string;
      const ADeal: TAssetDeal);

    function AssetYear(const AAsset: TAsset; AYear: Integer): TAssetYear;
    { those the ledger had in the year }
    function AssetYears(ALedgerId: Int64; AYear: Integer): TArray<TAssetYear>;
    { AAmount 0 takes the year's depreciation out of the book }
    procedure BookDepreciation(AAssetId: Int64; AYear: Integer; AAmount: Int64);

    function InventoryOf(ALedgerId: Int64; AYear: Integer): TInventory;
    procedure SaveInventory(ALedgerId: Int64; AYear: Integer; const AInventory: TInventory);
    { as the forms count it: a stock not written down is the same at the start and the end }
    function EffectiveInventory(ALedgerId: Int64; AYear: Integer): TInventory;

    function Adjustments(ALedgerId: Int64; AYear: Integer): TArray<TAdjustment>;
    procedure AddAdjustment(ALedgerId: Int64; AYear: Integer; const AAdjustment: TAdjustment);
    procedure DeleteAdjustment(AId: Int64);
    function AdjustmentTotal(ALedgerId: Int64; AYear: Integer; AKind: TAdjustmentKind): Int64;

    function AccountTotal(ALedgerId: Int64; AYear: Integer; const ACode: string): Int64;
    { the revenue the limits are compared with; ALedgerId's own book when nothing was entered. Unknown when neither is there }
    function RevenueOf(ALedgerId: Int64; AYear: Integer): Int64;
    procedure SavePriorRevenue(ALedgerId: Int64; AYear: Integer; AAmount: Int64);

    function IsClosed(ALedgerId: Int64; AYear: Integer): Boolean;
    procedure CloseYear(ALedgerId: Int64; AYear: Integer; AClosed: Boolean);
  end;

function EmptyInventory: TInventory;
function FirstDay(AYear: Integer): string;
function LastDay(AYear: Integer): string;
{ an encrypted database: only its page size and the like can be read }
function NeedsPassword(const AFileName: string): Boolean;
{ through a copy that is looked over before it takes the place of the file; the former file, when it could not be deleted }
function Reencrypt(const AFileName, AOldPassword, ANewPassword: string): string;
const
  PinLength = 6;

{ why it is no good, or '' }
function ProblemOfPin(const APin: string): string;
{ the copies made on closing, one for each day of the week }
function DailyBackup(const AFileName: string; ADay: TDateTime): string;
function DailyBackups(const AFileName: string): TArray<string>;

{ the parts of a year a list is shown by: the year, its months, quarters and halves }
function PeriodNames: TArray<string>;
procedure PeriodDays(AYear, APeriod: Integer; out AFrom, AUntil: string);
{ the shortest part that holds both days, which are of one year }
function PeriodHolding(const AFrom, AUntil: string): Integer;

{ raises what is wrong with it; the name and the days in the form they are kept }
procedure CheckBusiness(var ABusiness: TBusiness);

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Data.Sql.SQLite.Api,
  Ledger.Schema;
{$ENDREGION}

const
  EntryColumns = 'e.id, e.ledger_id, e.entry_date, e.kind, e.account_code, e.description, e.partner_name, e.amount, ' +
    'e.vat, e.evidence, e.payment, e.sales_count, e.memo, COALESCE(e.asset_id, 0) AS asset_ref, ' +
    'COALESCE(e.sub_id, 0) AS sub_ref, COALESCE((SELECT s.name FROM sub_account s WHERE s.id = e.sub_id), '''') AS sub_name';
  AssetColumns = 'a.id, a.ledger_id, a.kind, a.name, a.acquired_on, a.cost, a.method, a.life_years, a.opening_year, ' +
    'a.opening_accumulated, COALESCE(a.disposed_on, '''') AS disposed_day, a.disposed_amount';

function EmptyInventory: TInventory;
begin
  Result.GoodsOpening := Unknown;
  Result.GoodsClosing := Unknown;
  Result.MaterialOpening := Unknown;
  Result.MaterialClosing := Unknown;
end;

function FirstDay(AYear: Integer): string;
begin
  Result := Format('%.4d-01-01', [AYear]);
end;

function LastDay(AYear: Integer): string;
begin
  Result := Format('%.4d-12-31', [AYear]);
end;

function PeriodNames: TArray<string>;
begin
  Result := ['연간'];
  for var I := 1 to 12 do
    Result := Result + [IntToStr(I) + '월'];
  for var I := 1 to 4 do
    Result := Result + [IntToStr(I) + '분기'];
  Result := Result + ['상반기', '하반기'];
end;

procedure PeriodDays(AYear, APeriod: Integer; out AFrom, AUntil: string);
begin
  var Month := 1;
  var Count := 12;
  if APeriod in [1..12] then
  begin
    Month := APeriod;
    Count := 1;
  end
  else if APeriod in [13..16] then
  begin
    Month := (APeriod - 13) * 3 + 1;
    Count := 3;
  end
  else if APeriod in [17, 18] then
  begin
    Month := (APeriod - 17) * 6 + 1;
    Count := 6;
  end;
  AFrom := Format('%.4d-%.2d-01', [AYear, Month]);
  AUntil := DayText(IncMonth(DayValue(AFrom), Count) - 1);
end;

function PeriodHolding(const AFrom, AUntil: string): Integer;
begin
  var First := StrToInt(Copy(AFrom, 6, 2)) - 1;
  var Last := StrToInt(Copy(AUntil, 6, 2)) - 1;
  Result := if First = Last then First + 1
    else if First div 3 = Last div 3 then First div 3 + 13
    else if First div 6 = Last div 6 then First div 6 + 17 else 0;
end;

function BlankIsNull(const AText: string): Variant;
begin
  if AText = '' then
    Result := Null
  else
    Result := AText;
end;

function UnknownIsNull(AAmount: Int64): Variant;
begin
  if AAmount = Unknown then
    Result := Null
  else
    Result := AAmount;
end;

function TAssetYear.Accumulated: Int64;
begin
  Result := AccumulatedBefore + Amount;
end;

function TAssetYear.BookValue: Int64;
begin
  Result := Cost - Accumulated;
end;

{ TLedgerStore }

constructor TLedgerStore.Create(const AFileName: string; const APassword: string);
begin
  inherited Create;
  { looked for here: the first call into a missing DLL ends in an exception that says nothing }
  if LoadLibrary(SQLiteDll) = 0 then
    raise ELedgerError.Create('SQLite 엔진(' + SQLiteDll + ')을 찾을 수 없습니다. ' + ExtractFileName(ParamStr(0)) +
      '와 같은 폴더에 있어야 합니다.');
  FFileName := AFileName;
  FPassword := APassword;
  Connect;
end;

{ a database that is open and can be read; the caller frees it }
function OpenedDatabase(const AFileName, APassword: string): TDatabase;
begin
  var Locked := NeedsPassword(AFileName);
  if Locked and (APassword = '') then
    raise ELedgerLocked.Create('PIN이 필요한 장부 파일입니다.');
  Result := TDatabase.Create(nil);
  try
    Result.Driver := dbSQLite;
    Result.DatabaseName := AFileName;
    { a pool would keep the file, and its password, after it is closed }
    Result.Pooling.Enabled := False;
    if Locked then
      Result.Password := APassword;
    Result.Connected := True;
    { the first reading is what a wrong password fails at }
    var Query := autofree TQuery.Create(nil);
    Query.Database := Result;
    Query.SQL.Text := 'SELECT COUNT(*) FROM sqlite_master';
    Query.Open;
  except
    on E: Exception do
    begin
      Result.Free;
      if Locked and (Pos('not a database', E.Message) > 0) then
        raise ELedgerLocked.Create('PIN이 맞지 않습니다.');
      raise;
    end;
  end;
end;

function ValueOf(ADatabase: TDatabase; const ASql: string): string;
begin
  var Query := autofree TQuery.Create(nil);
  Query.Database := ADatabase;
  Query.SQL.Text := ASql;
  Query.Open;
  Result := if Query.IsEmpty then '' else Query.Fields[0].AsString;
end;

procedure Run(ADatabase: TDatabase; const ASql: string);
begin
  var Query := autofree TQuery.Create(nil);
  Query.Database := ADatabase;
  Query.SQL.Text := ASql;
  Query.ExecSQL;
end;

function Quoted(const AText: string): string;
begin
  Result := '''' + AText.Replace('''', '''''') + '''';
end;

function NeedsPassword(const AFileName: string): Boolean;
begin
  Result := False;
  if not FileExists(AFileName) then
    Exit;
  var Head: array[0..23] of Byte;
  var Stream := autofree TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  if Stream.Read(Head, SizeOf(Head)) < SizeOf(Head) then
    Exit;
  { the name of the format is gone, and the fractions of a page, which are always these, are not }
  Result := not ((Head[0] = Ord('S')) and (Head[1] = Ord('Q')) and (Head[2] = Ord('L')) and (Head[3] = Ord('i'))) and
    (Head[21] = 64) and (Head[22] = 32) and (Head[23] = 32);
end;

function Reencrypt(const AFileName, AOldPassword, ANewPassword: string): string;
begin
  var Fresh := AFileName + '.new';
  var Former := AFileName + '.old';
  for var Leftover in [Fresh, Former] do
    if FileExists(Leftover) and not DeleteFile(Leftover) then
      raise ELedgerError.Create('파일을 바꿀 수 없습니다: ' + Leftover);
  try
    var Version: string;
    begin
      var Source := autofree OpenedDatabase(AFileName, AOldPassword);
      Version := ValueOf(Source, 'PRAGMA user_version');
      Run(Source, 'VACUUM INTO ' + Quoted(Fresh));
    end;
    begin
      var Copied := autofree OpenedDatabase(Fresh, AOldPassword);
      { a file with a log beside it is not encrypted anew }
      if not SameText(ValueOf(Copied, 'PRAGMA journal_mode = DELETE'), 'delete') then
        raise ELedgerError.Create('장부 파일의 암호를 바꿀 수 없습니다.');
      Run(Copied, 'PRAGMA rekey = ' + Quoted(ANewPassword));
    end;
    begin
      var Checked := autofree OpenedDatabase(Fresh, ANewPassword);
      if (NeedsPassword(Fresh) <> (ANewPassword <> '')) or (ValueOf(Checked, 'PRAGMA user_version') <> Version) or
        not SameText(ValueOf(Checked, 'PRAGMA integrity_check'), 'ok') then
        raise ELedgerError.Create('암호를 바꾼 사본이 온전하지 않아 원래 파일을 그대로 두었습니다.');
    end;
    if not RenameFile(AFileName, Former) then
      raise ELedgerError.Create('다른 프로그램이 장부 파일을 쓰고 있어 암호를 바꿀 수 없습니다: ' + AFileName);
    if not RenameFile(Fresh, AFileName) then
    begin
      RenameFile(Former, AFileName);
      raise ELedgerError.Create('장부 파일을 바꿀 수 없습니다: ' + AFileName);
    end;
  except
    on E: Exception do
    begin
      if FileExists(Fresh) then
        DeleteFile(Fresh);
      if E is EDatabaseError then
        raise ELedgerError.Create('장부 파일의 암호를 바꾸지 못했습니다: ' + AFileName + sLineBreak + E.Message);
      raise;
    end;
  end;
  Result := if DeleteFile(Former) then '' else Former;
end;

function ProblemOfPin(const APin: string): string;
begin
  Result := '';
  if Length(APin) <> PinLength then
    Exit('PIN은 숫자 6자리입니다.');
  var Same := True;
  var Rising := True;
  var Falling := True;
  for var I := 1 to PinLength do
  begin
    if not CharInSet(APin[I], ['0'..'9']) then
      Exit('PIN은 숫자 6자리입니다.');
    if I = 1 then
      Continue;
    var Step := Ord(APin[I]) - Ord(APin[I - 1]);
    Same := Same and (Step = 0);
    Rising := Rising and (Step = 1);
    Falling := Falling and (Step = -1);
  end;
  if Same or Rising or Falling then
    Result := '같은 숫자나 이어지는 숫자는 PIN으로 쓸 수 없습니다.';
end;

function DailyBackup(const AFileName: string; ADay: TDateTime): string;
const
  Days: array[1..7] of string = ('sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat');
begin
  Result := ExtractFilePath(AFileName) + 'backup' + PathDelim + ChangeFileExt(ExtractFileName(AFileName), '') + '-' +
    Days[DayOfWeek(ADay)] + '.db';
end;

function DailyBackups(const AFileName: string): TArray<string>;
begin
  Result := nil;
  for var I := 0 to 6 do
    if FileExists(DailyBackup(AFileName, Date + I)) then
      Result := Result + [DailyBackup(AFileName, Date + I)];
end;

procedure TLedgerStore.Connect;
begin
  try
    FDatabase := OpenedDatabase(FFileName, FPassword);
    { of a file without protection it is not the password }
    if not NeedsPassword(FFileName) then
      FPassword := '';
    { what is sorted on the disk would be there for all to read }
    Exec('PRAGMA temp_store = MEMORY', []);
    Exec('PRAGMA foreign_keys = ON', []);
    if Number('PRAGMA foreign_keys', []) <> 1 then
      raise ELedgerError.Create('SQLite의 외래 키 검사를 켤 수 없습니다.');
    Upgrade;
  except
    on E: EDatabaseError do
      raise ELedgerError.Create('장부 파일을 열지 못했습니다: ' + FFileName + sLineBreak + E.Message);
  end;
end;

procedure TLedgerStore.ChangePassword(const APassword: string);
begin
  if FDepth > 0 then
    raise ELedgerError.Create('저장하는 중에는 암호를 바꿀 수 없습니다.');
  FreeAndNil(FDatabase);
  var Former := '';
  try
    Former := Reencrypt(FFileName, FPassword, APassword);
    FPassword := APassword;
  finally
    Connect;
  end;
  if Former <> '' then
    raise ELedgerError.Create('암호는 바꾸었지만 바꾸기 전의 파일이 남아 있습니다. 직접 지우십시오: ' + Former);
end;

function TLedgerStore.IsPassword(const APassword: string): Boolean;
begin
  Result := APassword = FPassword;
end;

function TLedgerStore.IsProtected: Boolean;
begin
  Result := FPassword <> '';
end;

destructor TLedgerStore.Destroy;
begin
  FDatabase.Free;
  inherited;
end;

procedure TLedgerStore.Upgrade;
begin
  var Version := Number('PRAGMA user_version', []);
  if Version > SchemaVersion then
    raise ELedgerError.Create('더 새로운 버전의 프로그램에서 만든 장부 파일입니다.');
  if (Version = 0) and (Number('SELECT COUNT(*) FROM sqlite_master', []) > 0) then
    raise ELedgerError.Create('간편장부 파일이 아닙니다.');

  for var I := Version + 1 to SchemaVersion do
    UpgradeTo(I);
end;

procedure TLedgerStore.UpgradeTo(AVersion: Integer);
begin
  Atomic(procedure
    begin
      for var Statement in SchemaStatements(AVersion) do
        Exec(Statement, []);

      if AVersion = 1 then
      begin
        var Position := 0;
        for var Account in Accounts do
        begin
          Inc(Position);
          Exec('INSERT INTO account (code, kind, caption, form_line, position) VALUES (:code, :kind, :caption, :line, :pos)',
            ['code', Account.Code, 'kind', Ord(Account.Kind), 'caption', Account.Caption, 'line', Account.FormLine,
            'pos', Position]);
        end;
      end;
      Exec('PRAGMA user_version = ' + IntToStr(AVersion), []);
    end);
end;

procedure TLedgerStore.Fill(AQuery: TQuery; const AArguments: array of Variant);
begin
  var I := 0;
  while I < High(AArguments) do
  begin
    AQuery.ParamByName(string(AArguments[I])).Value := AArguments[I + 1];
    Inc(I, 2);
  end;
end;

{ what the schema refused, in the user's words }
function TLedgerStore.Translated(E: Exception): Exception;
begin
  var Text := E.Message;
  if Pos('YEAR_CLOSED', Text) > 0 then
    Result := ELedgerError.Create('마감한 연도의 장부는 고칠 수 없습니다. 고치려면 먼저 마감을 푸십시오.')
  else if Pos('partner.name', Text) > 0 then
    Result := ELedgerError.Create('같은 상호의 거래처가 이미 있습니다.')
  else if Pos('partner.reg_no', Text) > 0 then
    Result := ELedgerError.Create('같은 사업자등록번호의 거래처가 이미 있습니다.')
  else if Pos('asset.ledger_id, asset.name', Text) > 0 then
    Result := ELedgerError.Create('같은 이름의 자산이 이미 있습니다.')
  else if Pos('source.ledger_id, source.name', Text) > 0 then
    Result := ELedgerError.Create('같은 이름의 결제수단이 이미 있습니다.')
  else if Pos('sub_account.name', Text) > 0 then
    Result := ELedgerError.Create('같은 이름의 계정이 이미 있습니다.')
  else if Pos('ledger.business_id, ledger.income_type', Text) > 0 then
    Result := ELedgerError.Create('이 사업장에는 같은 소득의 장부가 이미 있습니다.')
  else
    Result := ELedgerError.Create('장부 파일에 쓰지 못했습니다. ' + Text);
end;

function TLedgerStore.Open(const ASql: string; const AArguments: array of Variant): TQuery;
begin
  Result := TQuery.Create(nil);
  try
    Result.Database := FDatabase;
    Result.SQL.Text := ASql;
    Fill(Result, AArguments);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TLedgerStore.Exec(const ASql: string; const AArguments: array of Variant): Integer;
begin
  var Query := autofree TQuery.Create(nil);
  Query.Database := FDatabase;
  { the schema has no parameters, and its triggers would be searched for some }
  Query.ParamCheck := Length(AArguments) > 0;
  Query.SQL.Text := ASql;
  Fill(Query, AArguments);
  try
    Query.ExecSQL;
  except
    on E: EDatabaseError do
      raise Translated(E);
  end;
  Result := Query.RowsAffected;
end;

procedure TLedgerStore.ExecWithBytes(const ASql: string; const AArguments: array of Variant; const AName: string;
  const ABytes: TBytes);
begin
  var Query := autofree TQuery.Create(nil);
  Query.Database := FDatabase;
  Query.SQL.Text := ASql;
  Fill(Query, AArguments);
  Query.ParamByName(AName).AsBytes := ABytes;
  try
    Query.ExecSQL;
  except
    on E: EDatabaseError do
      raise Translated(E);
  end;
end;

function TLedgerStore.Number(const ASql: string; const AArguments: array of Variant): Int64;
begin
  var Query := autofree Open(ASql, AArguments);
  Result := if Query.IsEmpty or Query.Fields[0].IsNull then 0 else Query.Fields[0].AsLargeInt;
end;

function TLedgerStore.LastId: Int64;
begin
  Result := Number('SELECT last_insert_rowid()', []);
end;

procedure TLedgerStore.Atomic(const AWork: TProc);
begin
  if FDepth > 0 then
  begin
    AWork();
    Exit;
  end;

  FDatabase.StartTransaction;
  Inc(FDepth);
  try
    try
      AWork();
      FDatabase.Commit;
    except
      FDatabase.Rollback;
      raise;
    end;
  finally
    Dec(FDepth);
  end;
end;

procedure TLedgerStore.BackupTo(const AFileName: string);
begin
  { VACUUM INTO wants a new file: written beside the old copy, which goes only when the new one is whole }
  var Fresh := AFileName + '.new';
  if FileExists(Fresh) then
    DeleteFile(Fresh);
  Exec('VACUUM INTO ''' + Fresh.Replace('''', '''''') + '''', []);
  if FileExists(AFileName) and not DeleteFile(AFileName) then
    raise ELedgerError.Create('백업 파일을 바꿀 수 없습니다: ' + AFileName);
  if not RenameFile(Fresh, AFileName) then
    raise ELedgerError.Create('백업 파일을 만들 수 없습니다: ' + AFileName);
end;

function TLedgerStore.CheckFile: string;
begin
  var Integrity := autofree Open('PRAGMA integrity_check', []);
  Result := Integrity.Fields[0].AsString;
  if SameText(Result, 'ok') then
    Result := '';
  var Orphans := autofree Open('PRAGMA foreign_key_check', []);
  if not Orphans.IsEmpty then
    Result := Trim(Result + ' foreign_key_check: ' + Orphans.Fields[0].AsString);
end;

function TLedgerStore.FileName: string;
begin
  Result := FFileName;
end;

{ who and where }

function TLedgerStore.Businesses: TArray<TBusiness>;
begin
  Result := nil;
  var Query := autofree Open('''
    SELECT b.id, b.trade_name, b.reg_no, b.address, b.opened_on, COALESCE(b.closed_on, '') AS closed_day,
      b.small_business, (SELECT v.vat_type FROM vat_period v WHERE v.business_id = b.id
        ORDER BY v.valid_from DESC LIMIT 1) AS vat_type
    FROM business b ORDER BY b.id
    ''', []);
  while not Query.Eof do
  begin
    var Business: TBusiness;
    Business.Id := Query.Fields[0].AsLargeInt;
    Business.TradeName := Query.Fields[1].AsString;
    Business.RegNo := Query.Fields[2].AsString;
    Business.Address := Query.Fields[3].AsString;
    Business.OpenedOn := Query.Fields[4].AsString;
    Business.ClosedOn := Query.Fields[5].AsString;
    Business.SmallBusiness := Query.Fields[6].AsInteger = 1;
    Business.VatType := TVatType(Query.Fields[7].AsInteger);
    Result := Result + [Business];
    Query.Next;
  end;
end;

function TLedgerStore.BusinessOf(AId: Int64): TBusiness;
begin
  for var Business in Businesses do
    if Business.Id = AId then
      Exit(Business);
  raise ELedgerError.Create('없는 사업장입니다.');
end;

procedure CheckBusiness(var ABusiness: TBusiness);
begin
  ABusiness.TradeName := Trim(ABusiness.TradeName);
  if ABusiness.TradeName = '' then
    raise ELedgerError.Create('상호를 적으십시오.');
  { a person hired for services has none }
  if (ABusiness.RegNo <> '') and not IsRegNo(ABusiness.RegNo) then
    raise ELedgerError.Create('사업자등록번호가 맞지 않습니다.');
  if not TryParseDay(ABusiness.OpenedOn, ABusiness.OpenedOn) then
    raise ELedgerError.Create('개업일을 고르십시오.');
  if (ABusiness.ClosedOn <> '') and not TryParseDay(ABusiness.ClosedOn, ABusiness.ClosedOn) then
    raise ELedgerError.Create('폐업일이 날짜가 아닙니다.');
  if (ABusiness.ClosedOn <> '') and (ABusiness.ClosedOn < ABusiness.OpenedOn) then
    raise ELedgerError.Create('폐업일이 개업일보다 빠릅니다.');
end;

procedure TLedgerStore.SaveBusiness(var ABusiness: TBusiness);
begin
  var Business := ABusiness;
  CheckBusiness(Business);
  Atomic(procedure
    begin
      if Business.Id = 0 then
      begin
        Exec('INSERT INTO business (trade_name, reg_no, address, opened_on, closed_on, small_business) ' +
          'VALUES (:name, :reg, :address, :opened, :closed, :small)', ['name', Business.TradeName,
          'reg', DigitsOf(Business.RegNo), 'address', Trim(Business.Address), 'opened', Business.OpenedOn,
          'closed', BlankIsNull(Business.ClosedOn), 'small', Ord(Business.SmallBusiness)]);
        Business.Id := LastId;
        Exec('INSERT INTO vat_period (business_id, valid_from, vat_type) VALUES (:id, :day, :vat)',
          ['id', Business.Id, 'day', Business.OpenedOn, 'vat', Ord(Business.VatType)]);
      end
      else
      begin
        Exec('UPDATE business SET trade_name = :name, reg_no = :reg, address = :address, opened_on = :opened, ' +
          'closed_on = :closed, small_business = :small WHERE id = :id', ['name', Business.TradeName,
          'reg', DigitsOf(Business.RegNo), 'address', Trim(Business.Address), 'opened', Business.OpenedOn,
          'closed', BlankIsNull(Business.ClosedOn), 'small', Ord(Business.SmallBusiness), 'id', Business.Id]);
      end;
    end);
  ABusiness := Business;
end;

procedure TLedgerStore.ChangeVatType(ABusinessId: Int64; const AFrom: string; AVatType: TVatType);
begin
  var Day := '';
  if not TryParseDay(AFrom, Day) then
    raise ELedgerError.Create('과세유형을 바꾼 날이 날짜가 아닙니다.');
  if (AVatType <> vtGeneral) and (Number('''
    SELECT COUNT(*) FROM entry e JOIN ledger l ON l.id = e.ledger_id
    WHERE l.business_id = :id AND e.entry_date >= :day AND e.vat <> 0
    ''', ['id', ABusinessId, 'day', Day]) > 0) then
    raise ELedgerError.Create('그날 뒤에 부가세를 나누어 적은 거래가 있습니다. 먼저 그 거래를 고치십시오.');
  Exec('INSERT OR REPLACE INTO vat_period (business_id, valid_from, vat_type) VALUES (:id, :day, :vat)',
    ['id', ABusinessId, 'day', Day, 'vat', Ord(AVatType)]);
end;

function TLedgerStore.VatTypeOn(ABusinessId: Int64; const ADay: string): TVatType;
begin
  { before the first period: as the business began }
  Result := TVatType(Number('''
    SELECT COALESCE(
      (SELECT vat_type FROM vat_period WHERE business_id = :id AND valid_from <= :day ORDER BY valid_from DESC LIMIT 1),
      (SELECT vat_type FROM vat_period WHERE business_id = :id ORDER BY valid_from LIMIT 1))
    ''', ['id', ABusinessId, 'day', ADay]));
end;

function TLedgerStore.Ledgers: TArray<TLedger>;
begin
  Result := nil;
  var Query := autofree Open('''
    SELECT l.id, l.business_id, b.trade_name, l.income_type, l.industry, l.industry_code, l.scale_group, l.professional
    FROM ledger l JOIN business b ON b.id = l.business_id ORDER BY l.income_type, b.id
    ''', []);
  while not Query.Eof do
  begin
    var Ledger: TLedger;
    Ledger.Id := Query.Fields[0].AsLargeInt;
    Ledger.BusinessId := Query.Fields[1].AsLargeInt;
    Ledger.TradeName := Query.Fields[2].AsString;
    Ledger.IncomeType := Query.Fields[3].AsInteger;
    Ledger.Industry := Query.Fields[4].AsString;
    Ledger.IndustryCode := Query.Fields[5].AsString;
    Ledger.ScaleGroup := TScaleGroup(Query.Fields[6].AsInteger);
    Ledger.Professional := Query.Fields[7].AsInteger = 1;
    Result := Result + [Ledger];
    Query.Next;
  end;
end;

function TLedgerStore.LedgerOf(AId: Int64): TLedger;
begin
  for var Ledger in Ledgers do
    if Ledger.Id = AId then
      Exit(Ledger);
  raise ELedgerError.Create('없는 장부입니다.');
end;

procedure TLedgerStore.SaveLedger(var ALedger: TLedger);
begin
  if (ALedger.IndustryCode <> '') and
    ((Length(ALedger.IndustryCode) <> 6) or (DigitsOf(ALedger.IndustryCode) <> ALedger.IndustryCode)) then
    raise ELedgerError.Create('주업종코드는 여섯 자리 숫자입니다.');
  if ALedger.Id = 0 then
  begin
    Exec('INSERT INTO ledger (business_id, income_type, industry, industry_code, scale_group, professional) ' +
      'VALUES (:business, :type, :industry, :code, :scale, :professional)', ['business', ALedger.BusinessId,
      'type', ALedger.IncomeType, 'industry', Trim(ALedger.Industry), 'code', ALedger.IndustryCode,
      'scale', Ord(ALedger.ScaleGroup), 'professional', Ord(ALedger.Professional)]);
    ALedger.Id := LastId;
  end
  else
    Exec('UPDATE ledger SET industry = :industry, industry_code = :code, scale_group = :scale, ' +
      'professional = :professional WHERE id = :id', ['industry', Trim(ALedger.Industry), 'code', ALedger.IndustryCode,
      'scale', Ord(ALedger.ScaleGroup), 'professional', Ord(ALedger.Professional), 'id', ALedger.Id]);
end;

{ partners }

function TLedgerStore.Partners: TArray<TPartner>;
begin
  Result := nil;
  var Query := autofree Open('SELECT id, name, reg_no, pay_months, pay_day FROM partner ORDER BY name', []);
  while not Query.Eof do
  begin
    var Partner: TPartner;
    Partner.Id := Query.Fields[0].AsLargeInt;
    Partner.PartnerName := Query.Fields[1].AsString;
    Partner.RegNo := Query.Fields[2].AsString;
    Partner.PayMonths := Query.Fields[3].AsInteger;
    Partner.PayDay := Query.Fields[4].AsInteger;
    Result := Result + [Partner];
    Query.Next;
  end;
end;

procedure TLedgerStore.SavePartner(var APartner: TPartner);
begin
  APartner.PartnerName := Trim(APartner.PartnerName);
  if APartner.PartnerName = '' then
    raise ELedgerError.Create('상호를 적으십시오.');
  if (APartner.RegNo <> '') and not IsRegNo(APartner.RegNo) then
    raise ELedgerError.Create('사업자등록번호가 맞지 않습니다.');
  if (APartner.PayDay < 0) or (APartner.PayDay > (if APartner.PayMonths = 0 then 180 else 31)) or
    ((APartner.PayMonths > 0) and (APartner.PayDay = 0)) then
    raise ELedgerError.Create(if APartner.PayMonths = 0 then '외상 결제는 거래 뒤 180일까지입니다.' else '외상 결제일은 1에서 31까지입니다.');
  APartner.RegNo := DigitsOf(APartner.RegNo);

  if APartner.Id = 0 then
  begin
    Exec('INSERT INTO partner (name, reg_no, pay_months, pay_day) VALUES (:name, :reg, :months, :day)',
      ['name', APartner.PartnerName, 'reg', APartner.RegNo, 'months', APartner.PayMonths, 'day', APartner.PayDay]);
    APartner.Id := LastId;
  end
  else
    Exec('UPDATE partner SET name = :name, reg_no = :reg, pay_months = :months, pay_day = :day WHERE id = :id',
      ['name', APartner.PartnerName, 'reg', APartner.RegNo, 'months', APartner.PayMonths, 'day', APartner.PayDay,
      'id', APartner.Id]);
end;

procedure TLedgerStore.DeletePartner(AId: Int64);
begin
  if Number('SELECT COUNT(*) FROM entry WHERE partner_id = :id', ['id', AId]) > 0 then
    raise ELedgerError.Create('이 거래처와 거래한 내용이 장부에 있어 지울 수 없습니다.');
  Exec('DELETE FROM partner WHERE id = :id', ['id', AId]);
end;

function TLedgerStore.PartnerIdOf(const AName: string): Variant;
begin
  var Id := Number('SELECT id FROM partner WHERE name = :name', ['name', AName]);
  if Id = 0 then
    Result := Null
  else
    Result := Id;
end;

{ entries }

function TLedgerStore.ReadEntry(AQuery: TQuery): TEntry;
begin
  Result.Id := AQuery.Fields[0].AsLargeInt;
  Result.LedgerId := AQuery.Fields[1].AsLargeInt;
  Result.EntryDate := AQuery.Fields[2].AsString;
  Result.Kind := TEntryKind(AQuery.Fields[3].AsInteger);
  Result.AccountCode := AQuery.Fields[4].AsString;
  Result.Description := AQuery.Fields[5].AsString;
  Result.PartnerName := AQuery.Fields[6].AsString;
  Result.Amount := AQuery.Fields[7].AsLargeInt;
  Result.Vat := AQuery.Fields[8].AsLargeInt;
  Result.Evidence := TEvidence(AQuery.Fields[9].AsInteger);
  Result.Payment := TPayment(AQuery.Fields[10].AsInteger);
  Result.SalesCount := AQuery.Fields[11].AsInteger;
  Result.Memo := AQuery.Fields[12].AsString;
  Result.AssetId := AQuery.Fields[13].AsLargeInt;
  Result.SubId := AQuery.Fields[14].AsLargeInt;
  Result.SubName := AQuery.Fields[15].AsString;
end;

function TLedgerStore.EntryOf(AId: Int64): TEntry;
begin
  var Query := autofree Open('SELECT ' + EntryColumns + ' FROM entry e WHERE e.id = :id', ['id', AId]);
  if Query.IsEmpty then
    raise ELedgerError.Create('없는 거래입니다.');
  Result := ReadEntry(Query);
end;

function TLedgerStore.Entries(ALedgerId: Int64; const AFrom, AUntil: string): TArray<TEntry>;
begin
  var Query := autofree Open('SELECT ' + EntryColumns + ' FROM entry e WHERE e.ledger_id = :ledger ' +
    'AND e.entry_date BETWEEN :first AND :last ORDER BY e.entry_date, e.id',
    ['ledger', ALedgerId, 'first', AFrom, 'last', AUntil]);
  SetLength(Result, Query.RecordCount);
  var Position := 0;
  while not Query.Eof do
  begin
    Result[Position] := ReadEntry(Query);
    Inc(Position);
    Query.Next;
  end;
  SetLength(Result, Position);
end;

procedure TLedgerStore.CheckEntry(const AEntry: TEntry);
begin
  if AEntry.Description = '' then
    raise ELedgerError.Create('거래내용을 적으십시오.');
  if AEntry.Amount = 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  if AccountOf(AEntry.AccountCode).Kind <> AEntry.Kind then
    raise ELedgerError.Create('계정과목이 거래 구분과 맞지 않습니다.');
  if (AEntry.SubId <> 0) and (Number('SELECT COUNT(*) FROM sub_account WHERE id = :id AND account_code = :account',
    ['id', AEntry.SubId, 'account', AEntry.AccountCode]) = 0) then
    raise ELedgerError.Create('세부 계정이 계정과목과 맞지 않습니다.');
  if (AEntry.Vat <> 0) and (VatTypeOn(LedgerOf(AEntry.LedgerId).BusinessId, AEntry.EntryDate) <> vtGeneral) then
    raise ELedgerError.Create('간이과세자와 면세사업자는 부가세를 나누지 않고 금액에 모두 적습니다.');
  if (AEntry.Vat <> 0) and ((AEntry.Vat > 0) <> (AEntry.Amount > 0)) then
    raise ELedgerError.Create('금액과 부가세의 부호가 다릅니다.');
end;

procedure TLedgerStore.WriteEntry(var AEntry: TEntry);
begin
  var AssetRef: Variant := Null;
  if AEntry.AssetId <> 0 then
    AssetRef := AEntry.AssetId;
  var SubRef: Variant := Null;
  if AEntry.SubId <> 0 then
    SubRef := AEntry.SubId;

  if AEntry.Id = 0 then
  begin
    Exec('''
      INSERT INTO entry (ledger_id, entry_date, kind, account_code, description, partner_id, partner_name, amount, vat,
        evidence, payment, sales_count, memo, asset_id, sub_id)
      VALUES (:ledger, :day, :kind, :account, :description, :partner, :partner_name, :amount, :vat, :evidence, :payment,
        :sales, :memo, :asset, :sub)
      ''', ['ledger', AEntry.LedgerId, 'day', AEntry.EntryDate, 'kind', Ord(AEntry.Kind), 'account', AEntry.AccountCode,
      'description', AEntry.Description, 'partner', PartnerIdOf(AEntry.PartnerName), 'partner_name', AEntry.PartnerName,
      'amount', AEntry.Amount, 'vat', AEntry.Vat, 'evidence', Ord(AEntry.Evidence), 'payment', Ord(AEntry.Payment),
      'sales', AEntry.SalesCount, 'memo', AEntry.Memo, 'asset', AssetRef, 'sub', SubRef]);
    AEntry.Id := LastId;
  end
  else
    Exec('''
      UPDATE entry SET entry_date = :day, kind = :kind, account_code = :account, sub_id = :sub, description = :description,
        partner_id = :partner, partner_name = :partner_name, amount = :amount, vat = :vat, evidence = :evidence,
        payment = :payment, sales_count = :sales, memo = :memo, changed_at = datetime('now', 'localtime')
      WHERE id = :id
      ''', ['day', AEntry.EntryDate, 'kind', Ord(AEntry.Kind), 'account', AEntry.AccountCode,
      'description', AEntry.Description, 'partner', PartnerIdOf(AEntry.PartnerName), 'partner_name', AEntry.PartnerName,
      'amount', AEntry.Amount, 'vat', AEntry.Vat, 'evidence', Ord(AEntry.Evidence), 'payment', Ord(AEntry.Payment),
      'sales', AEntry.SalesCount, 'memo', AEntry.Memo, 'sub', SubRef, 'id', AEntry.Id]);
end;

procedure TLedgerStore.SaveEntry(var AEntry: TEntry);
begin
  if not TryParseDay(AEntry.EntryDate, AEntry.EntryDate) then
    raise ELedgerError.Create('일자가 날짜가 아닙니다.');
  AEntry.Description := Trim(AEntry.Description);
  AEntry.PartnerName := Trim(AEntry.PartnerName);
  AEntry.Memo := Trim(AEntry.Memo);
  if AEntry.AccountCode <> 'sales' then
    AEntry.SalesCount := 0;

  { their amounts belong to the asset's own numbers }
  if (AEntry.AssetId <> 0) or (AEntry.Kind in [ekAssetBuy, ekAssetSell]) or
    (AEntry.AccountCode = DepreciationAccount) then
    raise ELedgerError.Create('사업용 자산과 감가상각비는 자산대장에서 적습니다.');
  if (AEntry.Id <> 0) and (EntryOf(AEntry.Id).AssetId <> 0) then
    raise ELedgerError.Create('사업용 자산과 감가상각비는 자산대장에서 고칩니다.');

  CheckEntry(AEntry);
  WriteEntry(AEntry);
end;

procedure TLedgerStore.DeleteEntry(AId: Int64);
begin
  if EntryOf(AId).AssetId <> 0 then
    raise ELedgerError.Create('사업용 자산과 감가상각비는 자산대장에서 지웁니다.');
  Exec('DELETE FROM entry WHERE id = :id', ['id', AId]);
end;

function TLedgerStore.HasEntryLike(const AEntry: TEntry): Boolean;
begin
  Result := Number('''
    SELECT COUNT(*) FROM entry WHERE ledger_id = :ledger AND entry_date = :day AND account_code = :account
      AND partner_name = :partner AND amount = :amount AND description = :description
    ''', ['ledger', AEntry.LedgerId, 'day', AEntry.EntryDate, 'account', AEntry.AccountCode,
    'partner', AEntry.PartnerName, 'amount', AEntry.Amount, 'description', AEntry.Description]) > 0;
end;

{ assets }

function TLedgerStore.ReadAsset(AQuery: TQuery): TAsset;
begin
  Result.Id := AQuery.Fields[0].AsLargeInt;
  Result.LedgerId := AQuery.Fields[1].AsLargeInt;
  Result.Kind := TAssetKind(AQuery.Fields[2].AsInteger);
  Result.AssetName := AQuery.Fields[3].AsString;
  Result.AcquiredOn := AQuery.Fields[4].AsString;
  Result.Cost := AQuery.Fields[5].AsLargeInt;
  Result.Method := TDepreciationMethod(AQuery.Fields[6].AsInteger);
  Result.LifeYears := AQuery.Fields[7].AsInteger;
  Result.OpeningYear := AQuery.Fields[8].AsInteger;
  Result.OpeningAccumulated := AQuery.Fields[9].AsLargeInt;
  Result.DisposedOn := AQuery.Fields[10].AsString;
  Result.DisposedAmount := AQuery.Fields[11].AsLargeInt;
end;

function TLedgerStore.Assets(ALedgerId: Int64): TArray<TAsset>;
begin
  Result := nil;
  var Query := autofree Open('SELECT ' + AssetColumns + ' FROM asset a WHERE a.ledger_id = :ledger ' +
    'ORDER BY a.acquired_on, a.id', ['ledger', ALedgerId]);
  while not Query.Eof do
  begin
    Result := Result + [ReadAsset(Query)];
    Query.Next;
  end;
end;

function TLedgerStore.AssetOf(AId: Int64): TAsset;
begin
  var Query := autofree Open('SELECT ' + AssetColumns + ' FROM asset a WHERE a.id = :id', ['id', AId]);
  if Query.IsEmpty then
    raise ELedgerError.Create('없는 자산입니다.');
  Result := ReadAsset(Query);
end;

function TLedgerStore.LastDepreciationYear(AAssetId: Int64): Integer;
begin
  Result := Number('SELECT MAX(year) FROM depreciation WHERE asset_id = :id', ['id', AAssetId]);
end;

procedure TLedgerStore.RequireOpenYears(ALedgerId: Int64; AFirstYear: Integer);
begin
  if Number('SELECT COUNT(*) FROM closed_year WHERE ledger_id = :ledger AND year >= :year',
    ['ledger', ALedgerId, 'year', AFirstYear]) > 0 then
    raise ELedgerError.Create('마감한 연도의 장부는 고칠 수 없습니다. 고치려면 먼저 마감을 푸십시오.');
end;

procedure TLedgerStore.CheckAsset(const AAsset: TAsset);
begin
  if AAsset.AssetName = '' then
    raise ELedgerError.Create('자산 이름을 적으십시오.');
  if AAsset.Cost <= 0 then
    raise ELedgerError.Create('취득금액을 적으십시오.');
  if not MethodAllowed(AAsset.Kind, AAsset.Method) then
    raise ELedgerError.Create(AssetKindNames[AAsset.Kind] + '에는 쓸 수 없는 감가상각방법입니다.');
  if (AAsset.Method <> dmNone) and (DepreciationRate(AAsset.Method, AAsset.LifeYears) = 0) then
    raise ELedgerError.Create('내용연수는 2년에서 60년까지입니다.');
  if AAsset.OpeningYear <> 0 then
  begin
    if AAsset.OpeningYear <= YearOf(AAsset.AcquiredOn) then
      raise ELedgerError.Create('장부를 시작한 연도는 취득한 해보다 뒤여야 합니다.');
    if (AAsset.OpeningAccumulated < 0) or (AAsset.OpeningAccumulated > AAsset.Cost) then
      raise ELedgerError.Create('이미 상각한 금액이 취득금액보다 큽니다.');
  end;
end;

{ the purchase or the sale in the book, new or as it was changed }
procedure TLedgerStore.WriteDeal(const AAsset: TAsset; const ADeal: TAssetDeal; ASale: Boolean);
begin
  var Entry: TEntry;
  Entry.Kind := if ASale then ekAssetSell else ekAssetBuy;
  Entry.AccountCode := if ASale then AssetSellAccount else AssetBuyAccount;
  Entry.Id := Number('SELECT id FROM entry WHERE asset_id = :asset AND account_code = :account',
    ['asset', AAsset.Id, 'account', Entry.AccountCode]);
  Entry.LedgerId := AAsset.LedgerId;
  Entry.AssetId := AAsset.Id;
  Entry.EntryDate := if ASale then AAsset.DisposedOn else AAsset.AcquiredOn;
  Entry.Description := AAsset.AssetName + (if not ASale then ' 구입' else if AAsset.DisposedAmount = 0 then ' 폐기' else ' 매각');
  Entry.PartnerName := Trim(ADeal.PartnerName);
  Entry.Amount := if ASale then AAsset.DisposedAmount else AAsset.Cost;
  Entry.Vat := ADeal.Vat;
  Entry.Evidence := ADeal.Evidence;
  Entry.Payment := ADeal.Payment;
  Entry.SalesCount := 0;
  Entry.Memo := Trim(ADeal.Memo);
  { scrapped: nothing was paid, and the notice still wants the line }
  if Entry.Amount <> 0 then
    CheckEntry(Entry);
  WriteEntry(Entry);
end;

procedure TLedgerStore.SaveAsset(var AAsset: TAsset; const ADeal: TAssetDeal);
begin
  var Asset := AAsset;
  Asset.AssetName := Trim(Asset.AssetName);
  if not TryParseDay(Asset.AcquiredOn, Asset.AcquiredOn) then
    raise ELedgerError.Create('취득일이 날짜가 아닙니다.');
  if Asset.OpeningYear = 0 then
    Asset.OpeningAccumulated := 0;
  if Asset.Method = dmNone then
    Asset.LifeYears := 0;
  CheckAsset(Asset);

  var Deal := ADeal;
  Atomic(procedure
    begin
      var FirstYear := if Asset.OpeningYear <> 0 then Asset.OpeningYear else YearOf(Asset.AcquiredOn);
      if Asset.Id = 0 then
      begin
        RequireOpenYears(Asset.LedgerId, FirstYear);
        Exec('INSERT INTO asset (ledger_id, kind, name, acquired_on, cost, method, life_years, opening_year, ' +
          'opening_accumulated) VALUES (:ledger, :kind, :name, :day, :cost, :method, :life, :year, :accumulated)',
          ['ledger', Asset.LedgerId, 'kind', Ord(Asset.Kind), 'name', Asset.AssetName, 'day', Asset.AcquiredOn,
          'cost', Asset.Cost, 'method', Ord(Asset.Method), 'life', Asset.LifeYears, 'year', Asset.OpeningYear,
          'accumulated', Asset.OpeningAccumulated]);
        Asset.Id := LastId;
      end
      else
      begin
        var Before := AssetOf(Asset.Id);
        Asset.LedgerId := Before.LedgerId;
        Asset.DisposedOn := Before.DisposedOn;
        Asset.DisposedAmount := Before.DisposedAmount;
        var SameNumbers := (Before.Kind = Asset.Kind) and (Before.AcquiredOn = Asset.AcquiredOn) and
          (Before.Cost = Asset.Cost) and (Before.Method = Asset.Method) and (Before.LifeYears = Asset.LifeYears) and
          (Before.OpeningYear = Asset.OpeningYear) and (Before.OpeningAccumulated = Asset.OpeningAccumulated);
        if not SameNumbers and (LastDepreciationYear(Asset.Id) <> 0) then
          raise ELedgerError.Create('감가상각비를 적은 자산입니다. 금액, 방법, 내용연수를 고치려면 먼저 감가상각비를 지우십시오.');
        if (Asset.DisposedOn <> '') and (Asset.DisposedOn < Asset.AcquiredOn) then
          raise ELedgerError.Create('취득일이 처분일보다 늦습니다.');
        if not SameNumbers then
          RequireOpenYears(Asset.LedgerId, if FirstYear < YearOf(Before.AcquiredOn) then FirstYear
            else YearOf(Before.AcquiredOn));
        Exec('UPDATE asset SET kind = :kind, name = :name, acquired_on = :day, cost = :cost, method = :method, ' +
          'life_years = :life, opening_year = :year, opening_accumulated = :accumulated WHERE id = :id',
          ['kind', Ord(Asset.Kind), 'name', Asset.AssetName, 'day', Asset.AcquiredOn, 'cost', Asset.Cost,
          'method', Ord(Asset.Method), 'life', Asset.LifeYears, 'year', Asset.OpeningYear,
          'accumulated', Asset.OpeningAccumulated, 'id', Asset.Id]);
      end;

      if Asset.OpeningYear = 0 then
        WriteDeal(Asset, Deal, False)
      else
        Exec('DELETE FROM entry WHERE asset_id = :asset AND account_code = :account',
          ['asset', Asset.Id, 'account', AssetBuyAccount]);
    end);
  AAsset := Asset;
end;

function TLedgerStore.DealOf(AAssetId: Int64; ASale: Boolean): TAssetDeal;
begin
  Result.PartnerName := '';
  Result.Vat := 0;
  Result.Evidence := evTaxInvoice;
  Result.Payment := pyCash;
  Result.Memo := '';
  var Query := autofree Open('SELECT partner_name, vat, evidence, payment, memo FROM entry ' +
    'WHERE asset_id = :asset AND account_code = :account',
    ['asset', AAssetId, 'account', if ASale then AssetSellAccount else AssetBuyAccount]);
  if not Query.IsEmpty then
  begin
    Result.PartnerName := Query.Fields[0].AsString;
    Result.Vat := Query.Fields[1].AsLargeInt;
    Result.Evidence := TEvidence(Query.Fields[2].AsInteger);
    Result.Payment := TPayment(Query.Fields[3].AsInteger);
    Result.Memo := Query.Fields[4].AsString;
  end;
end;

procedure TLedgerStore.DeleteAsset(AId: Int64);
begin
  if LastDepreciationYear(AId) <> 0 then
    raise ELedgerError.Create('감가상각비를 적은 자산입니다. 먼저 감가상각비를 지우십시오.');
  Atomic(procedure
    begin
      var Asset := AssetOf(AId);
      RequireOpenYears(Asset.LedgerId, if Asset.OpeningYear <> 0 then Asset.OpeningYear else YearOf(Asset.AcquiredOn));
      Exec('DELETE FROM entry WHERE asset_id = :id', ['id', AId]);
      Exec('DELETE FROM asset WHERE id = :id', ['id', AId]);
    end);
end;

procedure TLedgerStore.DisposeAsset(AId: Int64; const ADay: string; AAmount: Int64; const ADeal: TAssetDeal);
begin
  var Day := '';
  if not TryParseDay(ADay, Day) then
    raise ELedgerError.Create('처분일이 날짜가 아닙니다.');
  if AAmount < 0 then
    raise ELedgerError.Create('처분금액은 0원보다 작을 수 없습니다.');
  var Asset := AssetOf(AId);
  if Day < Asset.AcquiredOn then
    raise ELedgerError.Create('처분일이 취득일보다 빠릅니다.');
  if YearOf(Day) < Asset.OpeningYear then
    raise ELedgerError.Create('처분일이 장부를 시작한 연도보다 빠릅니다.');
  { the months of that year change what may be written off }
  if LastDepreciationYear(AId) >= YearOf(Day) then
    raise ELedgerError.Create('처분한 해의 감가상각비가 이미 있습니다. 먼저 그 감가상각비를 지우고 처분한 뒤에 다시 적으십시오.');
  if Number('SELECT COUNT(*) FROM entry WHERE asset_id = :id AND account_code = :account AND entry_date > :day',
    ['id', AId, 'account', AssetImproveAccount, 'day', Day]) > 0 then
    raise ELedgerError.Create('처분일 뒤에 자본적 지출이 있습니다.');

  var Deal := ADeal;
  Asset.DisposedOn := Day;
  Asset.DisposedAmount := AAmount;
  Atomic(procedure
    begin
      Exec('UPDATE asset SET disposed_on = :day, disposed_amount = :amount WHERE id = :id',
        ['day', Asset.DisposedOn, 'amount', Asset.DisposedAmount, 'id', Asset.Id]);
      WriteDeal(Asset, Deal, True);
    end);
end;

procedure TLedgerStore.UndoDisposal(AId: Int64);
begin
  var Asset := AssetOf(AId);
  if Asset.DisposedOn = '' then
    Exit;
  if LastDepreciationYear(AId) >= YearOf(Asset.DisposedOn) then
    raise ELedgerError.Create('처분한 해의 감가상각비가 있습니다. 먼저 그 감가상각비를 지우십시오.');
  Atomic(procedure
    begin
      Exec('DELETE FROM entry WHERE asset_id = :id AND account_code = :account', ['id', AId, 'account', AssetSellAccount]);
      Exec('UPDATE asset SET disposed_on = NULL, disposed_amount = 0 WHERE id = :id', ['id', AId]);
    end);
end;

procedure TLedgerStore.ImproveAsset(AId: Int64; const ADay: string; AAmount: Int64; const ADescription: string;
  const ADeal: TAssetDeal);
begin
  var Asset := AssetOf(AId);
  var Entry: TEntry;
  Entry.Id := 0;
  if not TryParseDay(ADay, Entry.EntryDate) then
    raise ELedgerError.Create('일자가 날짜가 아닙니다.');
  if AAmount <= 0 then
    raise ELedgerError.Create('금액을 적으십시오.');
  if (Entry.EntryDate < Asset.AcquiredOn) or ((Asset.DisposedOn <> '') and (Entry.EntryDate > Asset.DisposedOn)) or
    (YearOf(Entry.EntryDate) < Asset.OpeningYear) then
    raise ELedgerError.Create('자산을 가지고 있던 기간이 아닙니다.');
  if LastDepreciationYear(AId) >= YearOf(Entry.EntryDate) then
    raise ELedgerError.Create('그해의 감가상각비가 이미 있습니다. 먼저 감가상각비를 지우십시오.');

  Entry.LedgerId := Asset.LedgerId;
  Entry.Kind := ekAssetBuy;
  Entry.AccountCode := AssetImproveAccount;
  Entry.Description := if Trim(ADescription) = '' then Asset.AssetName + ' 자본적 지출' else Trim(ADescription);
  Entry.PartnerName := Trim(ADeal.PartnerName);
  Entry.Amount := AAmount;
  Entry.Vat := ADeal.Vat;
  Entry.Evidence := ADeal.Evidence;
  Entry.Payment := ADeal.Payment;
  Entry.SalesCount := 0;
  Entry.Memo := Trim(ADeal.Memo);
  Entry.AssetId := AId;
  CheckEntry(Entry);
  WriteEntry(Entry);
end;

function TLedgerStore.AssetYear(const AAsset: TAsset; AYear: Integer): TAssetYear;
begin
  Result.Asset := AAsset;
  Result.Added := Number('SELECT SUM(amount) FROM entry WHERE asset_id = :id AND account_code = :account ' +
    'AND entry_date BETWEEN :first AND :last',
    ['id', AAsset.Id, 'account', AssetImproveAccount, 'first', FirstDay(AYear), 'last', LastDay(AYear)]);
  Result.Cost := AAsset.Cost + Number('SELECT SUM(amount) FROM entry WHERE asset_id = :id AND account_code = :account ' +
    'AND entry_date <= :last', ['id', AAsset.Id, 'account', AssetImproveAccount, 'last', LastDay(AYear)]);
  if YearOf(AAsset.AcquiredOn) = AYear then
    Result.Added := Result.Added + AAsset.Cost;
  Result.AccumulatedBefore := AAsset.OpeningAccumulated +
    Number('SELECT SUM(amount) FROM depreciation WHERE asset_id = :id AND year < :year', ['id', AAsset.Id, 'year', AYear]);
  Result.Amount := Number('SELECT amount FROM depreciation WHERE asset_id = :id AND year = :year',
    ['id', AAsset.Id, 'year', AYear]);

  { used in the business: from its opening, until it closes }
  var Business := BusinessOf(LedgerOf(AAsset.LedgerId).BusinessId);
  var UsedFrom := if AAsset.AcquiredOn > Business.OpenedOn then AAsset.AcquiredOn else Business.OpenedOn;
  var UsedUntil := AAsset.DisposedOn;
  if (Business.ClosedOn <> '') and ((UsedUntil = '') or (Business.ClosedOn < UsedUntil)) then
    UsedUntil := Business.ClosedOn;
  Result.WriteOff := YearlyWriteOff(AAsset.Method, AAsset.LifeYears, Result.Cost, Result.AccumulatedBefore,
    MonthsUsed(AYear, UsedFrom, UsedUntil));
end;

function TLedgerStore.AssetYears(ALedgerId: Int64; AYear: Integer): TArray<TAssetYear>;
begin
  Result := nil;
  for var Asset in Assets(ALedgerId) do
    if (YearOf(Asset.AcquiredOn) <= AYear) and (Asset.OpeningYear <= AYear) and
      ((Asset.DisposedOn = '') or (YearOf(Asset.DisposedOn) >= AYear)) then
      Result := Result + [AssetYear(Asset, AYear)];
end;

procedure TLedgerStore.BookDepreciation(AAssetId: Int64; AYear: Integer; AAmount: Int64);
begin
  var Asset := AssetOf(AAssetId);
  if AAmount < 0 then
    raise ELedgerError.Create('감가상각비는 0원보다 작을 수 없습니다.');
  if (AYear < YearOf(Asset.AcquiredOn)) or (AYear < Asset.OpeningYear) or
    ((Asset.DisposedOn <> '') and (AYear > YearOf(Asset.DisposedOn))) then
    raise ELedgerError.Create('자산을 가지고 있던 연도가 아닙니다.');
  { every later year was reckoned from this one }
  if LastDepreciationYear(AAssetId) > AYear then
    raise ELedgerError.Create('이 뒤의 연도에 감가상각비가 있습니다. 나중 연도부터 지우십시오.');

  var Numbers := AssetYear(Asset, AYear);
  if AAmount > Numbers.WriteOff.Limit then
    raise ELedgerError.Create('감가상각비 한도액 ' + Won(Numbers.WriteOff.Limit) + '원을 넘을 수 없습니다.');

  Atomic(procedure
    begin
      var EntryId := Number('SELECT entry_id FROM depreciation WHERE asset_id = :id AND year = :year',
        ['id', AAssetId, 'year', AYear]);
      if EntryId <> 0 then
      begin
        Exec('DELETE FROM depreciation WHERE asset_id = :id AND year = :year', ['id', AAssetId, 'year', AYear]);
        Exec('DELETE FROM entry WHERE id = :id', ['id', EntryId]);
      end;
      if AAmount = 0 then
        Exit;

      var Entry: TEntry;
      Entry.Id := 0;
      Entry.LedgerId := Asset.LedgerId;
      Entry.EntryDate := LastDay(AYear);
      Entry.Kind := ekExpense;
      Entry.AccountCode := DepreciationAccount;
      Entry.Description := Asset.AssetName;
      Entry.PartnerName := '';
      Entry.Amount := AAmount;
      Entry.Vat := 0;
      Entry.Evidence := evNone;
      Entry.Payment := pyCash;
      Entry.SalesCount := 0;
      Entry.Memo := '';
      Entry.AssetId := AAssetId;
      WriteEntry(Entry);
      Exec('INSERT INTO depreciation (asset_id, year, calculated, limit_amount, amount, entry_id) ' +
        'VALUES (:asset, :year, :calculated, :limit, :amount, :entry)', ['asset', AAssetId, 'year', AYear,
        'calculated', Numbers.WriteOff.Calculated, 'limit', Numbers.WriteOff.Limit, 'amount', AAmount,
        'entry', Entry.Id]);
    end);
end;

{ the year's stock and adjustments }

function TLedgerStore.InventoryOf(ALedgerId: Int64; AYear: Integer): TInventory;
begin
  Result := EmptyInventory;
  var Query := autofree Open('SELECT COALESCE(goods_opening, -1) AS o1, COALESCE(goods_closing, -1) AS c1, ' +
    'COALESCE(material_opening, -1) AS o2, COALESCE(material_closing, -1) AS c2 FROM inventory ' +
    'WHERE ledger_id = :ledger AND year = :year', ['ledger', ALedgerId, 'year', AYear]);
  if not Query.IsEmpty then
  begin
    Result.GoodsOpening := Query.Fields[0].AsLargeInt;
    Result.GoodsClosing := Query.Fields[1].AsLargeInt;
    Result.MaterialOpening := Query.Fields[2].AsLargeInt;
    Result.MaterialClosing := Query.Fields[3].AsLargeInt;
  end;
end;

procedure TLedgerStore.SaveInventory(ALedgerId: Int64; AYear: Integer; const AInventory: TInventory);
begin
  Exec('INSERT INTO inventory (ledger_id, year, goods_opening, goods_closing, material_opening, material_closing) ' +
    'VALUES (:ledger, :year, :o1, :c1, :o2, :c2) ON CONFLICT (ledger_id, year) DO UPDATE SET ' +
    'goods_opening = excluded.goods_opening, goods_closing = excluded.goods_closing, ' +
    'material_opening = excluded.material_opening, material_closing = excluded.material_closing',
    ['ledger', ALedgerId, 'year', AYear, 'o1', UnknownIsNull(AInventory.GoodsOpening),
    'c1', UnknownIsNull(AInventory.GoodsClosing), 'o2', UnknownIsNull(AInventory.MaterialOpening),
    'c2', UnknownIsNull(AInventory.MaterialClosing)]);
end;

function TLedgerStore.EffectiveInventory(ALedgerId: Int64; AYear: Integer): TInventory;

  procedure Even(var AOpening, AClosing: Int64; ABefore: Int64);
  begin
    if AOpening = Unknown then
      AOpening := ABefore;
    if AOpening = Unknown then
      AOpening := AClosing;
    if AClosing = Unknown then
      AClosing := AOpening;
    if AOpening = Unknown then
    begin
      AOpening := 0;
      AClosing := 0;
    end;
  end;

begin
  Result := InventoryOf(ALedgerId, AYear);
  var Before := InventoryOf(ALedgerId, AYear - 1);
  Even(Result.GoodsOpening, Result.GoodsClosing, Before.GoodsClosing);
  Even(Result.MaterialOpening, Result.MaterialClosing, Before.MaterialClosing);
end;

function TLedgerStore.Adjustments(ALedgerId: Int64; AYear: Integer): TArray<TAdjustment>;
begin
  Result := nil;
  var Query := autofree Open('SELECT id, kind, reason, amount FROM adjustment WHERE ledger_id = :ledger AND year = :year ' +
    'ORDER BY kind, id', ['ledger', ALedgerId, 'year', AYear]);
  while not Query.Eof do
  begin
    var Adjustment: TAdjustment;
    Adjustment.Id := Query.Fields[0].AsLargeInt;
    Adjustment.Kind := TAdjustmentKind(Query.Fields[1].AsInteger);
    Adjustment.Reason := Query.Fields[2].AsString;
    Adjustment.Amount := Query.Fields[3].AsLargeInt;
    Result := Result + [Adjustment];
    Query.Next;
  end;
end;

procedure TLedgerStore.AddAdjustment(ALedgerId: Int64; AYear: Integer; const AAdjustment: TAdjustment);
begin
  if Trim(AAdjustment.Reason) = '' then
    raise ELedgerError.Create('조정 사유를 적으십시오.');
  if AAdjustment.Amount <= 0 then
    raise ELedgerError.Create('조정 금액을 적으십시오.');
  Exec('INSERT INTO adjustment (ledger_id, year, kind, reason, amount) VALUES (:ledger, :year, :kind, :reason, :amount)',
    ['ledger', ALedgerId, 'year', AYear, 'kind', Ord(AAdjustment.Kind), 'reason', Trim(AAdjustment.Reason),
    'amount', AAdjustment.Amount]);
end;

procedure TLedgerStore.DeleteAdjustment(AId: Int64);
begin
  Exec('DELETE FROM adjustment WHERE id = :id', ['id', AId]);
end;

function TLedgerStore.AdjustmentTotal(ALedgerId: Int64; AYear: Integer; AKind: TAdjustmentKind): Int64;
begin
  Result := Number('SELECT SUM(amount) FROM adjustment WHERE ledger_id = :ledger AND year = :year AND kind = :kind',
    ['ledger', ALedgerId, 'year', AYear, 'kind', Ord(AKind)]);
end;

function TLedgerStore.AccountTotal(ALedgerId: Int64; AYear: Integer; const ACode: string): Int64;
begin
  Result := Number('SELECT SUM(amount) FROM entry WHERE ledger_id = :ledger AND account_code = :account ' +
    'AND entry_date BETWEEN :first AND :last',
    ['ledger', ALedgerId, 'account', ACode, 'first', FirstDay(AYear), 'last', LastDay(AYear)]);
end;

function TLedgerStore.RevenueOf(ALedgerId: Int64; AYear: Integer): Int64;
begin
  var Given := autofree Open('SELECT amount FROM prior_revenue WHERE ledger_id = :ledger AND year = :year',
    ['ledger', ALedgerId, 'year', AYear]);
  if not Given.IsEmpty then
    Exit(Given.Fields[0].AsLargeInt);

  if Number('SELECT COUNT(*) FROM entry WHERE ledger_id = :ledger AND entry_date BETWEEN :first AND :last',
    ['ledger', ALedgerId, 'first', FirstDay(AYear), 'last', LastDay(AYear)]) = 0 then
    Exit(Unknown);
  Result := AccountTotal(ALedgerId, AYear, 'sales') + AccountTotal(ALedgerId, AYear, 'other_income') -
    AdjustmentTotal(ALedgerId, AYear, ajIncomeExclude) + AdjustmentTotal(ALedgerId, AYear, ajIncomeAdd);
end;

procedure TLedgerStore.SavePriorRevenue(ALedgerId: Int64; AYear: Integer; AAmount: Int64);
begin
  if AAmount = Unknown then
    Exec('DELETE FROM prior_revenue WHERE ledger_id = :ledger AND year = :year', ['ledger', ALedgerId, 'year', AYear])
  else
    Exec('INSERT OR REPLACE INTO prior_revenue (ledger_id, year, amount) VALUES (:ledger, :year, :amount)',
      ['ledger', ALedgerId, 'year', AYear, 'amount', AAmount]);
end;

function TLedgerStore.IsClosed(ALedgerId: Int64; AYear: Integer): Boolean;
begin
  Result := Number('SELECT COUNT(*) FROM closed_year WHERE ledger_id = :ledger AND year = :year',
    ['ledger', ALedgerId, 'year', AYear]) > 0;
end;

procedure TLedgerStore.CloseYear(ALedgerId: Int64; AYear: Integer; AClosed: Boolean);
begin
  if AClosed then
    Exec('INSERT OR IGNORE INTO closed_year (ledger_id, year) VALUES (:ledger, :year)',
      ['ledger', ALedgerId, 'year', AYear])
  else
    Exec('DELETE FROM closed_year WHERE ledger_id = :ledger AND year = :year', ['ledger', ALedgerId, 'year', AYear]);
end;

end.
