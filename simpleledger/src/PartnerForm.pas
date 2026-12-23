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
    OkButton: TButton;
    CancelButton: TButton;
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
    Result := Window.ShowModal = mrOk;
    if Result then
      APartner := Window.FPartner;
  finally
    Window.Free;
  end;
end;

procedure TPartnerWindow.Apply;
begin
  var Partner := FPartner;
  Partner.PartnerName := NameEdit.Text;
  Partner.RegNo := RegNoEdit.Text;
  FStore.SavePartner(Partner);
  FPartner := Partner;
end;

end.
