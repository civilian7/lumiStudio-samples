unit CashSettingForm;

{ From when the plan is kept, how much is to stay, and which accounts are in it. }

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
  Vcl.DateTimePicker,
  Vcl.Grid,
  Ledger.Types,
  Ledger.Store,
  Ledger.CashPlan,
  Ledger.Dialogs;
{$ENDREGION}

type
  TCashSettingWindow = class(TLedgerDialog)
  published
    StartPickerLabel: TLabel;
    StartPicker: TDateTimePicker;
    KeepEditLabel: TLabel;
    KeepEdit: TEdit;
    StartNote: TLabel;
    PlaceTitle: TLabel;
    PlaceGrid: TGrid;
    OkButton: TButton;
    CancelButton: TButton;
    procedure PlaceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FStore: TLedgerStore;
    { the accounts; the cash is always in it }
    FPlaces: TArray<TCashPlace>;
    procedure Load;
  protected
    procedure Apply; override;
  end;

function EditCashSetting(AStore: TLedgerStore): Boolean;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Vcl.Themes;
{$ENDREGION}

{$R *.form}

function EditCashSetting(AStore: TLedgerStore): Boolean;
begin
  var Window := autofree TCashSettingWindow.Create(nil);
  Window.FStore := AStore;
  Window.Load;
  Result := Window.ShowModal = mrOk;
end;

procedure TCashSettingWindow.Load;
begin
  if not FindCashSetting(FStore, var Setting) then
    Setting.StartsOn := DayText(Date);
  ShowDay(StartPicker, Setting.StartsOn);
  KeepEdit.Text := Won(Setting.Keep);
  StartNote.TextColor := Theme('text.secondary');

  var Sheet := Default(TSheet);
  Sheet.AddColumn('계좌', 60);
  Sheet.AddColumn('잔액 날짜', 24, caCenter);
  Sheet.AddColumn('잔액', 28, caRight);
  for var Place in CashPlaces(FStore) do
    if Place.SourceId <> 0 then
    begin
      FPlaces := FPlaces + [Place];
      Sheet.AddRow([Place.Caption, Place.Day, if Place.Day = '' then '' else Won(Place.Amount)]);
    end;
  ShowSheet(PlaceGrid, Sheet, True);
  for var I := 0 to High(FPlaces) do
    PlaceGrid.Cells[0, I] := if FPlaces[I].Included then '1' else '0';

  { without an account there is nothing to choose }
  if Length(FPlaces) = 0 then
  begin
    PlaceTitle.Visible := False;
    PlaceGrid.Visible := False;
    Height := Height - (Footer.Top - PlaceTitle.Top);
  end;
end;

procedure TCashSettingWindow.PlaceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { in the column of the boxes the grid does it itself }
  if (Key <> VK_SPACE) or (Shift <> []) or (PlaceGrid.Row < 0) or (PlaceGrid.Col = 0) then
    Exit;
  Key := 0;
  PlaceGrid.Cells[0, PlaceGrid.Row] := if PlaceGrid.Cells[0, PlaceGrid.Row] = '1' then '0' else '1';
end;

procedure TCashSettingWindow.Apply;
begin
  var Setting: TCashSetting;
  Setting.StartsOn := ShownDay(StartPicker);
  Setting.Keep := AmountOf(KeepEdit, '남겨 둘 금액');
  FStore.Atomic(procedure
    begin
      SaveCashSetting(FStore, Setting);
      for var I := 0 to High(FPlaces) do
        IncludePlace(FStore, FPlaces[I], PlaceGrid.Cells[0, I] = '1');
    end);
end;

end.
