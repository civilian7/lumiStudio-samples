unit MainForm;

{ The window: a book and a year are chosen at the top, and every page is of them. What a page shows is a sheet
  (Ledger.Reports), and the same sheet is printed and exported. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Math,
  System.Lunar,
  System.Generics.Collections,
  Winapi.Windows,
  Vcl.WinControls,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.Bar,
  Vcl.Grid,
  Vcl.PageControl,
  Vcl.Chart,
  Vcl.MonthCalendar,
  Vcl.ExtCtrls,
  Vcl.Direct2D,
  Vcl.NavView,
  Vcl.Splitter,
  Vcl.ImageBox,
  Vcl.DateTimePicker,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Inbox,
  Ledger.Receipts,
  Ledger.ReceiptReader,
  Ledger.DaysOff,
  Ledger.CashPlan,
  Ledger.Dashboard;
{$ENDREGION}

type
  TMainWindow = class(TForm)
  published
    NavView: TNavView;
    Desk: TPanel;
    CommandBar: TToolBar;
    DayTimer: TTimer;
    ChoiceBar: TPanel;
    LedgerCombo: TComboBox;
    YearCombo: TComboBox;
    ClosedLabel: TLabel;
    Pages: TPageControl;
    DashPage: TPageTabSheet;
    DashPanel: TPanel;
    RevenueTile: TPanel;
    RevenueTitle: TLabel;
    RevenueValue: TLabel;
    RevenueNote: TLabel;
    ExpenseTile: TPanel;
    ExpenseTitle: TLabel;
    ExpenseValue: TLabel;
    ExpenseNote: TLabel;
    IncomeTile: TPanel;
    IncomeTitle: TLabel;
    IncomeValue: TLabel;
    IncomeNote: TLabel;
    VatTile: TPanel;
    VatTitle: TLabel;
    VatValue: TLabel;
    VatNote: TLabel;
    LimitTile: TPanel;
    LimitTitle: TLabel;
    LimitValue: TLabel;
    LimitNote: TLabel;
    MonthCard: TPanel;
    MonthTitle: TLabel;
    MonthChartView: TChart;
    TopExpenseCard: TPanel;
    TopExpenseTitle: TLabel;
    ExpenseBars: TPanel;
    CalendarCard: TPanel;
    TodayLabel: TLabel;
    TodayButton: TSpeedButton;
    DayCalendar: TMonthCalendar;
    DayLabel: TLabel;
    TodoCard: TPanel;
    TodoTitle: TLabel;
    TodoGrid: TGrid;
    DeadlineCard: TPanel;
    DeadlineTitle: TLabel;
    DeadlineGrid: TGrid;
    BookPage: TPageTabSheet;
    BookBar: TPanel;
    NewEntryButton: TButton;
    EditEntryButton: TButton;
    CopyEntryButton: TButton;
    DeleteEntryButton: TButton;
    FilesButton: TButton;
    PeriodCombo: TComboBox;
    FilterButton: TButton;
    SearchEdit: TEdit;
    BookGrid: TGrid;
    InboxPage: TPageTabSheet;
    InboxBar: TPanel;
    PasteButton: TButton;
    StatementButton: TButton;
    RuleButton: TButton;
    OpenItemButton: TButton;
    TakeBackButton: TButton;
    SourceButton: TButton;
    StateCombo: TComboBox;
    InboxPeriodCombo: TComboBox;
    OutsideLabel: TLabel;
    DecisionBar: TPanel;
    TreatmentLabel: TLabel;
    TreatmentCombo: TComboBox;
    EvidenceLabel: TLabel;
    EvidenceCombo: TComboBox;
    VatChoiceLabel: TLabel;
    VatChoiceCombo: TComboBox;
    TwinCheck: TCheckBox;
    DecideButton: TButton;
    OriginalLabel: TLabel;
    InboxGrid: TGrid;
    KindBar: TPanel;
    KindSwitch: TSegmentedButton;
    ReceiptPanel: TPanel;
    ReceiptBar: TPanel;
    AddReceiptButton: TButton;
    PhoneButton: TButton;
    PastePictureButton: TButton;
    ReadButton: TButton;
    TakeReceiptBackButton: TButton;
    DiscardButton: TButton;
    ReceiptStateCombo: TComboBox;
    ReceiptSide: TPanel;
    ReceiptFields: TPanel;
    ReceiptDayLabel: TLabel;
    ReceiptDayPicker: TDateTimePicker;
    ReceiptShopLabel: TLabel;
    ReceiptShopEdit: TEdit;
    ReceiptTotalLabel: TLabel;
    ReceiptTotalEdit: TEdit;
    ReceiptVatLabel: TLabel;
    ReceiptVatEdit: TEdit;
    ReceiptEvidenceLabel: TLabel;
    ReceiptEvidenceCombo: TComboBox;
    ReceiptAccountLabel: TLabel;
    ReceiptAccountCombo: TComboBox;
    AccountOriginLabel: TLabel;
    SamePaymentCheck: TCheckBox;
    ReceiptNoticeLabel: TLabel;
    OpenReceiptButton: TButton;
    ConfirmReceiptButton: TButton;
    ReceiptSplitter: TSplitter;
    PicturePanel: TPanel;
    ReceiptPicture: TImageBox;
    ZoomPanel: TPanel;
    FitButton: TButton;
    ZoomOutButton: TButton;
    ZoomInButton: TButton;
    ReceiptGrid: TGrid;
    CashPage: TPageTabSheet;
    CashTiles: TPanel;
    NowTile: TPanel;
    NowTitle: TLabel;
    NowValue: TLabel;
    NowNote: TLabel;
    LowestTile: TPanel;
    LowestTitle: TLabel;
    LowestValue: TLabel;
    LowestNote: TLabel;
    ComingInTile: TPanel;
    ComingInTitle: TLabel;
    ComingInValue: TLabel;
    ComingInNote: TLabel;
    GoingOutTile: TPanel;
    GoingOutTitle: TLabel;
    GoingOutValue: TLabel;
    GoingOutNote: TLabel;
    CashChartCard: TPanel;
    CashChartTitle: TLabel;
    CashChartView: TChart;
    CashBar: TPanel;
    CashButtons: TPanel;
    NewItemButton: TButton;
    FinishButton: TButton;
    ChangeLineButton: TButton;
    LeaveOutButton: TButton;
    RestoreButton: TButton;
    BalanceButton: TButton;
    CreditListButton: TButton;
    CashSettingButton: TButton;
    CashSpanCombo: TComboBox;
    CashGroupCombo: TComboBox;
    CashNoteLabel: TLabel;
    CashGrid: TGrid;
    AssetPage: TPageTabSheet;
    AssetBar: TPanel;
    NewAssetButton: TButton;
    EditAssetButton: TButton;
    DeleteAssetButton: TButton;
    ImproveButton: TButton;
    DisposeButton: TButton;
    DepreciateButton: TButton;
    DepreciateAllButton: TButton;
    AssetGrid: TGrid;
    PartnerPage: TPageTabSheet;
    PartnerBar: TPanel;
    NewPartnerButton: TButton;
    EditPartnerButton: TButton;
    DeletePartnerButton: TButton;
    UploadPartnerButton: TButton;
    UploadPartnerMenu: TPopupMenu;
    PartnerGrid: TGrid;
    ReportPage: TPageTabSheet;
    ReportBar: TPanel;
    ReportCombo: TComboBox;
    ReportPeriodCombo: TComboBox;
    DetailCombo: TComboBox;
    MoreButton: TButton;
    MoreMenu: TPopupMenu;
    FilterBar: TPanel;
    FilterLabel: TLabel;
    ClearFilterButton: TButton;
    ReportGrid: TGrid;
    FormPage: TPageTabSheet;
    FormBar: TPanel;
    FormCombo: TComboBox;
    ExportFormsButton: TButton;
    FormGrid: TGrid;
    TaxPage: TPageTabSheet;
    TaxBar: TPanel;
    OtherIncomeLabel: TLabel;
    OtherIncomeEdit: TEdit;
    DeductionsLabel: TLabel;
    DeductionsEdit: TEdit;
    LossLabel: TLabel;
    LossEdit: TEdit;
    FeeLabel: TLabel;
    FeeEdit: TEdit;
    VerdictPanel: TPanel;
    VerdictLabel: TLabel;
    AccountantLabel: TLabel;
    TaxNoteLabel: TLabel;
    TaxGrid: TGrid;
    CheckPage: TPageTabSheet;
    CheckGrid: TGrid;
    procedure WindowCreate(Sender: TObject);
    procedure WindowClose(Sender: TObject);
    procedure OpenFileClick(Sender: TObject);
    procedure BackupClick(Sender: TObject);
    procedure ProtectClick(Sender: TObject);
    procedure UploadClick(Sender: TObject);
    procedure ImportEntriesClick(Sender: TObject);
    procedure ImportPartnersClick(Sender: TObject);
    procedure EntryTemplateClick(Sender: TObject);
    procedure PartnerTemplateClick(Sender: TObject);
    procedure BooksClick(Sender: TObject);
    procedure YearClick(Sender: TObject);
    procedure PrintClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure ExportFormsClick(Sender: TObject);
    procedure TaxPlanExit(Sender: TObject);
    procedure TaxPlanKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ChoiceChange(Sender: TObject);
    procedure ClosedClick(Sender: TObject);
    procedure PageChange(ASender: TObject; ATabIndex: Integer);
    procedure FilterChange(Sender: TObject);
    procedure PeriodChange(Sender: TObject);
    procedure ReportChange(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
    procedure NewEntryClick(Sender: TObject);
    procedure EditEntryClick(Sender: TObject);
    procedure CopyEntryClick(Sender: TObject);
    procedure DeleteEntryClick(Sender: TObject);
    procedure PasteClick(Sender: TObject);
    procedure StatementClick(Sender: TObject);
    procedure OpenItemClick(Sender: TObject);
    procedure TakeBackClick(Sender: TObject);
    procedure SourceClick(Sender: TObject);
    procedure RuleClick(Sender: TObject);
    procedure TreatmentChange(Sender: TObject);
    procedure DecideClick(Sender: TObject);
    procedure NewCashItemClick(Sender: TObject);
    procedure FinishCashClick(Sender: TObject);
    procedure ChangeCashClick(Sender: TObject);
    procedure LeaveOutCashClick(Sender: TObject);
    procedure RestoreCashClick(Sender: TObject);
    procedure BalanceClick(Sender: TObject);
    procedure CreditListClick(Sender: TObject);
    procedure CashSettingClick(Sender: TObject);
    procedure CashResize(Sender: TObject);
    procedure CashDblClick(Sender: TObject);
    procedure CashKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure NewAssetClick(Sender: TObject);
    procedure EditAssetClick(Sender: TObject);
    procedure DeleteAssetClick(Sender: TObject);
    procedure ImproveClick(Sender: TObject);
    procedure DisposeClick(Sender: TObject);
    procedure DepreciateClick(Sender: TObject);
    procedure DepreciateAllClick(Sender: TObject);
    procedure NewPartnerClick(Sender: TObject);
    procedure EditPartnerClick(Sender: TObject);
    procedure DeletePartnerClick(Sender: TObject);
    procedure DashResize(Sender: TObject);
    procedure DayChange(Sender: TObject);
    procedure DayDblClick(Sender: TObject);
    procedure DayOffClick(Sender: TObject);
    procedure DaySubText(ASender: TObject; const ADate: TDate; var AText: string; var AColor: TColor);
    procedure DayMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure DayTimerTick(Sender: TObject);
    procedure TodayClick(Sender: TObject);
    procedure MonthCardPaint(ASender: TObject; AD2D: TD2DCanvas);
    procedure ExpenseBarsPaint(ASender: TObject; AD2D: TD2DCanvas);
    procedure TodoDblClick(Sender: TObject);
    procedure ReportDblClick(Sender: TObject);
    procedure FilesClick(Sender: TObject);
    procedure FilterClick(Sender: TObject);
    procedure ClearFilterClick(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure NavClick(ASender: TObject; AItem: TNavItem);
    procedure PageClosing(ASender: TObject; ATabIndex: Integer; var AAllow: Boolean);
    procedure RecurringListClick(Sender: TObject);
    procedure MakeRecurringClick(Sender: TObject);
    procedure BindClick(Sender: TObject);
    procedure AccountsClick(Sender: TObject);
    procedure CheckDblClick(Sender: TObject);
    procedure KindChange(Sender: TObject);
    procedure AddReceiptClick(Sender: TObject);
    procedure PhoneClick(Sender: TObject);
    procedure PastePictureClick(Sender: TObject);
    procedure WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FilesDropped(Sender: TObject; const AFiles: TArray<string>; X, Y: Single);
    procedure InboxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure RowChecked(Sender: TObject; ACol, ADataRow: Integer; const AOldValue, ANewValue: string);
    procedure ReadClick(Sender: TObject);
    procedure TakeReceiptBackClick(Sender: TObject);
    procedure DiscardClick(Sender: TObject);
    procedure ReceiptEdited(Sender: TObject);
    procedure ReceiptKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SamePaymentClick(Sender: TObject);
    procedure OpenReceiptClick(Sender: TObject);
    procedure ConfirmReceiptClick(Sender: TObject);
    procedure PictureDblClick(Sender: TObject);
    procedure ZoomClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgers: TArray<TLedger>;
    { of the page that is shown }
    FSheet: TSheet;
    { the dashboard's list of what to look into }
    FTodo: TSheet;
    FExpenses: TArray<TNamedAmount>;
    { the rows of the page of what was received }
    FInbox: TArray<TInboxItem>;
    { the rows of the receipts; the drafts of those that wait, with what the user has changed }
    FReceipts: TArray<TReceipt>;
    FDrafts: TArray<TReceiptDraft>;
    FEdited: TDictionary<Int64, TReceiptDraft>;
    { whose picture and values are shown; 0 none }
    FShownReceipt: Int64;
    FReceiptAccounts: TArray<TAccountChoice>;
    { the records that are checked, of what was received and of the receipts }
    FChecks: array[Boolean] of TArray<Int64>;
    { their rows in the list that is shown }
    FCheckedRows: TArray<Integer>;
    FCollecting: Boolean;
    { nil until something is read }
    FReader: TReceiptReader;
    { of the page of the money ahead: a row for each line, when it is by days }
    FPlan: TCashPlan;
    { what the entries of TreatmentCombo stand for, after the first, which is the proposal of each item }
    FTreatments: TArray<TDecision>;
    { the conditions of the book, without the words }
    FFilter: TEntryFilter;
    { the days that were given for the lists; '' none }
    FFirst: string;
    FLast: string;
    { the period before the days are asked for }
    FPeriodBefore: Integer;
    { combos are being filled: their events are not the user's }
    FFilling: Boolean;
    FClosed: Boolean;
    { the calendar's }
    FShownToday: string;
    FDayPressed: Boolean;
    FDays: TArray<TDaySum>;
    FDeadlines: TArray<TDeadline>;
    { nil without a ledger }
    FCalendar: TWorkCalendar;
    { False when its PIN was not given }
    function OpenStore(const AFileName: string): Boolean;
    procedure FillChoices;
    procedure ShowDays(ACombo: TComboBox; const AFrom, AUntil: string);
    procedure ShowEntry(const AEntry: TEntry);
    function LedgerId: Int64;
    function Year: Integer;
    function HasLedger: Boolean;
    { the days the book and the reports show }
    procedure ShownDays(out AFirst, ALast: string);
    { AFirst '' : a period of the year }
    procedure ChooseDays(APeriod: Integer; const AFirst, ALast: string);
    { the entries chosen in the book }
    function ChosenEntries: TArray<Int64>;
    procedure FillDetails(const ANames: array of string);
    function BookSheet: TSheet;
    function ReportSheet: TSheet;
    function FormSheet: TSheet;
    procedure ShowDashboard;
    procedure ShowCalendar;
    { a page has a tab from when it is first wanted until the user closes it }
    procedure OpenPage(APage: TPageTabSheet);
    procedure RestorePages;
    { the page that is shown, and what waits }
    procedure ShowNav(AWaiting: Integer);
    function NavItemOf(const AKey: string): TNavItem;
    procedure RefreshPage;
    function TaxSheet: TSheet;
    procedure ShowTaxPlan;
    function CashPlanSheet: TSheet;
    function ChosenLines: TArray<TCashLine>;
    procedure UpdateCash;
    procedure ShowCashItem(AItem: TCashItem);
    procedure OpenCredit(AEntryId: Int64);
    procedure UpdateButtons;
    function CurrentGrid: TGrid;
    { the record of the selected row; 0 none }
    function SelectedKey(AGrid: TGrid): Int64;
    procedure SelectKey(AGrid: TGrid; AKey: Int64);
    function InboxState: TInboxState;
    { the accounts of the file }
    procedure FillTreatments;
    procedure FillInboxChoices;
    function SelectedItems: TArray<TInboxItem>;
    { what the choices under the list make of an item; False when nothing is chosen or proposed }
    function DecisionFor(const AItem: TInboxItem; out ADecision: TDecision): Boolean;
    procedure ShowWaiting(ALastBefore: Int64);
    function LastReceived: Int64;
    procedure UpdateInbox;
    function ShowsReceipts: Boolean;
    function ReceiptList: TReceiptList;
    { the checked rows, or the one the user is at when none is }
    function ChosenRows(AGrid: TGrid): TArray<Integer>;
    procedure ShowChecks(AGrid: TGrid);
    procedure CollectChecks;
    procedure Uncheck;
    { Space, wherever in the row }
    procedure CheckByKey(AGrid: TGrid; var Key: Word; Shift: TShiftState);
    function SelectedReceipts: TArray<Integer>;
    procedure LoadReceipts;
    procedure ShowReceipts;
    procedure ShowReceipt(AIndex: Integer);
    { AKeepsFields: the user is writing in them }
    procedure UpdateReceipts(AKeepsFields: Boolean = False);
    { those of the chosen that have no reading yet }
    function UnreadReceipts: TArray<Int64>;
    function IsBeingRead(AReceiptId: Int64): Boolean;
    function AnyBeingRead(const AIndexes: TArray<Integer>): Boolean;
    procedure ReceiptWasRead(AReceiptId: Int64);
    procedure ShowReadings(AReceiptId: Int64);
    procedure AddReceipts(const AFiles: TArray<string>);
    procedure ShowAdded(AAdded: Integer; const AProblems: TArray<string>);
    { a day of the chosen year: today, if it is in it }
    function DefaultDay: string;
    procedure OpenEntry(AId: Int64);
    procedure SaveSheets(const ASheets: array of TSheet; const ATitle: string);
    procedure SaveTemplate(const ATitle: string; const AWrite: TProc<string>);
    function ChooseFile(out AFileName: string; const AFilter: string): Boolean;
    procedure BackupOfToday;
  public
    destructor Destroy; override;
  end;

var
  MainWindow: TMainWindow;

implementation

{$REGION 'uses'}
uses
  Vcl.Dialogs,
  Vcl.InputDialog,
  Vcl.Themes,
  Vcl.Base.Controls,
  Ledger.Reports,
  Ledger.Checks,
  Ledger.Books,
  Ledger.Vouchers,
  Ledger.Credits,
  Ledger.Attachments,
  Ledger.IncomeTax,
  Ledger.Exchange,
  Ledger.Printing,
  Ledger.Charts,
  Ledger.Dialogs,
  Ledger.Readings,
  Ledger.PhoneLink,
  Ledger.Pasting,
  Ledger.Pictures,
  EntryForm,
  PictureForm,
  PhoneForm,
  ReaderForm,
  PeriodForm,
  FilterForm,
  ManyForm,
  FilesForm,
  RecurringForm,
  RepeatForm,
  CashItemForm,
  CashLineForm,
  CashBalanceForm,
  CashSettingForm,
  CreditForm,
  BindForm,
  AccountsForm,
  PasteForm,
  StatementForm,
  DayOffForm,
  RuleForm,
  SourceForm,
  PinWindows,
  AssetForm,
  DealForm,
  PartnerForm,
  BookListForm,
  FirstRunForm,
  YearForm;
{$ENDREGION}

{$R *.form}

type
  { a page has its colour protected }
  TPageAccess = class(TPageTabSheet);
  TCalendarAccess = class(TMonthCalendar);

const
  { of a row in the dashboard's list }
  RecurringMark = 'recurring';
  CashMark = 'cash';
  WorkbookFilter = 'Excel 통합 문서|*.xlsx';
  { the places of TreatmentCombo before the treatments: as proposed, and linking }
  LinkTreatment = 1;
  FirstTreatment = 2;
  StatementFilter = '은행 거래내역, 카드 이용내역|*.csv;*.txt;*.xlsx;*.xls|모든 파일|*.*';
  LedgerFilter = '장부 파일|*.db|모든 파일|*.*';
  ReportNames: array[0..12] of string = ('유형별·기간별 집계표', '부가가치세 집계표', '법정 지출증빙이 없는 거래', '월별 손익표',
    '작년 대비표', '거래처별 집계표', '거래처별 원장', '계정별 원장', '수입 현황', '비용 현황', '사업용 자산 매입 현황',
    '사업용 자산 매도 현황', '외상 잔액');
  { the first five are of the year }
  FirstOfPeriod = 5;
  PartnerBookAt = 6;
  AccountBookAt = 7;
  FirstKindAt = 8;
  { every one that is left, whatever the period }
  CreditsAt = 12;
  FormNames: array[0..4] of string = ('간편장부소득금액계산서', '총수입금액 및 필요경비명세서', '감가상각비 조정명세서 (정률법)',
    '감가상각비 조정명세서 (정액법)', '감가상각비 조정명세서 합계표');

destructor TMainWindow.Destroy;
begin
  FReader.Free;
  FEdited.Free;
  FCalendar.Free;
  FStore.Free;
  inherited;
end;

const
  PagesSetting = 'pages.open';
  NavSetting = 'nav.compact';
  LunarSetting = 'calendar.lunar';

{ ---- the file ---- }

procedure TMainWindow.WindowCreate(Sender: TObject);
begin
  MenuMetrics.ItemHeight := 32;
  MenuMetrics.PaddingH := 12;
  MenuMetrics.MinWidth := 200;

  { a list on the dashboard has no row chosen until it is used }
  TodoGrid.HideSelection := True;
  DeadlineGrid.HideSelection := True;
  DayCalendar.ShowLunar := Application.Config.ReadBool(LunarSetting, True);
  TCalendarAccess(DayCalendar).OnMouseDown := DayMouseDown;
  TCalendarAccess(DayCalendar).OnDblClick := DayDblClick;
  { the commands, the choice and the tabs are one area; the page is the other }
  ChoiceBar.Color := Theme('panel.bg');
  for var Page in [BookPage, InboxPage, CashPage, AssetPage, PartnerPage, ReportPage, FormPage, TaxPage, CheckPage] do
    TPageAccess(Page).Color := Theme('bg');
  Desk.Color := Theme('panel.bg');
  RestorePages;
  FEdited := TDictionary<Int64, TReceiptDraft>.Create;
  OnDropFiles := FilesDropped;
  KeyPreview := True;
  OnKeyDown := WindowKeyDown;
  FFilling := True;
  try
    FillCombo(FormCombo, FormNames, 0);
    FillCombo(StateCombo, InboxStateNames, 0);
    FillInboxChoices;
    FillCombo(ReceiptStateCombo, ['기다림', '확정', '버림'], 0);
    var Evidences: TArray<string> := nil;
    for var Evidence := Low(TEvidence) to High(TEvidence) do
      Evidences := Evidences + [EvidenceNames[Evidence]];
    FillCombo(ReceiptEvidenceCombo, Evidences, -1);
    { a list opens with this month; a whole year is long }
    var Month := StrToInt(Copy(DayText(Date), 6, 2));
    FFilter := TEntryFilter.Everything;
    ChooseDays(Month, '', '');
    FillCombo(InboxPeriodCombo, PeriodNames + ['모든 기간'], Month);
    FillCombo(ReportCombo, ReportNames, 0);
    FillCombo(CashSpanCombo, ['1개월', '3개월', '6개월', '12개월'], 1);
    FillCombo(CashGroupCombo, CashGroupingNames, 0);
  finally
    FFilling := False;
  end;

  { without a file there is nothing to show }
  var Opened := False;
  Guarded(procedure
    begin
      if ParamCount > 0 then
        Opened := OpenStore(ParamStr(1))
      else
      begin
        ForceDirectories(Application.Paths.Data);
        Opened := OpenStore(IncludeTrailingPathDelimiter(Application.Paths.Data) + 'ledger.db');
      end;
    end);
  if not Opened then
    Application.Terminate;
end;

function TMainWindow.OpenStore(const AFileName: string): Boolean;
begin
  { the old file stays open when the new one cannot be }
  var Opened := OpenLedger(ExpandFileName(AFileName));
  if Opened = nil then
    Exit(False);
  { a file without a book is no use to the main window: the first book comes before it }
  try
    Result := (Length(Opened.Ledgers) > 0) or StartFirstBook(Opened);
  except
    Opened.Free;
    raise;
  end;
  if not Result then
  begin
    Opened.Free;
    Exit;
  end;
  FreeAndNil(FReader);
  FStore.Free;
  FEdited.Clear;
  FChecks[False] := nil;
  FChecks[True] := nil;
  FShownReceipt := 0;
  FStore := Opened;
  Caption := '간편장부 - ' + ExtractFileName(FStore.FileName);
  FillTreatments;
  FillChoices;
end;

procedure TMainWindow.WindowClose(Sender: TObject);
begin
  { in the order of the tabs }
  var Opened := '';
  for var I := 0 to Pages.TabCount - 1 do
    if Pages.Tabs[I].TabVisible and (Pages.Tabs[I] <> DashPage) then
      Opened := Opened + (if Opened = '' then '' else ',') + Pages.Tabs[I].Name;
  Application.Config.WriteString(PagesSetting, Opened);
  Application.Config.WriteBool(NavSetting, NavView.DisplayMode = nvmCompact);
  BackupOfToday;
  DeleteShownFiles;
end;

{ a copy for each day of the week, beside the file }
procedure TMainWindow.BackupOfToday;
begin
  if FStore = nil then
    Exit;
  try
    var Backup := DailyBackup(FStore.FileName, Date);
    ForceDirectories(ExtractFilePath(Backup));
    FStore.BackupTo(Backup);
  except
    on E: Exception do
      ShowProblem('자동 백업을 하지 못했습니다. ' + E.Message);
  end;
end;

function TMainWindow.ChooseFile(out AFileName: string; const AFilter: string): Boolean;
begin
  var Dialog := autofree TOpenDialog.Create(nil);
  Dialog.Filter := AFilter;
  Result := Dialog.Execute;
  if Result then
    AFileName := Dialog.FileName;
end;

procedure TMainWindow.OpenFileClick(Sender: TObject);
begin
  if ChooseFile(var FileName, LedgerFilter) then
    Guarded(procedure
      begin
        OpenStore(FileName);
      end);
end;

procedure TMainWindow.BackupClick(Sender: TObject);
begin
  var Dialog := autofree TSaveDialog.Create(nil);
  Dialog.Filter := LedgerFilter;
  Dialog.DefaultExt := 'db';
  Dialog.FileName := 'ledger-' + DayText(Date) + '.db';
  if not Dialog.Execute then
    Exit;
  var FileName := Dialog.FileName;
  if SameText(FileName, FStore.FileName) then
    ShowProblem('지금 쓰는 장부 파일에는 백업할 수 없습니다.')
  else if Guarded(procedure
    begin
      FStore.BackupTo(FileName);
    end) then
    ShowNote('백업했습니다: ' + FileName);
end;

procedure TMainWindow.ProtectClick(Sender: TObject);
begin
  EditPin(FStore);
  RefreshPage;
end;

{ ---- the book and the year ---- }

procedure TMainWindow.FillChoices;
begin
  FFilling := True;
  try
    var Before := LedgerId;
    var YearBefore := Year;
    FLedgers := FStore.Ledgers;
    var Names: TArray<string> := nil;
    var Selected := 0;
    for var I := 0 to High(FLedgers) do
    begin
      Names := Names + [FLedgers[I].Caption];
      if FLedgers[I].Id = Before then
        Selected := I;
    end;
    FillCombo(LedgerCombo, Names, if Length(Names) = 0 then -1 else Selected);

    { every year with something in it, and this one; on 31 May the return is of the last }
    var First := YearOf(DayText(Date)) - 1;
    var Oldest := FStore.Number('SELECT CAST(substr(MIN(entry_date), 1, 4) AS INTEGER) FROM entry', []);
    if (Oldest > 0) and (Oldest < First) then
      First := Oldest;
    var Last := YearOf(DayText(Date));
    var Newest := FStore.Number('SELECT CAST(substr(MAX(entry_date), 1, 4) AS INTEGER) FROM entry', []);
    if Newest > Last then
      Last := Newest;
    var Years: TArray<string> := nil;
    var YearAt := 0;
    for var I := Last downto First do
    begin
      if I = YearBefore then
        YearAt := Length(Years);
      Years := Years + [IntToStr(I) + '년'];
    end;
    FillCombo(YearCombo, Years, YearAt);
  finally
    FFilling := False;
  end;
  RefreshPage;
end;

{ the days come into view; the period stays when it has them already }
procedure TMainWindow.ShowDays(ACombo: TComboBox; const AFrom, AUntil: string);
begin
  var First := '';
  var Last := '9999-12-31';
  if ACombo = PeriodCombo then
    ShownDays(First, Last)
  else if ACombo.ItemIndex < Length(PeriodNames) then
    PeriodDays(Year, ACombo.ItemIndex, First, Last);
  if (AFrom >= First) and (AUntil <= Last) then
    Exit;
  if (ACombo = PeriodCombo) and ((YearOf(AFrom) <> YearOf(AUntil)) or
    (YearCombo.Items.IndexOf(Copy(AFrom, 1, 4) + '년') < 0)) then
  begin
    ChooseDays(0, AFrom, AUntil);
    Exit;
  end;
  FFilling := True;
  try
    if YearOf(AFrom) = YearOf(AUntil) then
    begin
      var YearAt := YearCombo.Items.IndexOf(Copy(AFrom, 1, 4) + '년');
      if YearAt >= 0 then
        YearCombo.ItemIndex := YearAt;
      ACombo.ItemIndex := if YearAt >= 0 then PeriodHolding(AFrom, AUntil) else ACombo.Items.Count - 1;
    end
    else
      ACombo.ItemIndex := ACombo.Items.Count - 1;
    if ACombo = PeriodCombo then
      ChooseDays(ACombo.ItemIndex, '', '');
  finally
    FFilling := False;
  end;
end;

{ an entry just written is seen, also when it is of another month }
procedure TMainWindow.ShowEntry(const AEntry: TEntry);
begin
  FillChoices;
  if (Pages.ActivePage = BookPage) or (Pages.ActivePage = ReportPage) then
  begin
    var YearBefore := Year;
    var PeriodBefore := PeriodCombo.ItemIndex;
    ShowDays(PeriodCombo, AEntry.EntryDate, AEntry.EntryDate);
    if (Year <> YearBefore) or (PeriodCombo.ItemIndex <> PeriodBefore) then
      RefreshPage;
  end;
  SelectKey(CurrentGrid, AEntry.Id);
end;

function TMainWindow.HasLedger: Boolean;
begin
  Result := (LedgerCombo.ItemIndex >= 0) and (LedgerCombo.ItemIndex <= High(FLedgers));
end;

function TMainWindow.LedgerId: Int64;
begin
  Result := if HasLedger then FLedgers[LedgerCombo.ItemIndex].Id else 0;
end;

function TMainWindow.Year: Integer;
begin
  Result := StrToIntDef(Copy(YearCombo.Text, 1, 4), YearOf(DayText(Date)));
end;

function TMainWindow.DefaultDay: string;
begin
  Result := DayText(Date);
  if YearOf(Result) <> Year then
    Result := FirstDay(Year);
end;

procedure TMainWindow.ChoiceChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  { another year is asked for: given days are of the one before }
  if (Sender = YearCombo) and (FFirst <> '') then
    ChooseDays(0, '', '');
  RefreshPage;
end;

procedure TMainWindow.ClosedClick(Sender: TObject);
begin
  if FFilling or not HasLedger or not Confirm(if FClosed then IntToStr(Year) + '년 마감을 풀까요?' else
    IntToStr(Year) + '년 장부를 마감할까요?'#10'마감하면 거래를 고칠 수 없습니다.') then
    Exit;
  FStore.CloseYear(LedgerId, Year, not FClosed);
  RefreshPage;
end;

procedure TMainWindow.BooksClick(Sender: TObject);
begin
  EditBooks(FStore);
  FillChoices;
end;

procedure TMainWindow.YearClick(Sender: TObject);
begin
  if HasLedger and EditYear(FStore, LedgerId, Year) then
    RefreshPage;
end;

{ ---- the pages ---- }

function TMainWindow.CurrentGrid: TGrid;
begin
  if Pages.ActivePage = DashPage then
    Result := TodoGrid
  else if Pages.ActivePage = BookPage then
    Result := BookGrid
  else if Pages.ActivePage = InboxPage then
    Result := if ShowsReceipts then ReceiptGrid else InboxGrid
  else if Pages.ActivePage = CashPage then
    Result := CashGrid
  else if Pages.ActivePage = AssetPage then
    Result := AssetGrid
  else if Pages.ActivePage = PartnerPage then
    Result := PartnerGrid
  else if Pages.ActivePage = ReportPage then
    Result := ReportGrid
  else if Pages.ActivePage = FormPage then
    Result := FormGrid
  else if Pages.ActivePage = TaxPage then
    Result := TaxGrid
  else
    Result := CheckGrid;
end;

procedure TMainWindow.ShownDays(out AFirst, ALast: string);
begin
  if FFirst = '' then
    PeriodDays(Year, PeriodCombo.ItemIndex, AFirst, ALast)
  else
  begin
    AFirst := FFirst;
    ALast := FLast;
  end;
end;

{ given days stand between the periods and the choice that asks for others }
procedure TMainWindow.ChooseDays(APeriod: Integer; const AFirst, ALast: string);
begin
  FFirst := AFirst;
  FLast := ALast;
  var Names := PeriodNames;
  var Chosen := APeriod;
  if AFirst <> '' then
  begin
    Chosen := Length(Names);
    Names := Names + [AFirst + ' ~ ' + (if YearOf(AFirst) = YearOf(ALast) then Copy(ALast, 6, 5) else ALast)];
  end;
  Names := Names + ['직접 지정...'];
  var WasFilling := FFilling;
  FFilling := True;
  try
    FillCombo(PeriodCombo, Names, Chosen);
    FillCombo(ReportPeriodCombo, Names, Chosen);
  finally
    FFilling := WasFilling;
  end;
  FPeriodBefore := Chosen;
end;

{ its sums are of what is shown }
function TMainWindow.BookSheet: TSheet;
begin
  ShownDays(var First, var Last);
  var Filter := FFilter;
  Filter.Words := Trim(SearchEdit.Text);
  FilterBar.Visible := not FFilter.IsEverything;
  FilterLabel.Caption := '조건: ' + FFilter.Caption;
  Result := LedgerSheet(FStore, LedgerId, First, Last, Filter, True);
end;

procedure TMainWindow.FillDetails(const ANames: array of string);
begin
  { the same one again, if the list still has it }
  var Chosen := 0;
  for var I := 0 to High(ANames) do
    if ANames[I] = DetailCombo.Text then
      Chosen := I;
  var WasFilling := FFilling;
  FFilling := True;
  try
    FillCombo(DetailCombo, ANames, if Length(ANames) = 0 then -1 else Chosen);
  finally
    FFilling := WasFilling;
  end;
end;

function TMainWindow.ReportSheet: TSheet;
begin
  var Report := ReportCombo.ItemIndex;
  ReportPeriodCombo.Visible := (Report >= FirstOfPeriod) and (Report <> CreditsAt);
  DetailCombo.Visible := Report in [PartnerBookAt, AccountBookAt];
  ReportPeriodCombo.Left := if DetailCombo.Visible then DetailCombo.Left + DetailCombo.Width + 8 else DetailCombo.Left;
  ShownDays(var First, var Last);
  case Report of
    0: Result := PeriodSheet(FStore, LedgerId, Year);
    1: Result := VatSheet(FStore, LedgerId, Year);
    2: Result := ReceiptSheet(FStore, LedgerId, Year);
    3: Result := ProfitByMonth(FStore, LedgerId, Year);
    4: Result := YearComparison(FStore, LedgerId, Year, DayText(Date));
    5: Result := PartnerTotals(FStore, LedgerId, First, Last);
    PartnerBookAt:
      begin
        FillDetails(PartnerNames(FStore, LedgerId, First, Last));
        Result := PartnerBook(FStore, LedgerId, First, Last, DetailCombo.Text);
      end;
    AccountBookAt:
      begin
        var Choices := EveryAccount(FStore);
        FillDetails(AccountCaptions(Choices));
        var Account := Choices[DetailCombo.ItemIndex];
        Result := AccountBook(FStore, LedgerId, First, Last, Account.AccountCode, Account.SubId, Account.SubName);
      end;
    CreditsAt: Result := CreditSheet(CreditsOf(FStore, LedgerId));
  else
    Result := AccountSheet(FStore, LedgerId, First, Last, TEntryKind(Report - FirstKindAt), '');
  end;
end;

function TMainWindow.FormSheet: TSheet;
begin
  case FormCombo.ItemIndex of
    0: Result := IncomeStatementSheet(FStore, Year);
    1: Result := ExpenseStatementSheet(FStore, Year);
    2: Result := DepreciationSheet(FStore, LedgerId, Year, dmDecliningBalance);
    3: Result := DepreciationSheet(FStore, LedgerId, Year, dmStraightLine);
  else
    Result := DepreciationSummarySheet(FStore, LedgerId, Year);
  end;
end;

{ five figures, two charts, what to look into and the returns ahead }
procedure TMainWindow.ShowDashboard;
begin
  for var Text in [RevenueValue, ExpenseValue, IncomeValue, VatValue, LimitValue] do
    Text.Caption := '-';
  for var Text in [RevenueNote, ExpenseNote, IncomeNote, VatNote, LimitNote] do
    Text.Caption := '';
  VatTitle.Caption := '부가가치세';
  LimitTitle.Caption := IntToStr(Year + 1) + '년 간편장부 기준';
  { the figure is what is read first }
  for var Text in [RevenueTitle, ExpenseTitle, IncomeTitle, VatTitle, LimitTitle, RevenueNote, ExpenseNote, IncomeNote, VatNote,
    LimitNote] do
    Text.TextColor := Theme('text.secondary');

  var Board := Default(TDashboard);
  if HasLedger then
  begin
    Board := DashboardOf(FStore, LedgerId, Year, DayText(Date));
    FSheet := MonthSheet(FStore, LedgerId, Year, Board);

    RevenueValue.Caption := Won(Board.Revenue);
    if Board.RevenueChange(var Tenths) then
      RevenueNote.Caption := '작년 같은 기간보다 ' + (if Tenths < 0 then '▼ ' else '▲ ') +
        Format('%d.%d%%', [Abs(Tenths) div 10, Abs(Tenths) mod 10])
    else
      RevenueNote.Caption := '작년 같은 기간의 수입 없음';
    ExpenseValue.Caption := Won(Board.Expense);
    if Board.Revenue > 0 then
      ExpenseNote.Caption := '수입금액의 ' + IntToStr(Round(Board.Expense * 100 / Board.Revenue)) + '%';
    IncomeValue.Caption := Won(Board.Income);
    IncomeNote.Caption := if Board.Income < 0 then '결손금' else '세무조정 후';

    if Board.HasVat then
    begin
      VatTitle.Caption := '부가가치세 ' + IntToStr(Board.VatHalf) + '기 ' + (if Board.VatDue < 0 then '환급 예상' else '납부 예상');
      VatValue.Caption := Won(Abs(Board.VatDue));
      VatNote.Caption := '매출 ' + Won(Board.VatOut) + ' - 매입 ' + Won(Board.VatIn);
    end
    else
      VatNote.Caption := VatTypeNames[FStore.VatTypeOn(FStore.LedgerOf(LedgerId).BusinessId, Board.ComparedUntil)];

    if (Board.NextYear.Limit > 0) and (Board.NextYear.Revenue <> Unknown) then
    begin
      LimitValue.Caption := IntToStr(Board.NextYear.Revenue * 100 div Board.NextYear.Limit) + '%' +
        (if Board.NextYear.Allowed then '' else ' 복식부기');
      LimitNote.Caption := Won(Board.NextYear.Revenue div 10000) + ' / ' + Won(Board.NextYear.Limit div 10000) + '만원';
    end
    else if not Board.NextYear.Allowed then
      LimitValue.Caption := '복식부기';
  end;
  LimitValue.TextColor := if HasLedger and not Board.NextYear.Allowed then Theme('status.danger') else Theme('text');

  MonthChartView.FigureJson.Text := MonthChart(Board, IsDarkTheme);
  FExpenses := Board.Expenses;
  ExpenseBars.Invalidate;
  FTodo := TodoSheet(Board);
  var Due := Length(DueEntries(FStore, LedgerId, DayText(Date)));
  if Due > 0 then
  begin
    FTodo.AddRow(['알림', '등록할 반복 거래가 ' + IntToStr(Due) + '건 있습니다.']);
    FTodo.Rows[High(FTodo.Rows)].Drill := RecurringMark;
  end;
  var Short := ShortageText(CashPlanOf(FStore, DayText(Date), DayText(Date + 30)));
  if Short <> '' then
  begin
    FTodo.AddRow(['자금', Short]);
    var Row := FTodo.Rows[High(FTodo.Rows)];
    Row.Drill := CashMark;
    FTodo.Rows := [Row] + Copy(FTodo.Rows, 0, High(FTodo.Rows));
  end;
  TodoTitle.Caption := '확인할 것 ' + IntToStr(Length(FTodo.Rows)) + '건';
  ShowSheet(TodoGrid, FTodo);
  ShowSheet(DeadlineGrid, DeadlineSheet(Board));
  FDeadlines := Board.Deadlines;
  ShowCalendar;
end;

{ today, the days with entries and those a return is due on }
procedure TMainWindow.ShowCalendar;
begin
  FShownToday := DayText(Date);
  TodayLabel.Caption := FormatDateTime('m"월 "d"일 "', Date) +
    Copy('일월화수목금토', DayOfWeek(Date), 1) + '요일';

  DayCalendar.WeekOptions.SundayColor := Theme('status.danger');
  DayCalendar.WeekOptions.HolidayColor := Theme('status.danger');

  FreeAndNil(FCalendar);
  DayCalendar.WeekOptions.Holidays.Clear;
  FDays := nil;
  if HasLedger then
  begin
    FCalendar := TWorkCalendar.Create(FStore, FStore.LedgerOf(LedgerId).BusinessId);
    for var Holiday in AddedHolidays(FStore) do
      DayCalendar.WeekOptions.Holidays.Add(Holiday.Day + '=' + Holiday.Caption);
    FDays := DaySums(FStore, LedgerId, FirstDay(Min(Year, YearOf(FShownToday)) - 1), LastDay(Max(Year, YearOf(FShownToday)) + 1));
  end;
  DayCalendar.Marks.BeginUpdate;
  try
    DayCalendar.Marks.Clear;
    for var Deadline in FDeadlines do
      DayCalendar.Marks.Add(DayValue(Deadline.Day), Theme('status.danger'), Deadline.Caption);
    for var Sum in FDays do
      DayCalendar.Marks.Add(DayValue(Sum.Day));
  finally
    DayCalendar.Marks.EndUpdate;
  end;
  DayChange(nil);
end;

procedure TMainWindow.DayChange(Sender: TObject);
begin
  var Day := DayText(DayCalendar.Date);
  var Text := FormatDateTime(if YearOf(Day) = YearOf(FShownToday) then 'm"월 "d"일 "' else 'yyyy"년 "m"월 "d"일 "', DayCalendar.Date);
  { also of a day whose place in the calendar says that the shop is closed }
  if DayCalendar.ShowLunar and SCIsLunarConvertible(DayCalendar.Date) then
  begin
    var Lunar := SCSolarToLunar(DayCalendar.Date);
    Text := Text + '(음 ' + (if Lunar.IsLeapMonth then '윤' else '') + IntToStr(Lunar.Month) + '.' + IntToStr(Lunar.Day) + ') ';
  end;
  var Found := False;
  for var Sum in FDays do
    if Sum.Day = Day then
    begin
      Found := True;
      Text := Text + '거래 ' + IntToStr(Sum.EntryCount) + '건';
      if Sum.Income <> 0 then
        Text := Text + sLineBreak + '수입 ' + Won(Sum.Income);
      if Sum.Expense <> 0 then
        Text := Text + (if Sum.Income <> 0 then '  ' else sLineBreak) + '비용 ' + Won(Sum.Expense);
    end;
  if not Found then
    Text := Text + '거래 없음';

  var Notes := '';
  if FCalendar <> nil then
  begin
    var Holiday := '';
    if FCalendar.IsHoliday(Day, Holiday) then
      Notes := Holiday;
    if FCalendar.IsShopClosed(Day, var Reason) then
      Notes := Notes + (if Notes = '' then '' else ', ') +
        (if (Reason = '') or (Reason = Holiday) then '휴무' else '휴무(' + Reason + ')');
  end;
  for var Deadline in FDeadlines do
    if Deadline.Day = Day then
      Notes := Notes + (if Notes = '' then '' else ', ') + Deadline.Caption;
  if Notes <> '' then
    Text := Text + sLineBreak + Notes;
  DayLabel.Caption := Text;
end;

procedure TMainWindow.DaySubText(ASender: TObject; const ADate: TDate; var AText: string; var AColor: TColor);
begin
  if (FCalendar <> nil) and FCalendar.IsShopClosed(DayText(ADate), var Reason) then
  begin
    AText := '휴무';
    AColor := Theme('text.secondary');
  end;
end;

procedure TMainWindow.DayOffClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  var Lunar := DayCalendar.ShowLunar;
  EditDaysOff(FStore, FStore.BusinessOf(FStore.LedgerOf(LedgerId).BusinessId), DayText(DayCalendar.Date), Lunar);
  DayCalendar.ShowLunar := Lunar;
  Application.Config.WriteBool(LunarSetting, Lunar);
  RefreshPage;
end;

{ the title and the arrows are no days }
procedure TMainWindow.DayMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDayPressed := DayCalendar.HitTestDay(X, Y) <> 0;
end;

{ the book, where the day's entries are }
procedure TMainWindow.DayDblClick(Sender: TObject);
begin
  if not HasLedger or not FDayPressed then
    Exit;
  var Day := DayText(DayCalendar.Date);
  OpenPage(BookPage);
  ShowDays(PeriodCombo, Day, Day);
  RefreshPage;
  for var I := 0 to High(FSheet.Rows) do
    if (FSheet.Rows[I].Key <> 0) and (FSheet.Rows[I].Cells[0] = Day) then
    begin
      SelectKey(BookGrid, FSheet.Rows[I].Key);
      Break;
    end;
end;

procedure TMainWindow.TodayClick(Sender: TObject);
begin
  DayCalendar.Date := Date;
end;

{ the program may be left open overnight }
procedure TMainWindow.DayTimerTick(Sender: TObject);
begin
  if (FShownToday <> '') and (FShownToday <> DayText(Date)) and (Pages.ActivePage = DashPage) then
  begin
    DayCalendar.Date := Date;
    RefreshPage;
  end;
end;

{ the sums end where the commands begin }
{ five columns: a tile takes one, the charts two each, the calendar one, the lists three and two, so that their edges meet }
procedure TMainWindow.DashResize(Sender: TObject);
begin
  var Pixels := function(AValue: Integer): Integer
    begin
      Result := MulDiv(AValue, CurrentPPI, 96);
    end;
  var Margin := Pixels(16);
  var Gap := Pixels(12);
  var ColumnWidth := (DashPanel.ClientWidth - Margin * 2 - Gap * 4) div 5;
  var RightEnd := DashPanel.ClientWidth - Margin;

  var TileHeight := Pixels(88);
  var Tiles: TArray<TPanel> := [RevenueTile, ExpenseTile, IncomeTile, VatTile, LimitTile];
  for var I := 0 to High(Tiles) do
  begin
    var TileLeft := Margin + I * (ColumnWidth + Gap);
    { the last one takes the pixels the division left }
    Tiles[I].SetBounds(TileLeft, Gap, if I = High(Tiles) then RightEnd - TileLeft else ColumnWidth, TileHeight);
  end;
  { the names begin and the figures end as far from the edges as in the cards below }
  for var Text in [RevenueTitle, RevenueValue, RevenueNote, ExpenseTitle, ExpenseValue, ExpenseNote, IncomeTitle, IncomeValue,
    IncomeNote, VatTitle, VatValue, VatNote, LimitTitle, LimitValue, LimitNote] do
    Text.Width := Round(Text.Parent.Width) - Pixels(24);

  var LeftWidth := ColumnWidth * 3 + Gap * 2;
  var RightAt := Margin + LeftWidth + Gap;
  var RightWidth := RightEnd - RightAt;
  var ChartTop := Gap + TileHeight + Gap;
  var Room := DashPanel.ClientHeight - Margin - Gap - ChartTop;
  { a low window takes from the lists, which can be scrolled; the calendar cannot }
  var ListHeight := EnsureRange(Room - Pixels(312), Pixels(130), Pixels(200));
  var ChartHeight := Max(Pixels(180), Room - ListHeight);
  var ChartWidth := ColumnWidth * 2 + Gap;
  var CalendarAt := Margin + (ColumnWidth + Gap) * 4;
  var ListTop := ChartTop + ChartHeight + Gap;

  { under the card's title, as far from its edges as the title }
  var Place := procedure(ACard: TPanel; AContent: TControl; ALeft, ATop, AWidth, AHeight: Integer)
    begin
      ACard.SetBounds(ALeft, ATop, AWidth, AHeight);
      var ContentTop := Pixels(38);
      AContent.SetBounds(Margin, ContentTop, AWidth - Margin * 2, AHeight - ContentTop - Pixels(12));
    end;
  Place(MonthCard, MonthChartView, Margin, ChartTop, ChartWidth, ChartHeight);
  { the chart keeps a margin of its own on the right }
  MonthChartView.Width := MonthChartView.Width + Pixels(8);
  Place(TopExpenseCard, ExpenseBars, Margin + ChartWidth + Gap, ChartTop, ChartWidth, ChartHeight);
  Place(CalendarCard, DayCalendar, CalendarAt, ChartTop, RightEnd - CalendarAt, ChartHeight);
  var NoteHeight := Pixels(51);
  DayCalendar.Height := DayCalendar.Height - NoteHeight - Pixels(8);
  DayLabel.SetBounds(Margin, DayCalendar.Top + DayCalendar.Height + Pixels(8), DayCalendar.Width, NoteHeight);
  TodayButton.Left := RightEnd - CalendarAt - Pixels(12) - TodayButton.Width;
  Place(TodoCard, TodoGrid, Margin, ListTop, LeftWidth, ListHeight);
  Place(DeadlineCard, DeadlineGrid, RightAt, ListTop, RightWidth, ListHeight);
end;

{ the chart's legend, on the line of the card's title }
procedure TMainWindow.MonthCardPaint(ASender: TObject; AD2D: TD2DCanvas);
begin
  var Pixels := function(AValue: Integer): Integer
    begin
      Result := MulDiv(AValue, CurrentPPI, 96);
    end;
  var Mark := Pixels(10);
  var EntryWidth := Pixels(52);
  { the last word is shorter than its place }
  var EntryLeft := MonthCard.ClientWidth - Pixels(16) - EntryWidth * 2 + Pixels(14);
  var Middle := MonthTitle.Top + MonthTitle.Height div 2;
  for var I := 0 to 1 do
  begin
    var Income := I = 0;
    AD2D.FillRect(Rect(EntryLeft, Middle - Mark div 2, EntryLeft + Mark, Middle - Mark div 2 + Mark),
      if Income then IncomeColor(IsDarkTheme) else ExpenseColor(IsDarkTheme));
    AD2D.DrawTextRect(Rect(EntryLeft + Mark, Middle - Pixels(10), EntryLeft + EntryWidth, Middle + Pixels(10)),
      if Income then '수입' else '비용', taLeftJustify, Theme('text'));
    EntryLeft := EntryLeft + EntryWidth;
  end;
end;

{ names on the left edge, amounts on the right one, the bars between them }
procedure TMainWindow.ExpenseBarsPaint(ASender: TObject; AD2D: TD2DCanvas);
begin
  if Length(FExpenses) = 0 then
    Exit;
  var Pixels := function(AValue: Integer): Integer
    begin
      Result := MulDiv(AValue, CurrentPPI, 96);
    end;
  var Largest: Int64 := 1;
  for var Item in FExpenses do
    Largest := Max(Largest, Item.Amount);

  { a text is drawn 4 inside its rectangle }
  var TextInset := Pixels(4);
  var RowWidth := ExpenseBars.ClientWidth;
  var NameWidth := Pixels(104);
  var AmountWidth := Pixels(64);
  var BarRoom := RowWidth - NameWidth - AmountWidth;
  { as if there were always as many as there can be: the rows do not jump from year to year }
  var RowHeight := ExpenseBars.ClientHeight div (ShownExpenses + 1);
  var BarHeight := Min(Pixels(18), RowHeight - Pixels(6));
  for var I := 0 to High(FExpenses) do
  begin
    var RowTop := I * RowHeight;
    var BarTop := RowTop + (RowHeight - BarHeight) div 2;
    var BarLength := if FExpenses[I].Amount > 0 then Max(1, Round(BarRoom * (FExpenses[I].Amount / Largest))) else 0;
    AD2D.DrawTextRect(Rect(-TextInset, RowTop, NameWidth, RowTop + RowHeight), FExpenses[I].Caption, taLeftJustify, Theme('text'));
    if BarLength > 0 then
      AD2D.FillRect(Rect(NameWidth, BarTop, NameWidth + BarLength, BarTop + BarHeight), ExpenseColor(IsDarkTheme));
    AD2D.DrawTextRect(Rect(RowWidth - AmountWidth, RowTop, RowWidth + TextInset, RowTop + RowHeight),
      Won(Round(FExpenses[I].Amount / 10000)), taRightJustify, Theme('text'));
  end;
end;

{ to the entry; what is about no single one is on the page of the checks }
procedure TMainWindow.TodoDblClick(Sender: TObject);
begin
  if (TodoGrid.Row < 0) or (TodoGrid.Row > High(FTodo.Rows)) then
    Exit;
  if FTodo.Rows[TodoGrid.Row].Drill = CashMark then
  begin
    OpenPage(CashPage);
    RefreshPage;
    Exit;
  end;
  if FTodo.Rows[TodoGrid.Row].Drill = RecurringMark then
  begin
    RecurringListClick(nil);
    Exit;
  end;
  var Key := FTodo.Rows[TodoGrid.Row].Key;
  if Key <> 0 then
    OpenEntry(Key)
  else
  begin
    OpenPage(CheckPage);
    RefreshPage;
  end;
end;

procedure TMainWindow.ShowTaxPlan;
begin
  var Plan := TaxPlanOf(FStore, Year);
  OtherIncomeEdit.Text := Won(Plan.OtherIncome);
  DeductionsEdit.Text := Won(Plan.Deductions);
  LossEdit.Text := Won(Plan.LossCarried);
  FeeEdit.Text := AmountText(Plan.Fee);
end;

function TMainWindow.TaxSheet: TSheet;
begin
  ShowTaxPlan;
  Result := ComparisonSheet(CompareFilings(FStore, Year), Year);
  VerdictLabel.Caption := Result.HeadLines[0];
  AccountantLabel.Caption := if Length(Result.HeadLines) > 1 then Result.HeadLines[1] else '';
  TaxNoteLabel.Caption := string.Join(sLineBreak, Result.FootLines);
end;

{ an amount that cannot be read goes back to what it was }
procedure TMainWindow.TaxPlanExit(Sender: TObject);
begin
  if (FStore = nil) or FFilling then
    Exit;
  Guarded(procedure
    begin
      var Before := TaxPlanOf(FStore, Year);
      var Plan := Before;
      Plan.OtherIncome := AmountOf(OtherIncomeEdit, OtherIncomeLabel.Caption);
      Plan.Deductions := AmountOf(DeductionsEdit, DeductionsLabel.Caption);
      Plan.LossCarried := AmountOf(LossEdit, LossLabel.Caption);
      Plan.Fee := AmountOf(FeeEdit, FeeLabel.Caption, Unknown);
      if (Plan.OtherIncome <> Before.OtherIncome) or (Plan.Deductions <> Before.Deductions) or
        (Plan.LossCarried <> Before.LossCarried) or (Plan.Fee <> Before.Fee) then
        SaveTaxPlan(FStore, Year, Plan);
    end);
  if Pages.ActivePage = TaxPage then
    RefreshPage;
end;

procedure TMainWindow.TaxPlanKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  TaxPlanExit(Sender);
end;

procedure TMainWindow.RefreshPage;
begin
  if (FStore = nil) or FFilling then
    Exit;
  FSheet := Default(TSheet);
  if Pages.ActivePage = DashPage then
    ShowDashboard
  else if HasLedger then
  begin
    if Pages.ActivePage = BookPage then
      FSheet := BookSheet
    else if ShowsReceipts then
      LoadReceipts
    else if Pages.ActivePage = InboxPage then
    begin
      var First := '';
      var Last := '';
      if InboxPeriodCombo.ItemIndex < InboxPeriodCombo.Items.Count - 1 then
        PeriodDays(Year, InboxPeriodCombo.ItemIndex, First, Last);
      FInbox := InboxItems(FStore, LedgerId, InboxState, First, Last);
      { what waits elsewhere must not be forgotten }
      var Outside := if InboxState = isWaiting then WaitingCount(FStore, LedgerId) - Length(FInbox) else 0;
      OutsideLabel.Caption := if Outside = 0 then '' else '다른 기간에 ' + IntToStr(Outside) + '건';
      FSheet := InboxSheet(FStore, FInbox, InboxState);
    end
    else if Pages.ActivePage = CashPage then
      FSheet := CashPlanSheet
    else if Pages.ActivePage = AssetPage then
      FSheet := AssetSheet(FStore, LedgerId, Year)
    else if Pages.ActivePage = PartnerPage then
      FSheet := PartnerSheet(FStore)
    else if Pages.ActivePage = ReportPage then
      FSheet := ReportSheet
    else if Pages.ActivePage = FormPage then
      FSheet := FormSheet
    else if Pages.ActivePage = TaxPage then
      FSheet := TaxSheet
    else
      FSheet := FindingSheet(FindingsOf(FStore, LedgerId, Year), Year);
  end;
  FClosed := HasLedger and FStore.IsClosed(LedgerId, Year);
  ClosedLabel.Visible := FClosed;
  var Waiting := if HasLedger then WaitingCount(FStore, LedgerId) + WaitingReceipts(FStore, LedgerId) else 0;
  ShowNav(Waiting);
  if Pages.ActivePage <> DashPage then
  begin
    var Grid := CurrentGrid;
    var WithChecks := (Grid = InboxGrid) or (Grid = ReceiptGrid) or
      ((Grid = CashGrid) and (CashGroupCombo.ItemIndex = Ord(cgDay)) and (Length(FSheet.Columns) > 0));
    FCheckedRows := nil;
    ShowSheet(Grid, FSheet, WithChecks);
    if WithChecks then
      ShowChecks(Grid);
  end;
  UpdateButtons;
end;

procedure TMainWindow.UpdateButtons;
begin
  var Open := HasLedger and not FClosed;
  var EntryKey := SelectedKey(BookGrid);
  NewEntryButton.Enabled := Open;
  EditEntryButton.Enabled := Open and (Length(ChosenEntries) > 0);
  CopyEntryButton.Enabled := Open and (EntryKey <> 0) and (Length(ChosenEntries) = 1);
  DeleteEntryButton.Enabled := EditEntryButton.Enabled;
  { the receipts of a closed year are still looked at }
  FilesButton.Enabled := HasLedger and (EntryKey <> 0) and (Length(ChosenEntries) = 1);
  MoreMenu.Items[0].Enabled := Open and FilesButton.Enabled;
  MoreMenu.Items[2].Enabled := HasLedger;

  var AssetKey := SelectedKey(AssetGrid);
  NewAssetButton.Enabled := Open;
  DepreciateAllButton.Enabled := Open;
  for var Button in [EditAssetButton, DeleteAssetButton, ImproveButton, DisposeButton, DepreciateButton] do
    Button.Enabled := Open and (AssetKey <> 0);
  if AssetKey <> 0 then
    DisposeButton.Caption := if FStore.AssetOf(AssetKey).DisposedOn = '' then '처분...' else '처분 취소';

  UpdateInbox;
  UpdateReceipts;
  UpdateCash;

  EditPartnerButton.Enabled := SelectedKey(PartnerGrid) <> 0;
  DeletePartnerButton.Enabled := EditPartnerButton.Enabled;
end;

{ only the page that is shown has its sheet at hand }
function TMainWindow.SelectedKey(AGrid: TGrid): Int64;
begin
  Result := 0;
  if (AGrid = CurrentGrid) and (AGrid.Row >= 0) and (AGrid.Row <= High(FSheet.Rows)) then
    Result := FSheet.Rows[AGrid.Row].Key;
end;

function TMainWindow.ChosenEntries: TArray<Int64>;
begin
  Result := nil;
  if Pages.ActivePage <> BookPage then
    Exit;
  var Rows := BookGrid.SelectedDataRows;
  if (Length(Rows) = 0) and (BookGrid.Row >= 0) then
    Rows := [BookGrid.Row];
  for var RowNo in Rows do
    if (RowNo <= High(FSheet.Rows)) and (FSheet.Rows[RowNo].Key <> 0) then
      Result := Result + [FSheet.Rows[RowNo].Key];
end;

procedure TMainWindow.SelectKey(AGrid: TGrid; AKey: Int64);
begin
  for var I := 0 to High(FSheet.Rows) do
    if (AKey <> 0) and (FSheet.Rows[I].Key = AKey) then
    begin
      AGrid.Row := I;
      Break;
    end;
  UpdateButtons;
end;

procedure TMainWindow.OpenPage(APage: TPageTabSheet);
begin
  if not APage.TabVisible then
  begin
    Pages.MoveTab(Pages.IndexOfTab(APage), Pages.TabCount - 1);
    APage.TabVisible := True;
  end;
  Pages.ActivePage := APage;
end;

{ those that were open the last time; the dashboard comes first }
procedure TMainWindow.RestorePages;
begin
  for var PageName in Application.Config.ReadString(PagesSetting, 'BookPage').Split([',']) do
  begin
    var Page := FindComponent(PageName);
    if (Page is TPageTabSheet) and (Page <> DashPage) then
    begin
      var Sheet := TPageTabSheet(Page);
      Pages.MoveTab(Pages.IndexOfTab(Sheet), Pages.TabCount - 1);
      Sheet.TabVisible := True;
    end;
  end;
  if Application.Config.ReadBool(NavSetting, False) then
    NavView.DisplayMode := nvmCompact;
end;

{ the page is only hidden: it is wanted again with what was chosen in it }
procedure TMainWindow.PageClosing(ASender: TObject; ATabIndex: Integer; var AAllow: Boolean);
begin
  AAllow := False;
  Pages.Tabs[ATabIndex].TabVisible := False;
end;

function TMainWindow.NavItemOf(const AKey: string): TNavItem;
begin
  for var Item in NavView.Items do
    if Item.Key = AKey then
      Exit(Item);
  Result := nil;
end;

procedure TMainWindow.ShowNav(AWaiting: Integer);
begin
  NavView.SelectedKey := Pages.ActivePage.Name;
  NavItemOf('InboxPage').Badge := if AWaiting = 0 then '' else IntToStr(AWaiting);
  var Due := if HasLedger then Length(DueEntries(FStore, LedgerId, DayText(Date))) else 0;
  NavItemOf('recurring').Badge := if Due = 0 then '' else IntToStr(Due);
  NavItemOf('close').Caption := IntToStr(Year) + '년 마감' + (if FClosed then ' 풀기...' else '...');
  for var Key in ['recurring', 'bind', 'year', 'daysoff', 'close'] do
    NavItemOf(Key).Enabled := HasLedger;
end;

{ a page by the name of its sheet, or a command, after which the page is the chosen one again }
procedure TMainWindow.NavClick(ASender: TObject; AItem: TNavItem);
begin
  var Key := AItem.Key;
  var Page := FindComponent(Key);
  if Page is TPageTabSheet then
  begin
    OpenPage(TPageTabSheet(Page));
    Exit;
  end;
  NavView.SelectedKey := Pages.ActivePage.Name;
  { the click is over before a window opens }
  TThread.ForceQueue(nil, procedure
    begin
      case Key of
        'recurring': RecurringListClick(nil);
        'bind': BindClick(nil);
        'accounts': AccountsClick(nil);
        'year': YearClick(nil);
        'daysoff': DayOffClick(nil);
        'close': ClosedClick(nil);
        'reader': EditReader(FStore);
        'books': BooksClick(nil);
        'open': OpenFileClick(nil);
        'backup': BackupClick(nil);
        'protect': ProtectClick(nil);
      end;
    end);
end;

procedure TMainWindow.PageChange(ASender: TObject; ATabIndex: Integer);
begin
  RefreshPage;
end;

procedure TMainWindow.FilterChange(Sender: TObject);
begin
  RefreshPage;
end;

{ the book and the reports are looked at for the same time }
procedure TMainWindow.PeriodChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  var Combo := Sender as TComboBox;
  var Chosen := Combo.ItemIndex;
  if Chosen = Combo.Items.Count - 1 then
  begin
    { the days that are shown now are where the choice starts }
    Combo.ItemIndex := FPeriodBefore;
    ShownDays(var First, var Last);
    if not ChoosePeriod(First, Last) then
    begin
      ChooseDays(if FFirst = '' then FPeriodBefore else 0, FFirst, FLast);
      Exit;
    end;
    var YearAt := YearCombo.Items.IndexOf(Copy(First, 1, 4) + '년');
    FFilling := True;
    try
      if YearAt >= 0 then
        YearCombo.ItemIndex := YearAt;
    finally
      FFilling := False;
    end;
    ChooseDays(0, First, Last);
  end
  else if Chosen < Length(PeriodNames) then
    ChooseDays(Chosen, '', '');
  RefreshPage;
end;

procedure TMainWindow.ReportChange(Sender: TObject);
begin
  RefreshPage;
end;

procedure TMainWindow.SelectionChanged(Sender: TObject);
begin
  if not FFilling and (FStore <> nil) then
    UpdateButtons;
end;

{ ---- entries ---- }

procedure TMainWindow.NewEntryClick(Sender: TObject);
begin
  var Entry := Default(TEntry);
  Entry.LedgerId := LedgerId;
  { of the period that is shown }
  ShownDays(var First, var Last);
  Entry.EntryDate := DefaultDay;
  if (Entry.EntryDate < First) or (Entry.EntryDate > Last) then
    Entry.EntryDate := First;
  Entry.Kind := ekIncome;
  Entry.AccountCode := 'sales';
  Entry.Evidence := evTaxInvoice;
  if EditEntry(FStore, Entry) then
  begin
    ShowEntry(Entry);
  end;
end;

{ from the book or from a report; an asset's lines lead to the asset }
procedure TMainWindow.OpenEntry(AId: Int64);
begin
  if (AId = 0) or FClosed then
    Exit;
  var Entry := FStore.EntryOf(AId);
  if Entry.AssetId <> 0 then
  begin
    OpenPage(AssetPage);
    RefreshPage;
    SelectKey(AssetGrid, Entry.AssetId);
    Exit;
  end;
  if EditEntry(FStore, Entry) then
  begin
    ShowEntry(Entry);
  end;
end;

procedure TMainWindow.EditEntryClick(Sender: TObject);
begin
  var Chosen := ChosenEntries;
  if Length(Chosen) = 1 then
    OpenEntry(Chosen[0])
  else if (Length(Chosen) > 1) and not FClosed and EditMany(FStore, Chosen) then
    RefreshPage;
end;

procedure TMainWindow.CopyEntryClick(Sender: TObject);
begin
  var Key := SelectedKey(BookGrid);
  if Key = 0 then
    Exit;
  var Entry := FStore.EntryOf(Key);
  if Entry.AssetId <> 0 then
  begin
    ShowProblem('사업용 자산과 감가상각비는 자산대장에서 적습니다.');
    Exit;
  end;
  Entry.Id := 0;
  if EditEntry(FStore, Entry) then
  begin
    ShowEntry(Entry);
  end;
end;

procedure TMainWindow.DeleteEntryClick(Sender: TObject);
begin
  var Chosen := ChosenEntries;
  if Length(Chosen) = 0 then
    Exit;
  var Question := '거래 ' + IntToStr(Length(Chosen)) + '건을 지울까요?';
  if Length(Chosen) = 1 then
  begin
    var Entry := FStore.EntryOf(Chosen[0]);
    Question := Entry.EntryDate + ' ' + Entry.Description + ' ' + Won(Entry.Amount + Entry.Vat) + '원 거래를 지울까요?';
  end;
  var Files := 0;
  for var Id in Chosen do
    Files := Files + Length(AttachmentsOf(FStore, Id));
  if Files > 0 then
    Question := Question + ' 첨부 파일 ' + IntToStr(Files) + '개도 함께 지워집니다.';
  if Confirm(Question) and Guarded(procedure
    begin
      DeleteEntries(FStore, Chosen);
    end) then
    RefreshPage;
end;

procedure TMainWindow.FilesClick(Sender: TObject);
begin
  var Key := SelectedKey(BookGrid);
  if Key = 0 then
    Exit;
  var Changes := Default(TFileChanges);
  if not EditFiles(FStore, Key, Changes) or Changes.IsNothing then
    Exit;
  Guarded(procedure
    begin
      SaveFiles(FStore, Key, Changes);
    end);
  RefreshPage;
  SelectKey(BookGrid, Key);
end;

procedure TMainWindow.FilterClick(Sender: TObject);
begin
  if HasLedger and ChooseFilter(FStore, FFilter) then
    RefreshPage;
end;

procedure TMainWindow.ClearFilterClick(Sender: TObject);
begin
  FFilter := TEntryFilter.Everything;
  RefreshPage;
end;

procedure TMainWindow.MoreClick(Sender: TObject);
begin
  var Corner := MoreButton.ClientToScreen(Point(0, MoreButton.Height));
  MoreMenu.Popup(Corner.X, Corner.Y);
end;

procedure TMainWindow.RecurringListClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  EditRecurrings(FStore, LedgerId);
  RefreshPage;
end;

procedure TMainWindow.MakeRecurringClick(Sender: TObject);
begin
  var Key := SelectedKey(BookGrid);
  if Key = 0 then
    Exit;
  var Entry := FStore.EntryOf(Key);
  if (Entry.AssetId <> 0) or (Entry.AccountCode = DepreciationAccount) then
  begin
    ShowProblem('사업용 자산과 감가상각비는 자산대장에서 적습니다.');
    Exit;
  end;
  var Recurring := RecurringFrom(Entry);
  if EditRecurring(FStore, Recurring) then
    RefreshPage;
end;

procedure TMainWindow.AccountsClick(Sender: TObject);
begin
  EditAccounts(FStore);
  FillTreatments;
  RefreshPage;
end;

procedure TMainWindow.BindClick(Sender: TObject);
begin
  if HasLedger then
    BindSheets(FStore, LedgerId, Year);
end;

{ ---- what was received ---- }

function TMainWindow.InboxState: TInboxState;
begin
  Result := TInboxState(StateCombo.ItemIndex);
end;

procedure TMainWindow.FillTreatments;
begin
  { before them in the combo: what is proposed, and the entry that is like it }
  FTreatments := Treatments(FStore);
  var Names: TArray<string> := ['제안대로', '장부의 비슷한 거래와 연결'] + TreatmentNames(FTreatments);
  FillCombo(TreatmentCombo, Names, 0);
end;

procedure TMainWindow.FillInboxChoices;
begin
  var Names: TArray<string> := ['자동'];
  for var Evidence := Low(TEvidence) to High(TEvidence) do
    Names := Names + [EvidenceNames[Evidence]];
  FillCombo(EvidenceCombo, Names, 0);
  FillCombo(VatChoiceCombo, VatChoiceNames, 0);
end;

function TMainWindow.SelectedItems: TArray<TInboxItem>;
begin
  Result := nil;
  if (Pages.ActivePage <> InboxPage) or ShowsReceipts then
    Exit;
  for var RowNo in ChosenRows(InboxGrid) do
    if RowNo <= High(FInbox) then
      Result := Result + [FInbox[RowNo]];
end;

procedure TMainWindow.UpdateInbox;
begin
  var Items := SelectedItems;
  var Waits := (InboxState = isWaiting) and (Length(Items) > 0);
  PasteButton.Enabled := HasLedger;
  StatementButton.Enabled := HasLedger;
  SourceButton.Enabled := HasLedger;
  RuleButton.Enabled := HasLedger;
  var HasChecks := Length(FCheckedRows) > 0;
  OpenItemButton.Enabled := (Length(Items) > 0) and (InboxState <> isExcluded);
  TakeBackButton.Enabled := (InboxState <> isWaiting) and (Length(Items) > 0);
  DecideButton.Enabled := Waits;
  DecideButton.Caption := '확정' + (if Waits and HasChecks then ' ' + IntToStr(Length(Items)) + '건' else '') + '(&B)';
  TreatmentCombo.Enabled := Waits;
  if not Waits then
    TreatmentCombo.ItemIndex := 0;
  TreatmentChange(nil);
  { several are always done with what tells the same }
  TwinCheck.Enabled := Waits and not HasChecks and (Items[0].TwinId <> 0);
  TwinCheck.Checked := TwinCheck.Enabled;

  OriginalLabel.Caption := '';
  if (Length(Items) = 1) and not HasChecks then
    OriginalLabel.Caption := if Items[0].Original <> '' then Items[0].Original.Replace(#10, ' ') else Items[0].Note
  else if Length(Items) > 0 then
  begin
    var MoneyIn: Int64 := 0;
    var MoneyOut: Int64 := 0;
    for var Item in Items do
      if Item.Incoming then
        MoneyIn := MoneyIn + Item.Amount
      else
        MoneyOut := MoneyOut + Item.Amount;
    OriginalLabel.Caption := IntToStr(Length(Items)) + '건 선택    입금 ' + Won(MoneyIn) + '    출금 ' + Won(MoneyOut);
  end;
end;

{ what is left out has no evidence and no tax }
procedure TMainWindow.TreatmentChange(Sender: TObject);
begin
  var Chosen := TreatmentCombo.ItemIndex - FirstTreatment;
  var Booked := TreatmentCombo.Enabled and (TreatmentCombo.ItemIndex <> LinkTreatment) and
    ((Chosen < 0) or not FTreatments[Chosen].Excluded);
  EvidenceCombo.Enabled := Booked;
  VatChoiceCombo.Enabled := Booked;
end;

function TMainWindow.DecisionFor(const AItem: TInboxItem; out ADecision: TDecision): Boolean;
begin
  ADecision := AItem.Proposal;
  if TreatmentCombo.ItemIndex = LinkTreatment then
  begin
    if AItem.HasProposal and not AItem.Proposal.Excluded and (AItem.Proposal.EntryId <> 0) then
      Exit(True);
    ADecision := Default(TDecision);
    ADecision.EntryId := SimilarEntry(FStore, AItem);
    Exit(ADecision.EntryId <> 0);
  end;
  var Chosen := TreatmentCombo.ItemIndex - FirstTreatment;
  Result := (Chosen >= 0) or AItem.HasProposal;
  if not Result then
    Exit;
  if Chosen >= 0 then
  begin
    if FTreatments[Chosen].Excluded then
    begin
      { the same as proposed, which knows what it pays }
      if not (AItem.HasProposal and AItem.Proposal.Excluded and (AItem.Proposal.Reason = FTreatments[Chosen].Reason)) then
        ADecision := FTreatments[Chosen];
    end
    else
    begin
      var Partner := if AItem.HasProposal and not AItem.Proposal.Excluded and (AItem.Proposal.EntryId = 0) then
        AItem.Proposal.PartnerName else AItem.Facts.Shop;
      ADecision := BookAs(AItem, FTreatments[Chosen].AccountCode);
      ADecision.SubId := FTreatments[Chosen].SubId;
      ADecision.SubName := FTreatments[Chosen].SubName;
      ADecision.PartnerName := Partner;
    end;
  end;
  if ADecision.Excluded or (ADecision.EntryId <> 0) then
    Exit;
  if EvidenceCombo.ItemIndex > 0 then
    ADecision.Evidence := TEvidence(EvidenceCombo.ItemIndex - 1);
  if VatChoiceCombo.ItemIndex > 0 then
    ADecision.Vat := TVatChoice(VatChoiceCombo.ItemIndex);
end;

procedure TMainWindow.DecideClick(Sender: TObject);
begin
  var Items := SelectedItems;
  if (Length(Items) = 0) or (InboxState <> isWaiting) then
    Exit;
  var RowBefore := InboxGrid.Row;
  var Undecided := 0;
  var Unpriced := 0;
  var Doubtful := 0;
  var Opposite := 0;
  var Separate := TwinCheck.Enabled and not TwinCheck.Checked;
  for var Selected in Items do
  begin
    { it may have gone with one before it }
    if not StillWaits(FStore, Selected.Id) then
      Continue;
    var Item := if Separate then Separated(Selected) else Selected;
    if not DecisionFor(Item, var Decision) then
    begin
      Inc(Undecided);
      Continue;
    end;
    { a payment and its cancellation among others are no expense, whatever was chosen for the others }
    if (Length(Items) > 1) and (Item.PairId <> 0) then
      Decision := Item.Proposal;
    if not Decision.Excluded and (Decision.EntryId = 0) then
    begin
      if Item.Amount = 0 then
      begin
        Inc(Unpriced);
        Continue;
      end;
      { money out as income is a refund, or a slip of the hand; what was remembered was asked before }
      if (TreatmentCombo.ItemIndex >= FirstTreatment) and ((Item.Incoming and not Item.Cancelled) <> (Decision.Kind = ekIncome)) then
      begin
        if Length(Items) > 1 then
        begin
          Inc(Opposite);
          Continue;
        end;
        if not Confirm((if Decision.Kind = ekExpense then '입금을 비용 계정에 적으면 비용이 그만큼 줄어듭니다.'
          else if Item.Cancelled then '카드 결제의 취소를 수입으로 적습니다.'
          else '출금을 수입 계정에 적으면 수입이 그만큼 줄어듭니다.') + sLineBreak + '이대로 확정할까요?') then
          Exit;
      end;
      { asked at the moment: one booked just now may be the same payment }
      var Similar := SimilarEntry(FStore, Item);
      if Similar <> 0 then
      begin
        var Entry := FStore.EntryOf(Similar);
        if Length(Items) > 1 then
        begin
          Inc(Doubtful);
          Continue;
        end;
        if not Confirm('장부에 금액이 같은 거래가 있습니다: ' + Entry.EntryDate + ' ' + Entry.Description + sLineBreak +
          '다른 거래로 보고 확정할까요?') then
          Exit;
      end;
    end;
    var Current := Item;
    if not Guarded(procedure
      begin
        Decide(FStore, Current, Decision);
      end) then
      Break;
  end;

  var Linking := TreatmentCombo.ItemIndex = LinkTreatment;
  TreatmentCombo.ItemIndex := 0;
  EvidenceCombo.ItemIndex := 0;
  VatChoiceCombo.ItemIndex := 0;
  { those that are left are to be looked at one by one }
  Uncheck;
  FillChoices;
  { on to the next one }
  if InboxGrid.RowCount > 0 then
    InboxGrid.Row := Min(RowBefore, InboxGrid.RowCount - 1);
  UpdateButtons;

  var Left: TArray<string> := nil;
  if Undecided > 0 then
    Left := Left + [if Linking then '장부에 비슷한 거래가 없는 ' + IntToStr(Undecided) + '건'
      else '제안이 없는 ' + IntToStr(Undecided) + '건: 처리에서 계정과목이나 제외 사유를 고르십시오.'];
  if Unpriced > 0 then
    Left := Left + ['원화 금액이 없는 ' + IntToStr(Unpriced) + '건: 거래로 열어 금액을 적으십시오.'];
  if Opposite > 0 then
    Left := Left + ['입금을 비용으로, 출금을 수입으로 고른 ' + IntToStr(Opposite) + '건: 맞으면 하나씩 확정하십시오.'];
  if Doubtful > 0 then
    Left := Left + ['장부에 금액이 같은 거래가 있는 ' + IntToStr(Doubtful) + '건: 하나씩 확정하십시오.'];
  if Length(Left) > 0 then
    ShowNote('확정하지 않고 남긴 내역이 있습니다.' + sLineBreak + string.Join(sLineBreak, Left));
end;

{ as an entry to be completed; one that is booked opens its entry }
procedure TMainWindow.OpenItemClick(Sender: TObject);
begin
  { a double click on a box is not meant for the row }
  if ((Sender = InboxGrid) and (InboxGrid.Col = 0)) or (InboxGrid.Row < 0) or (InboxGrid.Row > High(FInbox)) then
    Exit;
  var Item := FInbox[InboxGrid.Row];
  case Item.State of
    isBooked: OpenEntry(Item.EntryId);
    isWaiting:
      begin
        if TwinCheck.Enabled and not TwinCheck.Checked then
          Item := Separated(Item);
        if not DecisionFor(Item, var Decision) or Decision.Excluded or (Decision.EntryId <> 0) then
          Decision := BookAs(Item, if Item.Incoming and not Item.Cancelled then 'sales' else 'other_expense');
        var Entry := EntryFor(FStore, Item, Decision);
        if EditEntry(FStore, Entry, procedure(AEntryId: Int64)
          begin
            LinkEntry(FStore, Item, AEntryId);
          end) then
          FillChoices;
      end;
  end;
end;

procedure TMainWindow.TakeBackClick(Sender: TObject);
begin
  var Items := SelectedItems;
  if Length(Items) = 0 then
    Exit;
  if (InboxState = isBooked) and not Confirm(IntToStr(Length(Items)) + '건을 되돌릴까요? 이 내역으로 만든 거래는 장부에서 지워집니다.') then
    Exit;
  Guarded(procedure
    begin
      FStore.Atomic(procedure
        begin
          for var Item in Items do
            TakeBack(FStore, Item);
        end);
    end);
  RefreshPage;
end;

function TMainWindow.LastReceived: Int64;
begin
  Result := FStore.Number('SELECT COALESCE(MAX(id), 0) FROM received', []);
end;

{ what came after the last one before, and with it the time it is of }
procedure TMainWindow.ShowWaiting(ALastBefore: Int64);
begin
  FFilling := True;
  StateCombo.ItemIndex := Ord(isWaiting);
  FFilling := False;
  var Days := autofree FStore.Open('SELECT MIN(used_on), MAX(used_on) FROM received WHERE id > :last AND state = 0',
    ['last', ALastBefore]);
  if not Days.Fields[0].IsNull then
    ShowDays(InboxPeriodCombo, Days.Fields[0].AsString, Days.Fields[1].AsString);
  FillChoices;
end;

procedure TMainWindow.PasteClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  var LastBefore := LastReceived;
  if PasteMessages(FStore, LedgerId) then
    ShowWaiting(LastBefore);
end;

procedure TMainWindow.StatementClick(Sender: TObject);
begin
  if not HasLedger or not ChooseFile(var FileName, StatementFilter) then
    Exit;
  var LastBefore := LastReceived;
  if TakeStatement(FStore, LedgerId, FileName) then
    ShowWaiting(LastBefore);
end;

procedure TMainWindow.SourceClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  EditSources(FStore, LedgerId);
  RefreshPage;
end;

procedure TMainWindow.RuleClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  EditRules(FStore, LedgerId);
  RefreshPage;
end;

{ ---- assets ---- }

{ ---- the money ahead ---- }

function TMainWindow.CashPlanSheet: TSheet;
const
  Spans: array[0..3] of Integer = (1, 3, 6, 12);
begin
  var LastDay := DayText(IncMonth(Date, Spans[CashSpanCombo.ItemIndex]));
  FPlan := CashPlanOf(FStore, DayText(Date), LastDay);
  var Known := FPlan.InUse and FPlan.HasBalance;
  for var Text in [NowTitle, LowestTitle, ComingInTitle, GoingOutTitle, NowNote, LowestNote] do
    Text.TextColor := Theme('text.secondary');
  for var Text in [NowValue, LowestValue, ComingInValue, GoingOutValue] do
    Text.Caption := '-';
  NowNote.Caption := '';
  LowestNote.Caption := '';
  LowestValue.TextColor := Theme('text');
  CashNoteLabel.TextColor := Theme('text.secondary');
  if Known then
  begin
    NowValue.Caption := Won(FPlan.Now);
    NowNote.Caption := FPlan.BalanceDay + ' 잔액부터';
    if DayValue(FPlan.BalanceDay) < Date - OldBalanceDays then
      NowNote.TextColor := Theme('status.danger');
    LowestValue.Caption := Won(FPlan.Lowest);
    LowestNote.Caption := FPlan.LowestDay + (if FPlan.Lowest < 0 then ' 모자람' else '');
    if FPlan.ShortDay <> '' then
      LowestValue.TextColor := Theme('status.danger');
    ComingInValue.Caption := Won(FPlan.ComingIn);
    GoingOutValue.Caption := Won(FPlan.GoingOut);
    CashNoteLabel.Caption := string.Join(sLineBreak, FPlan.Notes);
    Result := CashSheet(FPlan, TCashGrouping(CashGroupCombo.ItemIndex));
  end
  else
  begin
    CashNoteLabel.Caption := if FPlan.InUse then '잔액을 적으면 셈합니다.' else '';
    Result := Default(TSheet);
  end;
  CashChartView.Visible := Known;
  CashChartView.FigureJson.Text := BalanceChart(FPlan, IsDarkTheme);
end;

procedure TMainWindow.UpdateCash;
begin
  if Pages.ActivePage <> CashPage then
    Exit;
  var Ready := FPlan.InUse and FPlan.HasBalance;
  CashSettingButton.Caption := if FPlan.InUse then '설정(&S)...' else '시작(&S)...';
  NewItemButton.Enabled := FPlan.InUse;
  BalanceButton.Enabled := FPlan.InUse;
  CreditListButton.Enabled := HasLedger;
  CashSpanCombo.Enabled := Ready;
  CashGroupCombo.Enabled := Ready;
  var Chosen := ChosenLines;
  { the entries of the book are changed there }
  var Expected := 0;
  var Restorable := 0;
  for var Line in Chosen do
  begin
    if (Line.Origin <> coEntry) and (Line.Status = csExpected) then
      Inc(Expected);
    if Line.Changed or (Line.Status <> csExpected) then
      Inc(Restorable);
  end;
  var All := (Length(Chosen) > 0) and (Expected = Length(Chosen));
  FinishButton.Enabled := All;
  FinishButton.Caption := if All and (Expected > 1) then '끝남 ' + IntToStr(Expected) + '건(&F)' else '끝남(&F)';
  LeaveOutButton.Enabled := All;
  ChangeLineButton.Enabled := All and (Expected = 1);
  RestoreButton.Enabled := (Restorable > 0) and (Restorable = Length(Chosen));
end;

function TMainWindow.ChosenLines: TArray<TCashLine>;
begin
  Result := nil;
  if (Pages.ActivePage <> CashPage) or (CashGroupCombo.ItemIndex <> Ord(cgDay)) then
    Exit;
  for var RowNo in ChosenRows(CashGrid) do
    if RowNo <= High(FPlan.Lines) then
      Result := Result + [FPlan.Lines[RowNo]];
end;

procedure TMainWindow.CashResize(Sender: TObject);
begin
  var Gap := MulDiv(12, CurrentPPI, 96);
  var TileWidth := (CashTiles.ClientWidth - Gap * 3) div 4;
  var Tiles: TArray<TPanel> := [NowTile, LowestTile, ComingInTile, GoingOutTile];
  for var I := 0 to High(Tiles) do
  begin
    var TileLeft := I * (TileWidth + Gap);
    Tiles[I].SetBounds(TileLeft, 0, if I = High(Tiles) then CashTiles.ClientWidth - TileLeft else TileWidth, Round(Tiles[I].Height));
  end;
  for var Text in [NowTitle, NowValue, NowNote, LowestTitle, LowestValue, LowestNote, ComingInTitle, ComingInValue, ComingInNote,
    GoingOutTitle, GoingOutValue, GoingOutNote] do
    Text.Width := Round(Text.Parent.Width) - Gap * 2;
  CashChartView.Width := CashChartCard.ClientWidth - Round(CashChartView.Left) - Gap;
end;

procedure TMainWindow.CashKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if CashGroupCombo.ItemIndex = Ord(cgDay) then
    CheckByKey(CashGrid, Key, Shift);
end;

procedure TMainWindow.CashSettingClick(Sender: TObject);
begin
  if not EditCashSetting(FStore) then
    Exit;
  RefreshPage;
  { nothing can be worked out without one }
  if not FPlan.HasBalance then
    BalanceClick(nil);
end;

procedure TMainWindow.BalanceClick(Sender: TObject);
begin
  if EditBalance(FStore) then
    RefreshPage;
end;

procedure TMainWindow.CreditListClick(Sender: TObject);
begin
  FFilling := True;
  try
    ReportCombo.ItemIndex := CreditsAt;
    OpenPage(ReportPage);
  finally
    FFilling := False;
  end;
  RefreshPage;
end;

procedure TMainWindow.OpenCredit(AEntryId: Int64);
begin
  if EditCredit(FStore, AEntryId) then
    OpenEntry(AEntryId);
  RefreshPage;
end;

procedure TMainWindow.NewCashItemClick(Sender: TObject);
begin
  var Item := Default(TCashItem);
  Item.Day := DayText(Date);
  ShowCashItem(Item);
end;

procedure TMainWindow.ShowCashItem(AItem: TCashItem);
begin
  case EditCashItem(FStore, AItem) of
    ceCancelled:
      Exit;
    ceBook:
      if AccountNamed(AItem.Caption, ekExpense, var Account) then
      begin
        var Recurring := Default(TRecurring);
        Recurring.Day := StrToInt(Copy(AItem.Day, 9, 2));
        Recurring.EveryMonths := AItem.EveryMonths;
        Recurring.FirstMonth := Copy(AItem.Day, 1, 7);
        Recurring.LastMonth := AItem.LastMonth;
        Recurring.Entry.LedgerId := LedgerId;
        Recurring.Entry.Kind := ekExpense;
        Recurring.Entry.AccountCode := Account.Code;
        Recurring.Entry.Description := AItem.Caption;
        Recurring.Entry.Amount := -AItem.Amount;
        Recurring.Entry.Payment := pyTransfer;
        EditRecurring(FStore, Recurring);
      end;
  end;
  RefreshPage;
end;

procedure TMainWindow.FinishCashClick(Sender: TObject);
begin
  var Chosen := ChosenLines;
  var Posted := 0;
  for var Line in Chosen do
    if Line.Origin = coRecurring then
      Inc(Posted);
  if (Posted > 0) and not Confirm('반복 거래 ' + IntToStr(Posted) + '건은 장부에 적습니다. 끝난 것으로 할까요?') then
    Exit;
  Guarded(procedure
    begin
      FinishLines(FStore, Chosen, DayText(Date));
    end);
  RefreshPage;
end;

procedure TMainWindow.ChangeCashClick(Sender: TObject);
begin
  var Chosen := ChosenLines;
  if (Length(Chosen) = 1) and EditCashLine(FStore, Chosen[0]) then
    RefreshPage;
end;

procedure TMainWindow.LeaveOutCashClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      for var Line in ChosenLines do
        LeaveOutLine(FStore, Line);
    end);
  RefreshPage;
end;

procedure TMainWindow.RestoreCashClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      for var Line in ChosenLines do
        RestoreLine(FStore, Line);
    end);
  RefreshPage;
end;

procedure TMainWindow.CashDblClick(Sender: TObject);
begin
  if (CashGroupCombo.ItemIndex <> Ord(cgDay)) or (CashGrid.Row < 0) or (CashGrid.Row > High(FPlan.Lines)) then
    Exit;
  var Line := FPlan.Lines[CashGrid.Row];
  case Line.Origin of
    coCredit:
      OpenCredit(Line.RecordId);
    coItem:
      ShowCashItem(CashItemOf(FStore, Line.RecordId));
    coEntry:
      begin
        var Entry := FStore.EntryOf(Line.RecordId);
        if not FStore.IsClosed(Entry.LedgerId, YearOf(Entry.EntryDate)) and EditEntry(FStore, Entry) then
          RefreshPage;
      end;
    coRecurring:
      for var Recurring in RecurringsOf(FStore, Line.LedgerId) do
        if Recurring.Id = Line.RecordId then
        begin
          var Changed := Recurring;
          if EditRecurring(FStore, Changed) then
            RefreshPage;
          Break;
        end;
  end;
end;

procedure TMainWindow.NewAssetClick(Sender: TObject);
begin
  var Asset := Default(TAsset);
  Asset.LedgerId := LedgerId;
  Asset.Kind := akFixture;
  Asset.AcquiredOn := DefaultDay;
  if EditAsset(FStore, Asset, Year) then
  begin
    FillChoices;
    SelectKey(AssetGrid, Asset.Id);
  end;
end;

procedure TMainWindow.EditAssetClick(Sender: TObject);
begin
  var Key := SelectedKey(AssetGrid);
  if (Key = 0) or FClosed then
    Exit;
  var Asset := FStore.AssetOf(Key);
  if EditAsset(FStore, Asset, Year) then
  begin
    FillChoices;
    SelectKey(AssetGrid, Key);
  end;
end;

procedure TMainWindow.DeleteAssetClick(Sender: TObject);
begin
  var Key := SelectedKey(AssetGrid);
  if (Key <> 0) and Confirm('"' + FStore.AssetOf(Key).AssetName + '" 자산과 장부에 적힌 그 자산의 거래를 모두 지울까요?') and
    Guarded(procedure
      begin
        FStore.DeleteAsset(Key);
      end) then
    RefreshPage;
end;

procedure TMainWindow.ImproveClick(Sender: TObject);
begin
  var Key := SelectedKey(AssetGrid);
  if (Key <> 0) and AskImprovement(FStore, FStore.AssetOf(Key), DefaultDay) then
  begin
    RefreshPage;
    SelectKey(AssetGrid, Key);
  end;
end;

procedure TMainWindow.DisposeClick(Sender: TObject);
begin
  var Key := SelectedKey(AssetGrid);
  if Key = 0 then
    Exit;
  var Asset := FStore.AssetOf(Key);
  var Changed: Boolean;
  if Asset.DisposedOn = '' then
    Changed := AskDisposal(FStore, Asset, DefaultDay)
  else
    Changed := Confirm('"' + Asset.AssetName + '"의 처분을 취소할까요?') and Guarded(procedure
      begin
        FStore.UndoDisposal(Key);
      end);
  if Changed then
  begin
    RefreshPage;
    SelectKey(AssetGrid, Key);
  end;
end;

procedure TMainWindow.DepreciateClick(Sender: TObject);
begin
  var Key := SelectedKey(AssetGrid);
  if Key = 0 then
    Exit;
  var Item := FStore.AssetYear(FStore.AssetOf(Key), Year);
  if (Item.WriteOff.Limit = 0) and (Item.Amount = 0) then
  begin
    ShowNote('올해 상각할 수 있는 금액이 없습니다.');
    Exit;
  end;
  var Text := Won(if Item.Amount <> 0 then Item.Amount else Item.WriteOff.Limit);
  if SCInputQuery(Item.Asset.AssetName + ' 감가상각비', '감가상각비 (한도액 ' + Won(Item.WriteOff.Limit) + '):', Text) and
    Guarded(procedure
      begin
        if not TryParseWon(Text, var Amount) then
          raise ELedgerError.Create('감가상각비에 숫자가 아닌 글자가 있습니다.');
        FStore.BookDepreciation(Key, Year, Amount);
      end) then
  begin
    RefreshPage;
    SelectKey(AssetGrid, Key);
  end;
end;

procedure TMainWindow.DepreciateAllClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      FStore.Atomic(procedure
        begin
          { what was entered by hand stays }
          for var Item in FStore.AssetYears(LedgerId, Year) do
            if (Item.Amount = 0) and (Item.WriteOff.Limit > 0) then
              FStore.BookDepreciation(Item.Asset.Id, Year, Item.WriteOff.Limit);
        end);
    end) then
    RefreshPage;
end;

{ ---- partners ---- }

procedure TMainWindow.NewPartnerClick(Sender: TObject);
begin
  var Partner := Default(TPartner);
  if EditPartner(FStore, Partner) then
  begin
    RefreshPage;
    SelectKey(PartnerGrid, Partner.Id);
  end;
end;

procedure TMainWindow.EditPartnerClick(Sender: TObject);
begin
  var Key := SelectedKey(PartnerGrid);
  for var Partner in FStore.Partners do
    if (Key <> 0) and (Partner.Id = Key) then
    begin
      var Changed := Partner;
      if EditPartner(FStore, Changed) then
      begin
        RefreshPage;
        SelectKey(PartnerGrid, Key);
      end;
      Exit;
    end;
end;

procedure TMainWindow.DeletePartnerClick(Sender: TObject);
begin
  var Key := SelectedKey(PartnerGrid);
  if (Key <> 0) and Confirm('"' + FSheet.Rows[PartnerGrid.Row].Cells[0] + '" 거래처를 지울까요?') and
    Guarded(procedure
      begin
        FStore.DeletePartner(Key);
      end) then
    RefreshPage;
end;

{ ---- reports ---- }

procedure TMainWindow.ReportDblClick(Sender: TObject);
begin
  var Key := SelectedKey(ReportGrid);
  if Key <> 0 then
  begin
    if ReportCombo.ItemIndex = CreditsAt then
      OpenCredit(Key)
    else
      OpenEntry(Key);
    Exit;
  end;

  { a number leads to the entries behind it }
  var Row := ReportGrid.Row;
  var Column := ReportGrid.Col;
  if (Row < 0) or (Row > High(FSheet.Rows)) or (Column < 0) or (Column > High(FSheet.Columns)) or
    not TDrill.Read(FSheet.Rows[Row].Drill + '|' + FSheet.Columns[Column].Drill, var Drill) then
    Exit;
  if Drill.PartnerName <> '' then
  begin
    FFilling := True;
    try
      ShownDays(var First, var Last);
      ReportCombo.ItemIndex := PartnerBookAt;
      FillCombo(DetailCombo, [Drill.PartnerName], 0);
    finally
      FFilling := False;
    end;
    RefreshPage;
    Exit;
  end;
  if Drill.First <> '' then
    ChooseDays(0, Drill.First, Drill.Last)
  else if Drill.Period >= 0 then
    ChooseDays(Drill.Period, '', '');
  FFilter := Drill.Filter;
  FFilling := True;
  try
    SearchEdit.Text := '';
    OpenPage(BookPage);
  finally
    FFilling := False;
  end;
  RefreshPage;
end;

{ ---- receipts ---- }

function TMainWindow.ShowsReceipts: Boolean;
begin
  Result := (Pages.ActivePage = InboxPage) and (KindSwitch.SelectedIndex = 1);
end;

function TMainWindow.ReceiptList: TReceiptList;
begin
  Result := TReceiptList(ReceiptStateCombo.ItemIndex);
end;

procedure TMainWindow.KindChange(Sender: TObject);
begin
  var Receipts := KindSwitch.SelectedIndex = 1;
  InboxBar.Visible := not Receipts;
  DecisionBar.Visible := not Receipts;
  InboxGrid.Visible := not Receipts;
  ReceiptPanel.Visible := Receipts;
  RefreshPage;
end;

function TMainWindow.SelectedReceipts: TArray<Integer>;
begin
  Result := nil;
  if not ShowsReceipts then
    Exit;
  for var RowNo in ChosenRows(ReceiptGrid) do
    if RowNo <= High(FReceipts) then
      Result := Result + [RowNo];
end;

function TMainWindow.ChosenRows(AGrid: TGrid): TArray<Integer>;
begin
  Result := if Length(FCheckedRows) > 0 then FCheckedRows else if AGrid.Row >= 0 then [AGrid.Row] else nil;
end;

{ what is no longer in the list is not checked any more: nothing is done to what is not seen }
procedure TMainWindow.ShowChecks(AGrid: TGrid);
begin
  var Known := autofree TDictionary<Int64, Boolean>.Create;
  { the lines of the plan are other ones each time }
  if AGrid <> CashGrid then
    for var Key in FChecks[AGrid = ReceiptGrid] do
      Known.AddOrSetValue(Key, True);
  AGrid.BeginUpdate;
  try
    for var I := 0 to High(FSheet.Rows) do
      AGrid.Cells[0, I] := if Known.ContainsKey(FSheet.Rows[I].Key) then '1' else '0';
  finally
    AGrid.EndUpdate;
  end;
  CollectChecks;
end;

procedure TMainWindow.CollectChecks;
begin
  FCollecting := False;
  var Grid := CurrentGrid;
  if (Grid <> InboxGrid) and (Grid <> ReceiptGrid) and (Grid <> CashGrid) then
    Exit;
  FCheckedRows := nil;
  var Keys: TArray<Int64> := nil;
  for var I := 0 to Min(High(FSheet.Rows), Grid.RowCount - 1) do
    if Grid.Cells[0, I] = '1' then
    begin
      FCheckedRows := FCheckedRows + [I];
      Keys := Keys + [FSheet.Rows[I].Key];
    end;
  if Grid <> CashGrid then
    FChecks[Grid = ReceiptGrid] := Keys;
end;

procedure TMainWindow.Uncheck;
begin
  FChecks[ShowsReceipts] := nil;
  FCheckedRows := nil;
end;

{ the box of the heading tells of each row: they are counted once }
procedure TMainWindow.RowChecked(Sender: TObject; ACol, ADataRow: Integer; const AOldValue, ANewValue: string);
begin
  if FCollecting then
    Exit;
  FCollecting := True;
  TThread.ForceQueue(nil, procedure
    begin
      CollectChecks;
      UpdateButtons;
    end);
end;

procedure TMainWindow.CheckByKey(AGrid: TGrid; var Key: Word; Shift: TShiftState);
begin
  { in the column of the boxes the grid does it itself }
  if (Key <> VK_SPACE) or (Shift <> []) or (AGrid.Row < 0) or (AGrid.Col = 0) then
    Exit;
  Key := 0;
  AGrid.Cells[0, AGrid.Row] := if AGrid.Cells[0, AGrid.Row] = '1' then '0' else '1';
  CollectChecks;
  UpdateButtons;
end;

procedure TMainWindow.InboxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  CheckByKey(InboxGrid, Key, Shift);
end;

procedure TMainWindow.LoadReceipts;
begin
  FReceipts := ReceiptsOf(FStore, LedgerId, ReceiptList);
  FDrafts := nil;
  if ReceiptList = rlWaiting then
  begin
    FDrafts := DraftsOf(FStore, FReceipts);
    { what the user wrote stays, and tells which payment it is }
    var AnyEdited := False;
    for var I := 0 to High(FReceipts) do
      if FEdited.TryGetValue(FReceipts[I].Id, var Edited) then
      begin
        FDrafts[I] := Edited;
        AnyEdited := True;
      end;
    if AnyEdited then
      MatchDrafts(FStore, FReceipts, FDrafts);
    for var I := 0 to High(FReceipts) do
      if FEdited.TryGetValue(FReceipts[I].Id, var Edited) and (Edited.Same.Kind = FDrafts[I].Same.Kind) and
        (Edited.Same.Id = FDrafts[I].Same.Id) then
        FDrafts[I].Linked := Edited.Linked;
  end;
  FSheet := PictureSheet(FStore, FReceipts, FDrafts, ReceiptList);
  for var I := 0 to High(FReceipts) do
    if IsBeingRead(FReceipts[I].Id) then
      FSheet.Rows[I].Cells[0] := '읽는 중';
end;

{ the list again, at the same receipt }
procedure TMainWindow.ShowReceipts;
begin
  var RowBefore := ReceiptGrid.Row;
  RefreshPage;
  if ReceiptGrid.RowCount > 0 then
    ReceiptGrid.Row := EnsureRange(RowBefore, 0, ReceiptGrid.RowCount - 1);
  UpdateButtons;
end;

procedure TMainWindow.ShowReceipt(AIndex: Integer);
begin
  var Receipt := Default(TReceipt);
  var Draft := Default(TReceiptDraft);
  Draft.Total := Unknown;
  Draft.Evidence := Unknown;
  if AIndex >= 0 then
    Receipt := FReceipts[AIndex];
  if Receipt.Id <> FShownReceipt then
  begin
    FShownReceipt := Receipt.Id;
    ReceiptPicture.Data := if Receipt.Id = 0 then nil else PictureOf(FStore, Receipt.Id);
  end;

  var Check := Default(TReceiptCheck);
  var Waits := (AIndex >= 0) and (ReceiptList = rlWaiting);
  if Waits then
  begin
    Draft := FDrafts[AIndex];
    if not IsBeingRead(Receipt.Id) then
      Check := CheckDraft(FStore, Receipt, Draft);
  end
  else if Receipt.EntryId <> 0 then
  begin
    var Entry := FStore.EntryOf(Receipt.EntryId);
    Draft.Day := Entry.EntryDate;
    Draft.Shop := Entry.PartnerName;
    Draft.Total := Entry.Amount + Entry.Vat;
    Draft.Vat := Entry.Vat;
    Draft.Evidence := Ord(Entry.Evidence);
    Draft.AccountCode := Entry.AccountCode;
    Draft.SubId := Entry.SubId;
  end;

  var WasFilling := FFilling;
  FFilling := True;
  try
    ShowDay(ReceiptDayPicker, Draft.Day);
    ReceiptShopEdit.Text := Draft.Shop;
    ReceiptTotalEdit.Text := if Draft.Total = Unknown then '' else Won(Draft.Total);
    ReceiptVatEdit.Text := if AIndex < 0 then '' else Won(Draft.Vat);
    ReceiptEvidenceCombo.ItemIndex := Draft.Evidence;
    FReceiptAccounts := AccountChoices(FStore, [ekExpense, ekAssetBuy], Draft.AccountCode, Draft.SubId);
    FillCombo(ReceiptAccountCombo, AccountCaptions(FReceiptAccounts),
      if Draft.AccountCode = '' then -1 else IndexOfAccount(FReceiptAccounts, Draft.AccountCode, Draft.SubId));
    AccountOriginLabel.Caption := AccountOriginNames[Draft.AccountOrigin];
    SamePaymentCheck.Visible := Waits and (Draft.Same.Kind in [mkEntry, mkReceived, mkOriginal]);
    SamePaymentCheck.Caption := Draft.Same.Caption;
    SamePaymentCheck.Checked := Draft.Linked;
  finally
    FFilling := WasFilling;
  end;

  var Fields: TArray<TWinControl> := [ReceiptDayPicker, ReceiptShopEdit, ReceiptTotalEdit, ReceiptVatEdit, ReceiptEvidenceCombo,
    ReceiptAccountCombo];
  for var Control in Fields do
    Control.Enabled := Waits and not IsBeingRead(Receipt.Id);
  SamePaymentCheck.Enabled := not IsBeingRead(Receipt.Id);
  { what to look at }
  var Mark := procedure(ALabel: TLabel; AField: TReceiptField)
    begin
      ALabel.TextColor := if AField in Check.Fields then Theme('status.danger') else Theme('text');
    end;
  Mark(ReceiptDayLabel, rfDay);
  Mark(ReceiptShopLabel, rfShop);
  Mark(ReceiptTotalLabel, rfTotal);
  Mark(ReceiptVatLabel, rfVat);
  Mark(ReceiptEvidenceLabel, rfEvidence);
  Mark(ReceiptAccountLabel, rfAccount);
  ReceiptNoticeLabel.Caption := if Length(Check.Notices) > 0 then string.Join(' ', Check.Notices) else Check.Obstacle;
end;

procedure TMainWindow.UpdateReceipts(AKeepsFields: Boolean);
begin
  if not ShowsReceipts then
    Exit;
  var Chosen := SelectedReceipts;
  var Waits := (ReceiptList = rlWaiting) and (Length(Chosen) > 0) and not AnyBeingRead(Chosen);
  AddReceiptButton.Enabled := HasLedger;
  PhoneButton.Enabled := HasLedger;
  PastePictureButton.Enabled := HasLedger;
  var Left := if FReader = nil then 0 else FReader.Left;
  var Unread := Length(UnreadReceipts);
  var HasChecks := Length(FCheckedRows) > 0;
  var Counted := function(const ACaption: string; ACount: Integer): string
    begin
      Result := ACaption + (if HasChecks and (ACount > 0) then ' ' + IntToStr(ACount) + '장' else '');
    end;
  ReadButton.Caption := if Left = 0 then Counted('읽기', Unread) + '(&R)' else '멈춤 (' + IntToStr(Left) + ')';
  ReadButton.Enabled := (Left > 0) or (Unread > 0);
  TakeReceiptBackButton.Enabled := (ReceiptList <> rlWaiting) and (Length(Chosen) > 0);
  DiscardButton.Enabled := Waits;
  DiscardButton.Caption := Counted('버리기', if Waits then Length(Chosen) else 0) + '(&D)';
  ConfirmReceiptButton.Enabled := Waits;
  ConfirmReceiptButton.Caption := Counted('확정', if Waits then Length(Chosen) else 0) + '(&B)';
  { the picture and the fields are of the row the user is at, whatever is checked }
  var Current := if (ReceiptGrid.Row >= 0) and (ReceiptGrid.Row <= High(FReceipts)) then ReceiptGrid.Row else -1;
  OpenReceiptButton.Enabled := (Current >= 0) and (ReceiptList <> rlDiscarded) and not IsBeingRead(FReceipts[Current].Id);
  if AKeepsFields then
    Exit;
  ShowReceipt(Current);
  ZoomPanel.Enabled := FShownReceipt <> 0;
end;

function TMainWindow.UnreadReceipts: TArray<Int64>;
begin
  Result := nil;
  if ReceiptList = rlWaiting then
    for var Index in SelectedReceipts do
      if FReceipts[Index].State in [rsUnread, rsUnreadable] then
        Result := Result + [FReceipts[Index].Id];
end;

function TMainWindow.IsBeingRead(AReceiptId: Int64): Boolean;
begin
  Result := (FReader <> nil) and FReader.IsReading(AReceiptId);
end;

function TMainWindow.AnyBeingRead(const AIndexes: TArray<Integer>): Boolean;
begin
  for var Index in AIndexes do
    if IsBeingRead(FReceipts[Index].Id) then
      Exit(True);
  Result := False;
end;

{ the button stops it while it goes on }
procedure TMainWindow.ReadClick(Sender: TObject);
begin
  if (FReader <> nil) and (FReader.Left > 0) then
  begin
    FReader.Cancel;
    ShowReadings(FShownReceipt);
    Exit;
  end;
  var Unread := UnreadReceipts;
  if (Length(Unread) = 0) or ((ChosenService = rvNone) and not EditReader(FStore)) or (ChosenService = rvNone) then
    Exit;
  if (Length(Unread) > 30) and not Confirm(IntToStr(Length(Unread)) + '장을 읽을까요?' + (if ChosenService = rvApi then
    ' 요금은 ' + DollarText(ReadingPrice(ChosenCare, Length(Unread))) + '로 어림됩니다.' else '')) then
    Exit;
  { as it is chosen now }
  FreeAndNil(FReader);
  FReader := TReceiptReader.Create(FStore, ChosenService, ChosenCare, ProviderOf(ChosenService), PictureToSend);
  FReader.OnRead := ReceiptWasRead;
  FReader.OnEnd := procedure(const AProblem: string)
    begin
      UpdateReceipts(ReceiptFields.ContainsControl(ActiveControl));
      { the answer is dealt with before a window opens }
      if AProblem <> '' then
        TThread.ForceQueue(nil, procedure
          begin
            ShowNote(AProblem);
          end);
    end;
  FReader.Read(Unread);
  ShowReadings(FShownReceipt);
end;

{ what the user wrote into it before stays }
procedure TMainWindow.ReceiptWasRead(AReceiptId: Int64);
begin
  if FEdited.TryGetValue(AReceiptId, var Edited) then
  begin
    var Receipt := ReceiptOf(FStore, AReceiptId);
    if Receipt.HasReading then
      FEdited.AddOrSetValue(AReceiptId, DraftWithReading(FStore, Receipt, Edited));
  end;
  ShowReadings(AReceiptId);
end;

{ the list stays as it is, with the rows that are chosen; only what it says changes. AReceiptId: the one that changed }
procedure TMainWindow.ShowReadings(AReceiptId: Int64);
begin
  if not ShowsReceipts then
    Exit;
  LoadReceipts;
  if Length(FSheet.Rows) <> ReceiptGrid.RowCount then
  begin
    ShowReceipts;
    Exit;
  end;
  ReceiptGrid.BeginUpdate;
  try
    for var I := 0 to High(FSheet.Rows) do
      for var J := 0 to High(FSheet.Columns) do
        ReceiptGrid.Cells[J + 1, I] := FSheet.Rows[I].Cells[J];
  finally
    ReceiptGrid.EndUpdate;
  end;
  UpdateReceipts((AReceiptId <> FShownReceipt) and ReceiptFields.ContainsControl(ActiveControl));
end;

function KnownNote(ACount: Integer): string;
begin
  Result := '이미 넣은 영수증 ' + IntToStr(ACount) + '장은 다시 넣지 않았습니다.';
end;

procedure TMainWindow.AddReceipts(const AFiles: TArray<string>);
begin
  if not HasLedger or (Length(AFiles) = 0) then
    Exit;
  var Known := 0;
  var Added := 0;
  var Problems: TArray<string> := nil;
  for var FileName in AFiles do
    try
      if AddReceiptFile(FStore, LedgerId, FileName) then
        Inc(Added)
      else
        Inc(Known);
    except
      on E: ELedgerError do
        Problems := Problems + [E.Message];
    end;
  if Known > 0 then
    Problems := [KnownNote(Known)] + Problems;
  ShowAdded(Added, Problems);
end;

{ the receipts that wait, at the first of the new ones, and what was refused }
procedure TMainWindow.ShowAdded(AAdded: Integer; const AProblems: TArray<string>);
begin
  OpenPage(InboxPage);
  ReceiptStateCombo.ItemIndex := Ord(rlWaiting);
  KindSwitch.SelectedIndex := 1;
  KindChange(nil);
  { the new ones are the last; several are checked, to be read or booked together }
  if AAdded > 1 then
  begin
    FChecks[True] := nil;
    for var I := Max(0, Length(FReceipts) - AAdded) to High(FReceipts) do
      FChecks[True] := FChecks[True] + [FReceipts[I].Id];
    ShowChecks(ReceiptGrid);
  end;
  if (AAdded > 0) and (ReceiptGrid.RowCount > 0) then
    ReceiptGrid.Row := Max(0, ReceiptGrid.RowCount - AAdded);
  UpdateButtons;
  if Length(AProblems) > 0 then
    ShowNote(string.Join(sLineBreak, AProblems));
end;

procedure TMainWindow.PhoneClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  var Added := ReceiveFromPhone(FStore, LedgerId, PhoneAddresses);
  if Added > 0 then
    ShowAdded(Added, nil);
end;

procedure TMainWindow.PastePictureClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  var Files := CopiedFiles;
  if Length(Files) > 0 then
  begin
    AddReceipts(Files);
    Exit;
  end;
  Guarded(procedure
    begin
      var Content := CopiedPicture(var Extension);
      if Content = nil then
        raise ELedgerError.Create('클립보드에 사진이 없습니다.');
      if AddReceipt(FStore, LedgerId, '붙여넣은 사진 ' + FormatDateTime('yyyy-mm-dd hhnnss', Now) + Extension, Content) then
        ShowAdded(1, nil)
      else
        ShowAdded(0, [KnownNote(1)]);
    end);
end;

{ Ctrl+V in the page of the receipts; in a field it pastes text }
procedure TMainWindow.WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key <> Ord('V')) or (Shift <> [ssCtrl]) or not ShowsReceipts or (ActiveControl is TCustomEdit) then
    Exit;
  Key := 0;
  PastePictureClick(nil);
end;

procedure TMainWindow.AddReceiptClick(Sender: TObject);
begin
  var Dialog := autofree TOpenDialog.Create(nil);
  Dialog.Filter := '사진|*' + PictureTypes.Replace('|', ';*');
  Dialog.Options := Dialog.Options + [ofAllowMultiSelect, ofFileMustExist];
  if Dialog.Execute then
    AddReceipts(Dialog.Files.ToStringArray);
end;

procedure TMainWindow.FilesDropped(Sender: TObject; const AFiles: TArray<string>; X, Y: Single);
begin
  if Pages.ActivePage = InboxPage then
    AddReceipts(AFiles);
end;

{ a field was left or a choice made: what follows from it is shown at once }
procedure TMainWindow.ReceiptEdited(Sender: TObject);
begin
  if FFilling or not ShowsReceipts or (ReceiptList <> rlWaiting) then
    Exit;
  var Chosen := -1;
  for var I := 0 to High(FReceipts) do
    if FReceipts[I].Id = FShownReceipt then
      Chosen := I;
  if Chosen < 0 then
    Exit;
  var Draft := FDrafts[Chosen];
  if not Guarded(procedure
    begin
      if Sender = ReceiptDayPicker then
        Draft.Day := ShownDay(ReceiptDayPicker)
      else if Sender = ReceiptShopEdit then
        Draft.Shop := Trim(ReceiptShopEdit.Text)
      else if Sender = ReceiptTotalEdit then
        Draft.Total := AmountOf(ReceiptTotalEdit, ReceiptTotalLabel.Caption, Unknown)
      else if Sender = ReceiptVatEdit then
        Draft.Vat := AmountOf(ReceiptVatEdit, ReceiptVatLabel.Caption)
      else if Sender = ReceiptEvidenceCombo then
        Draft.Evidence := ReceiptEvidenceCombo.ItemIndex
      else if (Sender = ReceiptAccountCombo) and (ReceiptAccountCombo.ItemIndex >= 0) then
      begin
        var Account := FReceiptAccounts[ReceiptAccountCombo.ItemIndex];
        Draft.AccountCode := Account.AccountCode;
        Draft.SubId := Account.SubId;
        Draft.SubName := Account.SubName;
        Draft.AccountOrigin := aoNone;
      end;
    end) then
  begin
    ShowReceipt(Chosen);
    Exit;
  end;
  var Before := FDrafts[Chosen];
  if (Draft.Day = Before.Day) and (Draft.Shop = Before.Shop) and (Draft.Total = Before.Total) and (Draft.Vat = Before.Vat) and
    (Draft.Evidence = Before.Evidence) and (Draft.AccountCode = Before.AccountCode) and (Draft.SubId = Before.SubId) then
    Exit;
  if (Sender = ReceiptShopEdit) and (Draft.AccountCode = '') then
    ProposeAccount(FStore, FReceipts[Chosen], Draft)
  else if (Sender = ReceiptEvidenceCombo) or (Sender = ReceiptAccountCombo) then
    Draft.Vat := DraftVat(FStore, FReceipts[Chosen], Draft);
  if Sender = ReceiptEvidenceCombo then
    Draft.Payment := case TEvidence(Draft.Evidence) of
      evCard: pyCard;
      evTaxInvoice, evInvoice: pyTransfer;
    else pyCash;
  FEdited.AddOrSetValue(FShownReceipt, Draft);
  ShowReceipts;
end;

procedure TMainWindow.SamePaymentClick(Sender: TObject);
begin
  if FFilling then
    Exit;
  for var I := 0 to High(FDrafts) do
    if (FReceipts[I].Id = FShownReceipt) and (FDrafts[I].Linked <> SamePaymentCheck.Checked) then
    begin
      var Draft := FDrafts[I];
      Draft.Linked := SamePaymentCheck.Checked;
      FEdited.AddOrSetValue(FShownReceipt, Draft);
      ShowReceipts;
      Exit;
    end;
end;

procedure TMainWindow.ReceiptKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Sender = ReceiptGrid then
    CheckByKey(ReceiptGrid, Key, Shift);
  if (Key <> VK_RETURN) or (Shift <> []) then
    Exit;
  Key := 0;
  if Sender = ReceiptGrid then
    ConfirmReceiptClick(nil)
  else
    ReceiptEdited(Sender);
end;

procedure TMainWindow.ConfirmReceiptClick(Sender: TObject);
begin
  var Chosen := SelectedReceipts;
  if (Length(Chosen) = 0) or (ReceiptList <> rlWaiting) or AnyBeingRead(Chosen) then
    Exit;
  var Kept := 0;
  for var Index in Chosen do
  begin
    var Receipt := FReceipts[Index];
    var Draft := FDrafts[Index];
    { of several only those with nothing to look at }
    if (Length(Chosen) > 1) and not CheckDraft(FStore, Receipt, Draft).IsClean then
    begin
      Inc(Kept);
      Continue;
    end;
    var Vat := VatOfReceipt(FStore, Receipt, Draft);
    if (Vat <> Unknown) and not Confirm('장부의 부가세 ' + Won(Abs(FStore.EntryOf(Draft.Same.Id).Vat)) + '원을 영수증의 ' + Won(Vat) +
      '원으로 고칠까요?') then
      Vat := Unknown;
    if not Guarded(procedure
      begin
        FStore.Atomic(procedure
          begin
            var EntryId := ConfirmReceipt(FStore, Receipt, Draft);
            if Vat <> Unknown then
              CorrectEntryVat(FStore, EntryId, Vat);
          end);
      end) then
      Break;
    FEdited.Remove(Receipt.Id);
  end;
  var RowBefore := ReceiptGrid.Row;
  { those that are left are to be looked at one by one }
  Uncheck;
  FillChoices;
  if ReceiptGrid.RowCount > 0 then
    ReceiptGrid.Row := EnsureRange(RowBefore, 0, ReceiptGrid.RowCount - 1);
  UpdateButtons;
  if Kept > 0 then
    ShowNote('살펴볼 것이 있는 ' + IntToStr(Kept) + '장은 남겼습니다. 하나씩 확정하십시오.');
end;

{ as an entry to be completed; one that is booked opens its entry }
procedure TMainWindow.OpenReceiptClick(Sender: TObject);
begin
  { a double click on a box is not meant for the row }
  var Index := ReceiptGrid.Row;
  if ((Sender = ReceiptGrid) and (ReceiptGrid.Col = 0)) or (Index < 0) or (Index > High(FReceipts)) or
    IsBeingRead(FReceipts[Index].Id) then
    Exit;
  var Receipt := FReceipts[Index];
  if ReceiptList = rlBooked then
    OpenEntry(Receipt.EntryId)
  else if ReceiptList = rlWaiting then
  begin
    var Draft := FDrafts[Index];
    { the picture goes to the entry that is there }
    if Draft.Linked and (Draft.Same.Kind = mkEntry) then
    begin
      OpenEntry(Draft.Same.Id);
      Exit;
    end;
    var Entry := EntryOfDraft(FStore, Receipt, Draft);
    if Entry.AccountCode = '' then
      Entry.AccountCode := 'other_expense';
    if EditEntry(FStore, Entry, procedure(AEntryId: Int64)
      begin
        LinkReceipt(FStore, Receipt, Draft, AEntryId);
      end) then
    begin
      FEdited.Remove(Receipt.Id);
      FillChoices;
    end;
  end;
end;

procedure TMainWindow.TakeReceiptBackClick(Sender: TObject);
begin
  var Chosen := SelectedReceipts;
  if (Length(Chosen) = 0) or (ReceiptList = rlWaiting) then
    Exit;
  var Made := 0;
  for var Index in Chosen do
    if FReceipts[Index].Made then
      Inc(Made);
  if (Made > 0) and not Confirm(IntToStr(Length(Chosen)) + '장을 되돌릴까요? 이 영수증으로 만든 거래 ' + IntToStr(Made) +
    '건은 장부에서 지워집니다.') then
    Exit;
  Guarded(procedure
    begin
      FStore.Atomic(procedure
        begin
          for var Index in Chosen do
            TakeBackReceipt(FStore, FReceipts[Index]);
        end);
    end);
  ShowReceipts;
end;

procedure TMainWindow.DiscardClick(Sender: TObject);
begin
  if ReceiptList <> rlWaiting then
    Exit;
  Guarded(procedure
    begin
      for var Index in SelectedReceipts do
      begin
        DiscardReceipt(FStore, FReceipts[Index].Id);
        FEdited.Remove(FReceipts[Index].Id);
      end;
    end);
  ShowReceipts;
end;

procedure TMainWindow.ZoomClick(Sender: TObject);
begin
  if Sender = ZoomInButton then
    ReceiptPicture.ZoomIn
  else if Sender = ZoomOutButton then
    ReceiptPicture.ZoomOut
  else
    ReceiptPicture.Fit;
end;

procedure TMainWindow.PictureDblClick(Sender: TObject);
begin
  for var Receipt in FReceipts do
    if Receipt.Id = FShownReceipt then
      ShowPicture(Receipt.FileName, PictureOf(FStore, Receipt.Id));
end;

procedure TMainWindow.CheckDblClick(Sender: TObject);
begin
  OpenEntry(SelectedKey(CheckGrid));
end;

procedure TMainWindow.PrintClick(Sender: TObject);
begin
  if Length(FSheet.Columns) > 0 then
    PreviewSheet(FSheet);
end;

procedure TMainWindow.SaveSheets(const ASheets: array of TSheet; const ATitle: string);
begin
  var Sheets: TArray<TSheet> := nil;
  for var Sheet in ASheets do
    if Length(Sheet.Columns) > 0 then
      Sheets := Sheets + [Sheet];
  if Length(Sheets) = 0 then
    Exit;
  SaveTemplate(ATitle, procedure(AFileName: string)
    begin
      ExportSheets(Sheets, AFileName);
    end);
end;

procedure TMainWindow.SaveTemplate(const ATitle: string; const AWrite: TProc<string>);
begin
  var Dialog := autofree TSaveDialog.Create(nil);
  Dialog.Filter := WorkbookFilter;
  Dialog.DefaultExt := 'xlsx';
  Dialog.FileName := ATitle + '.xlsx';
  if not Dialog.Execute then
    Exit;
  try
    AWrite(Dialog.FileName);
    ShowNote('저장했습니다: ' + Dialog.FileName);
  except
    on E: Exception do
      ShowProblem('파일을 저장하지 못했습니다. ' + E.Message);
  end;
end;

procedure TMainWindow.ExportClick(Sender: TObject);
begin
  SaveSheets([FSheet], FSheet.Title);
end;

procedure TMainWindow.ExportFormsClick(Sender: TObject);
begin
  if not HasLedger then
    Exit;
  var Sheets: TArray<TSheet> := [IncomeStatementSheet(FStore, Year), ExpenseStatementSheet(FStore, Year)];
  for var Ledger in FLedgers do
  begin
    var Declining := DepreciationSheet(FStore, Ledger.Id, Year, dmDecliningBalance);
    var Straight := DepreciationSheet(FStore, Ledger.Id, Year, dmStraightLine);
    Sheets := Sheets + [Declining, Straight];
    if (Length(Declining.Columns) > 0) or (Length(Straight.Columns) > 0) then
      Sheets := Sheets + [DepreciationSummarySheet(FStore, Ledger.Id, Year)];
  end;
  SaveSheets(Sheets, '신고서식 ' + IntToStr(Year));
end;

{ ---- Excel ---- }

procedure ShowResult(const AResult: TImportResult);
begin
  var Text := IntToStr(AResult.Added) + '건을 등록했습니다.';
  if AResult.Skipped > 0 then
    Text := Text + sLineBreak + '이미 장부에 있는 ' + IntToStr(AResult.Skipped) + '건은 건너뛰었습니다.';
  if AResult.Failed > 0 then
    Text := Text + sLineBreak + IntToStr(AResult.Failed) + '건은 등록하지 못했습니다. 까닭은 파일의 처리결과 열에 있습니다.';
  ShowNote(Text);
end;

{ the file or the empty form of it, under the button }
procedure TMainWindow.UploadClick(Sender: TObject);
begin
  var Button := Sender as TButton;
  var Corner := Button.ClientToScreen(Point(0, Button.Height));
  UploadPartnerMenu.Popup(Corner.X, Corner.Y);
end;

procedure TMainWindow.ImportEntriesClick(Sender: TObject);
begin
  if not HasLedger or not ChooseFile(var FileName, WorkbookFilter) then
    Exit;
  Guarded(procedure
    begin
      ShowResult(ImportEntries(FStore, LedgerId, FileName));
    end);
  FillChoices;
end;

procedure TMainWindow.ImportPartnersClick(Sender: TObject);
begin
  if not ChooseFile(var FileName, WorkbookFilter) then
    Exit;
  Guarded(procedure
    begin
      ShowResult(ImportPartners(FStore, FileName));
    end);
  RefreshPage;
end;

procedure TMainWindow.EntryTemplateClick(Sender: TObject);
begin
  SaveTemplate('거래 업로드 양식', procedure(AFileName: string)
    begin
      WriteEntryTemplate(FStore, AFileName);
    end);
end;

procedure TMainWindow.PartnerTemplateClick(Sender: TObject);
begin
  SaveTemplate('거래처 업로드 양식', procedure(AFileName: string)
    begin
      WritePartnerTemplate(AFileName);
    end);
end;

end.
