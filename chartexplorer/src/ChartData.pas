unit ChartData;

{ One file of the data folder: its fields as the arrays the chart library takes. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Json;
{$ENDREGION}

type
  TNumbers = TArray<Double>;
  TNumberGrid = TArray<TNumbers>;

  TChartData = class
  private
    FRoot: TJsonObject;
    FText: string;
    function NumbersOf(AList: TJsonArray): TNumbers;
    function TextsOf(AList: TJsonArray): TArray<string>;
    function Field(const AField: string): TJsonArray;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;

    /// <summary>A list of numbers; a null is NaN, which the charts leave out.</summary>
    function Numbers(const AField: string): TNumbers;
    /// <summary>A list of lists of numbers.</summary>
    function Grid(const AField: string): TNumberGrid;
    /// <summary>A list of texts.</summary>
    function Texts(const AField: string): TArray<string>;
    /// <summary>A list of lists of texts.</summary>
    function TextGrid(const AField: string): TArray<TArray<string>>;
    /// <summary>A list of ISO dates ("2025-01-31", with a time or not) as TDateTime numbers.</summary>
    function Dates(const AField: string): TNumbers;
    /// <summary>One number.</summary>
    function Number(const AField: string): Double;
    /// <summary>One text.</summary>
    function Caption(const AField: string): string;
    /// <summary>An object as JSON text (a map, a figure).</summary>
    function Json(const AField: string): string;
    /// <summary>Who published the data, and under what licence.</summary>
    function Source: string;

    /// <summary>The file as it is.</summary>
    property Text: string read FText;
  end;

/// <summary>0, 1, 2 ... ACount - 1: the positions of a category axis.</summary>
function Positions(ACount: Integer): TNumbers;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.DateUtils,
  System.IOUtils;
{$ENDREGION}

function Positions(ACount: Integer): TNumbers;
begin
  SetLength(Result, ACount);
  for var I := 0 to ACount - 1 do
    Result[I] := I;
end;

constructor TChartData.Create(const AFileName: string);
begin
  inherited Create;
  FText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  FRoot := TJsonBaseObject.Parse(FText) as TJsonObject;
end;

destructor TChartData.Destroy;
begin
  FRoot.Free;
  inherited;
end;

{ a field that is missing is a mistake in the sample: say so rather than draw an empty chart }
function TChartData.Field(const AField: string): TJsonArray;
begin
  if FRoot.Types[AField] <> jdtArray then
    raise EArgumentException.CreateFmt('자료에 "%s" 배열이 없습니다.', [AField]);

  Result := FRoot.A[AField];
end;

function TChartData.NumbersOf(AList: TJsonArray): TNumbers;
begin
  SetLength(Result, AList.Count);
  for var I := 0 to AList.Count - 1 do
    if AList.Types[I] in [jdtInt, jdtLong, jdtULong, jdtFloat] then
      Result[I] := AList.F[I]
    else
      Result[I] := NaN;
end;

function TChartData.TextsOf(AList: TJsonArray): TArray<string>;
begin
  SetLength(Result, AList.Count);
  for var I := 0 to AList.Count - 1 do
    Result[I] := AList.S[I];
end;

function TChartData.Numbers(const AField: string): TNumbers;
begin
  Result := NumbersOf(Field(AField));
end;

function TChartData.Grid(const AField: string): TNumberGrid;
begin
  var List := Field(AField);
  SetLength(Result, List.Count);
  for var I := 0 to List.Count - 1 do
    Result[I] := NumbersOf(List.A[I]);
end;

function TChartData.Texts(const AField: string): TArray<string>;
begin
  Result := TextsOf(Field(AField));
end;

function TChartData.TextGrid(const AField: string): TArray<TArray<string>>;
begin
  var List := Field(AField);
  SetLength(Result, List.Count);
  for var I := 0 to List.Count - 1 do
    Result[I] := TextsOf(List.A[I]);
end;

function TChartData.Dates(const AField: string): TNumbers;
begin
  var List := Field(AField);
  SetLength(Result, List.Count);
  for var I := 0 to List.Count - 1 do
  begin
    var Stamp := List.S[I];
    Result[I] := EncodeDate(StrToInt(Copy(Stamp, 1, 4)), StrToInt(Copy(Stamp, 6, 2)), StrToInt(Copy(Stamp, 9, 2)));
    if Length(Stamp) >= 16 then
      Result[I] := Result[I] + EncodeTime(StrToInt(Copy(Stamp, 12, 2)), StrToInt(Copy(Stamp, 15, 2)), 0, 0);
  end;
end;

function TChartData.Number(const AField: string): Double;
begin
  Result := FRoot.F[AField];
end;

function TChartData.Caption(const AField: string): string;
begin
  Result := FRoot.S[AField];
end;

function TChartData.Json(const AField: string): string;
begin
  if FRoot.Types[AField] <> jdtObject then
    raise EArgumentException.CreateFmt('자료에 "%s" 객체가 없습니다.', [AField]);

  Result := FRoot.O[AField].ToJSON(False);
end;

function TChartData.Source: string;
begin
  if FRoot.Types['source'] <> jdtObject then
    Exit('');

  var Origin := FRoot.O['source'];
  Result := Origin.S['name'] + ' · ' + Origin.S['license'];
end;

end.
