unit ManyForm;

{ The same change for several entries. }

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
  Vcl.ComboBox,
  Vcl.CheckControls,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Dialogs,
  Ledger.Vouchers;
{$ENDREGION}

type
  TManyWindow = class(TLedgerDialog)
  published
    AccountComboLabel: TLabel;
    AccountCombo: TComboBox;
    EvidenceComboLabel: TLabel;
    EvidenceCombo: TComboBox;
    PaymentComboLabel: TLabel;
    PaymentCombo: TComboBox;
    PartnerCheck: TCheckBox;
    PartnerCombo: TComboBox;
    OkButton: TButton;
    CancelButton: TButton;
    procedure PartnerCheckClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FIds: TArray<Int64>;
    FAccounts: TArray<TAccountChoice>;
  protected
    procedure Apply; override;
  end;

{ True when they were changed }
function EditMany(AStore: TLedgerStore; const AIds: TArray<Int64>): Boolean;

implementation

{$R *.form}

const
  SameText = '그대로';

function EditMany(AStore: TLedgerStore; const AIds: TArray<Int64>): Boolean;
begin
  var Window := autofree TManyWindow.Create(nil);
  Window.FStore := AStore;
  Window.FIds := AIds;
  Window.Caption := '거래 ' + IntToStr(Length(AIds)) + '건 수정';

  { an account belongs to a kind: with several kinds it stays }
  var Kind := AStore.EntryOf(AIds[0]).Kind;
  var OfOneKind := True;
  for var Id in AIds do
    OfOneKind := OfOneKind and (AStore.EntryOf(Id).Kind = Kind);
  var Names: TArray<string> := [SameText];
  if OfOneKind then
  begin
    Window.FAccounts := AccountChoices(AStore, [Kind]);
    Names := Names + AccountCaptions(Window.FAccounts);
  end;
  FillCombo(Window.AccountCombo, Names, 0);
  Window.AccountCombo.Enabled := OfOneKind;

  Names := [SameText];
  for var Caption in EvidenceNames do
    Names := Names + [Caption];
  FillCombo(Window.EvidenceCombo, Names, 0);
  Names := [SameText];
  for var Caption in PaymentNames do
    Names := Names + [Caption];
  FillCombo(Window.PaymentCombo, Names, 0);
  for var Partner in AStore.Partners do
    Window.PartnerCombo.Items.Add(Partner.PartnerName);
  Result := Window.ShowModal = mrOk;
end;

procedure TManyWindow.PartnerCheckClick(Sender: TObject);
begin
  PartnerCombo.Enabled := PartnerCheck.Checked;
end;

procedure TManyWindow.Apply;
begin
  var Change := TEntryChange.Nothing;
  if AccountCombo.ItemIndex > 0 then
  begin
    Change.AccountCode := FAccounts[AccountCombo.ItemIndex - 1].AccountCode;
    Change.SubId := FAccounts[AccountCombo.ItemIndex - 1].SubId;
  end;
  Change.Evidence := EvidenceCombo.ItemIndex - 1;
  Change.Payment := PaymentCombo.ItemIndex - 1;
  Change.ChangesPartner := PartnerCheck.Checked;
  Change.PartnerName := Trim(PartnerCombo.Text);
  if Change.IsNothing then
    raise ELedgerError.Create('바꿀 것을 고르십시오.');
  ChangeEntries(FStore, FIds, Change);
end;

end.
