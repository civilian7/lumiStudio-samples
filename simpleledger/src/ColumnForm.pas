unit ColumnForm;

{ Which column of a file is what, when its headings do not tell or tell it wrong. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.ComboBox,
  Vcl.Panel,
  Vcl.Grid,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Statements,
  Ledger.Dialogs;
{$ENDREGION}

type
  TColumnWindow = class(TLedgerDialog)
  published
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    HeadingComboLabel: TLabel;
    HeadingCombo: TComboBox;
    FieldLabel1: TLabel;
    FieldCombo1: TComboBox;
    FieldLabel2: TLabel;
    FieldCombo2: TComboBox;
    FieldLabel3: TLabel;
    FieldCombo3: TComboBox;
    FieldLabel4: TLabel;
    FieldCombo4: TComboBox;
    FieldLabel5: TLabel;
    FieldCombo5: TComboBox;
    FieldLabel6: TLabel;
    FieldCombo6: TComboBox;
    FieldLabel7: TLabel;
    FieldCombo7: TComboBox;
    FieldLabel8: TLabel;
    FieldCombo8: TComboBox;
    FieldLabel9: TLabel;
    FieldCombo9: TComboBox;
    FieldLabel10: TLabel;
    FieldCombo10: TComboBox;
    TableGrid: TGrid;
    ResultLabel: TLabel;
    OkButton: TButton;
    CancelButton: TButton;
    procedure KindChange(Sender: TObject);
    procedure FieldChange(Sender: TObject);
  private
    FCells: TCells;
    FLayout: TLayout;
    { what each combo is for }
    FFields: TArray<TField>;
    FFilling: Boolean;
    procedure Load;
    procedure ShowLayout;
    procedure ShowResult;
  protected
    procedure Apply; override;
  end;

{ False when the user gave up }
function PlaceColumns(const ACells: TCells; var ALayout: TLayout): Boolean;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.RegularExpressions,
  Vcl.Themes;
{$ENDREGION}

{$R *.form}

const
  { the headings are among these }
  ShownRows = 60;
  BankCaptions: array[TField] of string = ('거래일자', '거래시간', '출금액', '입금액', '거래금액', '잔액', '상대', '거래 종류', '', '', '', '',
    '', '');
  CardCaptions: array[TField] of string = ('이용일자', '이용시간', '', '', '이용금액', '', '가맹점', '', '카드번호', '해외 금액', '취소 금액',
    '사업자번호', '부가세', '승인번호');

function PlaceColumns(const ACells: TCells; var ALayout: TLayout): Boolean;
begin
  var Window := TColumnWindow.Create(nil);
  try
    Window.FCells := ACells;
    Window.FLayout := ALayout;
    Window.Load;
    Result := Window.ShowModal = mrOk;
    if Result then
      ALayout := Window.FLayout;
  finally
    Window.Free;
  end;
end;

{ A, B, ... Z, AA: as Excel names them }
function ColumnLetter(AColumn: Integer): string;
begin
  Result := (if AColumn >= 26 then Chr(Ord('A') + AColumn div 26 - 1) else '') + Chr(Ord('A') + AColumn mod 26);
end;

{ most of what is shown is an amount; a day or the number of a business is not one }
function HoldsAmounts(const ACells: TCells; AColumn: Integer): Boolean;
begin
  var Amounts := 0;
  var Others := 0;
  for var I := 0 to Min(High(ACells), ShownRows - 1) do
  begin
    var Text := if AColumn <= High(ACells[I]) then Trim(ACells[I][AColumn]) else '';
    if Text <> '' then
      if TRegEx.IsMatch(Text, '^[-+△]?(\d{1,3}(,\d{3})+|(?!20\d{6}$)\d{1,9})(\.0+)?원?$') then
        Inc(Amounts)
      else
        Inc(Others);
  end;
  Result := Amounts > Others;
end;

procedure TColumnWindow.Load;
begin
  var ColumnCount := 0;
  for var Row in FCells do
    ColumnCount := Max(ColumnCount, Length(Row));
  ColumnCount := Min(ColumnCount, 100);

  var Sheet := Default(TSheet);
  Sheet.AddColumn('줄', 10, caRight);
  for var I := 0 to ColumnCount - 1 do
    Sheet.AddColumn(ColumnLetter(I), 28, if HoldsAmounts(FCells, I) then caRight else caLeft);
  var RowNames: TArray<string> := ['없음'];
  for var I := 0 to Min(High(FCells), ShownRows - 1) do
  begin
    var Texts: TArray<string> := [IntToStr(I + 1)];
    for var J := 0 to ColumnCount - 1 do
      Texts := Texts + [if J <= High(FCells[I]) then FCells[I][J].Replace(#10, ' ') else ''];
    Sheet.AddRow(Texts);
    RowNames := RowNames + [IntToStr(I + 1) + '번째 줄'];
  end;
  ShowSheet(TableGrid, Sheet);

  FFilling := True;
  FillCombo(KindCombo, ['은행 거래내역', '카드 이용내역'], Ord(FLayout.OfCard));
  FillCombo(HeadingCombo, RowNames, if FLayout.HeadingRow < ShownRows then FLayout.HeadingRow + 1 else 0);
  FFilling := False;
  ShowLayout;
end;

procedure TColumnWindow.ShowLayout;
begin
  FFields := nil;
  for var Field := Low(TField) to High(TField) do
    if Field in (if FLayout.OfCard then CardFields else BankFields) then
      FFields := FFields + [Field];

  var Names: TArray<string> := ['없음'];
  for var I := 1 to TableGrid.Columns.Count - 1 do
  begin
    var Heading := '';
    if (FLayout.HeadingRow >= 0) and (I - 1 <= High(FCells[FLayout.HeadingRow])) then
      Heading := FCells[FLayout.HeadingRow][I - 1].Replace(#10, ' ');
    Names := Names + [Trim(ColumnLetter(I - 1) + '  ' + Heading)];
  end;

  var Labels: TArray<TLabel> := [FieldLabel1, FieldLabel2, FieldLabel3, FieldLabel4, FieldLabel5, FieldLabel6, FieldLabel7,
    FieldLabel8, FieldLabel9, FieldLabel10];
  var Combos: TArray<TComboBox> := [FieldCombo1, FieldCombo2, FieldCombo3, FieldCombo4, FieldCombo5, FieldCombo6, FieldCombo7,
    FieldCombo8, FieldCombo9, FieldCombo10];
  FFilling := True;
  try
    for var I := 0 to High(Combos) do
    begin
      var Used := I <= High(FFields);
      Labels[I].Visible := Used;
      Combos[I].Visible := Used;
      if not Used then
        Continue;
      Labels[I].Caption := if FLayout.OfCard then CardCaptions[FFields[I]] else BankCaptions[FFields[I]];
      FillCombo(Combos[I], Names, Min(FLayout.Columns[FFields[I]] + 1, High(Names)));
    end;
  finally
    FFilling := False;
  end;
  if FLayout.HeadingRow >= 0 then
    TableGrid.Row := FLayout.HeadingRow;
  ShowResult;
end;

procedure TColumnWindow.ShowResult;
begin
  var Count := 0;
  try
    var Statement := StatementWith(FCells, FLayout);
    Count := Length(Statement.Lines);
    ResultLabel.Caption := '거래 ' + IntToStr(Count) + '건, 거래가 아닌 줄 ' + IntToStr(Statement.LeftOut) + '줄';
  except
    on E: ELedgerError do
      ResultLabel.Caption := E.Message;
  end;
  ResultLabel.TextColor := Theme(if Count > 0 then 'text.secondary' else 'status.danger');
  OkButton.Enabled := Count > 0;
end;

{ other headings: what they tell }
procedure TColumnWindow.KindChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  FLayout := LayoutOf(FCells, HeadingCombo.ItemIndex - 1, KindCombo.ItemIndex = 1);
  ShowLayout;
end;

procedure TColumnWindow.FieldChange(Sender: TObject);
begin
  if FFilling then
    Exit;
  var Combos: TArray<TComboBox> := [FieldCombo1, FieldCombo2, FieldCombo3, FieldCombo4, FieldCombo5, FieldCombo6, FieldCombo7,
    FieldCombo8, FieldCombo9, FieldCombo10];
  for var I := 0 to High(FFields) do
    FLayout.Columns[FFields[I]] := Combos[I].ItemIndex - 1;
  ShowResult;
end;

procedure TColumnWindow.Apply;
begin
  StatementWith(FCells, FLayout);
end;

end.
