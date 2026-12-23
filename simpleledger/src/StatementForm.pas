unit StatementForm;

{ A file of dealings from a bank or a card company: which account or card it is of, and what is new in it, before it is taken
  in. }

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
  Vcl.Panel,
  Vcl.Grid,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Statements,
  Ledger.Inbox,
  Ledger.Dialogs;
{$ENDREGION}

type
  TStatementWindow = class(TLedgerDialog)
  published
    AccountComboLabel: TLabel;
    AccountCombo: TComboBox;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    PersonalCheck: TCheckBox;
    SumLabel: TLabel;
    WarningLabel: TLabel;
    PreviewGrid: TGrid;
    OkButton: TButton;
    CancelButton: TButton;
    ColumnsButton: TButton;
    procedure AccountChange(Sender: TObject);
    procedure ColumnsClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FFileName: string;
    FCells: TCells;
    FLayout: TLayout;
    FStatement: TStatement;
    { each line of a card company has the number of its card: the combo has the companies, not the cards }
    FByNumber: Boolean;
    { those of the combo; a new one comes after them }
    FAccounts: TArray<TPaymentSource>;
    procedure ReadLines;
    procedure Load;
    procedure ShowLines;
    { Id 0 a new one; of the lines that do not name their card }
    function Account: TPaymentSource;
  protected
    procedure Apply; override;
  end;

{ True when something was received }
function TakeStatement(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): Boolean;

implementation

{$REGION 'uses'}
uses
  Vcl.Themes,
  Ledger.Messages,
  ColumnForm;
{$ENDREGION}

{$R *.form}

const
  OtherCompany = '그 밖';

function TakeStatement(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): Boolean;
begin
  var Cells: TCells;
  if not Guarded(procedure
    begin
      Cells := ReadTable(AFileName);
    end) then
    Exit(False);
  if not LayoutFor(AStore, Cells, var Layout) then
  begin
    if not PlaceColumns(Cells, Layout) then
      Exit(False);
    KeepLayout(AStore, Cells, Layout);
  end;

  var Window := TStatementWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    Window.FFileName := AFileName;
    Window.FCells := Cells;
    Window.FLayout := Layout;
    Result := Guarded(procedure
      begin
        Window.ReadLines;
        Window.Load;
      end) and (Window.ShowModal = mrOk);
  finally
    Window.Free;
  end;
end;

procedure TStatementWindow.ReadLines;
begin
  FStatement := StatementWith(FCells, FLayout);
  if Length(FStatement.Lines) = 0 then
    raise ELedgerError.Create('파일에 거래가 없습니다.');
  if FStatement.Issuer = '' then
    FStatement.Issuer := CardCompanyIn(ExtractFileName(FFileName));
end;

procedure TStatementWindow.Load;
begin
  WarningLabel.TextColor := Theme('status.danger');
  Caption := if FStatement.OfCard then '카드 이용내역 받기' else '은행 거래내역 받기';
  PersonalCheck.Caption := if FStatement.OfCard then '개인 카드' else '개인 계좌';
  FAccounts := nil;
  for var Source in SourcesOf(FStore, FLedgerId) do
    if (Source.Kind = skAccount) <> FStatement.OfCard then
      FAccounts := FAccounts + [Source];

  FByNumber := FStatement.OfCard;
  for var Line in FStatement.Lines do
    FByNumber := FByNumber and (Line.CardNo <> '');
  NameEditLabel.Visible := not FByNumber;
  NameEdit.Visible := not FByNumber;

  var Names: TArray<string> := nil;
  var Selected := -1;
  if FByNumber then
  begin
    AccountComboLabel.Caption := '카드사';
    Names := CardCompanies + [OtherCompany];
    { a card that is known has its company }
    var Company := FStatement.Issuer;
    for var Source in FAccounts do
      if (Company = '') and TailsAgree(Source.Tail, FStatement.Lines[0].CardNo) then
        Company := Source.Issuer;
    for var I := 0 to High(Names) do
      if Names[I] = Company then
        Selected := I;
  end
  else
  begin
    AccountComboLabel.Caption := if FStatement.OfCard then '카드' else '계좌';
    var Known := AccountEnding(FStore, FLedgerId, FStatement.AccountNo);
    for var I := 0 to High(FAccounts) do
    begin
      Names := Names + [FAccounts[I].SourceName];
      if (FAccounts[I].Id = Known.Id) or FStatement.OfCard and (FStatement.Issuer <> '') and
        (FAccounts[I].Issuer = FStatement.Issuer) then
        Selected := I;
    end;
    { a file that does not say is of the only one there is }
    if (Selected < 0) and (FStatement.AccountNo = '') and (FStatement.Issuer = '') and (Length(FAccounts) = 1) then
      Selected := 0;
    if Selected < 0 then
      Selected := Length(FAccounts);
    Names := Names + [if FStatement.OfCard then '새 카드' else '새 계좌'];
  end;
  FillCombo(AccountCombo, Names, Selected);
  ShowLines;
  AccountChange(nil);
end;

procedure TStatementWindow.ShowLines;
begin
  var Sheet := Default(TSheet);
  Sheet.AddColumn('일자', 22, caCenter);
  Sheet.AddColumn('시각', 13, caCenter);
  if FStatement.OfCard then
  begin
    Sheet.AddColumn('카드', 14, caCenter);
    Sheet.AddColumn('가맹점', 48);
    Sheet.AddColumn('금액', 24, caRight);
    Sheet.AddColumn('부가세', 20, caRight);
    Sheet.AddColumn('알림', 27);
    for var Line in FStatement.Lines do
      Sheet.AddRow([Line.UsedOn, Copy(Line.UsedAt, 1, 5), Line.CardNo, Line.Counterpart,
        WonOrBlank(if Line.Cancelled then -Line.MoneyOut else Line.MoneyOut), if Line.Vat = Unknown then '' else Won(Line.Vat),
        Trim((if Line.Cancelled then '취소 ' else '') + (if Line.ForeignSum <> '' then '해외 ' + Line.ForeignSum else ''))]);
  end
  else
  begin
    Sheet.AddColumn('상대', 38);
    Sheet.AddColumn('입금', 24, caRight);
    Sheet.AddColumn('출금', 24, caRight);
    Sheet.AddColumn('잔액', 26, caRight);
    Sheet.AddColumn('알림', 21);
    for var Line in FStatement.Lines do
      Sheet.AddRow([Line.UsedOn, Copy(Line.UsedAt, 1, 5), Line.Counterpart, WonOrBlank(Line.MoneyIn), WonOrBlank(Line.MoneyOut),
        if FStatement.HasBalance then Won(Line.Balance) else '', if Line.Broken then '잔액 확인' else '']);
  end;
  ShowSheet(PreviewGrid, Sheet);
end;

function TStatementWindow.Account: TPaymentSource;
begin
  if not FByNumber and (AccountCombo.ItemIndex >= 0) and (AccountCombo.ItemIndex <= High(FAccounts)) then
    Exit(FAccounts[AccountCombo.ItemIndex]);
  Result := Default(TPaymentSource);
  Result.LedgerId := FLedgerId;
  Result.Kind := if FStatement.OfCard then skCreditCard else skAccount;
  if FByNumber then
    Result.Issuer := if AccountCombo.Text = OtherCompany then '' else AccountCombo.Text
  else
    Result.Issuer := FStatement.Issuer;
end;

procedure TStatementWindow.AccountChange(Sender: TObject);
begin
  if FStore = nil then
    Exit;
  var Source := Account;
  var Ending := Copy(FStatement.AccountNo, Length(FStatement.AccountNo) - 3, 4);
  if not FByNumber then
  begin
    NameEdit.Text := if Source.Id <> 0 then Source.SourceName
      else if FStatement.OfCard then (if Source.Issuer = '' then '카드' else Source.Issuer) else Trim('계좌 ' + Ending);
    PersonalCheck.Checked := Source.Personal;
    NameEdit.Enabled := Source.Id = 0;
    PersonalCheck.Enabled := Source.Id = 0;
  end;

  var Total := Length(FStatement.Lines);
  var Known := KnownLines(FStore, Source, FStatement);
  SumLabel.Caption := FStatement.Lines[0].UsedOn + ' ~ ' + FStatement.Lines[Total - 1].UsedOn + '    새 내역 ' +
    IntToStr(Total - Known) + '건, 이미 받음 ' + IntToStr(Known) + '건, 거래가 아닌 줄 ' + IntToStr(FStatement.LeftOut) + '줄';
  var Warnings: TArray<string> := nil;
  if AccountCombo.ItemIndex < 0 then
    Warnings := Warnings + ['카드사를 고르십시오.'];
  if FStatement.BrokenCount > 0 then
    Warnings := Warnings + ['잔액이 이어지지 않는 줄이 ' + IntToStr(FStatement.BrokenCount) + '개 있습니다.'];
  if HasGapBefore(FStore, Source.Id, FStatement) then
    Warnings := Warnings + ['지난번에 받은 내역과 잔액이 이어지지 않습니다. 빠진 기간이 있는지 확인하십시오.'];
  WarningLabel.Caption := string.Join(' ', Warnings);
  OkButton.Enabled := (Known < Total) and (AccountCombo.ItemIndex >= 0);
end;

procedure TStatementWindow.ColumnsClick(Sender: TObject);
begin
  var Layout := FLayout;
  if not PlaceColumns(FCells, Layout) then
    Exit;
  FLayout := Layout;
  KeepLayout(FStore, FCells, FLayout);
  ReadLines;
  Load;
end;

procedure TStatementWindow.Apply;
begin
  var Source := Account;
  if Source.Id = 0 then
  begin
    if not FByNumber then
      Source.SourceName := NameEdit.Text;
    Source.Personal := PersonalCheck.Checked;
  end;
  { the next file finds its account by it }
  var Changed := (Source.Tail = '') and (FStatement.AccountNo <> '') and not FStatement.OfCard;
  if Changed then
    Source.Tail := Copy(FStatement.AccountNo, Length(FStatement.AccountNo) - 3, 4);
  FStore.Atomic(procedure
    begin
      { the cards of a list are saved as its lines name them }
      if (Changed or (Source.Id = 0)) and not FByNumber then
        SaveSource(FStore, Source);
      AddStatement(FStore, Source, FStatement);
    end);
end;

end.
