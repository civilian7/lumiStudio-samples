unit EntryForm;

{ One dealing: income or expense. Assets and depreciation are entered in the register of assets. }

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
  Ledger.Accounts,
  Ledger.Attachments,
  Ledger.Dialogs;
{$ENDREGION}

type
  TEntryWindow = class(TLedgerDialog)
  published
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    AccountComboLabel: TLabel;
    AccountCombo: TComboBox;
    PartnerComboLabel: TLabel;
    PartnerCombo: TComboBox;
    DescriptionEditLabel: TLabel;
    DescriptionEdit: TEdit;
    AmountGroup: TLabel;
    EvidenceComboLabel: TLabel;
    EvidenceCombo: TComboBox;
    PaymentComboLabel: TLabel;
    PaymentCombo: TComboBox;
    TotalEditLabel: TLabel;
    TotalEdit: TEdit;
    SalesCountEditLabel: TLabel;
    SalesCountEdit: TEdit;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    VatEditLabel: TLabel;
    VatEdit: TEdit;
    MemoEditLabel: TLabel;
    MemoEdit: TEdit;
    NextButton: TButton;
    FilesButton: TButton;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure AccountChange(Sender: TObject);
    procedure EvidenceChange(Sender: TObject);
    procedure TaxChange(Sender: TObject);
    procedure AmountChange(Sender: TObject);
    procedure VatChange(Sender: TObject);
    procedure TotalChange(Sender: TObject);
    procedure NextClick(Sender: TObject);
    procedure FilesClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FEntry: TEntry;
    FAccounts: TArray<TAccountChoice>;
    { fields are being filled in: their events are not the user's }
    FFilling: Boolean;
    { the tax was typed, and is not to be reckoned again }
    FVatTyped: Boolean;
    FSaved: Boolean;
    { what else belongs to saving; nil nothing }
    FAfterSave: TProc<Int64>;
    { done when the entry is saved }
    FFiles: TFileChanges;
    procedure ShowFileCount;
    function BusinessVatType: TVatType;
    function Kind: TEntryKind;
    function Evidence: TEvidence;
    procedure FillAccounts(const ACode: string; ASubId: Int64);
    procedure Load(const AEntry: TEntry);
    procedure ShowTotal;
  protected
    procedure Apply; override;
  end;

{ AEntry.Id 0 is a new one, with what it already has filled in; True when something was saved.
  AAfterSave has the id of the entry, and when it fails the entry is not saved either }
function EditEntry(AStore: TLedgerStore; var AEntry: TEntry; const AAfterSave: TProc<Int64> = nil): Boolean;

implementation

{$REGION 'uses'}
uses
  FilesForm;
{$ENDREGION}

{$R *.form}

function EditEntry(AStore: TLedgerStore; var AEntry: TEntry; const AAfterSave: TProc<Int64>): Boolean;
begin
  var Window := TEntryWindow.Create(nil);
  try
    Window.FStore := AStore;
    for var Partner in AStore.Partners do
      Window.PartnerCombo.Items.Add(Partner.PartnerName);
    Window.FAfterSave := AAfterSave;
    Window.NextButton.Visible := (AEntry.Id = 0) and not Assigned(AAfterSave);
    Window.Load(AEntry);
    Window.ShowModal;
    Result := Window.FSaved;
    if Result then
      AEntry := Window.FEntry;
  finally
    Window.Free;
  end;
end;

procedure TEntryWindow.Load(const AEntry: TEntry);
begin
  FEntry := AEntry;
  FFilling := True;
  try
    DayPicker.Date := DayValue(AEntry.EntryDate);
    FillCombo(KindCombo, [EntryKindNames[ekIncome], EntryKindNames[ekExpense]], Ord(AEntry.Kind));
    FillAccounts(AEntry.AccountCode, AEntry.SubId);
    FillCombo(EvidenceCombo, EvidenceNames, Ord(AEntry.Evidence));
    FillCombo(PaymentCombo, PaymentNames, Ord(AEntry.Payment));
    DescriptionEdit.Text := AEntry.Description;
    PartnerCombo.Text := AEntry.PartnerName;
    AmountEdit.Text := WonOrBlank(AEntry.Amount);
    VatEdit.Text := if AEntry.Amount = 0 then '' else Won(AEntry.Vat);
    SalesCountEdit.Text := if AEntry.SalesCount = 0 then '' else IntToStr(AEntry.SalesCount);
    MemoEdit.Text := AEntry.Memo;
  finally
    FFilling := False;
  end;
  { what was saved otherwise than usual stays so }
  FVatTyped := (AEntry.Amount <> 0) and
    (AEntry.Vat <> UsualVat(BusinessVatType, AEntry.Kind, AEntry.Evidence, AEntry.Amount));
  VatEdit.Enabled := BusinessVatType = vtGeneral;
  SalesCountEdit.Enabled := AEntry.AccountCode = 'sales';
  FFiles := Default(TFileChanges);
  ShowFileCount;
  ShowTotal;
end;

procedure TEntryWindow.ShowFileCount;
begin
  var Count := FileCount(FStore, FEntry.Id, FFiles);
  FilesButton.Caption := '첨부 파일' + (if Count = 0 then '' else ' ' + IntToStr(Count)) + '(&F)...';
end;

procedure TEntryWindow.FilesClick(Sender: TObject);
begin
  if EditFiles(FStore, FEntry.Id, FFiles) then
    ShowFileCount;
end;

function TEntryWindow.BusinessVatType: TVatType;
begin
  Result := FStore.VatTypeOn(FStore.LedgerOf(FEntry.LedgerId).BusinessId, DayText(DayPicker.Date));
end;

function TEntryWindow.Kind: TEntryKind;
begin
  Result := TEntryKind(KindCombo.ItemIndex);
end;

function TEntryWindow.Evidence: TEvidence;
begin
  Result := TEvidence(EvidenceCombo.ItemIndex);
end;

procedure TEntryWindow.FillAccounts(const ACode: string; ASubId: Int64);
begin
  FAccounts := AccountChoices(FStore, [Kind], ACode, ASubId);
  FillCombo(AccountCombo, AccountCaptions(FAccounts), IndexOfAccount(FAccounts, ACode, ASubId));
end;

procedure TEntryWindow.KindChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FillAccounts('', 0);
  AccountChange(nil);
  TaxChange(nil);
end;

procedure TEntryWindow.AccountChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  SalesCountEdit.Enabled := FAccounts[AccountCombo.ItemIndex].AccountCode = 'sales';
  if not SalesCountEdit.Enabled then
    SalesCountEdit.Text := '';
end;

procedure TEntryWindow.EvidenceChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  if Evidence = evCard then
    PaymentCombo.ItemIndex := Ord(pyCard)
  else if PaymentCombo.ItemIndex = Ord(pyCard) then
    PaymentCombo.ItemIndex := Ord(pyCash);
  TaxChange(nil);
end;

{ the evidence, the kind or the day changed what is taxed }
procedure TEntryWindow.TaxChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FVatTyped := False;
  VatEdit.Enabled := BusinessVatType = vtGeneral;
  AmountChange(nil);
end;

procedure TEntryWindow.AmountChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  if not FVatTyped then
  begin
    FFilling := True;
    try
      if TryParseWon(AmountEdit.Text, var Amount) then
        VatEdit.Text := Won(UsualVat(BusinessVatType, Kind, Evidence, Amount))
      else
        VatEdit.Text := '';
    finally
      FFilling := False;
    end;
  end;
  ShowTotal;
end;

procedure TEntryWindow.VatChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FVatTyped := True;
  ShowTotal;
end;

procedure TEntryWindow.ShowTotal;
begin
  FFilling := True;
  try
    if TryParseWon(AmountEdit.Text, var Amount) then
    begin
      TryParseWon(VatEdit.Text, var Vat);
      TotalEdit.Text := Won(Amount + Vat);
    end
    else
      TotalEdit.Text := '';
  finally
    FFilling := False;
  end;
end;

{ what was paid in all, as on a card slip: divided into the price and the tax }
procedure TEntryWindow.TotalChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FFilling := True;
  try
    FVatTyped := False;
    if not TryParseWon(TotalEdit.Text, var Total) then
    begin
      AmountEdit.Text := '';
      VatEdit.Text := '';
      Exit;
    end;
    var Supply := Total;
    var Vat: Int64 := 0;
    { any amount will do to ask whether the tax is separate }
    if UsualVat(BusinessVatType, Kind, Evidence, 1000) <> 0 then
    begin
      SplitGross(Total, Supply, Vat);
      { the slip's own rounding may be a won away from a tenth }
      FVatTyped := True;
    end;
    AmountEdit.Text := Won(Supply);
    VatEdit.Text := Won(Vat);
  finally
    FFilling := False;
  end;
end;

procedure TEntryWindow.Apply;
begin
  var Entry := FEntry;
  Entry.EntryDate := DayText(DayPicker.Date);
  Entry.Kind := Kind;
  Entry.AccountCode := FAccounts[AccountCombo.ItemIndex].AccountCode;
  Entry.SubId := FAccounts[AccountCombo.ItemIndex].SubId;
  Entry.Description := DescriptionEdit.Text;
  Entry.PartnerName := PartnerCombo.Text;
  Entry.Amount := AmountOf(AmountEdit, '금액');
  Entry.Vat := AmountOf(VatEdit, '부가세');
  Entry.Evidence := Evidence;
  Entry.Payment := TPayment(PaymentCombo.ItemIndex);
  Entry.SalesCount := StrToIntDef(SalesCountEdit.Text, 0);
  Entry.Memo := MemoEdit.Text;
  FStore.Atomic(procedure
    begin
      FStore.SaveEntry(Entry);
      SaveFiles(FStore, Entry.Id, FFiles);
      if Assigned(FAfterSave) then
        FAfterSave(Entry.Id);
    end);
  FEntry := Entry;
  FSaved := True;
end;

procedure TEntryWindow.NextClick(Sender: TObject);
begin
  if not Guarded(procedure
    begin
      Apply;
    end) then
    Exit;
  { the next slip is often of the same day and kind }
  var Entry := FEntry;
  Entry.Id := 0;
  Entry.Description := '';
  Entry.PartnerName := '';
  Entry.Amount := 0;
  Entry.Vat := 0;
  Entry.SalesCount := 0;
  Entry.Memo := '';
  Load(Entry);
  DescriptionEdit.SetFocus;
end;

end.
