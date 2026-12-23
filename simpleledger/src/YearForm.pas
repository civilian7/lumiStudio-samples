unit YearForm;

{ What a year needs besides its dealings: the stock, the tax adjustments and last year's revenue. }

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
  TYearWindow = class(TLedgerDialog)
  published
    PriorGroup: TLabel;
    PriorEditLabel: TLabel;
    PriorEdit: TEdit;
    StockGroup: TLabel;
    GoodsOpeningEditLabel: TLabel;
    GoodsOpeningEdit: TEdit;
    GoodsClosingEditLabel: TLabel;
    GoodsClosingEdit: TEdit;
    MaterialOpeningEditLabel: TLabel;
    MaterialOpeningEdit: TEdit;
    MaterialClosingEditLabel: TLabel;
    MaterialClosingEdit: TEdit;
    AdjustmentGroup: TLabel;
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    ReasonComboLabel: TLabel;
    ReasonCombo: TComboBox;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    AddButton: TButton;
    DeleteButton: TButton;
    AdjustmentListFrame: TPanel;
    AdjustmentList: TListView;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure AdjustmentSelect(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FYear: Integer;
    FAdjustments: TArray<TAdjustment>;
    procedure FillAdjustments;
  protected
    procedure Apply; override;
  end;

function EditYear(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): Boolean;

implementation

{$R *.form}

{ the examples of the notes to form 74 }
function ReasonsOf(AKind: TAdjustmentKind): TArray<string>;
begin
  case AKind of
    ajIncomeExclude: Result := ['소득세·개인지방소득세 환급액', '국세·지방세 환급가산금', '자산 처분금액'];
    ajIncomeAdd: Result := ['간주임대료', '판매장려금', '국고보조금', '보험차익', '가사용으로 쓴 상품'];
    ajExpenseExclude: Result := ['소득세·개인지방소득세', '벌금·과태료', '증빙 없는 기업업무추진비', '기업업무추진비 한도초과액',
      '가사 관련 경비', '업무와 관련 없는 비용'];
    ajExpenseAdd: Result := ['면세사업자의 매입세액', '간이과세자가 낸 부가가치세'];
  else
    Result := ['기부금 조정'];
  end;
end;

function EditYear(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer): Boolean;
begin
  var Window := TYearWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    Window.FYear := AYear;
    Window.Caption := IntToStr(AYear) + '년 재고와 세무조정';
    Window.PriorEdit.Text := AmountText(AStore.RevenueOf(ALedgerId, AYear - 1));

    var Stock := AStore.InventoryOf(ALedgerId, AYear);
    { what was left last year is what there was this year }
    var Before := AStore.InventoryOf(ALedgerId, AYear - 1);
    if Stock.GoodsOpening = Unknown then
      Stock.GoodsOpening := Before.GoodsClosing;
    if Stock.MaterialOpening = Unknown then
      Stock.MaterialOpening := Before.MaterialClosing;
    Window.GoodsOpeningEdit.Text := AmountText(Stock.GoodsOpening);
    Window.GoodsClosingEdit.Text := AmountText(Stock.GoodsClosing);
    Window.MaterialOpeningEdit.Text := AmountText(Stock.MaterialOpening);
    Window.MaterialClosingEdit.Text := AmountText(Stock.MaterialClosing);

    FillCombo(Window.KindCombo, AdjustmentNames, 0);
    Window.KindChange(nil);
    Window.AdjustmentList.HeaderSort := False;
    Window.FAdjustments := AStore.Adjustments(ALedgerId, AYear);
    Window.FillAdjustments;
    Result := Window.ShowModal = mrOk;
  finally
    Window.Free;
  end;
end;

procedure TYearWindow.KindChange(Sender: TObject);
begin
  FillCombo(ReasonCombo, ReasonsOf(TAdjustmentKind(KindCombo.ItemIndex)), -1);
  ReasonCombo.Text := '';
end;

procedure TYearWindow.FillAdjustments;
begin
  AdjustmentList.BeginUpdate;
  try
    AdjustmentList.ClearItems;
    for var Adjustment in FAdjustments do
    begin
      var Item := AdjustmentList.AddItem(AdjustmentNames[Adjustment.Kind]);
      Item.SubItems.Add(Adjustment.Reason);
      Item.SubItems.Add(Won(Adjustment.Amount));
    end;
  finally
    AdjustmentList.EndUpdate;
  end;
  AdjustmentSelect(nil);
end;

procedure TYearWindow.AdjustmentSelect(Sender: TObject);
begin
  DeleteButton.Enabled := AdjustmentList.SelectedIndex >= 0;
end;

procedure TYearWindow.AddClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      var Adjustment: TAdjustment;
      Adjustment.Id := 0;
      Adjustment.Kind := TAdjustmentKind(KindCombo.ItemIndex);
      Adjustment.Reason := Trim(ReasonCombo.Text);
      Adjustment.Amount := AmountOf(AmountEdit, '조정 금액');
      if Adjustment.Reason = '' then
        raise ELedgerError.Create('조정 사유를 적으십시오.');
      if Adjustment.Amount <= 0 then
        raise ELedgerError.Create('조정 금액을 적으십시오.');
      FAdjustments := FAdjustments + [Adjustment];
      FillAdjustments;
      ReasonCombo.Text := '';
      AmountEdit.Text := '';
    end);
end;

procedure TYearWindow.DeleteClick(Sender: TObject);
begin
  if AdjustmentList.SelectedIndex < 0 then
    Exit;
  Delete(FAdjustments, AdjustmentList.SelectedIndex, 1);
  FillAdjustments;
end;

procedure TYearWindow.Apply;
begin
  { an adjustment typed but not added would be lost without a word }
  if Trim(AmountEdit.Text) <> '' then
    raise ELedgerError.Create('적어 둔 세무조정을 추가하거나 조정 금액을 지우십시오.');
  var Prior := AmountOf(PriorEdit, '직전연도 수입금액', Unknown);
  var Stock: TInventory;
  Stock.GoodsOpening := AmountOf(GoodsOpeningEdit, '기초 재고액', Unknown);
  Stock.GoodsClosing := AmountOf(GoodsClosingEdit, '기말 재고액', Unknown);
  Stock.MaterialOpening := AmountOf(MaterialOpeningEdit, '기초 재고액', Unknown);
  Stock.MaterialClosing := AmountOf(MaterialClosingEdit, '기말 재고액', Unknown);
  for var Amount in [Stock.GoodsOpening, Stock.GoodsClosing, Stock.MaterialOpening, Stock.MaterialClosing, Prior] do
    if Amount < Unknown then
      raise ELedgerError.Create('재고액과 수입금액은 0원보다 작을 수 없습니다.');

  FStore.Atomic(procedure
    begin
      { the book's own revenue need not be written down again }
      if Prior <> FStore.RevenueOf(FLedgerId, FYear - 1) then
        FStore.SavePriorRevenue(FLedgerId, FYear - 1, Prior);
      FStore.SaveInventory(FLedgerId, FYear, Stock);
      for var Before in FStore.Adjustments(FLedgerId, FYear) do
      begin
        var Kept := False;
        for var Adjustment in FAdjustments do
          Kept := Kept or (Adjustment.Id = Before.Id);
        if not Kept then
          FStore.DeleteAdjustment(Before.Id);
      end;
      for var Adjustment in FAdjustments do
        if Adjustment.Id = 0 then
          FStore.AddAdjustment(FLedgerId, FYear, Adjustment);
    end);
end;

end.
