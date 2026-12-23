unit IndustryForm;

{ An industry code by its name or by what the business does. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.Memo,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.Grid,
  Ledger.Types,
  Ledger.Industries,
  Ledger.Dialogs;
{$ENDREGION}

type
  TIndustryWindow = class(TLedgerDialog)
  published
    SearchEditLabel: TLabel;
    SearchEdit: TEdit;
    ListGrid: TGrid;
    DescriptionMemo: TMemo;
    OkButton: TButton;
    CancelButton: TButton;
    procedure SearchChange(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
    procedure ListDblClick(Sender: TObject);
  private
    FFound: TArray<TIndustry>;
    FFilling: Boolean;
    procedure Fill(const ACode: string);
  protected
    procedure Apply; override;
  end;

{ ACode is the one that is chosen now, '' none }
function PickIndustry(const ACode: string; out AIndustry: TIndustry): Boolean;

implementation

{$R *.form}

function PickIndustry(const ACode: string; out AIndustry: TIndustry): Boolean;
begin
  var Window := autofree TIndustryWindow.Create(nil);
  Window.Fill(ACode);
  Result := Window.ShowModal = mrOk;
  if Result then
    AIndustry := Window.FFound[Window.ListGrid.Row];
end;

procedure TIndustryWindow.Fill(const ACode: string);
begin
  FFound := SearchIndustries(SearchEdit.Text);
  var Selected := 0;
  for var I := 0 to High(FFound) do
    if FFound[I].Code = ACode then
      Selected := I;
  FFilling := True;
  try
    ShowSheet(ListGrid, IndustrySheet(FFound));
    if FFound <> nil then
      ListGrid.Row := Selected;
  finally
    FFilling := False;
  end;
  SelectionChanged(nil);
end;

procedure TIndustryWindow.SearchChange(Sender: TObject);
begin
  Fill('');
end;

procedure TIndustryWindow.SelectionChanged(Sender: TObject);
begin
  if FFilling then
    Exit;
  var HasChosen := (ListGrid.Row >= 0) and (ListGrid.Row <= High(FFound));
  DescriptionMemo.Text := if HasChosen then FFound[ListGrid.Row].Description else '';
  OkButton.Enabled := HasChosen;
end;

procedure TIndustryWindow.ListDblClick(Sender: TObject);
begin
  if OkButton.Enabled then
    OkClick(nil);
end;

procedure TIndustryWindow.Apply;
begin
  if (ListGrid.Row < 0) or (ListGrid.Row > High(FFound)) then
    raise ELedgerError.Create('업종을 고르십시오.');
end;

end.
