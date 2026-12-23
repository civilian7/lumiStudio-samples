unit RepeatForm;

{ A dealing that comes back every month or every few months. }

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
  Vcl.ComboBox,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Dialogs,
  Ledger.Vouchers;
{$ENDREGION}

type
  TRepeatWindow = class(TLedgerDialog)
  published
    EveryComboLabel: TLabel;
    EveryCombo: TComboBox;
    DayComboLabel: TLabel;
    DayCombo: TComboBox;
    FirstPickerLabel: TLabel;
    FirstPicker: TDateTimePicker;
    LastPickerLabel: TLabel;
    LastPicker: TDateTimePicker;
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    AccountComboLabel: TLabel;
    AccountCombo: TComboBox;
    DescriptionEditLabel: TLabel;
    DescriptionEdit: TEdit;
    PartnerComboLabel: TLabel;
    PartnerCombo: TComboBox;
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
    procedure KindChange(Sender: TObject);
    procedure AmountChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FRecurring: TRecurring;
    FAccounts: TArray<TAccountChoice>;
    FFilling: Boolean;
    procedure FillAccounts(const ACode: string; ASubId: Int64);
    procedure Load;
    function VatType: TVatType;
  protected
    procedure Apply; override;
  end;

{ True when it was saved }
function EditRecurring(AStore: TLedgerStore; var ARecurring: TRecurring): Boolean;

implementation

{$R *.form}

const
  Intervals: array[0..4] of Integer = (1, 2, 3, 6, 12);
  IntervalNames: array[0..4] of string = ('매달', '2개월마다', '3개월마다', '6개월마다', '매년');

function EditRecurring(AStore: TLedgerStore; var ARecurring: TRecurring): Boolean;
begin
  var Window := autofree TRepeatWindow.Create(nil);
  Window.FStore := AStore;
  Window.FRecurring := ARecurring;
  Window.Load;
  Result := Window.ShowModal = mrOk;
  if Result then
    ARecurring := Window.FRecurring;
end;

function TRepeatWindow.VatType: TVatType;
begin
  Result := FStore.VatTypeOn(FStore.LedgerOf(FRecurring.Entry.LedgerId).BusinessId, DayText(Date));
end;

procedure TRepeatWindow.Load;
begin
  FFilling := True;
  try
    var Interval := 0;
    for var I := 0 to High(Intervals) do
      if Intervals[I] = FRecurring.EveryMonths then
        Interval := I;
    FillCombo(EveryCombo, IntervalNames, Interval);
    var Days: TArray<string> := nil;
    for var I := 1 to 30 do
      Days := Days + [IntToStr(I) + '일'];
    FillCombo(DayCombo, Days + ['말일'], FRecurring.Day - 1);
    ShowDay(FirstPicker, FRecurring.FirstMonth + '-01');
    ShowDay(LastPicker, if FRecurring.LastMonth = '' then '' else FRecurring.LastMonth + '-01');
    FillCombo(KindCombo, [EntryKindNames[ekIncome], EntryKindNames[ekExpense]], Ord(FRecurring.Entry.Kind));
    FillAccounts(FRecurring.Entry.AccountCode, FRecurring.Entry.SubId);
    DescriptionEdit.Text := FRecurring.Entry.Description;
    for var Partner in FStore.Partners do
      PartnerCombo.Items.Add(Partner.PartnerName);
    PartnerCombo.Text := FRecurring.Entry.PartnerName;
    FillCombo(EvidenceCombo, EvidenceNames, Ord(FRecurring.Entry.Evidence));
    FillCombo(PaymentCombo, PaymentNames, Ord(FRecurring.Entry.Payment));
    AmountEdit.Text := WonOrBlank(FRecurring.Entry.Amount);
    VatEdit.Text := WonOrBlank(FRecurring.Entry.Vat);
    VatEdit.Enabled := VatType = vtGeneral;
    MemoEdit.Text := FRecurring.Entry.Memo;
  finally
    FFilling := False;
  end;
end;

procedure TRepeatWindow.FillAccounts(const ACode: string; ASubId: Int64);
begin
  FAccounts := AccountChoices(FStore, [TEntryKind(KindCombo.ItemIndex)], ACode, ASubId);
  FillCombo(AccountCombo, AccountCaptions(FAccounts), IndexOfAccount(FAccounts, ACode, ASubId));
end;

procedure TRepeatWindow.KindChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FillAccounts('', 0);
  AmountChange(nil);
end;

procedure TRepeatWindow.AmountChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  if TryParseWon(AmountEdit.Text, var Amount) then
    VatEdit.Text := WonOrBlank(UsualVat(VatType, TEntryKind(KindCombo.ItemIndex), TEvidence(EvidenceCombo.ItemIndex), Amount))
  else
    VatEdit.Text := '';
end;

procedure TRepeatWindow.Apply;
begin
  var Recurring := FRecurring;
  Recurring.EveryMonths := Intervals[EveryCombo.ItemIndex];
  Recurring.Day := DayCombo.ItemIndex + 1;
  Recurring.FirstMonth := Copy(ShownDay(FirstPicker), 1, 7);
  Recurring.LastMonth := Copy(ShownDay(LastPicker), 1, 7);
  Recurring.Entry.Kind := TEntryKind(KindCombo.ItemIndex);
  Recurring.Entry.AccountCode := FAccounts[AccountCombo.ItemIndex].AccountCode;
  Recurring.Entry.SubId := FAccounts[AccountCombo.ItemIndex].SubId;
  Recurring.Entry.Description := DescriptionEdit.Text;
  Recurring.Entry.PartnerName := PartnerCombo.Text;
  Recurring.Entry.Evidence := TEvidence(EvidenceCombo.ItemIndex);
  Recurring.Entry.Payment := TPayment(PaymentCombo.ItemIndex);
  Recurring.Entry.Amount := AmountOf(AmountEdit, '금액');
  Recurring.Entry.Vat := AmountOf(VatEdit, '부가세');
  Recurring.Entry.Memo := MemoEdit.Text;
  SaveRecurring(FStore, Recurring);
  FRecurring := Recurring;
end;

end.
