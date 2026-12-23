unit CreditForm;

{ One dealing on credit: when it is due, and what was paid of it. Each change is written at once. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinControls,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.Edit,
  Vcl.DateTimePicker,
  Vcl.Grid,
  Ledger.Types,
  Ledger.Store,
  Ledger.Credits,
  Ledger.Dialogs;
{$ENDREGION}

type
  TCreditWindow = class(TLedgerDialog)
  published
    DealLabel: TLabel;
    LeftLabel: TLabel;
    DuePickerLabel: TLabel;
    DuePicker: TDateTimePicker;
    DueButton: TButton;
    PaymentTitle: TLabel;
    PaymentGrid: TGrid;
    PaidPickerLabel: TLabel;
    PaidPicker: TDateTimePicker;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    AddButton: TButton;
    DeleteButton: TButton;
    EntryButton: TButton;
    CloseButton: TButton;
    procedure DueClick(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure EntryClick(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FStore: TLedgerStore;
    FEntryId: Int64;
    FCredit: TCredit;
    { False when all of it is paid }
    FIsOpen: Boolean;
    FPayments: TArray<TCreditPayment>;
    FWantsEntry: Boolean;
    procedure Fill;
  protected
    procedure Apply; override;
  end;

{ True: the user wants to see the entry itself }
function EditCredit(AStore: TLedgerStore; AEntryId: Int64): Boolean;

implementation

{$REGION 'uses'}
uses
  Vcl.Themes,
  Ledger.CashPlan;
{$ENDREGION}

{$R *.form}

function EditCredit(AStore: TLedgerStore; AEntryId: Int64): Boolean;
begin
  var Window := autofree TCreditWindow.Create(nil);
  Window.FStore := AStore;
  Window.FEntryId := AEntryId;
  Window.Fill;
  Window.ShowModal;
  Result := Window.FWantsEntry;
end;

procedure TCreditWindow.Fill;
begin
  var Entry := FStore.EntryOf(FEntryId);
  var Incoming := Entry.Kind in [ekIncome, ekAssetSell];
  FIsOpen := FindCredit(FStore, FEntryId, FCredit);
  FPayments := PaymentsOfCredit(FStore, FEntryId);
  DealLabel.Caption := Entry.EntryDate + '  ' + (if Entry.PartnerName = '' then '' else Entry.PartnerName + '  ') + Entry.Description;
  LeftLabel.Caption := (if Incoming then '받을 돈 ' else '줄 돈 ') + Won(Entry.Amount + Entry.Vat) + '원, 남은 금액 ' +
    Won(if FIsOpen then FCredit.Left else 0) + '원';
  ShowDay(DuePicker, if FCredit.GivenDay <> '' then FCredit.GivenDay else FCredit.DueOn);
  ShowDay(PaidPicker, DayText(Date));
  AmountEdit.Text := if FIsOpen then Won(FCredit.Left) else '';
  var Fields: TArray<TControl> := [DuePicker, DueButton, PaidPicker, AmountEdit, AddButton];
  for var Control in Fields do
    Control.Enabled := FIsOpen;
  ShowSheet(PaymentGrid, CreditPaymentSheet(FPayments));
  SelectionChanged(nil);
end;

procedure TCreditWindow.SelectionChanged(Sender: TObject);
begin
  { what the bank told is taken back among what was received }
  DeleteButton.Enabled := (PaymentGrid.Row >= 0) and (PaymentGrid.Row <= High(FPayments)) and
    not FPayments[PaymentGrid.Row].ByBank;
end;

procedure TCreditWindow.DueClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      var Line := Default(TCashLine);
      Line.Origin := coCredit;
      Line.Key := IntToStr(FEntryId);
      ChangeLine(FStore, Line, ShownDay(DuePicker), FCredit.Left);
    end) then
    Fill;
end;

procedure TCreditWindow.AddClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      AddCreditPayment(FStore, FCredit, ShownDay(PaidPicker), AmountOf(AmountEdit, '금액'), DayText(Date));
    end) then
    Fill;
end;

procedure TCreditWindow.DeleteClick(Sender: TObject);
begin
  var Payment := FPayments[PaymentGrid.Row];
  if Confirm(Payment.PaidOn + '에 갚은 ' + Won(Payment.Amount) + '원을 지울까요?') and
    Guarded(procedure
      begin
        DeleteCreditPayment(FStore, Payment.Id);
      end) then
    Fill;
end;

procedure TCreditWindow.EntryClick(Sender: TObject);
begin
  FWantsEntry := True;
  ModalResult := mrCancel;
end;

{ each button writes by itself }
procedure TCreditWindow.Apply;
begin
end;

end.
