unit DealForm;

{ What happens to an asset after it was bought: sold, scrapped, or improved. }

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
  TDealWindow = class(TLedgerDialog)
  published
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    PartnerComboLabel: TLabel;
    PartnerCombo: TComboBox;
    DescriptionEditLabel: TLabel;
    DescriptionEdit: TEdit;
    AmountGroup: TLabel;
    EvidenceComboLabel: TLabel;
    EvidenceCombo: TComboBox;
    PaymentComboLabel: TLabel;
    PaymentCombo: TComboBox;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    VatEditLabel: TLabel;
    VatEdit: TEdit;
    MemoEditLabel: TLabel;
    MemoEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure AmountChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FAsset: TAsset;
    FImproves: Boolean;
  protected
    procedure Apply; override;
  end;

function AskDisposal(AStore: TLedgerStore; const AAsset: TAsset; const ADay: string): Boolean;
function AskImprovement(AStore: TLedgerStore; const AAsset: TAsset; const ADay: string): Boolean;

implementation

{$R *.form}

function Run(AStore: TLedgerStore; const AAsset: TAsset; const ADay: string; AImproves: Boolean): Boolean;
begin
  var Window := TDealWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FAsset := AAsset;
    Window.FImproves := AImproves;
    Window.Caption := AAsset.AssetName + (if AImproves then ' - 자본적 지출' else ' - 처분');
    Window.DescriptionEdit.Text := if AImproves then AAsset.AssetName + ' 자본적 지출' else AAsset.AssetName + ' 처분';
    Window.DescriptionEdit.Enabled := AImproves;
    Window.DayPicker.Date := DayValue(ADay);
    for var Partner in AStore.Partners do
      Window.PartnerCombo.Items.Add(Partner.PartnerName);
    FillCombo(Window.EvidenceCombo, EvidenceNames, Ord(evTaxInvoice));
    FillCombo(Window.PaymentCombo, PaymentNames, Ord(pyCash));
    Result := Window.ShowModal = mrOk;
  finally
    Window.Free;
  end;
end;

function AskDisposal(AStore: TLedgerStore; const AAsset: TAsset; const ADay: string): Boolean;
begin
  Result := Run(AStore, AAsset, ADay, False);
end;

function AskImprovement(AStore: TLedgerStore; const AAsset: TAsset; const ADay: string): Boolean;
begin
  Result := Run(AStore, AAsset, ADay, True);
end;

procedure TDealWindow.AmountChange(Sender: TObject);
begin
  if TryParseWon(AmountEdit.Text, var Amount) then
    VatEdit.Text := WonOrBlank(UsualVat(FStore.VatTypeOn(FStore.LedgerOf(FAsset.LedgerId).BusinessId,
      DayText(DayPicker.Date)), if FImproves then ekAssetBuy else ekAssetSell, TEvidence(EvidenceCombo.ItemIndex), Amount));
end;

procedure TDealWindow.Apply;
begin
  var Deal: TAssetDeal;
  Deal.PartnerName := PartnerCombo.Text;
  Deal.Vat := AmountOf(VatEdit, '부가세');
  Deal.Evidence := TEvidence(EvidenceCombo.ItemIndex);
  Deal.Payment := TPayment(PaymentCombo.ItemIndex);
  Deal.Memo := MemoEdit.Text;
  var Day := DayText(DayPicker.Date);
  if FImproves then
    FStore.ImproveAsset(FAsset.Id, Day, AmountOf(AmountEdit, '금액'), DescriptionEdit.Text, Deal)
  else
    FStore.DisposeAsset(FAsset.Id, Day, AmountOf(AmountEdit, '금액'), Deal);
end;

end.
