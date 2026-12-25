unit ChartCatalog;

{ The charts of the tree. Each Charts.* unit registers its own: a chart is a procedure that fills Chart.Figure from
  one file of the data folder. The units themselves are resources of the program (ChartExplorer.lumiproj), so the
  source tab shows the very code that drew the chart. }

interface

{$REGION 'uses'}
uses
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Chart,
  Charting.Trace,
  ChartData,
  ChartSettings,
  PanesView;
{$ENDREGION}

type
  { a chart is drawn on one of two controls: the chart, or the plots under one another. An explorer of another control
    (it is built on these units) makes entries of its own class, which give a TChartView }
  TDrawChart = procedure(Chart: TChart; Data: TChartData);
  TDrawPanes = procedure(View: TPanesView; Data: TChartData);

  /// <summary>Another control on the chart's page, for as long as its entry is on show.</summary>
  TChartView = class
  public
    procedure SaveToPng(const AFileName: string); virtual; abstract;
    procedure SaveToSvg(const AFileName: string); virtual; abstract;
    procedure CopyToClipboard; virtual; abstract;
    procedure Invalidate; virtual; abstract;
    /// <summary>Its properties into the pane beside the chart.</summary>
    procedure ShowSettings(ASettings: TChartSettings); virtual; abstract;
    /// <summary>How the data reaches it, for the page about the chart.</summary>
    function DataWords: string; virtual; abstract;
  end;

  TChartEntry = class
  public
    Category: string;
    Title: string;
    { the procedure, and its name in the source }
    Draw: TDrawChart;
    DrawPanes: TDrawPanes;
    Routine: string;
    { the resource that holds the unit's text }
    SourceName: string;
    DataFile: string;

    /// <summary>The entry's own view, drawn in AParent; nil when it is drawn on one of the two controls.</summary>
    function NewView(AParent: TWinControl; AData: TChartData): TChartView; virtual;
    /// <summary>The procedure's own lines, cut out of its unit.</summary>
    function SourceText: string;
    /// <summary>What the chart is and when to use it, from src\Descriptions.md: label and words, in turn.</summary>
    function About: TArray<string>;
    /// <summary>The unit that holds the procedure, without ".pas".</summary>
    function UnitName: string;
  end;

  TCategory = record
    Caption: string;
    SourceName: string;
    /// <summary>One chart of the category. Its data is bin\data\ADataFile.json.</summary>
    procedure Add(const ATitle, ARoutine, ADataFile: string; ADraw: TDrawChart); overload;
    procedure Add(const ATitle, ARoutine, ADataFile: string; ADraw: TDrawPanes); overload;
  private
    function NewEntry(const ATitle, ARoutine, ADataFile: string): TChartEntry;
  end;

/// <summary>A category of the tree, whose charts are drawn by the unit in the resource ASourceName.</summary>
function Category(const ACaption, ASourceName: string): TCategory;

/// <summary>Gives a series the palette's colour of its turn (line, marker and fill).</summary>
procedure Paint(ATrace: TChartTrace; ATurn: Integer);

/// <summary>A text resource of the program.</summary>
function ResourceText(const AResource: string): string;

/// <summary>All charts, in the tree's order.</summary>
function Entries: TObjectList<TChartEntry>;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Charting.Color;
{$ENDREGION}

var
  EntryList: TObjectList<TChartEntry>;

function Entries: TObjectList<TChartEntry>;
begin
  if EntryList = nil then
    EntryList := TObjectList<TChartEntry>.Create;
  Result := EntryList;
end;

function Category(const ACaption, ASourceName: string): TCategory;
begin
  Result.Caption := ACaption;
  Result.SourceName := ASourceName;
end;

function TCategory.NewEntry(const ATitle, ARoutine, ADataFile: string): TChartEntry;
begin
  Result := TChartEntry.Create;
  Result.Category := Caption;
  Result.Title := ATitle;
  Result.Routine := ARoutine;
  Result.DataFile := ADataFile;
  Result.SourceName := SourceName;
  Entries.Add(Result);
end;

procedure TCategory.Add(const ATitle, ARoutine, ADataFile: string; ADraw: TDrawChart);
begin
  NewEntry(ATitle, ARoutine, ADataFile).Draw := ADraw;
end;

procedure TCategory.Add(const ATitle, ARoutine, ADataFile: string; ADraw: TDrawPanes);
begin
  NewEntry(ATitle, ARoutine, ADataFile).DrawPanes := ADraw;
end;

procedure Paint(ATrace: TChartTrace; ATurn: Integer);
begin
  var Color := ColorwayAt(ATurn);
  ATrace.Line.Color := Color;
  ATrace.Marker.Color := Color;
  ATrace.Fill.Color := Color;
end;

function ResourceText(const AResource: string): string;
begin
  var Stream := autofree TResourceStream.Create(HInstance, AResource, RT_RCDATA);
  var Reader := autofree TStreamReader.Create(Stream, TEncoding.UTF8);
  Result := Reader.ReadToEnd;
end;

function TChartEntry.NewView(AParent: TWinControl; AData: TChartData): TChartView;
begin
  Result := nil;
end;

function TChartEntry.SourceText: string;
begin
  var Lines := autofree TStringList.Create;
  Lines.Text := ResourceText(SourceName);

  { from its heading to the "end;" at the left edge }
  var Taking := False;
  var Picked := autofree TStringList.Create;
  for var I := 0 to Lines.Count - 1 do
  begin
    if Lines[I].StartsWith('procedure ' + Routine + '(') then
      Taking := True;

    if Taking then
    begin
      Picked.Add(Lines[I]);
      if Lines[I] = 'end;' then
        Break;
    end;
  end;

  Result := Picked.Text;
end;

{ the part of Descriptions.md under "## <procedure>", up to the next heading: label and words, in turn.
  A line of it reads "- **label**: words". }
function TChartEntry.About: TArray<string>;
begin
  var Lines := autofree TStringList.Create;
  Lines.Text := ResourceText('DESCRIPTIONS');

  var Taking := False;
  var Picked := autofree TStringList.Create;
  for var I := 0 to Lines.Count - 1 do
  begin
    if Lines[I].StartsWith('## ') then
    begin
      if Taking then
        Break;
      Taking := Lines[I] = '## ' + Routine;
      Continue;
    end;

    if Taking and Lines[I].StartsWith('- **') then
    begin
      var Rest := Lines[I].Substring(4);
      var Stop := Rest.IndexOf('**: ');
      Picked.Add(Rest.Substring(0, Stop));
      Picked.Add(Rest.Substring(Stop + 4));
    end;
  end;

  Result := Picked.ToStringArray;
end;

{ SOURCE_LINES is the resource of Charts.Lines.pas }
function TChartEntry.UnitName: string;
begin
  var Name := SourceName.Substring(SourceName.IndexOf('_') + 1).ToLower;
  Result := 'Charts.' + Name.Substring(0, 1).ToUpper + Name.Substring(1);
end;

initialization

finalization
  EntryList.Free;

end.
