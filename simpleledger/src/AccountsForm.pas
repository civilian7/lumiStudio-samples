unit AccountsForm;

{ The accounts: those of the notice, which stay as they are, and the user's own below them. Each change is written at once. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.Grid,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts,
  Ledger.Dialogs;
{$ENDREGION}

type
  TAccountsWindow = class(TLedgerDialog)
  published
    ListGrid: TGrid;
    NewButton: TButton;
    EditButton: TButton;
    DeleteButton: TButton;
    HideButton: TButton;
    CloseButton: TButton;
    procedure NewClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure HideClick(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLines: TArray<TAccountLine>;
    FFilling: Boolean;
    procedure Fill(const ACode: string; ASubId: Int64);
    function HasChosen: Boolean;
    function Chosen: TAccountChoice;
    function ChosenSub: TSubAccount;
  protected
    procedure Apply; override;
  end;

procedure EditAccounts(AStore: TLedgerStore);

implementation

{$REGION 'uses'}
uses
  AccountForm;
{$ENDREGION}

{$R *.form}

procedure EditAccounts(AStore: TLedgerStore);
begin
  var Window := autofree TAccountsWindow.Create(nil);
  Window.FStore := AStore;
  Window.Fill('other_expense', 0);
  Window.ShowModal;
end;

procedure TAccountsWindow.Fill(const ACode: string; ASubId: Int64);
begin
  FLines := AccountLines(FStore);
  var Selected := 0;
  for var I := 0 to High(FLines) do
    if (FLines[I].Choice.AccountCode = ACode) and (FLines[I].Choice.SubId = ASubId) then
      Selected := I;
  FFilling := True;
  try
    ShowSheet(ListGrid, AccountListSheet(FLines));
    ListGrid.Row := Selected;
  finally
    FFilling := False;
  end;
  SelectionChanged(nil);
end;

function TAccountsWindow.HasChosen: Boolean;
begin
  Result := (ListGrid.Row >= 0) and (ListGrid.Row <= High(FLines));
end;

function TAccountsWindow.Chosen: TAccountChoice;
begin
  Result := FLines[ListGrid.Row].Choice;
end;

function TAccountsWindow.ChosenSub: TSubAccount;
begin
  Result.Id := Chosen.SubId;
  Result.AccountCode := Chosen.AccountCode;
  Result.SubName := Chosen.SubName;
  Result.Hidden := Chosen.Hidden;
end;

procedure TAccountsWindow.SelectionChanged(Sender: TObject);
begin
  if FFilling then
    Exit;
  var Own := HasChosen and (Chosen.SubId <> 0);
  EditButton.Enabled := Own;
  DeleteButton.Enabled := Own and (FLines[ListGrid.Row].Entries = 0);
  HideButton.Enabled := HasChosen;
  HideButton.Caption := if HasChosen and Chosen.Hidden then '보이기(&H)' else '숨기기(&H)';
end;

{ below the one that is chosen }
procedure TAccountsWindow.NewClick(Sender: TObject);
begin
  var Sub := Default(TSubAccount);
  Sub.AccountCode := if HasChosen then Chosen.AccountCode else 'other_expense';
  if EditSubAccount(FStore, Sub) then
    Fill(Sub.AccountCode, Sub.Id);
end;

procedure TAccountsWindow.EditClick(Sender: TObject);
begin
  if not HasChosen or (Chosen.SubId = 0) then
    Exit;
  var Sub := ChosenSub;
  if EditSubAccount(FStore, Sub) then
    Fill(Sub.AccountCode, Sub.Id);
end;

procedure TAccountsWindow.DeleteClick(Sender: TObject);
begin
  if not HasChosen or (Chosen.SubId = 0) then
    Exit;
  var Sub := ChosenSub;
  if Confirm('"' + Sub.SubName + '" 계정을 지울까요?') and Guarded(procedure
    begin
      DeleteSubAccount(FStore, Sub.Id);
    end) then
    Fill(Sub.AccountCode, 0);
end;

procedure TAccountsWindow.HideClick(Sender: TObject);
begin
  if not HasChosen then
    Exit;
  var Choice := Chosen;
  if Guarded(procedure
    begin
      HideAccount(FStore, Choice, not Choice.Hidden);
    end) then
    Fill(Choice.AccountCode, Choice.SubId);
end;

{ each button writes by itself }
procedure TAccountsWindow.Apply;
begin
end;

end.
