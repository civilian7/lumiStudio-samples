unit BindForm;

{ Several books and tables printed or saved at once, with a cover and boxes for signatures. }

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
  Vcl.CheckGroup,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs,
  Ledger.Printing;
{$ENDREGION}

type
  TBindWindow = class(TLedgerDialog)
  published
    PeriodComboLabel: TLabel;
    PeriodCombo: TComboBox;
    DirectionComboLabel: TLabel;
    DirectionCombo: TComboBox;
    SheetGroup: TCheckGroup;
    CoverCheck: TCheckBox;
    TitleEdit: TEdit;
    SignCheck: TCheckBox;
    SignersEdit: TEdit;
    NumberComboLabel: TLabel;
    NumberCombo: TComboBox;
    PreviewButton: TButton;
    PdfButton: TButton;
    ExcelButton: TButton;
    CloseButton: TButton;
    procedure CoverCheckClick(Sender: TObject);
    procedure SignCheckClick(Sender: TObject);
    procedure PreviewClick(Sender: TObject);
    procedure PdfClick(Sender: TObject);
    procedure ExcelClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FYear: Integer;
    function Sheets: TArray<TSheet>;
    function Binding: TBinding;
    procedure Load;
    procedure Keep;
    function ChooseFile(const AExtension, AFilter: string; out AFileName: string): Boolean;
  protected
    procedure Apply; override;
  end;

procedure BindSheets(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer);

implementation

{$REGION 'uses'}
uses
  Vcl.Base.Forms,
  Vcl.Dialogs,
  Ledger.Reports,
  Ledger.Books,
  Ledger.Exchange;
{$ENDREGION}

{$R *.form}

type
  TBoundSheet = (bsBook, bsProfit, bsYears, bsPeriods, bsVat, bsPartners, bsAccountBooks, bsPartnerBooks, bsNoEvidence, bsAssets,
    bsIncomeForm, bsExpenseForm, bsDecliningForm, bsStraightForm, bsSummaryForm);

const
  SheetNames: array[TBoundSheet] of string = ('간편장부', '월별 손익표', '작년 대비표', '유형별·기간별 집계표', '부가가치세 집계표',
    '거래처별 집계표', '계정별 원장', '거래처별 원장', '법정 지출증빙이 없는 거래', '사업용 자산', '간편장부소득금액계산서',
    '총수입금액 및 필요경비명세서', '감가상각비 조정명세서 (정률법)', '감가상각비 조정명세서 (정액법)', '감가상각비 조정명세서 합계표');
  Setting = 'binding.';

procedure BindSheets(AStore: TLedgerStore; ALedgerId: Int64; AYear: Integer);
begin
  var Window := autofree TBindWindow.Create(nil);
  Window.FStore := AStore;
  Window.FLedgerId := ALedgerId;
  Window.FYear := AYear;
  Window.Load;
  Window.ShowModal;
  Window.Keep;
end;

procedure TBindWindow.Load;
begin
  FillCombo(PeriodCombo, PeriodNames, 0);
  var Config := Application.Config;
  FillCombo(DirectionCombo, ['세로', '가로'], Config.ReadInteger(Setting + 'landscape', 1));
  FillCombo(NumberCombo, NumberingNames, Config.ReadInteger(Setting + 'numbering', 0));
  var Chosen := ',' + Config.ReadString(Setting + 'sheets', '0,1,3,4') + ',';
  for var Kind := Low(TBoundSheet) to High(TBoundSheet) do
  begin
    SheetGroup.Items.Add(SheetNames[Kind]);
    SheetGroup.Checked[Ord(Kind)] := Pos(',' + IntToStr(Ord(Kind)) + ',', Chosen) > 0;
  end;
  TitleEdit.Text := IntToStr(FYear) + '년 장부';
  CoverCheck.Checked := Config.ReadBool(Setting + 'cover', True);
  SignCheck.Checked := Config.ReadBool(Setting + 'signed', False);
  SignersEdit.Text := Config.ReadString(Setting + 'signers', '담당, 대표');
  CoverCheckClick(nil);
  SignCheckClick(nil);
end;

procedure TBindWindow.Keep;
begin
  var Config := Application.Config;
  Config.WriteInteger(Setting + 'landscape', DirectionCombo.ItemIndex);
  Config.WriteInteger(Setting + 'numbering', NumberCombo.ItemIndex);
  var Chosen := '';
  for var I := 0 to SheetGroup.Items.Count - 1 do
    if SheetGroup.Checked[I] then
      Chosen := Chosen + (if Chosen = '' then '' else ',') + IntToStr(I);
  Config.WriteString(Setting + 'sheets', Chosen);
  Config.WriteBool(Setting + 'cover', CoverCheck.Checked);
  Config.WriteBool(Setting + 'signed', SignCheck.Checked);
  Config.WriteString(Setting + 'signers', SignersEdit.Text);
end;

procedure TBindWindow.CoverCheckClick(Sender: TObject);
begin
  TitleEdit.Enabled := CoverCheck.Checked;
end;

procedure TBindWindow.SignCheckClick(Sender: TObject);
begin
  SignersEdit.Enabled := SignCheck.Checked;
end;

{ those that have something in them }
function TBindWindow.Sheets: TArray<TSheet>;
begin
  Result := nil;
  PeriodDays(FYear, PeriodCombo.ItemIndex, var First, var Last);
  for var Kind := Low(TBoundSheet) to High(TBoundSheet) do
  begin
    if not SheetGroup.Checked[Ord(Kind)] then
      Continue;
    var Sheet := Default(TSheet);
    case Kind of
      bsBook: Sheet := LedgerSheet(FStore, FLedgerId, First, Last);
      bsProfit: Sheet := ProfitByMonth(FStore, FLedgerId, FYear);
      bsYears: Sheet := YearComparison(FStore, FLedgerId, FYear, DayText(Date));
      bsPeriods: Sheet := PeriodSheet(FStore, FLedgerId, FYear);
      bsVat: Sheet := VatSheet(FStore, FLedgerId, FYear);
      bsPartners: Sheet := PartnerTotals(FStore, FLedgerId, First, Last);
      bsAccountBooks:
        for var Account in Accounts do
          if FStore.Number('SELECT COUNT(*) FROM entry WHERE ledger_id = :ledger AND account_code = :account ' +
            'AND entry_date BETWEEN :first AND :last', ['ledger', FLedgerId, 'account', Account.Code, 'first', First,
            'last', Last]) > 0 then
            Result := Result + [AccountBook(FStore, FLedgerId, First, Last, Account.Code)];
      bsPartnerBooks:
        for var PartnerName in PartnerNames(FStore, FLedgerId, First, Last) do
          Result := Result + [PartnerBook(FStore, FLedgerId, First, Last, PartnerName)];
      bsNoEvidence: Sheet := ReceiptSheet(FStore, FLedgerId, FYear);
      bsAssets: Sheet := AssetSheet(FStore, FLedgerId, FYear);
      bsIncomeForm: Sheet := IncomeStatementSheet(FStore, FYear);
      bsExpenseForm: Sheet := ExpenseStatementSheet(FStore, FYear);
      bsDecliningForm: Sheet := DepreciationSheet(FStore, FLedgerId, FYear, dmDecliningBalance);
      bsStraightForm: Sheet := DepreciationSheet(FStore, FLedgerId, FYear, dmStraightLine);
      bsSummaryForm: Sheet := DepreciationSummarySheet(FStore, FLedgerId, FYear);
    end;
    if (Length(Sheet.Columns) > 0) and (Length(Sheet.Rows) > 0) then
      Result := Result + [Sheet];
  end;
  if Length(Result) = 0 then
    raise ELedgerError.Create('고른 것 가운데 내용이 있는 장부나 표가 없습니다.');
end;

function TBindWindow.Binding: TBinding;
begin
  Result := Default(TBinding);
  Result.Title := if Trim(TitleEdit.Text) = '' then IntToStr(FYear) + '년 장부' else Trim(TitleEdit.Text);
  Result.HasCover := CoverCheck.Checked;
  PeriodDays(FYear, PeriodCombo.ItemIndex, var First, var Last);
  Result.CoverLines := [FStore.LedgerOf(FLedgerId).Caption, First + ' ~ ' + Last];
  if SignCheck.Checked then
    for var Signer in SignersEdit.Text.Split([',']) do
      if (Trim(Signer) <> '') and (Length(Result.Signers) < 6) then
        Result.Signers := Result.Signers + [Trim(Signer)];
  Result.Numbering := TNumbering(NumberCombo.ItemIndex);
  Result.Landscape := DirectionCombo.ItemIndex = 1;
end;

procedure TBindWindow.PreviewClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      PreviewSheets(Sheets, Binding);
    end);
end;

function TBindWindow.ChooseFile(const AExtension, AFilter: string; out AFileName: string): Boolean;
begin
  var Dialog := autofree TSaveDialog.Create(nil);
  Dialog.Filter := AFilter;
  Dialog.DefaultExt := AExtension;
  Dialog.FileName := Binding.Title + '.' + AExtension;
  Dialog.Options := Dialog.Options + [ofOverwritePrompt];
  Result := Dialog.Execute;
  AFileName := Dialog.FileName;
end;

procedure TBindWindow.PdfClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      var Chosen := Sheets;
      if not ChooseFile('pdf', 'PDF|*.pdf', var FileName) then
        Exit;
      SavePdf(Chosen, Binding, FileName);
      ShowNote('저장했습니다: ' + FileName);
    end);
end;

procedure TBindWindow.ExcelClick(Sender: TObject);
begin
  Guarded(procedure
    begin
      var Chosen := Sheets;
      if not ChooseFile('xlsx', 'Excel 통합 문서|*.xlsx', var FileName) then
        Exit;
      try
        ExportSheets(Chosen, FileName);
      except
        on E: EStreamError do
          raise ELedgerError.Create('파일을 저장하지 못했습니다. ' + E.Message);
      end;
      ShowNote('저장했습니다: ' + FileName);
    end);
end;

{ each button does its own }
procedure TBindWindow.Apply;
begin
end;

end.
