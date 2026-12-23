unit CashItemForm;

{ Money that will come or go, once or every few months, and is no entry of the book. }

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
  Vcl.DateTimePicker,
  Ledger.Types,
  Ledger.Store,
  Ledger.CashPlan,
  Ledger.Dialogs;
{$ENDREGION}

type
  TCashItemWindow = class(TLedgerDialog)
  published
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    FlowComboLabel: TLabel;
    FlowCombo: TComboBox;
    CaptionEditLabel: TLabel;
    CaptionEdit: TEdit;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    AmountEditLabel: TLabel;
    AmountEdit: TEdit;
    EveryComboLabel: TLabel;
    EveryCombo: TComboBox;
    LastPickerLabel: TLabel;
    LastPicker: TDateTimePicker;
    DeleteButton: TButton;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure EveryChange(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FItem: TCashItem;
    FBelongsInBook: Boolean;
    { the name of the kind, as long as the user has not written another }
    FProposed: string;
    procedure Load;
  protected
    procedure Apply; override;
  end;

type
  { ceBook: an expense, which the user wants as a recurring entry instead; AItem has what was given }
  TCashItemResult = (ceCancelled, ceSaved, ceBook);

function EditCashItem(AStore: TLedgerStore; var AItem: TCashItem): TCashItemResult;

implementation

{$R *.form}

const
  Intervals: array[0..5] of Integer = (0, 1, 2, 3, 6, 12);
  IntervalNames: array[0..5] of string = ('한 번', '매달', '2개월마다', '3개월마다', '6개월마다', '매년');

function EditCashItem(AStore: TLedgerStore; var AItem: TCashItem): TCashItemResult;
begin
  var Window := autofree TCashItemWindow.Create(nil);
  Window.FStore := AStore;
  Window.FItem := AItem;
  Window.Load;
  if Window.ShowModal <> mrOk then
    Exit(ceCancelled);
  AItem := Window.FItem;
  Result := if Window.FBelongsInBook then ceBook else ceSaved;
end;

procedure TCashItemWindow.Load;
begin
  FillCombo(KindCombo, CashKindNames, Ord(FItem.Kind));
  FillCombo(FlowCombo, ['나감', '들어옴'], if FItem.Amount > 0 then 1 else 0);
  var Interval := 0;
  for var I := 0 to High(Intervals) do
    if Intervals[I] = FItem.EveryMonths then
      Interval := I;
  FillCombo(EveryCombo, IntervalNames, Interval);
  CaptionEdit.Text := FItem.Caption;
  ShowDay(DayPicker, FItem.Day);
  ShowDay(LastPicker, if FItem.LastMonth = '' then '' else FItem.LastMonth + '-01');
  AmountEdit.Text := WonOrBlank(Abs(FItem.Amount));
  DeleteButton.Visible := FItem.Id <> 0;
  if FItem.Id = 0 then
    KindChange(nil);
  EveryChange(nil);
end;

procedure TCashItemWindow.KindChange(Sender: TObject);
begin
  var Kind := TCashKind(KindCombo.ItemIndex);
  FlowCombo.ItemIndex := if Kind in [ckNewLoan, ckOwnMoney] then 1 else 0;
  if CaptionEdit.Text = FProposed then
  begin
    FProposed := if Kind = ckOther then '' else CashKindNames[Kind];
    CaptionEdit.Text := FProposed;
  end;
end;

procedure TCashItemWindow.EveryChange(Sender: TObject);
begin
  LastPicker.Enabled := EveryCombo.ItemIndex > 0;
end;

procedure TCashItemWindow.DeleteClick(Sender: TObject);
begin
  if Confirm('"' + FItem.Caption + '" 예정을 지울까요?' + (if FItem.EveryMonths = 0 then '' else ' 앞으로의 것이 모두 없어집니다.')) and
    Guarded(procedure
      begin
        DeleteCashItem(FStore, FItem.Id);
      end) then
    ModalResult := mrOk;
end;

procedure TCashItemWindow.Apply;
begin
  var Item := FItem;
  Item.Kind := TCashKind(KindCombo.ItemIndex);
  Item.Caption := CaptionEdit.Text;
  Item.Day := ShownDay(DayPicker);
  Item.EveryMonths := Intervals[EveryCombo.ItemIndex];
  Item.LastMonth := if Item.EveryMonths = 0 then '' else Copy(ShownDay(LastPicker), 1, 7);
  Item.Amount := Abs(AmountOf(AmountEdit, '금액'));
  if FlowCombo.ItemIndex = 0 then
    Item.Amount := -Item.Amount;

  { an expense of the business is in the book too }
  FBelongsInBook := (Item.Id = 0) and (Item.EveryMonths > 0) and (Item.Amount < 0) and
    AccountNamed(Item.Caption, ekExpense, var Account) and
    Confirm('"' + Account.Caption + '"은 장부에도 비용으로 적습니다. 반복 거래로 적을까요?');
  if not FBelongsInBook then
    SaveCashItem(FStore, Item);
  FItem := Item;
end;

end.
