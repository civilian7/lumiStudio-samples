unit AssetForm;

{ An asset of the business, and its purchase in the book. }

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
  TAssetWindow = class(TLedgerDialog)
  published
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    CostEditLabel: TLabel;
    CostEdit: TEdit;
    VatEditLabel: TLabel;
    VatEdit: TEdit;
    DepreciationGroup: TLabel;
    MethodComboLabel: TLabel;
    MethodCombo: TComboBox;
    LifeEditLabel: TLabel;
    LifeEdit: TEdit;
    OlderCheck: TCheckBox;
    OpeningYearEditLabel: TLabel;
    OpeningYearEdit: TEdit;
    OpeningEditLabel: TLabel;
    OpeningEdit: TEdit;
    DealGroup: TLabel;
    EvidenceComboLabel: TLabel;
    EvidenceCombo: TComboBox;
    PaymentComboLabel: TLabel;
    PaymentCombo: TComboBox;
    PartnerComboLabel: TLabel;
    PartnerCombo: TComboBox;
    MemoEditLabel: TLabel;
    MemoEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure OlderClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FAsset: TAsset;
  protected
    procedure Apply; override;
  end;

{ AAsset.Id 0 is a new one }
function EditAsset(AStore: TLedgerStore; var AAsset: TAsset; AYear: Integer): Boolean;

implementation

{$REGION 'uses'}
uses
  Ledger.Depreciation;
{$ENDREGION}

{$R *.form}

function EditAsset(AStore: TLedgerStore; var AAsset: TAsset; AYear: Integer): Boolean;
begin
  var Window := TAssetWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FAsset := AAsset;
    for var Partner in AStore.Partners do
      Window.PartnerCombo.Items.Add(Partner.PartnerName);

    var Deal := AStore.DealOf(AAsset.Id, False);
    FillCombo(Window.KindCombo, AssetKindNames, Ord(AAsset.Kind));
    FillCombo(Window.MethodCombo, MethodNames, Ord(AAsset.Method));
    FillCombo(Window.EvidenceCombo, EvidenceNames, Ord(Deal.Evidence));
    FillCombo(Window.PaymentCombo, PaymentNames, Ord(Deal.Payment));
    Window.DayPicker.Date := DayValue(AAsset.AcquiredOn);
    Window.NameEdit.Text := AAsset.AssetName;
    Window.CostEdit.Text := WonOrBlank(AAsset.Cost);
    Window.VatEdit.Text := WonOrBlank(Deal.Vat);
    Window.LifeEdit.Text := if AAsset.LifeYears = 0 then '' else IntToStr(AAsset.LifeYears);
    Window.PartnerCombo.Text := Deal.PartnerName;
    Window.MemoEdit.Text := Deal.Memo;
    Window.OlderCheck.Checked := AAsset.OpeningYear <> 0;
    Window.OpeningYearEdit.Text := IntToStr(if AAsset.OpeningYear = 0 then AYear else AAsset.OpeningYear);
    Window.OpeningEdit.Text := WonOrBlank(AAsset.OpeningAccumulated);
    Window.OlderClick(nil);
    if AAsset.Id = 0 then
      Window.KindChange(nil);

    Result := Window.ShowModal = mrOk;
    if Result then
      AAsset := Window.FAsset;
  finally
    Window.Free;
  end;
end;

procedure TAssetWindow.KindChange(Sender: TObject);
begin
  UsualDepreciation(TAssetKind(KindCombo.ItemIndex), var Method, var LifeYears);
  MethodCombo.ItemIndex := Ord(Method);
  LifeEdit.Text := if LifeYears = 0 then '' else IntToStr(LifeYears);
end;

{ an older asset has no purchase in this book }
procedure TAssetWindow.OlderClick(Sender: TObject);
begin
  var Older := OlderCheck.Checked;
  OpeningYearEdit.Enabled := Older;
  OpeningEdit.Enabled := Older;
  VatEdit.Enabled := not Older;
  PartnerCombo.Enabled := not Older;
  EvidenceCombo.Enabled := not Older;
  PaymentCombo.Enabled := not Older;
  MemoEdit.Enabled := not Older;
end;

procedure TAssetWindow.Apply;
begin
  var Asset := FAsset;
  Asset.Kind := TAssetKind(KindCombo.ItemIndex);
  Asset.AssetName := NameEdit.Text;
  Asset.AcquiredOn := DayText(DayPicker.Date);
  Asset.Cost := AmountOf(CostEdit, '취득금액');
  Asset.Method := TDepreciationMethod(MethodCombo.ItemIndex);
  Asset.LifeYears := StrToIntDef(LifeEdit.Text, 0);
  Asset.OpeningYear := if OlderCheck.Checked then StrToIntDef(OpeningYearEdit.Text, 0) else 0;
  if OlderCheck.Checked and (Asset.OpeningYear = 0) then
    raise ELedgerError.Create('장부 시작 연도를 적으십시오.');
  Asset.OpeningAccumulated := if OlderCheck.Checked then AmountOf(OpeningEdit, '전기말 누계액') else 0;

  var Deal: TAssetDeal;
  Deal.PartnerName := PartnerCombo.Text;
  Deal.Vat := if OlderCheck.Checked then 0 else AmountOf(VatEdit, '부가세');
  Deal.Evidence := TEvidence(EvidenceCombo.ItemIndex);
  Deal.Payment := TPayment(PaymentCombo.ItemIndex);
  Deal.Memo := MemoEdit.Text;
  FStore.SaveAsset(Asset, Deal);
  FAsset := Asset;
end;

end.
