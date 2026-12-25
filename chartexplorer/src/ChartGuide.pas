unit ChartGuide;

{ The page a chart has beside its picture, as Markdown: what the chart is (src\Descriptions.md), the fields it reads
  out of its data file and how they reach the chart, and the procedure that draws it. }

interface

{$REGION 'uses'}
uses
  ChartData,
  ChartCatalog;
{$ENDREGION}

const
  { the page's two links about the data file; the form opens the file, or its folder with the file picked }
  OPEN_DATA_LINK = 'https://chartexplorer.invalid/open-data';
  SHOW_DATA_LINK = 'https://chartexplorer.invalid/show-data';

/// <summary>The page of AEntry. AData is its data file, AFileName that file's name.</summary>
function GuideMarkdown(AEntry: TChartEntry; AData: TChartData; const AFileName: string): string;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Math,
  System.Generics.Collections;
{$ENDREGION}

const
  SHOWN = 5;

type
  { one "Data.Numbers('years')" of the source }
  TFieldUse = record
    Method: string;
    Field: string;
  end;

function Plain(AValue: Double): string;
begin
  if IsNan(AValue) then
    Exit('null');
  Result := FloatToStr(RoundTo(AValue, -4), TFormatSettings.Invariant);
end;

function Counted(ACount: Integer; const AFirst: string): string;
begin
  Result := AFirst;
  if ACount > SHOWN then
    Result := Result + ', …';
  Result := Result + Format(' (%d개)', [ACount]);
end;

function FirstNumbers(const AValues: TNumbers): string;
begin
  Result := '';
  for var I := 0 to Min(SHOWN, Length(AValues)) - 1 do
    Result := Result + (if I > 0 then ', ' else '') + Plain(AValues[I]);
  Result := Counted(Length(AValues), Result);
end;

function FirstDates(const AValues: TNumbers): string;
begin
  Result := '';
  for var I := 0 to Min(SHOWN, Length(AValues)) - 1 do
    Result := Result + (if I > 0 then ', ' else '') + FormatDateTime('yyyy-mm-dd', AValues[I]);
  Result := Counted(Length(AValues), Result);
end;

function FirstTexts(const AValues: TArray<string>): string;
begin
  Result := '';
  for var I := 0 to Min(SHOWN, Length(AValues)) - 1 do
    Result := Result + (if I > 0 then ', ' else '') + AValues[I].Replace('|', '/');
  Result := Counted(Length(AValues), Result);
end;

function Shortened(const AText: string): string;
begin
  Result := AText.Replace(#13, '').Replace(#10, ' ').Replace('|', '/');
  if Length(Result) > 60 then
    Result := Result.Substring(0, 60) + ' …';
end;

{ every Data.<method>('<field>') of the source, once each, in the order they are read }
function FieldUses(const ASource: string): TArray<TFieldUse>;
const
  MARK = 'Data.';
begin
  var Found := autofree TList<TFieldUse>.Create;
  var Seen := autofree TStringList.Create;
  var Place := ASource.IndexOf(MARK);
  while Place >= 0 do
  begin
    var Open := ASource.IndexOf('(''', Place);
    var Close := if Open >= 0 then ASource.IndexOf('''', Open + 2) else -1;
    var Use: TFieldUse;
    Use.Method := if Open >= 0 then ASource.Substring(Place + Length(MARK), Open - Place - Length(MARK)) else '';
    if (Close >= 0) and (Use.Method <> '') and (Use.Method.IndexOfAny([' ', '.', ')', ';', #10]) < 0) then
    begin
      Use.Field := ASource.Substring(Open + 2, Close - Open - 2);
      if Seen.IndexOf(Use.Method + ' ' + Use.Field) < 0 then
      begin
        Seen.Add(Use.Method + ' ' + Use.Field);
        Found.Add(Use);
      end;
    end;

    Place := ASource.IndexOf(MARK, Place + Length(MARK));
  end;

  Result := Found.ToArray;
end;

{ what the method gives the program, and the first values of the field }
procedure Described(AData: TChartData; const AUse: TFieldUse; out AGives, AValues: string);
begin
  AGives := '';
  AValues := '';
  try
    if AUse.Method = 'Numbers' then
    begin
      AGives := '숫자 배열';
      AValues := FirstNumbers(AData.Numbers(AUse.Field));
    end
    else if AUse.Method = 'Dates' then
    begin
      AGives := '날짜 배열 (TDateTime)';
      AValues := FirstDates(AData.Dates(AUse.Field));
    end
    else if AUse.Method = 'Texts' then
    begin
      AGives := '글 배열';
      AValues := FirstTexts(AData.Texts(AUse.Field));
    end
    else if AUse.Method = 'Grid' then
    begin
      AGives := '숫자 배열의 배열';
      var Rows := AData.Grid(AUse.Field);
      AValues := Format('%d줄, 첫 줄: %s', [Length(Rows), if Length(Rows) > 0 then FirstNumbers(Rows[0]) else '']);
    end
    else if AUse.Method = 'TextGrid' then
    begin
      AGives := '글 배열의 배열';
      var Rows := AData.TextGrid(AUse.Field);
      AValues := Format('%d줄, 첫 줄: %s', [Length(Rows), if Length(Rows) > 0 then FirstTexts(Rows[0]) else '']);
    end
    else if AUse.Method = 'Number' then
    begin
      AGives := '숫자 하나';
      AValues := Plain(AData.Number(AUse.Field));
    end
    else if AUse.Method = 'Caption' then
    begin
      AGives := '글 하나';
      AValues := Shortened(AData.Caption(AUse.Field));
    end
    else if AUse.Method = 'Json' then
    begin
      AGives := 'JSON 글 그대로';
      AValues := '`' + Shortened(AData.Json(AUse.Field)).Replace('`', '''') + '`';
    end;
  except
    { the field's name is put together in the code: the table has the name alone }
    on Exception do
      AValues := '';
  end;
end;

{ the file's first lines, the long ones shortened; ACut says whether anything was left out }
function Excerpt(const AText: string; out ACut: Boolean): string;
const
  LINES = 60;
  WIDTH = 160;
begin
  var All := autofree TStringList.Create;
  All.Text := AText;
  ACut := All.Count > LINES;

  var Kept := autofree TStringList.Create;
  for var I := 0 to Min(LINES, All.Count) - 1 do
    if Length(All[I]) > WIDTH then
    begin
      Kept.Add(All[I].Substring(0, WIDTH) + ' …');
      ACut := True;
    end
    else
      Kept.Add(All[I]);

  if All.Count > LINES then
    Kept.Add('…');
  Result := Kept.Text.TrimRight;
end;

{ the Add... methods the source calls, once each }
function AddCalls(const ASource: string): string;
const
  MARK = '.Add';
begin
  var Seen := autofree TStringList.Create;
  var Place := ASource.IndexOf(MARK);
  while Place >= 0 do
  begin
    var Open := ASource.IndexOf('(', Place);
    if Open > Place then
    begin
      var Name := ASource.Substring(Place + 1, Open - Place - 1);
      if (Name.IndexOfAny([' ', '.', ';', #10]) < 0) and (Seen.IndexOf(Name) < 0) and (Name <> 'Add') then
        Seen.Add(Name);
    end;

    Place := ASource.IndexOf(MARK, Place + Length(MARK));
  end;

  Result := '';
  for var I := 0 to Seen.Count - 1 do
    Result := Result + (if I > 0 then ', ' else '') + '`' + Seen[I] + '`';
end;

function GuideMarkdown(AEntry: TChartEntry; AData: TChartData; const AFileName: string): string;
begin
  var Page := autofree TStringList.Create;
  Page.Add('# ' + AEntry.Title);
  Page.Add('');

  var Parts := AEntry.About;
  for var I := 0 to Length(Parts) div 2 - 1 do
  begin
    Page.Add('## ' + Parts[I * 2]);
    Page.Add('');
    Page.Add(Parts[I * 2 + 1]);
    Page.Add('');
  end;

  var Source := AEntry.SourceText;
  var Fields := FieldUses(Source);

  Page.Add('## 자료를 넘기는 방법');
  Page.Add('');
  Page.Add(Format('자료는 `data\%s` 에 있다 (출처: %s). JSON 파일이고, `TChartData` 가 필드 하나를 배열 하나로 꺼내 준다. ' +
    '차트는 파일을 모른다. 배열만 받는다.', [AFileName, AData.Source]));
  Page.Add('');
  if Length(Fields) > 0 then
  begin
    Page.Add('이 차트가 읽는 필드:');
    Page.Add('');
    Page.Add('| 필드 | 꺼내는 호출 | 받는 것 | 값 |');
    Page.Add('|---|---|---|---|');
    for var Use in Fields do
    begin
      var Gives, Values: string;
      Described(AData, Use, Gives, Values);
      Page.Add(Format('| `%s` | `Data.%s(''%s'')` | %s | %s |', [Use.Field, Use.Method, Use.Field, Gives, Values]));
    end;

    Page.Add('');
  end;

  var Calls := AddCalls(Source);
  if Assigned(AEntry.DrawStock) then
    Page.Add('주식 차트(`TStockChart`)는 날짜, 시가, 고가, 저가, 종가, 거래량 배열을 한 번에 받는다. 봉의 종류, 지표, ' +
      '그리기 도구는 그 뒤에 속성과 메서드로 정한다.')
  else if Assigned(AEntry.DrawPanes) then
    Page.Add('영역마다 그림(`TChartFigure`)이 하나씩 있다. `AddPane` 이 돌려준 그림에 배열을 넘기고, 가로축은 모든 영역이 함께 쓴다.')
  else if Calls <> '' then
    Page.Add(Format('꺼낸 배열은 `Chart.Figure` 의 %s 에 인자로 넘긴다. 돌려받은 계열(`TChartTrace`)의 속성으로 색과 모양을 ' +
      '정한다. 가로 값과 세로 값의 배열은 길이가 같아야 한다.', [Calls]))
  else
    Page.Add('이 차트는 배열 대신 글(JSON, CSS)을 통째로 넘긴다. 차트가 그 글을 읽어 계열과 배치를 만든다.');
  Page.Add('');

  Page.Add('## 소스');
  Page.Add('');
  Page.Add(Format('`src\%s.pas` 의 `%s` 다. 트리에서 이 차트를 고르면 이 프로시저가 불린다.',
    [AEntry.UnitName, AEntry.Routine]));
  Page.Add('');
  Page.Add('```pascal');
  Page.Add(Source.TrimRight);
  Page.Add('```');
  Page.Add('');

  Page.Add('## 자료 파일');
  Page.Add('');
  var Cut: Boolean;
  var Json := Excerpt(AData.Text, Cut);
  if Cut then
    Page.Add(Format('`data\%s` 의 앞부분이다. 파일 전체는 %s자라서 긴 줄과 뒤쪽은 줄였다.',
      [AFileName, FormatFloat('#,##0', Length(AData.Text))]))
  else
    Page.Add(Format('`data\%s` 전체다.', [AFileName]));
  Page.Add('');
  Page.Add(Format('[원본 파일 열기](%s) · [폴더에서 보기](%s)', [OPEN_DATA_LINK, SHOW_DATA_LINK]));
  Page.Add('');
  Page.Add('```json');
  Page.Add(Json);
  Page.Add('```');

  Result := Page.Text;
end;

end.
