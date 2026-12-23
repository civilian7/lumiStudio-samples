unit DayOffForm;

{ The days the shop is closed, the public holidays and the tax service's calendar. Each change is written at once. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.DateTimePicker,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.Panel,
  Vcl.PageControl,
  Vcl.Grid,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.DaysOff,
  Ledger.TaxDays,
  Ledger.Dialogs;
{$ENDREGION}

type
  TDayOffWindow = class(TLedgerDialog)
  published
    Pages: TPageControl;
    ShopPage: TPageTabSheet;
    WeekGroup: TLabel;
    MondayLabel: TLabel;
    MondayCombo: TComboBox;
    TuesdayLabel: TLabel;
    TuesdayCombo: TComboBox;
    WednesdayLabel: TLabel;
    WednesdayCombo: TComboBox;
    ThursdayLabel: TLabel;
    ThursdayCombo: TComboBox;
    FridayLabel: TLabel;
    FridayCombo: TComboBox;
    SaturdayLabel: TLabel;
    SaturdayCombo: TComboBox;
    SundayLabel: TLabel;
    SundayCombo: TComboBox;
    HolidayCheck: TCheckBox;
    DaysGroup: TLabel;
    FirstPickerLabel: TLabel;
    FirstPicker: TDateTimePicker;
    UntilLabel: TLabel;
    LastPicker: TDateTimePicker;
    OpenCombo: TComboBox;
    ReasonEditLabel: TLabel;
    ReasonEdit: TEdit;
    AddDaysButton: TButton;
    DeleteDaysButton: TButton;
    DaysGrid: TGrid;
    HolidayPage: TPageTabSheet;
    YearCombo: TComboBox;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    AddHolidayButton: TButton;
    DeleteHolidayButton: TButton;
    HolidayGrid: TGrid;
    TaxPage: TPageTabSheet;
    WithholdingLabel: TLabel;
    WithholdingCombo: TComboBox;
    DownloadButton: TButton;
    ImportButton: TButton;
    TaxGrid: TGrid;
    CoveredLabel: TLabel;
    LunarCheck: TCheckBox;
    CloseButton: TButton;
    procedure WeekChange(Sender: TObject);
    procedure AddDaysClick(Sender: TObject);
    procedure DeleteDaysClick(Sender: TObject);
    procedure YearChange(Sender: TObject);
    procedure HolidaySelected(Sender: TObject);
    procedure AddHolidayClick(Sender: TObject);
    procedure DeleteHolidayClick(Sender: TObject);
    procedure WithholdingChange(Sender: TObject);
    procedure DownloadClick(Sender: TObject);
    procedure ImportClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FBusinessId: Int64;
    FFirstYear: Integer;
    FDays: TArray<TShopDays>;
    FHolidays: TArray<TPublicHoliday>;
    FFilling: Boolean;
    function WeekdayCombos: TArray<TComboBox>;
    procedure FillWeek;
    procedure FillDays;
    procedure FillHolidays;
    procedure FillTaxDays;
  protected
    procedure DoShow; override;
    procedure Apply; override;
  end;

{ ADay is proposed for what is added; ALunar is whether the calendar shows the lunar days }
procedure EditDaysOff(AStore: TLedgerStore; const ABusiness: TBusiness; const ADay: string; var ALunar: Boolean);

implementation

{$REGION 'uses'}
uses
  System.ShellExecute,
  Vcl.Themes,
  Vcl.Dialogs;
{$ENDREGION}

{$R *.form}

type
  TPageAccess = class(TPageTabSheet);

const
  { the first is IsOpen = False }
  OpenNames: array[Boolean] of string = ('휴무', '영업');

procedure EditDaysOff(AStore: TLedgerStore; const ABusiness: TBusiness; const ADay: string; var ALunar: Boolean);
begin
  var Window := TDayOffWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FBusinessId := ABusiness.Id;
    Window.Caption := '휴일과 세무일정 - ' + ABusiness.TradeName;
    ShowDay(Window.FirstPicker, ADay);
    ShowDay(Window.LastPicker, '');
    ShowDay(Window.DayPicker, ADay);
    FillCombo(Window.OpenCombo, OpenNames, 0);
    Window.FillWeek;
    Window.FillDays;

    Window.FFirstYear := YearOf(ADay) - 2;
    var Years: TArray<string> := nil;
    for var I := 0 to 4 do
      Years := Years + [IntToStr(Window.FFirstYear + I) + '년'];
    FillCombo(Window.YearCombo, Years, 2);
    Window.FillHolidays;
    FillCombo(Window.WithholdingCombo, WithholdingNames, Ord(WithholdingOf(AStore, ABusiness.Id)));
    Window.FillTaxDays;
    Window.LunarCheck.Checked := ALunar;
    Window.ShowModal;
    ALunar := Window.LunarCheck.Checked;
  finally
    Window.Free;
  end;
end;

procedure TDayOffWindow.DoShow;
begin
  TPageAccess(ShopPage).Color := Theme('bg');
  TPageAccess(HolidayPage).Color := Theme('bg');
  TPageAccess(TaxPage).Color := Theme('bg');
  inherited;
end;

{ nothing is left to save }
procedure TDayOffWindow.Apply;
begin
end;

function TDayOffWindow.WeekdayCombos: TArray<TComboBox>;
begin
  Result := [MondayCombo, TuesdayCombo, WednesdayCombo, ThursdayCombo, FridayCombo, SaturdayCombo, SundayCombo];
end;

procedure TDayOffWindow.FillWeek;
begin
  FFilling := True;
  try
    var Week := ShopWeekOf(FStore, FBusinessId);
    var Combos := WeekdayCombos;
    for var I := 0 to High(Combos) do
      FillCombo(Combos[I], ClosedWeeksNames, Ord(Week.Weekdays[I + 1]));
    HolidayCheck.Checked := Week.OnHolidays;
  finally
    FFilling := False;
  end;
end;

procedure TDayOffWindow.WeekChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  var Week := Default(TShopWeek);
  var Combos := WeekdayCombos;
  for var I := 0 to High(Combos) do
    Week.Weekdays[I + 1] := TClosedWeeks(Combos[I].ItemIndex);
  Week.OnHolidays := HolidayCheck.Checked;
  SaveShopWeek(FStore, FBusinessId, Week);
end;

procedure TDayOffWindow.FillDays;
begin
  FDays := ShopDaysOf(FStore, FBusinessId);
  var Sheet := Default(TSheet);
  Sheet.AddColumn('시작일', 28, caCenter);
  Sheet.AddColumn('종료일', 28, caCenter);
  Sheet.AddColumn('구분', 18, caCenter);
  Sheet.AddColumn('사유', 60);
  for var Days in FDays do
    Sheet.AddRow([Days.FirstDay, Days.LastDay, OpenNames[Days.IsOpen], Days.Caption]);
  ShowSheet(DaysGrid, Sheet);
  DeleteDaysButton.Enabled := Length(FDays) > 0;
end;

procedure TDayOffWindow.AddDaysClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      var Days := Default(TShopDays);
      Days.BusinessId := FBusinessId;
      Days.FirstDay := ShownDay(FirstPicker);
      Days.LastDay := ShownDay(LastPicker);
      Days.IsOpen := OpenCombo.ItemIndex = 1;
      Days.Caption := ReasonEdit.Text;
      AddShopDays(FStore, Days);
    end) then
  begin
    ShowDay(LastPicker, '');
    ReasonEdit.Text := '';
    FillDays;
  end;
end;

procedure TDayOffWindow.DeleteDaysClick(Sender: TObject);
begin
  if (DaysGrid.Row < 0) or (DaysGrid.Row > High(FDays)) then
    Exit;
  var Days := FDays[DaysGrid.Row];
  if Confirm(Days.FirstDay + (if Days.LastDay = Days.FirstDay then '' else ' ~ ' + Days.LastDay) + ' ' +
    OpenNames[Days.IsOpen] + '을 지울까요?') then
  begin
    DeleteShopDays(FStore, Days.Id);
    FillDays;
  end;
end;

procedure TDayOffWindow.FillHolidays;
begin
  FHolidays := HolidaysOf(FStore, FFirstYear + YearCombo.ItemIndex);
  var Sheet := Default(TSheet);
  Sheet.AddColumn('날짜', 28, caCenter);
  Sheet.AddColumn('요일', 16, caCenter);
  Sheet.AddColumn('구분', 18, caCenter);
  Sheet.AddColumn('이름', 60);
  for var Holiday in FHolidays do
    Sheet.AddRow([Holiday.Day, WeekdayName(Holiday.Day), HolidaySourceNames[Holiday.Source], Holiday.Caption]);
  ShowSheet(HolidayGrid, Sheet);
  HolidaySelected(nil);
end;

procedure TDayOffWindow.YearChange(Sender: TObject);
begin
  if YearCombo.ItemIndex >= 0 then
    FillHolidays;
end;

{ only what was added can be taken away }
procedure TDayOffWindow.HolidaySelected(Sender: TObject);
begin
  DeleteHolidayButton.Enabled := (HolidayGrid.Row >= 0) and (HolidayGrid.Row <= High(FHolidays)) and
    (FHolidays[HolidayGrid.Row].Source = hsAdded);
end;

procedure TDayOffWindow.AddHolidayClick(Sender: TObject);
begin
  if not Guarded(procedure
    begin
      AddHoliday(FStore, ShownDay(DayPicker), NameEdit.Text);
    end) then
    Exit;
  NameEdit.Text := '';
  { the year it was added to, so that it is seen }
  var Day := '';
  if TryParseDay(ShownDay(DayPicker), Day) and (YearOf(Day) >= FFirstYear) and (YearOf(Day) < FFirstYear + YearCombo.Items.Count) then
    YearCombo.ItemIndex := YearOf(Day) - FFirstYear;
  FillHolidays;
  for var I := 0 to High(FHolidays) do
    if FHolidays[I].Day = Day then
      HolidayGrid.Row := I;
  HolidaySelected(nil);
end;

procedure TDayOffWindow.DeleteHolidayClick(Sender: TObject);
begin
  var Holiday := FHolidays[HolidayGrid.Row];
  if Confirm(Holiday.Day + ' "' + Holiday.Caption + '" 공휴일을 지울까요?') then
  begin
    DeleteHoliday(FStore, Holiday.Day);
    FillHolidays;
  end;
end;

procedure TDayOffWindow.FillTaxDays;
begin
  var TaxDays := TaxDaysOf(FStore);
  var Sheet := Default(TSheet);
  Sheet.AddColumn('날짜', 28, caCenter);
  Sheet.AddColumn('요일', 16, caCenter);
  Sheet.AddColumn('대상 기간', 46);
  Sheet.AddColumn('내용', 60);
  var Today := DayText(Date);
  var Next := 0;
  for var TaxDay in TaxDaysFor(TaxDays, FStore.VatTypeOn(FBusinessId, Today), TWithholding(WithholdingCombo.ItemIndex)) do
  begin
    if TaxDay.Day < Today then
      Inc(Next);
    Sheet.AddRow([TaxDay.Day, WeekdayName(TaxDay.Day), TaxDay.Period, TaxDay.Caption]);
  end;
  ShowSheet(TaxGrid, Sheet);
  { the first that is still to come }
  if Next < Length(Sheet.Rows) then
    TaxGrid.Row := Next;
  CoveredLabel.Caption := if Length(TaxDays) = 0 then '' else
    '가져온 기간: ' + TaxDays[0].Day + ' ~ ' + TaxDays[High(TaxDays)].Day;
end;

procedure TDayOffWindow.WithholdingChange(Sender: TObject);
begin
  if WithholdingCombo.ItemIndex < 0 then
    Exit;
  SaveWithholding(FStore, FBusinessId, TWithholding(WithholdingCombo.ItemIndex));
  FillTaxDays;
end;

procedure TDayOffWindow.DownloadClick(Sender: TObject);
begin
  SCShellExecute(TaxDaysPage);
end;

procedure TDayOffWindow.ImportClick(Sender: TObject);
begin
  var Dialog := autofree TOpenDialog.Create(nil);
  Dialog.Filter := 'CSV 파일 (*.csv)|*.csv|모든 파일 (*.*)|*.*';
  if not Dialog.Execute then
    Exit;
  var FileName := Dialog.FileName;
  var Count := 0;
  if Guarded(procedure
    begin
      Count := ImportTaxDays(FStore, FileName);
    end) then
  begin
    FillTaxDays;
    ShowNote('세무일정 ' + IntToStr(Count) + '건을 가져왔습니다.');
  end;
end;

end.
