unit PartnerForm;

{ A partner: whom the business buys from or sells to. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.DateTimePicker,
  Vcl.ListView,
  Vcl.Panel,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs;
{$ENDREGION}

type
  TPartnerWindow = class(TLedgerDialog)
  published
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    RegNoEditLabel: TLabel;
    RegNoEdit: TEdit;
    PayComboLabel: TLabel;
    PayCombo: TComboBox;
    PayDayEdit: TEdit;
    PayDayLabel: TLabel;
    OkButton: TButton;
    CancelButton: TButton;
    procedure PayChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FPartner: TPartner;
  protected
    procedure Apply; override;
  end;

{ APartner.Id 0 is a new one }
function EditPartner(AStore: TLedgerStore; var APartner: TPartner): Boolean;

implementation

{$R *.form}

function EditPartner(AStore: TLedgerStore; var APartner: TPartner): Boolean;
begin
  var Window := TPartnerWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FPartner := APartner;
    Window.NameEdit.Text := APartner.PartnerName;
    Window.RegNoEdit.Text := RegNoText(APartner.RegNo);
    { the first is that nothing was agreed; then so many days after the dealing, and so many months later }
    FillCombo(Window.PayCombo, ['정하지 않음', '거래한 날부터', '다음 달', '2개월 뒤', '3개월 뒤'],
      if APartner.PayDay = 0 then 0 else APartner.PayMonths + 1);
    Window.PayDayEdit.Text := if APartner.PayDay = 0 then '' else IntToStr(APartner.PayDay);
    Window.PayChange(nil);
    Result := Window.ShowModal = mrOk;
    if Result then
      APartner := Window.FPartner;
  finally
    Window.Free;
  end;
end;

procedure TPartnerWindow.PayChange(Sender: TObject);
begin
  PayDayEdit.Enabled := PayCombo.ItemIndex > 0;
end;

procedure TPartnerWindow.Apply;
begin
  var Partner := FPartner;
  Partner.PartnerName := NameEdit.Text;
  Partner.RegNo := RegNoEdit.Text;
  Partner.PayMonths := if PayCombo.ItemIndex = 0 then 0 else PayCombo.ItemIndex - 1;
  Partner.PayDay := 0;
  if (PayCombo.ItemIndex > 0) and (not TryStrToInt(Trim(PayDayEdit.Text), Partner.PayDay) or (Partner.PayDay < 1)) then
    raise ELedgerError.Create('외상을 며칠에 갚는지 적으십시오.');
  FStore.SavePartner(Partner);
  FPartner := Partner;
end;

end.
