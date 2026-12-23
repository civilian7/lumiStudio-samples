unit Ledger.Depreciation;

{ How much of an asset may be written off in a year: articles 62 to 71 of the Income Tax Act's decree. Without the
  database, so that it can be tested by itself. }

interface

{$REGION 'uses'}
uses
  Ledger.Types;
{$ENDREGION}

type
  TWriteOff = record
    { cost x rate, or what is left x rate, for the months used }
    Calculated: Int64;
    { with the rest of the last year added, and the memorandum value kept: what may be booked }
    Limit: Int64;
  end;

{ in thousandths; 0 when there is none for that life (2 to 60 years) }
function DepreciationRate(AMethod: TDepreciationMethod; ALifeYears: Integer): Integer;

{ the months of a year the asset was used in, a part of a month being a month; 0 not used in it }
function MonthsUsed(AYear: Integer; const AFrom, AUntil: string): Integer;

{ ACost with what was added to the asset, AAccumulated before the year }
function YearlyWriteOff(AMethod: TDepreciationMethod; ALifeYears: Integer; ACost, AAccumulated: Int64;
  AMonths: Integer): TWriteOff;

{ the usual method and life of a kind; ALifeYears 0 when it depends on the industry }
procedure UsualDepreciation(AKind: TAssetKind; out AMethod: TDepreciationMethod; out ALifeYears: Integer);
{ buildings, intangibles and land have no choice }
function MethodAllowed(AKind: TAssetKind; AMethod: TDepreciationMethod): Boolean;

implementation

const
  { the table of depreciation rates for 2 to 60 years }
  StraightLine: array[2..60] of Integer = (500, 333, 250, 200, 166, 142, 125, 111, 100, 90, 83, 76, 71, 66, 62, 58, 55,
    52, 50, 48, 46, 44, 42, 40, 39, 37, 36, 35, 34, 33, 32, 31, 30, 29, 28, 27, 27, 26, 25, 25, 24, 24, 23, 23, 22, 22,
    21, 21, 20, 20, 20, 19, 19, 19, 18, 18, 18, 17, 17);
  DecliningBalance: array[2..60] of Integer = (777, 632, 528, 451, 394, 349, 313, 284, 259, 239, 221, 206, 193, 182, 171,
    162, 154, 146, 140, 133, 128, 123, 118, 113, 109, 106, 102, 99, 96, 93, 90, 87, 85, 83, 80, 78, 76, 74, 73, 71, 69,
    68, 66, 65, 64, 62, 61, 60, 59, 58, 56, 55, 54, 54, 53, 52, 51, 50, 49);
  MemorandumValue = 1000;

function DepreciationRate(AMethod: TDepreciationMethod; ALifeYears: Integer): Integer;
begin
  Result := 0;
  if (ALifeYears >= Low(StraightLine)) and (ALifeYears <= High(StraightLine)) then
    if AMethod = dmStraightLine then
      Result := StraightLine[ALifeYears]
    else if AMethod = dmDecliningBalance then
      Result := DecliningBalance[ALifeYears];
end;

function MonthsUsed(AYear: Integer; const AFrom, AUntil: string): Integer;
begin
  var FirstMonth := 1;
  var LastMonth := 12;
  if (YearOf(AFrom) > AYear) or ((AUntil <> '') and (YearOf(AUntil) < AYear)) then
    Exit(0);
  if YearOf(AFrom) = AYear then
    FirstMonth := MonthOf(AFrom);
  if (AUntil <> '') and (YearOf(AUntil) = AYear) then
    LastMonth := MonthOf(AUntil);
  Result := if LastMonth < FirstMonth then 0 else LastMonth - FirstMonth + 1;
end;

function YearlyWriteOff(AMethod: TDepreciationMethod; ALifeYears: Integer; ACost, AAccumulated: Int64;
  AMonths: Integer): TWriteOff;
begin
  Result.Calculated := 0;
  Result.Limit := 0;

  var Rate := DepreciationRate(AMethod, ALifeYears);
  var BookValue := ACost - AAccumulated;
  var FivePercent := ACost div 20;
  var Memorandum: Int64 := if FivePercent < MemorandumValue then FivePercent else MemorandumValue;
  if (Rate = 0) or (AMonths <= 0) or (BookValue <= Memorandum) then
    Exit;

  var Base := if AMethod = dmStraightLine then ACost else BookValue;
  { to the nearest won, as in the case books of the Tax Service: 4,794,135.86 is 4,794,136; a half stays in the asset }
  var Divisor: Int64 := 12000;
  var Months := if AMonths < 12 then AMonths else 12;
  Result.Calculated := (Base * Rate * Months * 2 + Divisor - 1) div (Divisor * 2);
  Result.Limit := Result.Calculated;

  { declining: the first year that leaves five percent or less takes the rest too (article 71) }
  if (AMethod = dmDecliningBalance) and (BookValue - Result.Limit <= FivePercent) then
    Result.Limit := BookValue;
  if BookValue - Result.Limit < Memorandum then
    Result.Limit := BookValue - Memorandum;
end;

procedure UsualDepreciation(AKind: TAssetKind; out AMethod: TDepreciationMethod; out ALifeYears: Integer);
begin
  AMethod := dmDecliningBalance;
  ALifeYears := 0;
  case AKind of
    akBuilding:
      begin
        AMethod := dmStraightLine;
        ALifeYears := 40;
      end;
    akVehicle, akFixture: ALifeYears := 5;
    akIntangible:
      begin
        AMethod := dmStraightLine;
        ALifeYears := 5;
      end;
    akLand: AMethod := dmNone;
  end;
end;

function MethodAllowed(AKind: TAssetKind; AMethod: TDepreciationMethod): Boolean;
begin
  case AKind of
    akBuilding, akIntangible: Result := AMethod = dmStraightLine;
    akLand: Result := AMethod = dmNone;
  else
    Result := AMethod in [dmStraightLine, dmDecliningBalance];
  end;
end;

end.
