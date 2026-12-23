unit CashBalanceForm;

{ What is in an account or in cash on a day, as the user tells it. }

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
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.DateTimePicker,
  Ledger.Types,
  Ledger.Store,
  Ledger.CashPlan,
  Ledger.Dialogs;
{$ENDREGION}

type
  TCashBalanceWindow = class(TLedgerDialog)
  published
    PlaceComboLabel: TLabel;
    PlaceCombo: TComboBox;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    KnownLabel: TLabel;
    OkButton: TButton;
    CancelButton: TButton;
    procedure PlaceChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FPlaces: TArray<TCashPlace>;
  protected
    procedure Apply; override;
  end;

function EditBalance(AStore: TLedgerStore): Boolean;

implementation

{$R *.form}

function EditBalance(AStore: TLedgerStore): Boolean;
begin
  var Window := autofree TCashBalanceWindow.Create(nil);
  Window.FStore := AStore;
  Window.FPlaces := CashPlaces(AStore);
  var Names: TArray<string> := nil;
  for var Place in Window.FPlaces do
    Names := Names + [Place.Caption];
  FillCombo(Window.PlaceCombo, Names, 0);
  ShowDay(Window.DayPicker, DayText(Date));
  Window.PlaceChange(nil);
  Result := Window.ShowModal = mrOk;
end;

procedure TCashBalanceWindow.PlaceChange(Sender: TObject);
begin
  var Place := FPlaces[PlaceCombo.ItemIndex];
  KnownLabel.Caption := if Place.Day = '' then '' else Place.Day + ' 잔액 ' + Won(Place.Amount) + '원' +
    (if Place.ByBank then ' (은행 파일)' else '');
end;

procedure TCashBalanceWindow.Apply;
begin
  if Trim(AmountEdit.Text) = '' then
    raise ELedgerError.Create('잔액을 적으십시오.');
  SaveBalance(FStore, FPlaces[PlaceCombo.ItemIndex], ShownDay(DayPicker), AmountOf(AmountEdit, '잔액'), DayText(Date));
end;

end.
