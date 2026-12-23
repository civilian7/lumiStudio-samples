unit Ledger.DaysOff;

{ Public holidays, which put off what is due, and the days a shop is closed, which do not. The statutory holidays come from
  the platform; what the government declares for one day is added here, for all businesses of the file. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.DateUtils,
  System.Holiday,
  System.Generics.Collections,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  { which of a month's Mondays, Tuesdays ... are closed; stored as a number, 0 is not }
  TClosedWeeks = (cwNone, cwEvery, cwFirstThird, cwSecondFourth);

  TShopWeek = record
    { 1 is Monday }
    Weekdays: array[1..7] of TClosedWeeks;
    OnHolidays: Boolean;
  end;

  { an exception to the week: a vacation, or a day open after all }
  TShopDays = record
    Id: Int64;
    BusinessId: Int64;
    FirstDay: string;
    LastDay: string;
    IsOpen: Boolean;
    Caption: string;
  end;

  THolidaySource = (hsStatute, hsSubstitute, hsAdded);

  TPublicHoliday = record
    Day: string;
    Caption: string;
    Source: THolidaySource;
  end;

  { asked for many days at a time, so it reads the file once }
  TWorkCalendar = class
  private
    FAdded: TArray<TPublicHoliday>;
    FYears: TList<Integer>;
    FHolidays: TDictionary<string, string>;
    FBusiness: TBusiness;
    FWeek: TShopWeek;
    FShopDays: TArray<TShopDays>;
    procedure ReadYear(AYear: Integer);
  public
    constructor Create(AStore: TLedgerStore; ABusinessId: Int64);
    destructor Destroy; override;
    function IsHoliday(const ADay: string; out ACaption: string): Boolean;
    { False also before the business was opened and after it was given up }
    function IsShopClosed(const ADay: string; out ACaption: string): Boolean;
    { the day itself, or the next that is no Saturday, Sunday or public holiday }
    function OnWorkday(const ADay: string): string;
  end;

const
  ClosedWeeksNames: array[TClosedWeeks] of string = ('영업', '매주', '1·3번째', '2·4번째');
  HolidaySourceNames: array[THolidaySource] of string = ('법정', '대체', '추가');

function WeekdayName(const ADay: string): string;

{ those of the year, in order; an added one the platform knows by now is not repeated }
function HolidaysOf(AStore: TLedgerStore; AYear: Integer): TArray<TPublicHoliday>;
{ of all years }
function AddedHolidays(AStore: TLedgerStore): TArray<TPublicHoliday>;
procedure AddHoliday(AStore: TLedgerStore; const ADay, ACaption: string);
procedure DeleteHoliday(AStore: TLedgerStore; const ADay: string);

function ShopWeekOf(AStore: TLedgerStore; ABusinessId: Int64): TShopWeek;
procedure SaveShopWeek(AStore: TLedgerStore; ABusinessId: Int64; const AWeek: TShopWeek);
{ the latest days first }
function ShopDaysOf(AStore: TLedgerStore; ABusinessId: Int64): TArray<TShopDays>;
{ LastDay '' is one day }
procedure AddShopDays(AStore: TLedgerStore; var ADays: TShopDays);
procedure DeleteShopDays(AStore: TLedgerStore; AId: Int64);

implementation

function WeekdayName(const ADay: string): string;
begin
  Result := Copy('월화수목금토일', DayOfTheWeek(DayValue(ADay)), 1);
end;

function StatutoryHolidays(AYear: Integer): TArray<TPublicHoliday>;
begin
  Result := nil;
  if (AYear < TKoreanHolidays.MinYear) or (AYear > TKoreanHolidays.MaxYear) then
    Exit;
  for var Known in TKoreanHolidays.ForYear(AYear) do
  begin
    var Holiday: TPublicHoliday;
    Holiday.Day := DayText(Known.Date);
    Holiday.Caption := if Known.SubstituteFor = '' then Known.Name else Known.Name + '(' + Known.SubstituteFor + ')';
    Holiday.Source := if Known.Kind = hkSubstitute then hsSubstitute else hsStatute;
    Result := Result + [Holiday];
  end;
end;

function AddedHolidays(AStore: TLedgerStore): TArray<TPublicHoliday>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT day, caption FROM holiday ORDER BY day', []);
  while not Query.Eof do
  begin
    var Holiday: TPublicHoliday;
    Holiday.Day := Query.Fields[0].AsString;
    Holiday.Caption := Query.Fields[1].AsString;
    Holiday.Source := hsAdded;
    Result := Result + [Holiday];
    Query.Next;
  end;
end;

function Contains(const AHolidays: TArray<TPublicHoliday>; const ADay: string): Boolean;
begin
  Result := False;
  for var Holiday in AHolidays do
    if Holiday.Day = ADay then
      Exit(True);
end;

function HolidaysOf(AStore: TLedgerStore; AYear: Integer): TArray<TPublicHoliday>;
begin
  var Known := StatutoryHolidays(AYear);
  var Added: TArray<TPublicHoliday> := nil;
  for var Holiday in AddedHolidays(AStore) do
    if (YearOf(Holiday.Day) = AYear) and not Contains(Known, Holiday.Day) then
      Added := Added + [Holiday];

  { both are in order }
  Result := nil;
  var Next := 0;
  for var Holiday in Known do
  begin
    while (Next < Length(Added)) and (Added[Next].Day < Holiday.Day) do
    begin
      Result := Result + [Added[Next]];
      Inc(Next);
    end;
    Result := Result + [Holiday];
  end;
  for var I := Next to High(Added) do
    Result := Result + [Added[I]];
end;

procedure AddHoliday(AStore: TLedgerStore; const ADay, ACaption: string);
begin
  var Day := '';
  if not TryParseDay(ADay, Day) then
    raise ELedgerError.Create('공휴일이 날짜가 아닙니다.');
  if Trim(ACaption) = '' then
    raise ELedgerError.Create('공휴일의 이름을 적으십시오.');
  if Contains(HolidaysOf(AStore, YearOf(Day)), Day) then
    raise ELedgerError.Create(Day + '은 이미 공휴일입니다.');
  AStore.Exec('INSERT INTO holiday (day, caption) VALUES (:day, :caption)', ['day', Day, 'caption', Trim(ACaption)]);
end;

procedure DeleteHoliday(AStore: TLedgerStore; const ADay: string);
begin
  AStore.Exec('DELETE FROM holiday WHERE day = :day', ['day', ADay]);
end;

function ShopWeekOf(AStore: TLedgerStore; ABusinessId: Int64): TShopWeek;
begin
  Result := Default(TShopWeek);
  Result.OnHolidays := AStore.Number('SELECT closed_on_holidays FROM business WHERE id = :id', ['id', ABusinessId]) = 1;
  var Query := autofree AStore.Open('SELECT weekday, weeks FROM shop_week WHERE business_id = :id', ['id', ABusinessId]);
  while not Query.Eof do
  begin
    Result.Weekdays[Query.Fields[0].AsInteger] := TClosedWeeks(Query.Fields[1].AsInteger);
    Query.Next;
  end;
end;

procedure SaveShopWeek(AStore: TLedgerStore; ABusinessId: Int64; const AWeek: TShopWeek);
begin
  var Week := AWeek;
  AStore.Atomic(procedure
    begin
      AStore.Exec('UPDATE business SET closed_on_holidays = :closed WHERE id = :id',
        ['closed', Ord(Week.OnHolidays), 'id', ABusinessId]);
      AStore.Exec('DELETE FROM shop_week WHERE business_id = :id', ['id', ABusinessId]);
      for var I := 1 to 7 do
        if Week.Weekdays[I] <> cwNone then
          AStore.Exec('INSERT INTO shop_week (business_id, weekday, weeks) VALUES (:id, :weekday, :weeks)',
            ['id', ABusinessId, 'weekday', I, 'weeks', Ord(Week.Weekdays[I])]);
    end);
end;

function ShopDaysOf(AStore: TLedgerStore; ABusinessId: Int64): TArray<TShopDays>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, business_id, first_day, last_day, is_open, caption FROM shop_days ' +
    'WHERE business_id = :id ORDER BY first_day DESC, id DESC', ['id', ABusinessId]);
  while not Query.Eof do
  begin
    var Days: TShopDays;
    Days.Id := Query.Fields[0].AsLargeInt;
    Days.BusinessId := Query.Fields[1].AsLargeInt;
    Days.FirstDay := Query.Fields[2].AsString;
    Days.LastDay := Query.Fields[3].AsString;
    Days.IsOpen := Query.Fields[4].AsInteger = 1;
    Days.Caption := Query.Fields[5].AsString;
    Result := Result + [Days];
    Query.Next;
  end;
end;

procedure AddShopDays(AStore: TLedgerStore; var ADays: TShopDays);
begin
  var Days := ADays;
  if not TryParseDay(Days.FirstDay, Days.FirstDay) then
    raise ELedgerError.Create('시작일이 날짜가 아닙니다.');
  if Trim(Days.LastDay) = '' then
    Days.LastDay := Days.FirstDay
  else if not TryParseDay(Days.LastDay, Days.LastDay) then
    raise ELedgerError.Create('종료일이 날짜가 아닙니다.');
  if Days.LastDay < Days.FirstDay then
    raise ELedgerError.Create('종료일이 시작일보다 빠릅니다.');
  Days.Caption := Trim(Days.Caption);
  { which of two would count could not be seen }
  if AStore.Number('SELECT COUNT(*) FROM shop_days WHERE business_id = :id AND first_day <= :last AND last_day >= :first',
    ['id', Days.BusinessId, 'last', Days.LastDay, 'first', Days.FirstDay]) > 0 then
    raise ELedgerError.Create('이미 정한 날과 겹칩니다. 먼저 그것을 지우십시오.');
  AStore.Exec('INSERT INTO shop_days (business_id, first_day, last_day, is_open, caption) ' +
    'VALUES (:id, :first, :last, :open, :caption)', ['id', Days.BusinessId, 'first', Days.FirstDay, 'last', Days.LastDay,
    'open', Ord(Days.IsOpen), 'caption', Days.Caption]);
  Days.Id := AStore.LastId;
  ADays := Days;
end;

procedure DeleteShopDays(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Exec('DELETE FROM shop_days WHERE id = :id', ['id', AId]);
end;

{ TWorkCalendar }

constructor TWorkCalendar.Create(AStore: TLedgerStore; ABusinessId: Int64);
begin
  inherited Create;
  FYears := TList<Integer>.Create;
  FHolidays := TDictionary<string, string>.Create;
  FAdded := AddedHolidays(AStore);
  FBusiness := AStore.BusinessOf(ABusinessId);
  FWeek := ShopWeekOf(AStore, ABusinessId);
  FShopDays := ShopDaysOf(AStore, ABusinessId);
  for var Holiday in FAdded do
    FHolidays.AddOrSetValue(Holiday.Day, Holiday.Caption);
end;

destructor TWorkCalendar.Destroy;
begin
  FHolidays.Free;
  FYears.Free;
  inherited;
end;

procedure TWorkCalendar.ReadYear(AYear: Integer);
begin
  if FYears.Contains(AYear) then
    Exit;
  FYears.Add(AYear);
  { two may be on one day }
  var Known := StatutoryHolidays(AYear);
  for var I := High(Known) downto 0 do
    FHolidays.AddOrSetValue(Known[I].Day, Known[I].Caption);
end;

function TWorkCalendar.IsHoliday(const ADay: string; out ACaption: string): Boolean;
begin
  ReadYear(YearOf(ADay));
  Result := FHolidays.TryGetValue(ADay, ACaption);
  if not Result then
    ACaption := '';
end;

function TWorkCalendar.IsShopClosed(const ADay: string; out ACaption: string): Boolean;
begin
  ACaption := '';
  if (ADay < FBusiness.OpenedOn) or ((FBusiness.ClosedOn <> '') and (ADay > FBusiness.ClosedOn)) then
    Exit(False);
  for var Days in FShopDays do
    if (ADay >= Days.FirstDay) and (ADay <= Days.LastDay) then
    begin
      ACaption := Days.Caption;
      Exit(not Days.IsOpen);
    end;
  if FWeek.OnHolidays and IsHoliday(ADay, ACaption) then
    Exit(True);

  ACaption := '';
  var Day := DayValue(ADay);
  var Week := (DayOf(Day) - 1) div 7 + 1;
  Result := case FWeek.Weekdays[DayOfTheWeek(Day)] of
    cwEvery: True;
    cwFirstThird: Week in [1, 3];
    cwSecondFourth: Week in [2, 4];
  else False;
end;

function TWorkCalendar.OnWorkday(const ADay: string): string;
begin
  Result := ADay;
  while (DayOfTheWeek(DayValue(Result)) in [DaySaturday, DaySunday]) or IsHoliday(Result, var Caption) do
    Result := DayText(DayValue(Result) + 1);
end;

end.
