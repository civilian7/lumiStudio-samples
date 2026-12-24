unit MainForm;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.TreeView,
  Vcl.Splitter,
  Vcl.StatusBar,
  Vcl.PageControl,
  Vcl.TextEditor.CodeEditor,
  Vcl.Chart,
  Vcl.StockChart,
  Charting.Figure,
  ChartData,
  ChartCatalog,
  PanesView;
{$ENDREGION}

type
  TExplorerForm = class(TForm)
  published
    Status: TStatusBar;
    ChartTree: TTreeView;
    TreeSplitter: TSplitter;
    Pages: TPageControl;
    ChartPage: TPageTabSheet;
    Chart: TChart;
    SourcePage: TPageTabSheet;
    CodeEdit: TCodeEditor;
    SourceSplitter: TSplitter;
    DataEdit: TCodeEditor;
    procedure FormCreate(Sender: TObject);
    procedure ChartTreeNodeSelected(ANode: TTreeNode);
  private
    { data, beside the program: bin\data }
    FDataFolder: string;
    { the two other controls an entry may draw on, beside Chart; made anew for each stock chart }
    FPanes: TPanesView;
    FStock: TStockChart;
    procedure FillTree;
    procedure DrawEntry(AEntry: TChartEntry; AData: TChartData);
    procedure ShowEntry(AEntry: TChartEntry);
    procedure RenderAll(const AFolder: string);
  end;

var
  ExplorerForm: TExplorerForm;

implementation

{$R *.form}

procedure SetSyntax(AEditor: TCodeEditor; const AResource: string);
begin
  AEditor.Highlighter.JSON.Text := ResourceText(AResource);
  AEditor.Highlighter.LoadFromJSON;
end;

procedure TExplorerForm.FormCreate(Sender: TObject);
const
  RENDER_OPTION = '--render=';
  SHOW_OPTION = '--show=';
begin
  FDataFolder := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'data');

  FPanes := TPanesView.Create(Self);
  FPanes.Parent := ChartPage;
  FPanes.Align := alClient;
  FPanes.Visible := False;

  { --render=<folder>: every chart to a PNG and an SVG there, then quit (tools\verify_charts.py reads them) }
  if ParamStr(1).StartsWith(RENDER_OPTION) then
  begin
    RenderAll(ParamStr(1).Substring(Length(RENDER_OPTION)));
    Halt(0);
  end;

  SetSyntax(CodeEdit, 'SYNTAX_PASCAL');
  SetSyntax(DataEdit, 'SYNTAX_JSON');
  FillTree;

  { --show=<procedure>: open with that chart, as in --show=DrawStockCandles }
  if ParamStr(1).StartsWith(SHOW_OPTION) then
    for var I := 0 to Entries.Count - 1 do
      if SameText(Entries[I].Routine, ParamStr(1).Substring(Length(SHOW_OPTION))) then
        ShowEntry(Entries[I]);
end;

{ a chart's node holds its number in the list; a category's holds -1 }
procedure TExplorerForm.FillTree;
begin
  var Parent: TTreeNode := nil;
  for var I := 0 to Entries.Count - 1 do
  begin
    if (Parent = nil) or (Parent.Text <> Entries[I].Category) then
    begin
      Parent := ChartTree.RootNodes.Add(Entries[I].Category);
      Parent.Tag := -1;
      Parent.Expanded := I = 0;
    end;

    Parent.AddChild(Entries[I].Title).Tag := I;
    Parent.Badge := IntToStr(Parent.Children.Count);
  end;

  Status.Panels.Find('count').Text := Format('차트 %d개', [Entries.Count]);
  ShowEntry(Entries[0]);
end;

procedure TExplorerForm.ChartTreeNodeSelected(ANode: TTreeNode);
begin
  if (ANode <> nil) and (ANode.Tag >= 0) then
    ShowEntry(Entries[ANode.Tag]);
end;

{ the control the entry draws on is shown, the others hidden }
procedure TExplorerForm.DrawEntry(AEntry: TChartEntry; AData: TChartData);
begin
  Chart.Visible := Assigned(AEntry.Draw);
  FPanes.Visible := Assigned(AEntry.DrawPanes);
  FPanes.Clear;
  FreeAndNil(FStock);

  if Assigned(AEntry.DrawStock) then
  begin
    FStock := TStockChart.Create(Self);
    FStock.Parent := ChartPage;
    FStock.Align := alClient;
    AEntry.DrawStock(FStock, AData);
    Exit;
  end;

  if Assigned(AEntry.DrawPanes) then
  begin
    AEntry.DrawPanes(FPanes, AData);
    FPanes.Title := AEntry.Title.Substring(AEntry.Title.IndexOf(':') + 1).Trim;
    Exit;
  end;

  { an empty figure in the theme's colours, filled by the entry's procedure }
  Chart.Figure := TChartFigure.Create;
  Chart.ThemeColors := False;
  Chart.ThemeColors := True;

  AEntry.Draw(Chart, AData);

  if Chart.Figure.Layout.Title = '' then
    Chart.Figure.Layout.Title := AEntry.Title.Substring(AEntry.Title.IndexOf(':') + 1).Trim;

  { room around the title, the legend and the labels }
  var Margin := Chart.Figure.Layout.OuterMargin;
  Margin.Left := 16;
  Margin.Top := 12;
  Margin.Right := 24;
  Margin.Bottom := 12;
  Chart.Figure.Layout.OuterMargin := Margin;
  Chart.Invalidate;
end;

procedure TExplorerForm.ShowEntry(AEntry: TChartEntry);
begin
  var FileName := AEntry.DataFile + '.json';
  var Data := autofree TChartData.Create(TPath.Combine(FDataFolder, FileName));
  DrawEntry(AEntry, Data);

  CodeEdit.Lines.Text := AEntry.SourceText;
  DataEdit.Lines.Text := Data.Text;

  Status.Panels.Find('origin').Text := '자료: ' + Data.Source;
  Status.Panels.Find('file').Text := 'data\' + FileName;
end;

procedure TExplorerForm.RenderAll(const AFolder: string);
begin
  ForceDirectories(AFolder);
  for var I := 0 to Entries.Count - 1 do
  begin
    var Target := TPath.Combine(AFolder, Format('%.3d-%s', [I + 1, Entries[I].Routine]));
    try
      if Entries[I].SourceText = '' then
        raise Exception.Create('source not found');

      var Data := autofree TChartData.Create(TPath.Combine(FDataFolder, Entries[I].DataFile + '.json'));
      DrawEntry(Entries[I], Data);
      if Assigned(Entries[I].DrawStock) then
      begin
        FStock.SaveToPng(Target + '.png');
        FStock.SaveToSvg(Target + '.svg');
      end
      else if Assigned(Entries[I].DrawPanes) then
      begin
        FPanes.SaveToPng(Target + '.png');
        FPanes.SaveToSvg(Target + '.svg');
      end
      else
      begin
        Chart.SetBounds(0, 0, 880, 560);
        Chart.SaveToPng(Target + '.png');
        Chart.SaveToSvg(Target + '.svg');
      end;
    except
      on E: Exception do
        TFile.WriteAllText(Target + '.error.txt', E.ClassName + ': ' + E.Message);
    end;
  end;
end;

end.
