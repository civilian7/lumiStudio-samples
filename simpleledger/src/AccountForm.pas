unit AccountForm;

{ An account of the user's own, and the account of the notice it belongs to. }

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
  Vcl.Panel,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Dialogs;
{$ENDREGION}

type
  TAccountWindow = class(TLedgerDialog)
  published
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    ParentComboLabel: TLabel;
    ParentCombo: TComboBox;
    OkButton: TButton;
    CancelButton: TButton;
  private
    FStore: TLedgerStore;
    FSub: TSubAccount;
    FParents: TArray<TAccount>;
  protected
    procedure Apply; override;
  end;

{ ASub.Id 0 is a new one }
function EditSubAccount(AStore: TLedgerStore; var ASub: TSubAccount): Boolean;

implementation

{$R *.form}

function EditSubAccount(AStore: TLedgerStore; var ASub: TSubAccount): Boolean;
begin
  var Window := autofree TAccountWindow.Create(nil);
  Window.FStore := AStore;
  Window.FSub := ASub;
  Window.NameEdit.Text := ASub.SubName;
  var Names: TArray<string> := nil;
  var Selected := 0;
  for var Account in Accounts do
    if CanHaveSubs(Account) then
    begin
      if Account.Code = ASub.AccountCode then
        Selected := Length(Names);
      Window.FParents := Window.FParents + [Account];
      Names := Names + [EntryKindNames[Account.Kind] + ': ' + Account.Caption];
    end;
  FillCombo(Window.ParentCombo, Names, Selected);
  Result := Window.ShowModal = mrOk;
  if Result then
    ASub := Window.FSub;
end;

procedure TAccountWindow.Apply;
begin
  var Sub := FSub;
  Sub.SubName := NameEdit.Text;
  Sub.AccountCode := FParents[ParentCombo.ItemIndex].Code;
  SaveSubAccount(FStore, Sub);
  FSub := Sub;
end;

end.
