unit RecurringForm;

{ What comes back every month: what is to be entered now, and the list of it. Each change is written at once. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.Grid,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs,
  Ledger.Vouchers;
{$ENDREGION}

type
  TRecurringWindow = class(TLedgerDialog)
  published
    DueTitle: TLabel;
    DueGrid: TGrid;
    PostButton: TButton;
    CorrectButton: TButton;
    SkipButton: TButton;
    ListTitle: TLabel;
    ListGrid: TGrid;
    NewButton: TButton;
    EditButton: TButton;
    DeleteButton: TButton;
    CloseButton: TButton;
    procedure PostClick(Sender: TObject);
    procedure CorrectClick(Sender: TObject);
    procedure SkipClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FDue: TArray<TDueEntry>;
    FRecurrings: TArray<TRecurring>;
    FFilling: Boolean;
    procedure Fill;
    function ChosenDue: TArray<TDueEntry>;
    function HasChosen: Boolean;
  protected
    procedure Apply; override;
  end;

procedure EditRecurrings(AStore: TLedgerStore; ALedgerId: Int64);

implementation

{$REGION 'uses'}
uses
  EntryForm,
  RepeatForm;
{$ENDREGION}

{$R *.form}

procedure EditRecurrings(AStore: TLedgerStore; ALedgerId: Int64);
begin
  var Window := autofree TRecurringWindow.Create(nil);
  Window.FStore := AStore;
  Window.FLedgerId := ALedgerId;
  Window.Fill;
  Window.ShowModal;
end;

procedure TRecurringWindow.Fill;
begin
  FDue := DueEntries(FStore, FLedgerId, DayText(Date));
  FRecurrings := RecurringsOf(FStore, FLedgerId);
  FFilling := True;
  try
    ShowSheet(DueGrid, DueSheet(FDue));
    ShowSheet(ListGrid, RecurringSheet(FRecurrings));
  finally
    FFilling := False;
  end;
  DueTitle.Caption := '등록할 거래 ' + IntToStr(Length(FDue)) + '건';
  { most of the time all of them are right }
  if Length(FDue) > 0 then
    DueGrid.SelectAll;
  SelectionChanged(nil);
end;

function TRecurringWindow.ChosenDue: TArray<TDueEntry>;
begin
  Result := nil;
  var Rows := DueGrid.SelectedDataRows;
  if (Length(Rows) = 0) and (DueGrid.Row >= 0) then
    Rows := [DueGrid.Row];
  for var RowNo in Rows do
    if RowNo <= High(FDue) then
      Result := Result + [FDue[RowNo]];
end;

function TRecurringWindow.HasChosen: Boolean;
begin
  Result := (ListGrid.Row >= 0) and (ListGrid.Row <= High(FRecurrings));
end;

procedure TRecurringWindow.SelectionChanged(Sender: TObject);
begin
  if FFilling then
    Exit;
  var Count := Length(ChosenDue);
  PostButton.Enabled := Count > 0;
  SkipButton.Enabled := Count > 0;
  CorrectButton.Enabled := Count = 1;
  EditButton.Enabled := HasChosen;
  DeleteButton.Enabled := HasChosen;
end;

procedure TRecurringWindow.PostClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      PostEntries(FStore, ChosenDue);
    end);
  Fill;
end;

{ a bill that is another each month }
procedure TRecurringWindow.CorrectClick(Sender: TObject);
begin
  var Chosen := ChosenDue;
  if Length(Chosen) <> 1 then
    Exit;
  var Entry := Chosen[0].Entry;
  if EditEntry(FStore, Entry, procedure(AEntryId: Int64)
    begin
      MarkDone(FStore, Chosen[0], AEntryId);
    end) then
    Fill;
end;

procedure TRecurringWindow.SkipClick(Sender: TObject);
begin
  var Chosen := ChosenDue;
  if (Length(Chosen) = 0) or not Confirm(IntToStr(Length(Chosen)) + '건을 장부에 적지 않고 넘길까요?') then
    Exit;
  Guarded(procedure
    begin
      SkipEntries(FStore, Chosen);
    end);
  Fill;
end;

procedure TRecurringWindow.NewClick(Sender: TObject);
begin
  var Recurring := Default(TRecurring);
  Recurring.Day := 1;
  Recurring.EveryMonths := 1;
  Recurring.FirstMonth := Copy(DayText(Date), 1, 7);
  Recurring.Entry.LedgerId := FLedgerId;
  Recurring.Entry.Kind := ekExpense;
  Recurring.Entry.AccountCode := 'rent';
  Recurring.Entry.Evidence := evTaxInvoice;
  if EditRecurring(FStore, Recurring) then
    Fill;
end;

procedure TRecurringWindow.EditClick(Sender: TObject);
begin
  if not HasChosen then
    Exit;
  var Recurring := FRecurrings[ListGrid.Row];
  if EditRecurring(FStore, Recurring) then
    Fill;
end;

procedure TRecurringWindow.DeleteClick(Sender: TObject);
begin
  if not HasChosen then
    Exit;
  var Recurring := FRecurrings[ListGrid.Row];
  if Confirm('"' + Recurring.Entry.Description + '" 반복 거래를 지울까요? 이미 등록한 거래는 장부에 남습니다.') and
    Guarded(procedure
      begin
        DeleteRecurring(FStore, Recurring.Id);
      end) then
    Fill;
end;

{ each button writes by itself }
procedure TRecurringWindow.Apply;
begin
end;

end.
