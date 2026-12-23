unit RuleForm;

{ What is proposed for a name: remembered from each decision, and written here for all names with a word in them. }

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
  Vcl.Grid,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Inbox,
  Ledger.Dialogs;
{$ENDREGION}

type
  TRuleWindow = class(TLedgerDialog)
  published
    RuleGrid: TGrid;
    NewButton: TButton;
    DeleteButton: TButton;
    PatternEditLabel: TLabel;
    PatternEdit: TEdit;
    WholeComboLabel: TLabel;
    WholeCombo: TComboBox;
    SourceComboLabel: TLabel;
    SourceCombo: TComboBox;
    DirectionComboLabel: TLabel;
    DirectionCombo: TComboBox;
    TreatmentComboLabel: TLabel;
    TreatmentCombo: TComboBox;
    VatComboLabel: TLabel;
    VatCombo: TComboBox;
    PartnerEditLabel: TLabel;
    PartnerEdit: TEdit;
    SaveButton: TButton;
    CancelButton: TButton;
    procedure SelectionChanged(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure TreatmentChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FRules: TArray<TRule>;
    FTreatments: TArray<TDecision>;
    { in the fields; Id 0 a new one }
    FRule: TRule;
    FFilling: Boolean;
    procedure FillRules(ASelect: Int64);
    procedure LoadRule(const ARule: TRule);
  protected
    procedure Apply; override;
  end;

procedure EditRules(AStore: TLedgerStore; ALedgerId: Int64);

implementation

{$R *.form}

const
  { the first is Whole = False }
  WholeNames: array[Boolean] of string = ('이름에 들어 있음', '이름이 같음');
  { the first is Incoming = False }
  DirectionNames: array[Boolean] of string = ('출금·카드 사용', '입금');

function SourceNames: TArray<string>;
begin
  Result := nil;
  for var Caption in SourceKindNames do
    Result := Result + [Caption];
  { at AnySource }
  Result := Result + ['모두'];
end;

procedure EditRules(AStore: TLedgerStore; ALedgerId: Int64);
begin
  var Window := TRuleWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    { a rule may lead to an account that is hidden now }
    Window.FTreatments := Treatments(AStore, True);
    FillCombo(Window.WholeCombo, WholeNames, 0);
    FillCombo(Window.SourceCombo, SourceNames, AnySource);
    FillCombo(Window.DirectionCombo, DirectionNames, 0);
    FillCombo(Window.TreatmentCombo, TreatmentNames(Window.FTreatments), 0);
    FillCombo(Window.VatCombo, VatChoiceNames, 0);
    Window.FillRules(0);
    Window.ShowModal;
  finally
    Window.Free;
  end;
end;

procedure TRuleWindow.FillRules(ASelect: Int64);
begin
  FRules := RulesOf(FStore, FLedgerId);
  var Kinds := SourceNames;
  var Sheet := Default(TSheet);
  Sheet.AddColumn('이름', 34);
  Sheet.AddColumn('비교', 26);
  Sheet.AddColumn('결제수단', 20);
  Sheet.AddColumn('방향', 24);
  Sheet.AddColumn('처리', 36);
  var Selected := 0;
  for var I := 0 to High(FRules) do
  begin
    Sheet.AddRow([FRules[I].Pattern, WholeNames[FRules[I].Whole], Kinds[FRules[I].SourceKind], DirectionNames[FRules[I].Incoming],
      DecisionText(FRules[I].Decision)]);
    if FRules[I].Id = ASelect then
      Selected := I;
  end;
  FFilling := True;
  try
    ShowSheet(RuleGrid, Sheet);
    if Length(FRules) > 0 then
      RuleGrid.Row := Selected;
  finally
    FFilling := False;
  end;
  if Length(FRules) > 0 then
    LoadRule(FRules[Selected])
  else
    NewClick(nil);
end;

procedure TRuleWindow.LoadRule(const ARule: TRule);
begin
  FRule := ARule;
  PatternEdit.Text := ARule.Pattern;
  WholeCombo.ItemIndex := Ord(ARule.Whole);
  SourceCombo.ItemIndex := ARule.SourceKind;
  DirectionCombo.ItemIndex := Ord(ARule.Incoming);
  VatCombo.ItemIndex := Ord(ARule.Decision.Vat);
  PartnerEdit.Text := ARule.Decision.PartnerName;
  for var I := 0 to High(FTreatments) do
    if (FTreatments[I].Excluded = ARule.Decision.Excluded) and (FTreatments[I].AccountCode = ARule.Decision.AccountCode) and
      (FTreatments[I].SubId = ARule.Decision.SubId) and
      (FTreatments[I].Reason = ARule.Decision.Reason) then
      TreatmentCombo.ItemIndex := I;
  TreatmentChange(nil);
  DeleteButton.Enabled := ARule.Id <> 0;
end;

{ what is left out has no tax and no partner }
procedure TRuleWindow.TreatmentChange(Sender: TObject);
begin
  var Booked := (TreatmentCombo.ItemIndex >= 0) and not FTreatments[TreatmentCombo.ItemIndex].Excluded;
  VatCombo.Enabled := Booked;
  PartnerEdit.Enabled := Booked;
end;

procedure TRuleWindow.SelectionChanged(Sender: TObject);
begin
  if not FFilling and (RuleGrid.Row >= 0) and (RuleGrid.Row <= High(FRules)) then
    LoadRule(FRules[RuleGrid.Row]);
end;

procedure TRuleWindow.NewClick(Sender: TObject);
begin
  var Rule := Default(TRule);
  Rule.LedgerId := FLedgerId;
  Rule.SourceKind := AnySource;
  Rule.Decision.Kind := ekExpense;
  Rule.Decision.AccountCode := 'other_expense';
  LoadRule(Rule);
  if Sender <> nil then
    PatternEdit.SetFocus;
end;

procedure TRuleWindow.DeleteClick(Sender: TObject);
begin
  if (FRule.Id <> 0) and Confirm('"' + FRule.Pattern + '" 규칙을 지울까요?') and Guarded(procedure
    begin
      DeleteRule(FStore, FRule.Id);
    end) then
    FillRules(0);
end;

procedure TRuleWindow.SaveClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      Apply;
    end) then
    FillRules(FRule.Id);
end;

procedure TRuleWindow.Apply;
begin
  var Rule := FRule;
  Rule.Pattern := PatternEdit.Text;
  Rule.Whole := WholeCombo.ItemIndex = 1;
  Rule.SourceKind := SourceCombo.ItemIndex;
  Rule.Incoming := DirectionCombo.ItemIndex = 1;
  Rule.Decision := FTreatments[TreatmentCombo.ItemIndex];
  if not Rule.Decision.Excluded then
  begin
    Rule.Decision.Vat := TVatChoice(VatCombo.ItemIndex);
    Rule.Decision.PartnerName := Trim(PartnerEdit.Text);
  end;
  SaveRule(FStore, Rule);
  FRule := Rule;
end;

end.
