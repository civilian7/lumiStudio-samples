unit CashLineForm;

{ Another day or amount for one line of the plan, this one time. }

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
  Vcl.DateTimePicker,
  Ledger.Types,
  Ledger.Store,
  Ledger.CashPlan,
  Ledger.Dialogs;
{$ENDREGION}

type
  TCashLineWindow = class(TLedgerDialog)
  published
    LineLabel: TLabel;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  private
    FStore: TLedgerStore;
    FLine: TCashLine;
  protected
    procedure Apply; override;
  end;

function EditCashLine(AStore: TLedgerStore; const ALine: TCashLine): Boolean;

implementation

{$R *.form}

function EditCashLine(AStore: TLedgerStore; const ALine: TCashLine): Boolean;
begin
  var Window := autofree TCashLineWindow.Create(nil);
  Window.FStore := AStore;
  Window.FLine := ALine;
  Window.LineLabel.Caption := ALine.GroupName + ': ' + ALine.Caption;
  ShowDay(Window.DayPicker, ALine.Day);
  Window.AmountEdit.Text := Won(Abs(ALine.Amount));
  { what is left of a credit is not for the plan to change }
  Window.AmountEdit.Enabled := ALine.Origin <> coCredit;
  Result := Window.ShowModal = mrOk;
end;

procedure TCashLineWindow.Apply;
begin
  var Amount := Abs(AmountOf(AmountEdit, '금액'));
  ChangeLine(FStore, FLine, ShownDay(DayPicker), if FLine.Amount < 0 then -Amount else Amount);
end;

end.
