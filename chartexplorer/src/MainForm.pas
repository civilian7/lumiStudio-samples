unit MainForm;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.TreeView,
  Vcl.Bar,
  Vcl.Inspector,
  Vcl.Themes,
  Vcl.TitleBarCtrls,
  Vcl.Panel,
  Vcl.Breadcrumb,
  Vcl.Splitter,
  ChartSettings,
  Vcl.Dialogs,
  Vcl.Svg,
  Vcl.StatusBar,
  Vcl.PageControl,
  Vcl.Memo,
  Vcl.Edge,
  Vcl.MarkdownViewer,
  Vcl.Chart,
  Vcl.StockChart,
  Charting.Figure,
  ChartData,
  ChartCatalog,
  ChartGuide,
  PanesView;
{$ENDREGION}

type
  TExplorerForm = class(TFramelessForm)
  published
    CommandBar: TToolBar;
    Body: TPanel;
    Header: TPanel;
    ViewBar: TToolBar;
    Trail: TBreadcrumb;
    Settings: TObjectInspector;
    SettingsSplitter: TSplitter;
    Status: TStatusBar;
    ChartTree: TTreeView;
    TreeSplitter: TSplitter;
    Pages: TPageControl;
    ChartPage: TPageTabSheet;
    Chart: TChart;
    AboutPage: TPageTabSheet;
    AboutView: TMarkdownViewer;
    AboutText: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure ChartTreeNodeSelected(ANode: TTreeNode);
    procedure PagesTabChange(ASender: TObject; ATabIndex: Integer);
    procedure AboutViewLinkClick(ASender: TObject; const AHref, AKind: string; ACtrl: Boolean);
    procedure StatusPanelClick(Sender: TObject; APanelIndex: Integer);
    procedure AboutViewDocumentLoaded(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    procedure ThemeClick(Sender: TObject);
    procedure PreviousClick(Sender: TObject);
    procedure NextClick(Sender: TObject);
    procedure SavePngClick(Sender: TObject);
    procedure SaveSvgClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure OpenDataClick(Sender: TObject);
    procedure ShowDataClick(Sender: TObject);
  private
    { data, beside the program: bin\data }
    FDataFolder: string;
    { the page beside the chart is Markdown in a web view; without WebView2 or lumiwebview.dll it is shown as it is written }
    FHasWeb: Boolean;
    { the data file of the chart on show }
    FDataFile: string;
    { the chart on show, and every chart's node in the tree }
    FEntry: TChartEntry;
    { the rows of Settings: the properties of the chart on show }
    FSettings: TChartSettings;
    FThemeButton: TCaptionButtonItem;
    FNodes: TArray<TTreeNode>;
    { the two other controls an entry may draw on, beside Chart; made anew for each stock chart }
    FPanes: TPanesView;
    FStock: TStockChart;
    procedure OpenDataFile(AInFolder: Boolean);
    procedure ShowSettings;
    procedure ShowTrail;
    procedure MatchTab;
    procedure ShowThemeButton;
    procedure SettingChanged;
    procedure Step(ABy: Integer);
    procedure SavePicture(const AKind: string);
    procedure FillTree;
    procedure DrawEntry(AEntry: TChartEntry; AData: TChartData);
    procedure ShowEntry(AEntry: TChartEntry);
    procedure RenderAll(const AFolder: string);
  end;

var
  ExplorerForm: TExplorerForm;

implementation

{$R *.form}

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
    { the pictures have the sizes they had before the panes beside the chart came }
    Settings.Visible := False;
    SettingsSplitter.Visible := False;
    Header.Visible := False;
    Chart.Align := alNone;
    RenderAll(ParamStr(1).Substring(Length(RENDER_OPTION)));
    Halt(0);
  end;

  { the caption bar's button turns the theme over: dark to light and back }
  FThemeButton := CaptionButtons.Add('', 'moon');
  FThemeButton.OnClick := ThemeClick;
  ShowThemeButton;

  FSettings := TChartSettings.Create(Settings);
  FSettings.OnChanged := SettingChanged;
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
  FHasWeb := TWebView.IsRuntimeInstalled;
  AboutView.Visible := FHasWeb;
  AboutView.OnLinkClick := AboutViewLinkClick;
  AboutView.OnDocumentLoaded := AboutViewDocumentLoaded;
  AboutText.Visible := not FHasWeb;
  SvgIcons.RegisterFromFolder(TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'icons'));
  var Parent: TTreeNode := nil;
  for var I := 0 to Entries.Count - 1 do
  begin
    if (Parent = nil) or (Parent.Text <> Entries[I].Category) then
    begin
      Parent := ChartTree.RootNodes.Add(Entries[I].Category);
      Parent.Tag := -1;
      Parent.Expanded := I = 0;
    end;

    var Node := Parent.AddChild(Entries[I].Title);
    FNodes := FNodes + [Node];
    Node.Tag := I;
    { the picture of the chart's shape: bin\icons\<procedure>.svg (tools\build_icons.py draws them) }
    Node.IconName := Entries[I].Routine;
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

{ The page's web view is a window of its own, laid over the form. It follows its control only when the control is
  drawn or resized, so on a tab that is no longer open it would stay where it was, over the other tab (reported to
  the library). Resizing it as its tab closes makes it look, and hide. }
{ the button shows what a click gives: the sun in the dark, the moon in the light }
procedure TExplorerForm.ShowThemeButton;
begin
  FThemeButton.IconName := if IsDarkTheme then 'sun' else 'moon';
  FThemeButton.Hint := if IsDarkTheme then '밝은 테마로' else '어두운 테마로';
end;

procedure TExplorerForm.ThemeClick(Sender: TObject);
begin
  TThemeManager.Instance.SetByType(if IsDarkTheme then ttLight else ttDark);
  ShowThemeButton;

  { the chart is drawn anew, so that what its procedure coloured itself follows the theme too }
  if FEntry <> nil then
    ShowEntry(FEntry);
end;

{ the tab that is open is given the colour of what fills its page, so that the two read as one piece }
procedure TExplorerForm.MatchTab;
begin
  { the tabs are set up before the form's own parts are made }
  if (FPanes = nil) or (Chart.Figure = nil) then
    Exit;

  if Pages.ActivePage = AboutPage then
    Pages.ActiveTabColor := Theme('bg')
  else if (FStock <> nil) and FStock.Visible then
    Pages.ActiveTabColor := FStock.Colors.Background
  else if FPanes.Visible and (FPanes.Figures.Count > 0) then
    Pages.ActiveTabColor := FPanes.Figures[0].Layout.PaperColor.ToColor
  else
    Pages.ActiveTabColor := Chart.Figure.Layout.PaperColor.ToColor;
end;

procedure TExplorerForm.PagesTabChange(ASender: TObject; ATabIndex: Integer);
begin
  MatchTab;
  if not FHasWeb then
    Exit;

  if Pages.ActivePage = AboutPage then
    AboutView.Align := alClient
  else
  begin
    AboutView.Align := alNone;
    AboutView.SetBounds(0, 0, 8, 8);
  end;
end;

{ the data file in the program Windows opens .json with, or its folder with the file picked }
procedure TExplorerForm.OpenDataFile(AInFolder: Boolean);
begin
  if not TFile.Exists(FDataFile) then
    Exit;

  if AInFolder then
    ShellExecute(Handle, 'open', 'explorer.exe', PChar('/select,"' + FDataFile + '"'), nil, SW_SHOWNORMAL)
  else
    ShellExecute(Handle, 'open', PChar(FDataFile), nil, nil, SW_SHOWNORMAL);
end;

procedure TExplorerForm.AboutViewLinkClick(ASender: TObject; const AHref, AKind: string; ACtrl: Boolean);
begin
  if AHref.StartsWith(OPEN_DATA_LINK) then
    OpenDataFile(False)
  else if AHref.StartsWith(SHOW_DATA_LINK) then
    OpenDataFile(True);
end;

procedure TExplorerForm.FormDestroy(Sender: TObject);
begin
  FSettings.Free;
end;

{ the rows are those of the control the chart is drawn on }
procedure TExplorerForm.ShowSettings;
begin
  if Assigned(FEntry.DrawStock) then
    FSettings.ShowStock(FStock)
  else if Assigned(FEntry.DrawPanes) then
    FSettings.ShowPanes(FPanes.Figures.ToArray)
  else
    FSettings.ShowChart(Chart);
end;

{ where the chart stands: the tree's group, then the kind of chart (the title before its colon) }
procedure TExplorerForm.ShowTrail;
begin
  Trail.Items.Clear;
  Trail.Items.Add('차트');
  var Place := Entries.IndexOf(FEntry);
  if (Place >= 0) and (Place < Length(FNodes)) then
    Trail.Items.Add(FEntry.Category);
  Trail.Items.Add(FEntry.Title.Split([':'])[0].Trim);
end;

{ a row has changed a property: the chart is drawn again with it }
procedure TExplorerForm.SettingChanged;
begin
  MatchTab;
  if Assigned(FEntry.DrawStock) then
    FStock.Invalidate
  else if Assigned(FEntry.DrawPanes) then
    FPanes.Invalidate
  else
    Chart.Invalidate;
end;

procedure TExplorerForm.SettingsClick(Sender: TObject);
begin
  Settings.Visible := not Settings.Visible;
  SettingsSplitter.Visible := Settings.Visible;
  ViewBar.FindByName('settings').Checked := Settings.Visible;
end;

{ the chart before or after the one on show, picked in the tree as a click would }
procedure TExplorerForm.Step(ABy: Integer);
begin
  var Place := Entries.IndexOf(FEntry) + ABy;
  if (Place < 0) or (Place >= Entries.Count) then
    Exit;

  FNodes[Place].Parent.Expanded := True;
  ChartTree.SelectNode(FNodes[Place]);
  if FEntry <> Entries[Place] then
    ShowEntry(Entries[Place]);
end;

procedure TExplorerForm.PreviousClick(Sender: TObject);
begin
  Step(-1);
end;

procedure TExplorerForm.NextClick(Sender: TObject);
begin
  Step(1);
end;

{ the chart on show to a file the user names: AKind is "png" or "svg" }
procedure TExplorerForm.SavePicture(const AKind: string);
begin
  var Dialog := autofree TSaveDialog.Create(nil);
  Dialog.Filter := AKind.ToUpper + '|*.' + AKind;
  Dialog.DefaultExt := AKind;
  Dialog.FileName := FEntry.Routine + '.' + AKind;
  Dialog.Options := [ofOverwritePrompt, ofPathMustExist];
  if not Dialog.Execute then
    Exit;

  var IsPng := AKind = 'png';
  if Assigned(FEntry.DrawStock) then
    if IsPng then FStock.SaveToPng(Dialog.FileName) else FStock.SaveToSvg(Dialog.FileName)
  else if Assigned(FEntry.DrawPanes) then
    if IsPng then FPanes.SaveToPng(Dialog.FileName) else FPanes.SaveToSvg(Dialog.FileName)
  else if IsPng then
    Chart.SaveToPng(Dialog.FileName)
  else
    Chart.SaveToSvg(Dialog.FileName);
end;

procedure TExplorerForm.SavePngClick(Sender: TObject);
begin
  SavePicture('png');
end;

procedure TExplorerForm.SaveSvgClick(Sender: TObject);
begin
  SavePicture('svg');
end;

procedure TExplorerForm.CopyClick(Sender: TObject);
begin
  if Assigned(FEntry.DrawStock) then
    FStock.CopyToClipboard
  else if Assigned(FEntry.Draw) then
    Chart.CopyToClipboard;
end;

procedure TExplorerForm.OpenDataClick(Sender: TObject);
begin
  OpenDataFile(False);
end;

procedure TExplorerForm.ShowDataClick(Sender: TObject);
begin
  OpenDataFile(True);
end;

{ a new chart's page is read from its top, wherever the last one was left }
procedure TExplorerForm.AboutViewDocumentLoaded(Sender: TObject);
begin
  AboutView.ScrollToLine(0);
end;

{ a click on the file's name in the status bar opens the file too }
procedure TExplorerForm.StatusPanelClick(Sender: TObject; APanelIndex: Integer);
begin
  if Status.Panels[APanelIndex].Name = 'file' then
    OpenDataFile(False);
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
  Margin.Left := 24;
  Margin.Top := 20;
  Margin.Right := 32;
  Margin.Bottom := 24;
  Chart.Figure.Layout.OuterMargin := Margin;
  Chart.Invalidate;
end;

procedure TExplorerForm.ShowEntry(AEntry: TChartEntry);
begin
  var FileName := AEntry.DataFile + '.json';
  FEntry := AEntry;
  FDataFile := TPath.Combine(FDataFolder, FileName);
  var Data := autofree TChartData.Create(FDataFile);
  DrawEntry(AEntry, Data);
  ShowSettings;
  ShowTrail;
  MatchTab;
  var Guide := GuideMarkdown(AEntry, Data, FileName);
  if FHasWeb then
    AboutView.Markdown := Guide
  else
    AboutText.Text := Guide;

  var Place := Entries.IndexOf(AEntry);
  CommandBar.FindByName('previous').Enabled := Place > 0;
  CommandBar.FindByName('next').Enabled := Place < Entries.Count - 1;
  { the plots under one another have no copy of their own }
  CommandBar.FindByName('copy').Enabled := not Assigned(AEntry.DrawPanes);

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
        Chart.SetBounds(0, 0, 876, 678);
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
