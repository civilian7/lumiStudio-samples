unit BookListForm;

{ The books: one for each place of business and kind of income. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.ListView,
  Vcl.Panel,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs;
{$ENDREGION}

type
  TBookListWindow = class(TLedgerDialog)
  published
    AddButton: TButton;
    EditButton: TButton;
    LedgerListFrame: TPanel;
    LedgerList: TListView;
    CloseButton: TButton;
    procedure WindowShow(Sender: TObject);
    procedure LedgerSelect(Sender: TObject);
    procedure LedgerDblClick(ASender: TObject; AIndex: Integer);
    procedure AddClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgers: TArray<TLedger>;
    procedure FillLedgers;
  protected
    procedure Apply; override;
  end;

procedure EditBooks(AStore: TLedgerStore);

implementation

{$REGION 'uses'}
uses
  BusinessForm;
{$ENDREGION}

{$R *.form}

procedure EditBooks(AStore: TLedgerStore);
begin
  var Window := TBookListWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.ShowModal;
  finally
    Window.Free;
  end;
end;

procedure TBookListWindow.WindowShow(Sender: TObject);
begin
  LedgerList.HeaderSort := False;
  FillLedgers;
end;

procedure TBookListWindow.FillLedgers;
begin
  FLedgers := FStore.Ledgers;
  LedgerList.BeginUpdate;
  try
    LedgerList.ClearItems;
    for var Ledger in FLedgers do
    begin
      var Item := LedgerList.AddItem(Ledger.TradeName);
      Item.SubItems.Add(if Ledger.IncomeType = 30 then '부동산임대' else '사업소득');
      Item.SubItems.Add(Ledger.Industry);
    end;
  finally
    LedgerList.EndUpdate;
  end;
  LedgerSelect(nil);
end;

procedure TBookListWindow.LedgerSelect(Sender: TObject);
begin
  EditButton.Enabled := LedgerList.SelectedIndex >= 0;
end;

procedure TBookListWindow.LedgerDblClick(ASender: TObject; AIndex: Integer);
begin
  EditClick(nil);
end;

procedure TBookListWindow.AddClick(Sender: TObject);
begin
  var Ledger := Default(TLedger);
  Ledger.IncomeType := 40;
  if EditBusiness(FStore, Ledger) then
    FillLedgers;
end;

procedure TBookListWindow.EditClick(Sender: TObject);
begin
  if LedgerList.SelectedIndex < 0 then
    Exit;
  var Ledger := FLedgers[LedgerList.SelectedIndex];
  if EditBusiness(FStore, Ledger) then
    FillLedgers;
end;

{ each book is saved in its own dialog }
procedure TBookListWindow.Apply;
begin
end;

end.
