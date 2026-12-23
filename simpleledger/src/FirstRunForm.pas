unit FirstRunForm;

{ The first place of business and its book, a step at a time: shown before the main window while the file has none. }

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
  Vcl.Buttons,
  Vcl.ButtonTypes,
  Vcl.Panel,
  Vcl.Base.Controls,
  Vcl.Wizard,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  TFirstRunWindow = class(TForm)
  published
    BusinessPanel: TPanel;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    OpenedPickerLabel: TLabel;
    OpenedPicker: TDateTimePicker;
    RegNoEditLabel: TLabel;
    RegNoEdit: TEdit;
    RegNoOptionLabel: TLabel;
    AddressEditLabel: TLabel;
    AddressEdit: TEdit;
    AddressOptionLabel: TLabel;
    VatPanel: TPanel;
    GeneralRadio: TRadioButton;
    SimpleRadio: TRadioButton;
    ExemptRadio: TRadioButton;
    SmallCheck: TCheckBox;
    IndustryPanel: TPanel;
    IncomeComboLabel: TLabel;
    IncomeCombo: TComboBox;
    CodeEditLabel: TLabel;
    CodeEdit: TEdit;
    FindButton: TButton;
    IndustryEditLabel: TLabel;
    IndustryEdit: TEdit;
    ScaleComboLabel: TLabel;
    ScaleCombo: TComboBox;
    ProfessionalCheck: TCheckBox;
    PinPanel: TPanel;
    OpenRadio: TRadioButton;
    PinRadio: TRadioButton;
    PinNoteLabel: TLabel;
    SummaryPanel: TPanel;
    NameCaption: TLabel;
    NameValue: TLabel;
    OpenedCaption: TLabel;
    OpenedValue: TLabel;
    RegNoCaption: TLabel;
    RegNoValue: TLabel;
    AddressCaption: TLabel;
    AddressValue: TLabel;
    VatCaption: TLabel;
    VatValue: TLabel;
    IncomeCaption: TLabel;
    IncomeValue: TLabel;
    IndustryCaption: TLabel;
    IndustryValue: TLabel;
    ScaleCaption: TLabel;
    ScaleValue: TLabel;
    PinCaption: TLabel;
    PinValue: TLabel;
    procedure WindowShow(Sender: TObject);
    procedure WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CodeChange(Sender: TObject);
    procedure FindClick(Sender: TObject);
    procedure PageChanging(ASender: TObject; AFromIndex, AToIndex: Integer; var AAllow: Boolean);
    procedure PageChanged(Sender: TObject);
    procedure WizardFinish(Sender: TObject);
    procedure WizardCancel(Sender: TObject);
  private
    FFilling: Boolean;
    Wizard: TWizard;
    BusinessPage: TWizardPage;
    VatPage: TWizardPage;
    IndustryPage: TWizardPage;
    PinPage: TWizardPage;
    SummaryPage: TWizardPage;
    FStore: TLedgerStore;
    { a panel of the form becomes a step }
    function AddStep(const ACaption: string; APanel: TPanel): TWizardPage;
    procedure BuildSteps;
    function EnteredBusiness: TBusiness;
    procedure FocusFirst;
    procedure ShowSummary;
    procedure Save;
  public
    destructor Destroy; override;
  end;

{ False when the user gave up: the file still has no book }
function StartFirstBook(AStore: TLedgerStore): Boolean;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  Winapi.Windows,
  Ledger.Industries,
  Ledger.Dialogs,
  IndustryForm,
  PinWindows;
{$ENDREGION}

{$R *.form}

function StartFirstBook(AStore: TLedgerStore): Boolean;
begin
  var Window := autofree TFirstRunWindow.Create(nil);
  Window.FStore := AStore;
  Window.BuildSteps;
  FillCombo(Window.IncomeCombo, ['사업소득 (40)', '부동산임대 (30)'], 0);
  FillCombo(Window.ScaleCombo, ScaleGroupNames, 0);
  Window.OpenedPicker.Clear;
  Window.PinPage.PageVisible := not AStore.IsProtected;
  Result := Window.ShowModal = mrOk;
  if Result and Window.PinRadio.Checked then
    EditPin(AStore);
end;

function TFirstRunWindow.AddStep(const ACaption: string; APanel: TPanel): TWizardPage;
begin
  Result := Wizard.AddPage(ACaption);
  APanel.Parent := Result;
end;

procedure TFirstRunWindow.BuildSteps;
begin
  Wizard := TWizard.Create(Self);
  Wizard.Name := 'Wizard';
  Wizard.Parent := Self;
  Wizard.Align := alClient;
  Wizard.ShowSteps := wsLeft;
  BusinessPage := AddStep('사업장', BusinessPanel);
  VatPage := AddStep('과세유형', VatPanel);
  IndustryPage := AddStep('업종', IndustryPanel);
  PinPage := AddStep('장부 보호', PinPanel);
  SummaryPage := AddStep('확인', SummaryPanel);
  Wizard.OnPageChanging := PageChanging;
  Wizard.OnPageChanged := PageChanged;
  Wizard.OnFinish := WizardFinish;
  Wizard.OnCancel := WizardCancel;
  KeyPreview := True;
  OnKeyDown := WindowKeyDown;
end;

{ before its steps, which the window owns: one that goes first makes TWizard look for those already gone }
destructor TFirstRunWindow.Destroy;
begin
  FreeAndNil(Wizard);
  inherited;
end;

procedure TFirstRunWindow.WindowShow(Sender: TObject);
begin
  Wizard.BtnFinish.Variant := bvPrimary;
  Wizard.BtnCancel.Cancel := True;
  FocusFirst;
end;

{ Enter goes on, except on a button, which it presses }
procedure TFirstRunWindow.WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key <> VK_RETURN) or (Shift <> []) or (ActiveControl is TButton) then
    Exit;
  Key := 0;
  Wizard.GoNext;
end;

procedure TFirstRunWindow.FocusFirst;
begin
  if Wizard.ActivePage = BusinessPage then
    ActiveControl := NameEdit
  else if Wizard.ActivePage = VatPage then
    ActiveControl := if SimpleRadio.Checked then SimpleRadio else if ExemptRadio.Checked then ExemptRadio else GeneralRadio
  else if Wizard.ActivePage = IndustryPage then
    ActiveControl := CodeEdit
  else if Wizard.ActivePage = PinPage then
    ActiveControl := if PinRadio.Checked then PinRadio else OpenRadio
  else
    ActiveControl := Wizard.BtnFinish;
end;

{ a code tells the name of the industry and the limit; either can still be changed }
procedure TFirstRunWindow.CodeChange(Sender: TObject);
begin
  if FFilling or not FindIndustry(CodeEdit.Text, var Industry) then
    Exit;
  IndustryEdit.Text := Industry.Caption;
  ScaleCombo.ItemIndex := Ord(Industry.ScaleGroup);
end;

procedure TFirstRunWindow.FindClick(Sender: TObject);
begin
  if not PickIndustry(CodeEdit.Text, var Industry) then
    Exit;
  FFilling := True;
  CodeEdit.Text := Industry.Code;
  FFilling := False;
  CodeChange(nil);
end;

function TFirstRunWindow.EnteredBusiness: TBusiness;
begin
  Result := Default(TBusiness);
  Result.TradeName := NameEdit.Text;
  Result.RegNo := RegNoEdit.Text;
  Result.Address := AddressEdit.Text;
  Result.OpenedOn := ShownDay(OpenedPicker);
  Result.SmallBusiness := SmallCheck.Checked;
  Result.VatType := if SimpleRadio.Checked then vtSimple else if ExemptRadio.Checked then vtExempt else vtGeneral;
end;

{ what is wrong is said in the step it is in }
procedure TFirstRunWindow.PageChanging(ASender: TObject; AFromIndex, AToIndex: Integer; var AAllow: Boolean);
begin
  if (AToIndex > AFromIndex) and (Wizard.Pages[AFromIndex] = BusinessPage) then
    AAllow := Guarded(procedure
      begin
        var Business := EnteredBusiness;
        CheckBusiness(Business);
      end);
end;

procedure TFirstRunWindow.PageChanged(Sender: TObject);
begin
  if Wizard.ActivePage = SummaryPage then
    ShowSummary;
  FocusFirst;
end;

procedure TFirstRunWindow.ShowSummary;
begin
  var Business := EnteredBusiness;
  CheckBusiness(Business);
  NameValue.Caption := Business.TradeName;
  OpenedValue.Caption := Business.OpenedOn;
  RegNoValue.Caption := RegNoText(Business.RegNo);
  AddressValue.Caption := Business.Address;
  VatValue.Caption := VatTypeNames[Business.VatType] + (if Business.SmallBusiness then ', 중소기업' else '');
  IncomeValue.Caption := IncomeCombo.Text;
  IndustryValue.Caption := Trim(CodeEdit.Text + ' ' + IndustryEdit.Text) +
    (if ProfessionalCheck.Checked then ' (전문직)' else '');
  ScaleValue.Caption := ScaleCombo.Text;
  PinValue.Caption := if FStore.IsProtected or PinRadio.Checked then 'PIN으로 보호' else '보호하지 않음';
end;

procedure TFirstRunWindow.Save;
begin
  var Business := EnteredBusiness;
  var Ledger := Default(TLedger);
  Ledger.IncomeType := if IncomeCombo.ItemIndex = 1 then 30 else 40;
  Ledger.Industry := IndustryEdit.Text;
  Ledger.IndustryCode := CodeEdit.Text;
  Ledger.ScaleGroup := TScaleGroup(ScaleCombo.ItemIndex);
  Ledger.Professional := ProfessionalCheck.Checked;
  FStore.Atomic(procedure
    begin
      FStore.SaveBusiness(Business);
      Ledger.BusinessId := Business.Id;
      FStore.SaveLedger(Ledger);
    end);
end;

procedure TFirstRunWindow.WizardFinish(Sender: TObject);
begin
  if Guarded(Save) then
    ModalResult := mrOk;
end;

procedure TFirstRunWindow.WizardCancel(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.
