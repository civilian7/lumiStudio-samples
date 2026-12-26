unit KoreanClockComponent;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  System.Math,

  Vcl.Controls,
  Vcl.Direct2D,
  Vcl.Graphics,
  Vcl.ExtCtrls;

const
  // 연노랑 형광색 #F0FF50
  NEON_YELLOW = TColor($0050FFF0);

type
  TKoreanClock = class(TCustomControl)
  private
    FActiveColor: TColor;
    FActiveIndices: TArray<TPoint>;
    FBackgroundColor: TColor;
    FFontName: string;
    FGridLayout: array[0..4, 0..4] of string;
    FInactiveColor: TColor;
    FTimer: TTimer;

    function  GetActiveIndicesForTime(AHour, AMinute: Integer): TArray<TPoint>;
    function  IsActiveCell(ARow, ACol: Integer): Boolean;
    function  NeonCoreColor: TColor;
    procedure InitializeGrid;
    procedure OnTimerTick(Sender: TObject);
    procedure SetActiveColor(const Value: TColor);
    procedure SetBackgroundColor(const Value: TColor);
    procedure SetFontName(const Value: string);
    procedure SetInactiveColor(const Value: TColor);
    procedure UpdateActiveIndices;
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure UpdateTime;
  published
    property ActiveColor: TColor read FActiveColor write SetActiveColor default NEON_YELLOW;
    property InactiveColor: TColor read FInactiveColor write SetInactiveColor default clGray;
    property BackgroundColor: TColor read FBackgroundColor write SetBackgroundColor default clBlack;
    property FontName: string read FFontName write SetFontName;

    property Align;
    property Anchors;
    property Enabled;
    property PopupMenu;
    property Visible;
    property OnMouseDown;
  end;

implementation

uses
  System.DateUtils;

{ TKoreanClock }

constructor TKoreanClock.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  Width := 400;
  Height := 400;

  FActiveColor := NEON_YELLOW;
  FInactiveColor := clGray;
  FBackgroundColor := clBlack;
  FFontName := '맑은 고딕';

  InitializeGrid;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 1000;
  FTimer.OnTimer := OnTimerTick;
  FTimer.Enabled := True;

  UpdateTime;
end;

destructor TKoreanClock.Destroy;
begin
  FTimer.Free;

  inherited;
end;

procedure TKoreanClock.InitializeGrid;
begin
  // 한글시계 그리드 레이아웃
  FGridLayout[0, 0] := '열'; FGridLayout[0, 1] := '한'; FGridLayout[0, 2] := '다';
  FGridLayout[0, 3] := '세'; FGridLayout[0, 4] := '네';

  FGridLayout[1, 0] := '두'; FGridLayout[1, 1] := '여'; FGridLayout[1, 2] := '섯';
  FGridLayout[1, 3] := '일'; FGridLayout[1, 4] := '곱';

  FGridLayout[2, 0] := '여'; FGridLayout[2, 1] := '덟'; FGridLayout[2, 2] := '아';
  FGridLayout[2, 3] := '홉'; FGridLayout[2, 4] := '시';

  FGridLayout[3, 0] := '자'; FGridLayout[3, 1] := '정'; FGridLayout[3, 2] := '이';
  FGridLayout[3, 3] := '삼'; FGridLayout[3, 4] := '십';

  FGridLayout[4, 0] := '사'; FGridLayout[4, 1] := '오'; FGridLayout[4, 2] := '십';
  FGridLayout[4, 3] := '오'; FGridLayout[4, 4] := '분';
end;

function TKoreanClock.GetActiveIndicesForTime(AHour, AMinute: Integer): TArray<TPoint>;
var
  Indices: TArray<TPoint>;
  Count: Integer;
  IsMidnight: Boolean;

  procedure AddIndex(Row, Col: Integer);
  begin
    SetLength(Indices, Count + 1);
    Indices[Count] := TPoint.Create(Col, Row);
    Inc(Count);
  end;

begin
  Count := 0;
  SetLength(Indices, 0);

  IsMidnight := (AHour = 0) and (AMinute = 0);

  // 시간 표시 (12시간 형식)
  AHour := AHour mod 12;
  if AHour = 0 then AHour := 12;

  case AHour of
    1: AddIndex(0, 1);  // 한
    2: AddIndex(1, 0);  // 두
    3: AddIndex(0, 3);  // 세
    4: AddIndex(0, 4);  // 네
    5: begin AddIndex(0, 2); AddIndex(1, 2); end;  // 다섯
    6: begin AddIndex(1, 1); AddIndex(1, 2); end;  // 여섯
    7: begin AddIndex(1, 3); AddIndex(1, 4); end;  // 일곱
    8: begin AddIndex(2, 0); AddIndex(2, 1); end;  // 여덟
    9: begin AddIndex(2, 2); AddIndex(2, 3); end;  // 아홉
    10: AddIndex(0, 0);  // 열
    11: begin AddIndex(0, 0); AddIndex(0, 1); end;  // 열한
    12: begin AddIndex(0, 0); AddIndex(1, 0); end;  // 열두
  end;

  // "시" 추가
  AddIndex(2, 4);

  // 분 표시
  if IsMidnight then
  begin
    AddIndex(3, 0);  // 자
    AddIndex(3, 1);  // 정
  end
  else if AMinute > 0 then
  begin
    // 10분 단위
    case AMinute div 10 of
      1: AddIndex(3, 4);  // 십
      2: begin AddIndex(3, 2); AddIndex(3, 4); end;  // 이십
      3: begin AddIndex(3, 3); AddIndex(3, 4); end;  // 삼십
      4: begin AddIndex(4, 0); AddIndex(4, 2); end;  // 사십
      5: begin AddIndex(4, 1); AddIndex(4, 2); end;  // 오십
    end;

    // 5분 단위
    if (AMinute mod 10) >= 5 then
      AddIndex(4, 3);
    // 1분 단위
//    case AMinute mod 10 of
//      1: AddIndex(0, 1);  // 한
//      2: AddIndex(1, 0);  // 두
//      3: AddIndex(0, 3);  // 세
//      4: AddIndex(0, 4);  // 네
//      5: AddIndex(4, 3);  // 오
//      6: begin AddIndex(1, 1); AddIndex(1, 2); end;  // 여섯
//      7: begin AddIndex(1, 3); AddIndex(1, 4); end;  // 일곱
//      8: begin AddIndex(2, 0); AddIndex(2, 1); end;  // 여덟
//      9: begin AddIndex(2, 2); AddIndex(2, 3); end;  // 아홉
//    end;

    // "분" 추가
    AddIndex(4, 4);
  end;

  Result := Indices;
end;

procedure TKoreanClock.UpdateActiveIndices;
var
  Now: TDateTime;
  Hour, Min, Sec, MSec: Word;
begin
  Now := System.SysUtils.Now;
  DecodeTime(Now, Hour, Min, Sec, MSec);
  FActiveIndices := GetActiveIndicesForTime(Hour, Min);
end;

procedure TKoreanClock.UpdateTime;
begin
  UpdateActiveIndices;
  Invalidate;
end;

procedure TKoreanClock.OnTimerTick(Sender: TObject);
begin
  UpdateTime;
end;

function TKoreanClock.IsActiveCell(ARow, ACol: Integer): Boolean;
begin
  Result := False;
  for var I := 0 to Length(FActiveIndices) - 1 do
    if (FActiveIndices[I].X = ACol) and (FActiveIndices[I].Y = ARow) then
      Exit(True);
end;

// 네온관의 심지 색. 어두운 배경에서는 활성 색에 흰빛을 반 섞고, 밝은 배경에서는 묻히지 않게 활성 색을 그대로 쓴다.
function TKoreanClock.NeonCoreColor: TColor;
begin
  var Back := TColorRec(ColorToRGB(FBackgroundColor));
  if Back.R * 299 + Back.G * 587 + Back.B * 114 < 128000 then
  begin
    var Lit := TColorRec(ColorToRGB(FActiveColor));
    Lit.R := (Lit.R + 255) div 2;
    Lit.G := (Lit.G + 255) div 2;
    Lit.B := (Lit.B + 255) div 2;
    Result := Lit;
  end
  else
    Result := FActiveColor;
end;

// 프레임은 TCustomControl 이 열고 닫는다. 여기서는 그리기만 한다.
procedure TKoreanClock.DoPaintD2D(ACanvas: TD2DCanvas);
var
  CellWidth, CellHeight: Integer;
  Row, Col: Integer;
  CellRect: TRect;
  Lit: Boolean;
begin
  ACanvas.FillRect(ClientRect, FBackgroundColor);

  CellWidth := ClientWidth div 5;
  CellHeight := ClientHeight div 5;

  // 칸 크기는 픽셀, 글꼴 크기는 포인트다. 96 DPI 기준으로 되돌려야 고해상도 화면에서도 비율이 같다.
  // 칸의 0.54배 포인트 = 글자 높이가 칸의 약 72% - 글자 사이가 벌어져 보이지 않는 크기다.
  ACanvas.SetFont(FFontName, Max(1, MulDiv(Min(CellWidth, CellHeight), 96, CurrentPPI) * 54 div 100), True);

  // 꺼진 글자를 먼저, 켜진 글자를 나중에 그린다. 빛이 이웃 칸까지 번지기 때문이다.
  for Lit := False to True do
    for Row := 0 to 4 do
      for Col := 0 to 4 do
      begin
        if IsActiveCell(Row, Col) <> Lit then
          Continue;

        CellRect := Rect(
          Col * CellWidth,
          Row * CellHeight,
          (Col + 1) * CellWidth,
          (Row + 1) * CellHeight
        );

        if Lit then
          ACanvas.DrawGlowText(CellRect, FGridLayout[Row, Col], taCenter, NeonCoreColor, FActiveColor,
            Min(CellWidth, CellHeight) / 12, 2, 1.0, 0, False)
        else
          ACanvas.DrawTextRect(CellRect, FGridLayout[Row, Col], taCenter, FInactiveColor, 1.0, 0, False);
      end;
end;

procedure TKoreanClock.SetActiveColor(const Value: TColor);
begin
  if FActiveColor <> Value then
  begin
    FActiveColor := Value;
    Invalidate;
  end;
end;

procedure TKoreanClock.SetFontName(const Value: string);
begin
  if FFontName <> Value then
  begin
    FFontName := Value;
    Invalidate;
  end;
end;

procedure TKoreanClock.SetInactiveColor(const Value: TColor);
begin
  if FInactiveColor <> Value then
  begin
    FInactiveColor := Value;
    Invalidate;
  end;
end;

procedure TKoreanClock.SetBackgroundColor(const Value: TColor);
begin
  if FBackgroundColor <> Value then
  begin
    FBackgroundColor := Value;
    Invalidate;
  end;
end;

end.
