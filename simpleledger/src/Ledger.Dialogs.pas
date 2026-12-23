unit Ledger.Dialogs;

{ What the windows have in common: the form of the dialogs, and reading and showing amounts, days and lists. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Edit,
  Vcl.DateTimePicker,
  Vcl.ComboBox,
  Vcl.Panel,
  Vcl.Grid,
  Ledger.Types;
{$ENDREGION}

type
  { the buttons are in a strip (Footer) at the bottom; OK saves, and what is wrong keeps the dialog open }
  TLedgerDialog = class(TForm)
  published
    Footer: TPanel;
    procedure OkClick(Sender: TObject);
    { an amount with its commas when the user leaves it }
    procedure AmountExit(Sender: TObject);
  protected
    procedure InitializeNewForm; override;
    procedure DoShow; override;
    procedure Apply; virtual; abstract;
  end;

procedure ShowProblem(const AText: string);
procedure ShowNote(const AText: string);
function Confirm(const AText: string): Boolean;
{ False when a rule of the ledger was broken, which it says }
function Guarded(const AWork: TProc): Boolean;

{ '' is AEmpty; ACaption names the field when it is no amount }
function AmountOf(AEdit: TEdit; const ACaption: string; AEmpty: Int64 = 0): Int64;
function AmountText(AAmount: Int64): string;

{ '' is an empty field }
procedure ShowDay(APicker: TDateTimePicker; const ADay: string);
function ShownDay(APicker: TDateTimePicker): string;

procedure FillCombo(ACombo: TComboBox; const ANames: array of string; ASelect: Integer);

{ the sheet in the grid: its columns, rows, sums in bold, reductions in red. AWithChecks: before them a column to check rows }
procedure ShowSheet(AGrid: TGrid; const ASheet: TSheet; AWithChecks: Boolean = False);

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  Vcl.Graphics,
  Vcl.GridStyleRules,
  Vcl.Themes,
  Vcl.Dialogs;
{$ENDREGION}

procedure ShowDay(APicker: TDateTimePicker; const ADay: string);
begin
  if ADay = '' then
    APicker.Clear
  else
    APicker.Date := DayValue(ADay);
end;

function ShownDay(APicker: TDateTimePicker): string;
begin
  Result := if APicker.IsEmpty then '' else DayText(APicker.Date);
end;

procedure TLedgerDialog.InitializeNewForm;
begin
  inherited;
  BorderStyle := bsDialog;
end;

procedure TLedgerDialog.DoShow;
begin
  Footer.Color := Theme('panel.bg');
  inherited;
end;

procedure TLedgerDialog.OkClick(Sender: TObject);
begin
  if Guarded(Apply) then
    ModalResult := mrOk;
end;

procedure TLedgerDialog.AmountExit(Sender: TObject);
begin
  var Edit := Sender as TEdit;
  if TryParseWon(Edit.Text, var Amount) then
    Edit.Text := Won(Amount);
end;

procedure ShowProblem(const AText: string);
begin
  MessageDlg(AText, mtError, [mbOK], 0);
end;

procedure ShowNote(const AText: string);
begin
  MessageDlg(AText, mtInformation, [mbOK], 0);
end;

function Confirm(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function Guarded(const AWork: TProc): Boolean;
begin
  Result := False;
  try
    AWork();
    Result := True;
  except
    on E: ELedgerError do
      ShowProblem(E.Message);
  end;
end;

function AmountOf(AEdit: TEdit; const ACaption: string; AEmpty: Int64): Int64;
begin
  if Trim(AEdit.Text) = '' then
    Exit(AEmpty);
  if not TryParseWon(AEdit.Text, Result) then
    raise ELedgerError.Create(ACaption + '에 숫자가 아닌 글자가 있습니다.');
end;

function AmountText(AAmount: Int64): string;
begin
  Result := if AAmount = Unknown then '' else Won(AAmount);
end;

procedure FillCombo(ACombo: TComboBox; const ANames: array of string; ASelect: Integer);
begin
  ACombo.DropDownItemHeight := 28;
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    for var Caption in ANames do
      ACombo.Items.Add(Caption);
  finally
    ACombo.Items.EndUpdate;
  end;
  ACombo.ItemIndex := ASelect;
end;

procedure ShowSheet(AGrid: TGrid; const ASheet: TSheet; AWithChecks: Boolean);
begin
  AGrid.BeginUpdate;
  try
    AGrid.Clear;
    AGrid.Columns.Clear;
    var Offset := if AWithChecks then 1 else 0;
    if AWithChecks then
    begin
      var Box := AGrid.Columns.Add as TGridColumn;
      Box.Width := 32;
      Box.EditorKind := ekCheckBox;
      { also in a grid that is only read }
      Box.CheckMode := cmAlways;
      Box.ShowHeaderCheckBox := True;
      Box.Alignment := taCenter;
    end;
    var Grouped := False;
    for var Column in ASheet.Columns do
    begin
      Grouped := Grouped or (Column.Group <> '');
      var Target := AGrid.Columns.Add as TGridColumn;
      Target.Title := Column.Caption;
      Target.HeaderGroup := Column.Group;
      { four pixels a millimetre: the paper's proportions, wide enough for the screen's font }
      Target.Width := Column.Width * 4;
      Target.ReadOnly := True;
      if AGrid.Columns.Count - Offset <= ASheet.MergedColumns then
        Target.AutoMerge := amEqualWithinLeft;
      Target.Alignment := case Column.Align of
        caRight: taRightJustify;
        caCenter: taCenter;
      else taLeftJustify;
    end;
    { a text in the last column takes what is left; an amount stays beside what it belongs to }
    if AGrid.Columns.Count > 0 then
    begin
      var Last := AGrid.Columns[AGrid.Columns.Count - 1] as TGridColumn;
      if Last.Alignment = taLeftJustify then
      begin
        Last.MinWidth := if AGrid.HideSelection then 40 else if AWithChecks then Last.Width * 2 div 5 else Last.Width * 3 div 4;
        Last.AutoWidth := True;
      end;
    end;
    AGrid.HeaderHeight := if Grouped then 48 else 28;

    for var I := 0 to High(ASheet.Rows) do
    begin
      var RowNo := AGrid.AddRow;
      for var J := 0 to High(ASheet.Columns) do
      begin
        var Text := ASheet.Rows[I].Cells[J];
        AGrid.Cells[J + Offset, RowNo] := Text;
        var Reduced := Text.StartsWith('△');
        if Reduced or (ASheet.Rows[I].Style <> rsNormal) then
        begin
          var Look := Default(TGridCellStyle);
          if Reduced then
          begin
            Look.Flags := [csfFontColor];
            Look.FontColor := Theme('status.danger');
          end
          else if ASheet.Rows[I].Style = rsMuted then
          begin
            Look.Flags := [csfFontColor];
            Look.FontColor := Theme('text.secondary');
          end
          else if ASheet.Rows[I].Style = rsWarning then
          begin
            Look.Flags := [csfFontColor];
            Look.FontColor := Theme('status.danger');
          end;
          { the name of several rows is not of the sum among them }
          var Shared := (J < ASheet.MergedColumns) and (((I > 0) and (ASheet.Rows[I - 1].Cells[J] = Text)) or
            ((I < High(ASheet.Rows)) and (ASheet.Rows[I + 1].Cells[J] = Text)));
          if (ASheet.Rows[I].Style = rsTotal) and not Shared then
          begin
            Look.Flags := Look.Flags + [csfFontStyle];
            Look.FontStyle := [fsBold];
          end;
          AGrid.SetCellStyle(J + Offset, RowNo, Look);
        end;
      end;
    end;
  finally
    AGrid.EndUpdate;
  end;
end;

end.
