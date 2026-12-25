unit ChartSettings;

{ The properties of the chart on show, in an object inspector: a row to a property, under the names the code uses
  (Layout.XAxis.Title), so that what is tried here can be written down as it is. The rows are read from the objects
  themselves, so a property the library gains shows up here with nothing to add. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Rtti,
  System.TypInfo,
  System.Generics.Collections,
  Vcl.Graphics,
  Vcl.Inspector,
  Vcl.Inspector.Types,
  Vcl.Inspector.Editors,
  Vcl.Inspector.Manual,
  Vcl.Chart,
  Charting.Trace,
  Charting.Figure;
{$ENDREGION}

type
  { one row: the property and the object it belongs to }
  TSettingRow = record
    Target: TObject;
    Prop: TRttiProperty;
  end;

  TChartSettings = class
  private
    FInspector: TObjectInspector;
    FContext: TRttiContext;
    { the source of FInspector, which owns it }
    FRows: TManualInspectorSource;
    FByKey: TDictionary<string, TSettingRow>;
    { ShowObject's row of its own }
    FExtraKey: string;
    FOnExtra: TProc<string>;
    FOnChanged: TProc;
    { the series picked in the chart: its rows come first, and open }
    FFocus: TChartTrace;
    { the part picked in the chart: its settings come first, in a group of their own }
    FFocusPart: TChartPart;
    FFocusLayout: TObject;
    FFocusGroup: TInspectorItem;
    function IsOfFocus(const AName: string): Boolean;
    procedure AddAxis(const APath: string; AFigure: TChartFigure; APart: TChartPart);
    procedure AddTrace(const APath: string; AFigure: TChartFigure; AIndex: Integer);
    function RowSetValue(ASender: TObject; AItem: TInspectorItem; var AValue: TValue): Boolean;
    procedure RowEditorClass(ASender: TObject; AItem: TInspectorItem; var AClass: TInspectorEditorClass);
    { the rows of ATarget's properties under AOwner; ANames, when given, are the only ones wanted }
    procedure AddRows(AOwner: TInspectorItem; const APath: string; ATarget: TObject; const ANames: TArray<string>;
      ADepth: Integer);
    procedure AddFigure(const APath: string; AFigure: TChartFigure);
    procedure Start;
    procedure Finish;
  public
    constructor Create(AInspector: TObjectInspector);
    destructor Destroy; override;
    { what was picked in the chart comes first, and open: the series AFocus, or the part APart (title, legend, an axis...) }
    procedure ShowChart(AChart: TChart; AFocus: TChartTrace = nil; APart: TChartPart = chpNone);
    { any object: the rows ANames, and one more that is not a property: its text goes to AOnExtra when it is changed }
    procedure ShowObject(const ACaption: string; ATarget: TObject; const ANames: TArray<string>; const AExtra, AExtraText: string;
      AOnExtra: TProc<string>);
    { the plots under one another: a figure to a plot }
    procedure ShowPanes(const AFigures: TArray<TChartFigure>);
    { after a row has changed its property: the chart is to be drawn again }
    property OnChanged: TProc read FOnChanged write FOnChanged;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Winapi.Windows,
  Vcl.DialogService,
  Charting.Types,
  Charting.Color;
{$ENDREGION}

const
  COLOR_KEY = 'color:';
  { more traces than this are not listed: a chart of a year's days has 365 }
  MOST_TRACES = 12;

type
  { a colour's row: a chip of the colour, and a dialog to choose another }
  TColorRowEditor = class(TManualInspectorEditor)
  public
    function ChipColor: TColor; override;
    function Edit: Boolean; override;
    function ExtraClick: Boolean; override;
    function GetAttributes: TInspectorEditorAttributes; override;
  end;

function TColorRowEditor.ChipColor: TColor;
begin
  var Color := ParseColor(GetValueText, Default(TChartColor)).Value;
  Result := TColor(RGB(Byte(Color shr 16), Byte(Color shr 8), Byte(Color)));
end;

function TColorRowEditor.Edit: Boolean;
begin
  var Color := ChipColor;
  Result := TDialogService.SelectColor(Color) and
    SetValueText(Format('#%.2x%.2x%.2x', [GetRValue(Color), GetGValue(Color), GetBValue(Color)]));
end;

function TColorRowEditor.ExtraClick: Boolean;
begin
  Result := Edit;
end;

function TColorRowEditor.GetAttributes: TInspectorEditorAttributes;
begin
  Result := [ieaColorChip, ieaDialog];
end;

{ #RRGGBB, with the alpha behind when it is not opaque }
function ColorText(AColor: TChartColor): string;
begin
  var Alpha := Byte(AColor.Value shr 24);
  Result := Format('#%.6x', [AColor.Value and $FFFFFF]);
  if Alpha <> 255 then
    Result := Result + Format('%.2x', [Alpha]);
end;

function IsColor(AType: TRttiType): Boolean;
begin
  Result := AType.Handle = TypeInfo(TChartColor);
end;

{ lists and the like are not rows }
function IsPart(AValue: TObject): Boolean;
begin
  Result := (AValue <> nil) and not (AValue is TStrings) and not AValue.ClassName.StartsWith('TList')
    and not AValue.ClassName.StartsWith('TObjectList') and not (AValue is TChartFigure);
end;

constructor TChartSettings.Create(AInspector: TObjectInspector);
begin
  inherited Create;
  FInspector := AInspector;
  FInspector.OnItemSetValue := RowSetValue;
  FInspector.OnGetEditorClass := RowEditorClass;
  FContext := TRttiContext.Create;
  FByKey := TDictionary<string, TSettingRow>.Create;
end;

destructor TChartSettings.Destroy;
begin
  FByKey.Free;
  inherited;
end;

procedure TChartSettings.RowEditorClass(ASender: TObject; AItem: TInspectorItem; var AClass: TInspectorEditorClass);
begin
  if AItem.Name.StartsWith(COLOR_KEY) then
    AClass := TColorRowEditor;
end;

procedure TChartSettings.AddRows(AOwner: TInspectorItem; const APath: string; ATarget: TObject;
  const ANames: TArray<string>; ADepth: Integer);

  function IsWanted(const AName: string): Boolean;
  begin
    Result := ANames = nil;
    for var Name in ANames do
      if SameText(Name, AName) then
        Exit(True);
  end;

begin
  var Parts: TArray<TRttiProperty> := [];
  for var Prop in FContext.GetType(ATarget.ClassType).GetProperties do
  begin
    if not IsWanted(Prop.Name) or not Prop.IsReadable then
      Continue;
    { a setting of the picked part is shown once, in the group of that part }
    if (ATarget = FFocusLayout) and (IsOfFocus(Prop.Name) <> (AOwner = FFocusGroup)) then
      Continue;

    var Kind := Prop.PropertyType.TypeKind;
    if Kind = tkClass then
    begin
      Parts := Parts + [Prop];
      Continue;
    end;
    if not Prop.IsWritable then
      Continue;

    var Value := Prop.GetValue(ATarget);
    var Key := APath + '.' + Prop.Name;
    var Row: TInspectorItem := nil;
    if IsColor(Prop.PropertyType) then
    begin
      Key := COLOR_KEY + Key;
      Row := FRows.AddProperty(AOwner, Key, mpkString);
      FRows.SetValueOf(Row, ColorText(Value.AsType<TChartColor>));
    end
    else if Prop.PropertyType.Handle = TypeInfo(Boolean) then
    begin
      Row := FRows.AddProperty(AOwner, Key, mpkBoolean);
      FRows.SetValueOf(Row, BoolToStr(Value.AsBoolean, True));
    end
    else if Kind = tkEnumeration then
    begin
      Row := FRows.AddProperty(AOwner, Key, mpkEnum);
      var Names: TArray<string> := [];
      var Data := GetTypeData(Prop.PropertyType.Handle);
      for var I := Data.MinValue to Data.MaxValue do
        Names := Names + [GetEnumName(Prop.PropertyType.Handle, I)];
      FRows.SetEnumOptions(Row, Names, Names);
      FRows.SetValueOf(Row, GetEnumName(Prop.PropertyType.Handle, Value.AsOrdinal));
    end
    else if Kind = tkFloat then
    begin
      Row := FRows.AddProperty(AOwner, Key, mpkFloat);
      FRows.SetValueOf(Row, FloatToStr(Value.AsExtended));
    end
    else if Kind in [tkInteger, tkInt64] then
    begin
      Row := FRows.AddProperty(AOwner, Key, mpkInteger);
      FRows.SetValueOf(Row, IntToStr(Value.AsInt64));
    end
    else if Kind in [tkUString, tkString, tkLString, tkWString] then
    begin
      Row := FRows.AddProperty(AOwner, Key, mpkString);
      FRows.SetValueOf(Row, Value.AsString);
    end
    else
      Continue;

    Row.Caption := Prop.Name;
    var Entry: TSettingRow;
    Entry.Target := ATarget;
    Entry.Prop := Prop;
    FByKey.AddOrSetValue(Key, Entry);
  end;

  { the objects inside come after the values, each closed until it is asked for }
  if ADepth <= 0 then
    Exit;
  for var Prop in Parts do
  begin
    var Inner := Prop.GetValue(ATarget).AsObject;
    if not IsPart(Inner) then
      Continue;

    var Part := FRows.AddProperty(AOwner, APath + '.' + Prop.Name + '.', mpkString);
    Part.Caption := Prop.Name;
    Part.ReadOnly := True;
    Part.Expandable := True;
    Part.Expanded := False;
    AddRows(Part, APath + '.' + Prop.Name, Inner, nil, ADepth - 1);
  end;
end;

procedure TChartSettings.AddFigure(const APath: string; AFigure: TChartFigure);
begin
  var Layout := AFigure.Layout;
  AddRows(FRows.AddCategory(APath + 'Layout', APath + 'Layout'), APath + 'Layout', Layout, nil, 0);

  for var Part in [chpXAxis, chpYAxis, chpXAxisTop, chpYAxisRight] do
    if Part <> FFocusPart then
      AddAxis(APath, AFigure, Part);

  for var I := 0 to Min(AFigure.Data.Count, MOST_TRACES) - 1 do
    if AFigure.Data[I] <> FFocus then
      AddTrace(APath, AFigure, I);
end;

procedure TChartSettings.AddAxis(const APath: string; AFigure: TChartFigure; APart: TChartPart);
begin
  var Layout := AFigure.Layout;
  var Axis := Layout.XAxis;
  var Name := 'XAxis';
  case APart of
    chpYAxis: begin Axis := Layout.YAxis; Name := 'YAxis'; end;
    chpXAxisTop: begin Axis := Layout.XAxisTop; Name := 'XAxisTop'; end;
    chpYAxisRight: begin Axis := Layout.YAxisRight; Name := 'YAxisRight'; end;
  end;

  var Path := APath + 'Layout.' + Name;
  var Group := FRows.AddCategory(Path, Path);
  Group.Expanded := APart = FFocusPart;
  AddRows(Group, Path, Axis, nil, 0);
end;

function TChartSettings.IsOfFocus(const AName: string): Boolean;
begin
  var Prefixes: TArray<string> := [];
  case FFocusPart of
    chpTitle: Prefixes := ['Title'];
    chpSubtitle: Prefixes := ['Subtitle'];
    chpLegend: Prefixes := ['Legend', 'ShowLegend'];
    chpPlot: Prefixes := ['Plot', 'Grid', 'Border', 'ShowBorder', 'SplitArea'];
    chpPaper: Prefixes := ['Paper', 'AutoMargin', 'LabelColor', 'LabelFont'];
  end;

  Result := False;
  for var Prefix in Prefixes do
    if AName.StartsWith(Prefix, True) then
      Exit(True);
end;

procedure TChartSettings.AddTrace(const APath: string; AFigure: TChartFigure; AIndex: Integer);
begin
  var Trace := AFigure.Data[AIndex];
  var Path := Format('%sData[%d]', [APath, AIndex]);
  var Caption := Path;
  if Trace.Name <> '' then
    Caption := Caption + ' ' + Trace.Name;
  var Group := FRows.AddCategory(Path, Caption);
  Group.Expanded := Trace = FFocus;
  AddRows(Group, Path, Trace, nil, 1);
end;

procedure TChartSettings.Start;
begin
  FByKey.Clear;
  FExtraKey := '';
  FOnExtra := nil;
  FRows := TManualInspectorSource.Create;
end;

procedure TChartSettings.Finish;
begin
  var Kept: IInspectorSource := FRows;
  FInspector.Source := Kept;
end;

procedure TChartSettings.ShowChart(AChart: TChart; AFocus: TChartTrace; APart: TChartPart);
const
  CAPTIONS: array[chpPaper..chpPlot] of string = ('Paper', 'Title', 'Subtitle', 'Legend', 'Plot');
begin
  FFocus := AFocus;
  FFocusPart := APart;
  FFocusLayout := nil;
  FFocusGroup := nil;
  Start;
  if APart in [chpXAxis, chpYAxis, chpXAxisTop, chpYAxisRight] then
    AddAxis('', AChart.Figure, APart)
  else if APart in [chpPaper..chpPlot] then
  begin
    FFocusLayout := AChart.Figure.Layout;
    FFocusGroup := FRows.AddCategory(CAPTIONS[APart], CAPTIONS[APart]);
    AddRows(FFocusGroup, 'Layout', FFocusLayout, nil, 0);
  end;
  if (AFocus <> nil) and (AChart.Figure.Data.IndexOf(AFocus) >= 0) then
    AddTrace('', AChart.Figure, AChart.Figure.Data.IndexOf(AFocus));
  AddRows(FRows.AddCategory('Chart', 'Chart'), 'Chart', AChart, ['ThemeColors', 'Interactive', 'ShowTooltip'], 0);
  AddFigure('', AChart.Figure);
  Finish;
  FFocus := nil;
  FFocusPart := chpNone;
  FFocusLayout := nil;
  FFocusGroup := nil;
end;

procedure TChartSettings.ShowObject(const ACaption: string; ATarget: TObject; const ANames: TArray<string>; const AExtra,
  AExtraText: string; AOnExtra: TProc<string>);
begin
  Start;
  var Group := FRows.AddCategory(ACaption, ACaption);
  AddRows(Group, ACaption, ATarget, ANames, 0);
  if AExtra <> '' then
  begin
    FExtraKey := 'extra:' + AExtra;
    FOnExtra := AOnExtra;
    var Row := FRows.AddProperty(Group, FExtraKey, mpkString);
    Row.Caption := AExtra;
    FRows.SetValueOf(Row, AExtraText);
  end;

  Finish;
end;

procedure TChartSettings.ShowPanes(const AFigures: TArray<TChartFigure>);
begin
  Start;
  for var I := 0 to High(AFigures) do
    AddFigure(Format('Pane[%d].', [I]), AFigures[I]);
  Finish;
end;

function TChartSettings.RowSetValue(ASender: TObject; AItem: TInspectorItem; var AValue: TValue): Boolean;
begin
  var Text := Trim(AValue.AsString);
  if FRows.GetValueOf(AItem) = Text then
    Exit(False);

  if (FExtraKey <> '') and (AItem.Name = FExtraKey) then
  begin
    FOnExtra(Text);
    if Assigned(FOnChanged) then
      FOnChanged();
    Exit(True);
  end;

  var Row: TSettingRow;
  if not FByKey.TryGetValue(AItem.Name, Row) then
    Exit(False);

  { what cannot be read as the property's type leaves the chart and the row as they were }
  try
    var Kind := Row.Prop.PropertyType.TypeKind;
    var Handle := Row.Prop.PropertyType.Handle;
    if IsColor(Row.Prop.PropertyType) then
    begin
      var Before := Row.Prop.GetValue(Row.Target).AsType<TChartColor>;
      var Color := ParseColor(Text, Before);
      if (Color.Value = Before.Value) and not SameText(Text, ColorText(Before)) then
        Exit(False);
      Row.Prop.SetValue(Row.Target, TValue.From<TChartColor>(Color));
    end
    else if Handle = TypeInfo(Boolean) then
      Row.Prop.SetValue(Row.Target, TValue.From<Boolean>(SameText(Text, 'True')))
    else if Kind = tkEnumeration then
    begin
      var Ordinal := GetEnumValue(Handle, Text);
      if Ordinal < 0 then
        Exit(False);
      Row.Prop.SetValue(Row.Target, TValue.FromOrdinal(Handle, Ordinal));
    end
    else if Handle = TypeInfo(Single) then
      Row.Prop.SetValue(Row.Target, TValue.From<Single>(StrToFloat(Text)))
    else if Kind = tkFloat then
      Row.Prop.SetValue(Row.Target, TValue.From<Double>(StrToFloat(Text)))
    else if Kind = tkInt64 then
      Row.Prop.SetValue(Row.Target, TValue.From<Int64>(StrToInt64(Text)))
    else if Kind = tkInteger then
      Row.Prop.SetValue(Row.Target, TValue.From<Integer>(StrToInt(Text)))
    else
      Row.Prop.SetValue(Row.Target, TValue.From<string>(AValue.AsString));
  except
    on EConvertError do
      Exit(False);
  end;

  Result := True;
  if Assigned(FOnChanged) then
    FOnChanged();
end;

end.
