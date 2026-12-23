unit BusinessForm;

{ A place of business and one of its books: letting and other business are kept apart. }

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
  TBusinessWindow = class(TLedgerDialog)
  published
    BusinessGroup: TLabel;
    BusinessComboLabel: TLabel;
    BusinessCombo: TComboBox;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    RegNoEditLabel: TLabel;
    RegNoEdit: TEdit;
    AddressEditLabel: TLabel;
    AddressEdit: TEdit;
    OpenedPickerLabel: TLabel;
    OpenedPicker: TDateTimePicker;
    ClosedPickerLabel: TLabel;
    ClosedPicker: TDateTimePicker;
    VatComboLabel: TLabel;
    VatCombo: TComboBox;
    VatFromPickerLabel: TLabel;
    VatFromPicker: TDateTimePicker;
    SmallCheck: TCheckBox;
    LedgerGroup: TLabel;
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
    OkButton: TButton;
    CancelButton: TButton;
    procedure BusinessChange(Sender: TObject);
    procedure CodeChange(Sender: TObject);
    procedure FindClick(Sender: TObject);
  private
    FFilling: Boolean;
    FStore: TLedgerStore;
    FLedger: TLedger;
    { behind the items of the combo after the first, which is a new one }
    FBusinesses: TArray<TBusiness>;
  protected
    procedure Apply; override;
  end;

{ ALedger.Id 0 is a new book }
function EditBusiness(AStore: TLedgerStore; var ALedger: TLedger): Boolean;

implementation

{$REGION 'uses'}
uses
  Ledger.Industries,
  IndustryForm;
{$ENDREGION}

{$R *.form}

function EditBusiness(AStore: TLedgerStore; var ALedger: TLedger): Boolean;
begin
  var Window := TBusinessWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedger := ALedger;
    Window.FBusinesses := AStore.Businesses;

    var Selected := 0;
    var Names: TArray<string> := ['새 사업장'];
    for var Business in Window.FBusinesses do
    begin
      Names := Names + [Business.TradeName];
      if Business.Id = ALedger.BusinessId then
        Selected := High(Names);
    end;
    FillCombo(Window.BusinessCombo, Names, Selected);
    Window.BusinessCombo.Enabled := ALedger.Id = 0;
    FillCombo(Window.IncomeCombo, ['사업소득 (40)', '부동산임대 (30)'], if ALedger.IncomeType = 30 then 1 else 0);
    Window.IncomeCombo.Enabled := ALedger.Id = 0;
    FillCombo(Window.ScaleCombo, ScaleGroupNames, Ord(ALedger.ScaleGroup));
    Window.IndustryEdit.Text := ALedger.Industry;
    Window.FFilling := True;
    Window.CodeEdit.Text := ALedger.IndustryCode;
    Window.FFilling := False;
    Window.ProfessionalCheck.Checked := ALedger.Professional;
    Window.BusinessChange(nil);

    Result := Window.ShowModal = mrOk;
    if Result then
      ALedger := Window.FLedger;
  finally
    Window.Free;
  end;
end;

procedure TBusinessWindow.BusinessChange(Sender: TObject);
begin
  var Business := Default(TBusiness);
  Business.SmallBusiness := True;
  if BusinessCombo.ItemIndex > 0 then
    Business := FBusinesses[BusinessCombo.ItemIndex - 1];
  NameEdit.Text := Business.TradeName;
  RegNoEdit.Text := RegNoText(Business.RegNo);
  AddressEdit.Text := Business.Address;
  ShowDay(OpenedPicker, Business.OpenedOn);
  ShowDay(ClosedPicker, Business.ClosedOn);
  SmallCheck.Checked := Business.SmallBusiness;
  FillCombo(VatCombo, VatTypeNames, Ord(Business.VatType));
  { a new business has its type from the start }
  ShowDay(VatFromPicker, '');
  VatFromPicker.Enabled := Business.Id <> 0;
end;

{ a code tells the name of the industry and the limit; either can still be changed }
procedure TBusinessWindow.CodeChange(Sender: TObject);
begin
  if FFilling or not FindIndustry(CodeEdit.Text, var Industry) then
    Exit;
  IndustryEdit.Text := Industry.Caption;
  ScaleCombo.ItemIndex := Ord(Industry.ScaleGroup);
end;

procedure TBusinessWindow.FindClick(Sender: TObject);
begin
  if not PickIndustry(CodeEdit.Text, var Industry) then
    Exit;
  FFilling := True;
  CodeEdit.Text := Industry.Code;
  FFilling := False;
  CodeChange(nil);
end;

procedure TBusinessWindow.Apply;
begin
  var Business := Default(TBusiness);
  if BusinessCombo.ItemIndex > 0 then
    Business := FBusinesses[BusinessCombo.ItemIndex - 1];
  var VatBefore := Business.VatType;
  Business.TradeName := NameEdit.Text;
  Business.RegNo := RegNoEdit.Text;
  Business.Address := AddressEdit.Text;
  Business.OpenedOn := ShownDay(OpenedPicker);
  Business.ClosedOn := ShownDay(ClosedPicker);
  Business.SmallBusiness := SmallCheck.Checked;
  Business.VatType := TVatType(VatCombo.ItemIndex);

  var Ledger := FLedger;
  Ledger.IncomeType := if IncomeCombo.ItemIndex = 1 then 30 else 40;
  Ledger.Industry := IndustryEdit.Text;
  Ledger.IndustryCode := CodeEdit.Text;
  Ledger.ScaleGroup := TScaleGroup(ScaleCombo.ItemIndex);
  Ledger.Professional := ProfessionalCheck.Checked;

  var VatFrom := ShownDay(VatFromPicker);
  FStore.Atomic(procedure
    begin
      var IsNew := Business.Id = 0;
      FStore.SaveBusiness(Business);
      if not IsNew and (Business.VatType <> VatBefore) then
      begin
        if VatFrom.Trim = '' then
          raise ELedgerError.Create('바뀐 과세유형을 적용하는 날을 적으십시오.');
        FStore.ChangeVatType(Business.Id, VatFrom, Business.VatType);
      end;
      Ledger.BusinessId := Business.Id;
      FStore.SaveLedger(Ledger);
    end);
  FLedger := Ledger;
end;

end.
