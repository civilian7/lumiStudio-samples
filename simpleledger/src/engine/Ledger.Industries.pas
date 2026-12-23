unit Ledger.Industries;

{ The industry codes of the National Tax Service with their expense rates (notice 2026-14, for the income of 2025) and what
  belongs to each. A new list comes each spring for the year before: tools/gen_industries.py makes industries.txt of it. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types;
{$ENDREGION}

type
  { the rates in tenths of a percent }
  TIndustry = record
    Code: string;
    Simple: Integer;
    { of the revenue over 40 million won of one who sells their own services; 0 none }
    SimpleOver: Integer;
    Standard: Integer;
    { the division and the class of the standard classification }
    Division: string;
    ClassName: string;
    { as the notice calls it, with the kind of business before a slash }
    Caption: string;
    { as the classification calls it }
    Detail: string;
    { what belongs to it, examples, and what belongs elsewhere }
    Description: string;
    { which limit of revenue decides who may keep this kind of book: article 208 (5) 2 of the decree }
    function ScaleGroup: TScaleGroup;
  end;

const
  RatesYear = 2025;

function FindIndustry(const ACode: string; out AIndustry: TIndustry): Boolean;
{ those with every word of the text, or whose code begins with it; the ones named so come first, all of them for '' }
function SearchIndustries(const AText: string): TArray<TIndustry>;
function IndustrySheet(const AIndustries: TArray<TIndustry>): TSheet;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.Types;
{$ENDREGION}

const
  { in the "resources" of the project }
  ListResource = 'INDUSTRIES';
  { what does not belong to an industry is told after this }
  ExceptMarks: array[0..1] of string = ('<제 외>', '<제외>');

var
  { in the order of the codes; read when first wanted }
  Industries: TArray<TIndustry>;

function Every: TArray<TIndustry>;
begin
  if Industries = nil then
  begin
    var Source := autofree TResourceStream.Create(HInstance, ListResource, RT_RCDATA);
    var Bytes: TBytes := nil;
    SetLength(Bytes, Source.Size);
    Source.ReadBuffer(Bytes[0], Length(Bytes));
    var Lines := TEncoding.UTF8.GetString(Bytes).Split([#10]);
    var Read: TArray<TIndustry> := nil;
    SetLength(Read, Length(Lines));
    for var I := 0 to High(Lines) do
    begin
      var Fields := Lines[I].Split([#9]);
      Read[I].Code := Fields[0];
      Read[I].Simple := StrToInt(Fields[1]);
      Read[I].SimpleOver := StrToInt(Fields[2]);
      Read[I].Standard := StrToInt(Fields[3]);
      Read[I].Division := Fields[4];
      Read[I].ClassName := Fields[5];
      Read[I].Caption := Fields[6];
      Read[I].Detail := Fields[7];
      Read[I].Description := Fields[8].Replace('\n', #13#10);
    end;
    Industries := Read;
  end;
  Result := Industries;
end;

function TIndustry.ScaleGroup: TScaleGroup;
begin
  { baths are the one exception of the rule (article 95-2) }
  if Detail = '욕탕업' then
    Exit(sgIndustry);
  if ClassName = '상품 중개업' then
    Exit(sgIndustry);
  if ClassName = '비주거용 건물 건설업' then
    Exit(sgTrade);
  if ClassName = '부동산 개발 및 공급업' then
    Exit(if Detail.StartsWith('주거용') then sgIndustry else sgTrade);

  Result := sgTrade;
  for var Name in ['제조업', '숙박 및 음식점업', '전기, 가스', '수도, 하수', '건설업', '운수 및 창고업', '정보통신업',
    '금융 및 보험업'] do
    if Division.StartsWith(Name) then
      Exit(sgIndustry);
  for var Name in ['부동산업', '전문, 과학', '사업시설 관리', '교육서비스업', '보건업', '예술, 스포츠', '협회 및 단체',
    '가구 내'] do
    if Division.StartsWith(Name) then
      Exit(sgService);
end;

function FindIndustry(const ACode: string; out AIndustry: TIndustry): Boolean;
begin
  AIndustry := Default(TIndustry);
  var List := Every;
  var First := 0;
  var Last := High(List);
  while First <= Last do
  begin
    var Middle := (First + Last) div 2;
    if List[Middle].Code = ACode then
    begin
      AIndustry := List[Middle];
      Exit(True);
    end;
    if List[Middle].Code < ACode then
      First := Middle + 1
    else
      Last := Middle - 1;
  end;
  Result := False;
end;

function HasEvery(const AText: string; const AWords: TArray<string>): Boolean;
begin
  for var Word in AWords do
    if Pos(Word, AText) = 0 then
      Exit(False);
  Result := True;
end;

function SearchIndustries(const AText: string): TArray<TIndustry>;
begin
  Result := nil;
  var Words: TArray<string> := nil;
  for var Word in AnsiLowerCase(AText).Split([' ']) do
    if Word <> '' then
      Words := Words + [Word];
  if Words = nil then
    Exit(Every);

  var Named: TArray<TIndustry> := nil;
  var Described: TArray<TIndustry> := nil;
  for var Industry in Every do
  begin
    var Names := AnsiLowerCase(Industry.Caption + ' ' + Industry.Detail);
    var Belongs := Industry.Description;
    for var Mark in ExceptMarks do
      if Pos(Mark, Belongs) > 0 then
        Belongs := Copy(Belongs, 1, Pos(Mark, Belongs) - 1);
    if ((Length(Words) = 1) and Industry.Code.StartsWith(Words[0])) or HasEvery(Names, Words) then
      Named := Named + [Industry]
    else if HasEvery(Names + ' ' + AnsiLowerCase(Industry.ClassName + ' ' + Belongs), Words) then
      Described := Described + [Industry];
  end;
  Result := Named + Described;
end;

function IndustrySheet(const AIndustries: TArray<TIndustry>): TSheet;
begin
  Result := Default(TSheet);
  Result.Title := '업종코드';
  Result.AddColumn('코드', 18, caCenter);
  Result.AddColumn('업종', 72);
  Result.AddColumn('세부 분류', 78);
  for var Industry in AIndustries do
    Result.AddRow([Industry.Code, Industry.Caption, Industry.Detail]);
end;

end.
