unit SourceForm;

{ The cards and accounts things are received from. Most are added by the first message or file of theirs. }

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
  Ledger.Inbox,
  Ledger.Dialogs;
{$ENDREGION}

type
  TSourceWindow = class(TLedgerDialog)
  published
    SourceGrid: TGrid;
    NewButton: TButton;
    DeleteButton: TButton;
    NameEditLabel: TLabel;
    NameEdit: TEdit;
    KindComboLabel: TLabel;
    KindCombo: TComboBox;
    IssuerEditLabel: TLabel;
    IssuerEdit: TEdit;
    TailEditLabel: TLabel;
    TailEdit: TEdit;
    PersonalCheck: TCheckBox;
    SaveButton: TButton;
    CancelButton: TButton;
    procedure SelectionChanged(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FSources: TArray<TPaymentSource>;
    { in the fields; Id 0 a new one }
    FSource: TPaymentSource;
    FFilling: Boolean;
    procedure FillSources(ASelect: Int64);
    procedure LoadSource(const ASource: TPaymentSource);
  protected
    procedure Apply; override;
  end;

procedure EditSources(AStore: TLedgerStore; ALedgerId: Int64);

implementation

{$R *.form}

procedure EditSources(AStore: TLedgerStore; ALedgerId: Int64);
begin
  var Window := TSourceWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    FillCombo(Window.KindCombo, SourceKindNames, 0);
    Window.FillSources(0);
    Window.ShowModal;
  finally
    Window.Free;
  end;
end;

procedure TSourceWindow.FillSources(ASelect: Int64);
begin
  FSources := SourcesOf(FStore, FLedgerId);
  var Sheet := Default(TSheet);
  Sheet.AddColumn('이름', 48);
  Sheet.AddColumn('종류', 26);
  Sheet.AddColumn('번호', 16, caCenter);
  Sheet.AddColumn('용도', 20);
  var Selected := 0;
  for var I := 0 to High(FSources) do
  begin
    Sheet.AddRow([FSources[I].SourceName, SourceKindNames[FSources[I].Kind], FSources[I].Tail,
      if FSources[I].Personal then '개인' else '사업용']);
    if FSources[I].Id = ASelect then
      Selected := I;
  end;
  FFilling := True;
  try
    ShowSheet(SourceGrid, Sheet);
    if Length(FSources) > 0 then
      SourceGrid.Row := Selected;
  finally
    FFilling := False;
  end;
  if Length(FSources) > 0 then
    LoadSource(FSources[Selected])
  else
    NewClick(nil);
end;

procedure TSourceWindow.LoadSource(const ASource: TPaymentSource);
begin
  FSource := ASource;
  NameEdit.Text := ASource.SourceName;
  KindCombo.ItemIndex := Ord(ASource.Kind);
  IssuerEdit.Text := ASource.Issuer;
  TailEdit.Text := ASource.Tail;
  PersonalCheck.Checked := ASource.Personal;
  DeleteButton.Enabled := ASource.Id <> 0;
end;

procedure TSourceWindow.SelectionChanged(Sender: TObject);
begin
  if not FFilling and (SourceGrid.Row >= 0) and (SourceGrid.Row <= High(FSources)) then
    LoadSource(FSources[SourceGrid.Row]);
end;

procedure TSourceWindow.NewClick(Sender: TObject);
begin
  var Source := Default(TPaymentSource);
  Source.LedgerId := FLedgerId;
  LoadSource(Source);
  if Sender <> nil then
    NameEdit.SetFocus;
end;

procedure TSourceWindow.DeleteClick(Sender: TObject);
begin
  if (FSource.Id <> 0) and Confirm('"' + FSource.SourceName + '" 결제수단을 지울까요?') and Guarded(procedure
    begin
      DeleteSource(FStore, FSource.Id);
    end) then
    FillSources(0);
end;

procedure TSourceWindow.SaveClick(Sender: TObject);
begin
  if Guarded(procedure
    begin
      Apply;
    end) then
    FillSources(FSource.Id);
end;

procedure TSourceWindow.Apply;
begin
  var Source := FSource;
  Source.SourceName := NameEdit.Text;
  Source.Kind := TSourceKind(KindCombo.ItemIndex);
  Source.Issuer := IssuerEdit.Text;
  Source.Tail := TailEdit.Text;
  Source.Personal := PersonalCheck.Checked;
  SaveSource(FStore, Source);
  FSource := Source;
end;

end.
