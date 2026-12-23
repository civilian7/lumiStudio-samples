unit Ledger.Pictures;

{ A picture that fits its place until it is zoomed, and is zoomed from the size it has there.

  TImageBox itself begins at the picture's own size: a photograph of a phone would jump to many times what was
  shown. What it keeps private (where the picture lies) is moved here by the steps it offers, which keep the
  middle in its place. }

interface

{$REGION 'uses'}
uses
  System.Types,
  System.Classes,
  Vcl.ImageBox;
{$ENDREGION}

type
  TFittedPicture = class(TImageBox)
  private
    function FittingZoom: Double;
    procedure StepZoom(ALarger: Boolean);
    procedure LeaveFit;
  protected
    function DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
  public
    procedure ZoomIn;
    { not smaller than its place: there it fits again }
    procedure ZoomOut;
    procedure Fit;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Winapi.Windows,
  Vcl.WinControls;
{$ENDREGION}

function TFittedPicture.FittingZoom: Double;
begin
  Result := Min(ClientWidth / Max(1, ImageWidth), ClientHeight / Max(1, ImageHeight));
end;

{ a quarter more or less, around the middle }
procedure TFittedPicture.StepZoom(ALarger: Boolean);
begin
  var Key: Word := if ALarger then VK_ADD else VK_SUBTRACT;
  inherited KeyDown(Key, []);
end;

{ from "fitting" to a zoom of nearly the same size: a quarter and a seventh combine to within a few percent }
procedure TFittedPicture.LeaveFit;
begin
  if (DisplayMode = idmZoom) or (ImageWidth = 0) then
    Exit;
  var Wanted := FittingZoom;
  var BestQuarters := 0;
  var BestSevenths := 0;
  var BestError := MaxDouble;
  for var Quarters := -24 to 24 do
    for var Sevenths := -6 to 6 do
    begin
      var Error := Abs(Ln(Power(1.25, Quarters) * Power(1.15, Sevenths) / Wanted));
      if Error + 0.002 * (Abs(Quarters) + Abs(Sevenths)) < BestError then
      begin
        BestError := Error + 0.002 * (Abs(Quarters) + Abs(Sevenths));
        BestQuarters := Quarters;
        BestSevenths := Sevenths;
      end;
    end;
  DisplayMode := idmZoom;
  { at its own size, in the middle }
  ResetView;
  for var I := 1 to Abs(BestQuarters) do
    StepZoom(BestQuarters > 0);
  var Middle := ClientToScreen(Point(ClientWidth div 2, ClientHeight div 2));
  for var I := 1 to Abs(BestSevenths) do
    inherited DoMouseWheel([], Sign(BestSevenths) * WHEEL_DELTA, Middle);
end;

procedure TFittedPicture.ZoomIn;
begin
  LeaveFit;
  StepZoom(True);
end;

procedure TFittedPicture.ZoomOut;
begin
  if DisplayMode <> idmZoom then
    Exit;
  StepZoom(False);
  if Zoom <= FittingZoom * 1.05 then
    Fit;
end;

procedure TFittedPicture.Fit;
begin
  DisplayMode := idmProportional;
end;

function TFittedPicture.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  { nothing smaller than fitting }
  if (AWheelDelta < 0) and (DisplayMode <> idmZoom) then
    Exit(True);
  LeaveFit;
  Result := inherited DoMouseWheel(AShift, AWheelDelta, AMousePos);
  if (AWheelDelta < 0) and (Zoom <= FittingZoom * 1.05) then
    Fit;
end;

procedure TFittedPicture.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  case AKey of
    VK_ADD, VK_OEM_PLUS: ZoomIn;
    VK_SUBTRACT, VK_OEM_MINUS: ZoomOut;
  else
    inherited KeyDown(AKey, AShift);
    Exit;
  end;
  AKey := 0;
end;

end.
