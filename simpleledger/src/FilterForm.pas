unit FilterForm;

{ Which entries of the book are to be shown. }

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
  Vcl.CheckControls,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Dialogs;
{$ENDREGION}

type
  TFilterWindow = class(TLedgerDialog)
  published
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    AccountComboLabel: TLabel;
    AccountCombo: TComboBox;
    EvidenceComboLabel: TLabel;
    EvidenceCombo: TComboBox;
    PaymentComboLabel: TLabel;
    PaymentCombo: TComboBox;
    PartnerComboLabel: TLabel;
    PartnerCombo: TComboBox;
    LowEditLabel: TLabel;
    LowEdit: TEdit;
    HighEditLabel: TLabel;
    HighEdit: TEdit;
    NoFileCheck: TCheckBox;
    ClearButton: TButton;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure ClearClick(Sender: TObject);
  private
    FFilter: TEntryFilter;
    FStore: TLedgerStore;
    FAccounts: TArray<TAccountChoice>;
    procedure FillAccounts(const ACode: string; ASubId: Int64);
    procedure Load(const AFilter: TEntryFilter);
  protected
    procedure Apply; override;
  end;

{ False when it was called off }
function ChooseFilter(AStore: TLedgerStore; var AFilter: TEntryFilter): Boolean;

implementation

{$R *.form}

const
  AllText = '전체';

function ChooseFilter(AStore: TLedgerStore; var AFilter: TEntryFilter): Boolean;
begin
  var Window := autofree TFilterWindow.Create(nil);
  for var Partner in AStore.Partners do
    Window.PartnerCombo.Items.Add(Partner.PartnerName);
  Window.FStore := AStore;
  Window.Load(AFilter);
  Result := Window.ShowModal = mrOk;
  if Result then
    AFilter := Window.FFilter;
end;

{ after the choice of all }
function WithAll(const ANames: array of string): TArray<string>;
begin
  Result := [AllText];
  for var Caption in ANames do
    Result := Result + [Caption];
end;

procedure TFilterWindow.Load(const AFilter: TEntryFilter);
begin
  FFilter := AFilter;
  { several kinds come from a table, and are left when nothing else is chosen }
  var Kinds := WithAll(EntryKindNames);
  var Chosen := 0;
  var Count := 0;
  var Several := '';
  for var Kind in AFilter.Kinds do
  begin
    Inc(Count);
    Chosen := Ord(Kind) + 1;
    Several := Several + (if Several = '' then '' else ', ') + EntryKindNames[Kind];
  end;
  if Count > 1 then
  begin
    Chosen := Length(Kinds);
    Kinds := Kinds + [Several];
  end;
  FillCombo(KindCombo, Kinds, Chosen);
  FillAccounts(AFilter.AccountCode, AFilter.SubId);
  FillCombo(EvidenceCombo, WithAll(EvidenceNames), AFilter.Evidence + 1);
  FillCombo(PaymentCombo, WithAll(PaymentNames), AFilter.Payment + 1);
  PartnerCombo.Text := AFilter.PartnerName;
  LowEdit.Text := AmountText(AFilter.LowAmount);
  HighEdit.Text := AmountText(AFilter.HighAmount);
  NoFileCheck.Checked := AFilter.WithoutFile;
end;

procedure TFilterWindow.FillAccounts(const ACode: string; ASubId: Int64);
begin
  FAccounts := nil;
  var Names: TArray<string> := [AllText];
  var Selected := 0;
  { also those hidden now: there may be entries of them }
  for var Account in EveryAccount(FStore) do
    if (KindCombo.ItemIndex = 0) or (KindCombo.ItemIndex > Length(EntryKindNames)) or
      (Ord(Account.Kind) = KindCombo.ItemIndex - 1) then
    begin
      FAccounts := FAccounts + [Account];
      Names := Names + [Account.Caption];
      if (Account.AccountCode = ACode) and (Account.SubId = ASubId) then
        Selected := High(Names);
    end;
  FillCombo(AccountCombo, Names, Selected);
end;

procedure TFilterWindow.KindChange(Sender: TObject);
begin
  if AccountCombo.ItemIndex > 0 then
    FillAccounts(FAccounts[AccountCombo.ItemIndex - 1].AccountCode, FAccounts[AccountCombo.ItemIndex - 1].SubId)
  else
    FillAccounts('', 0);
end;

procedure TFilterWindow.ClearClick(Sender: TObject);
begin
  Load(TEntryFilter.Everything);
end;

procedure TFilterWindow.Apply;
begin
  var Filter := TEntryFilter.Everything;
  if KindCombo.ItemIndex > Length(EntryKindNames) then
    Filter.Kinds := FFilter.Kinds
  else if KindCombo.ItemIndex > 0 then
    Filter.Kinds := [TEntryKind(KindCombo.ItemIndex - 1)];
  if AccountCombo.ItemIndex > 0 then
  begin
    var Account := FAccounts[AccountCombo.ItemIndex - 1];
    Filter.AccountCode := Account.AccountCode;
    Filter.SubId := Account.SubId;
    Filter.SubName := Account.SubName;
  end;
  Filter.Evidence := EvidenceCombo.ItemIndex - 1;
  Filter.Payment := PaymentCombo.ItemIndex - 1;
  Filter.PartnerName := Trim(PartnerCombo.Text);
  Filter.LowAmount := AmountOf(LowEdit, '금액 이상', Unknown);
  Filter.HighAmount := AmountOf(HighEdit, '금액 이하', Unknown);
  if (Filter.LowAmount <> Unknown) and (Filter.HighAmount <> Unknown) and (Filter.HighAmount < Filter.LowAmount) then
    raise ELedgerError.Create('금액의 범위가 거꾸로입니다.');
  Filter.WithoutFile := NoFileCheck.Checked;
  FFilter := Filter;
end;

end.
