unit Ledger.Pictures;

{ A picture made ready to be sent: upright, no larger than the reader looks at, and as a new JPEG, which has nothing of
  where and when it was taken. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

const
  { the longer side; the service makes larger ones smaller itself }
  LongestSide = 2576;

{ nil when this PC cannot open it }
function PictureToSend(const AContent: TBytes): TBytes;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.Math,
  Winapi.Windows,
  Winapi.Wincodec,
  Vcl.Graphics,
  Vcl.Wic;
{$ENDREGION}

function FrameOf(AStream: TStream): IWICBitmapFrameDecode;
begin
  Result := nil;
  var Decoder: IWICBitmapDecoder;
  if (TWic.Factory = nil) or (TWic.Factory.CreateDecoderFromStream(TStreamAdapter.Create(AStream, soReference) as IStream,
    GUID_NULL, WICDecodeMetadataCacheOnDemand, Decoder) <> S_OK) or (Decoder.GetFrame(0, Result) <> S_OK) then
    Result := nil;
end;

{ made smaller before it is turned: turning needs all of it in memory }
function Fitted(const AFrame: IWICBitmapFrameDecode): IWICBitmapSource;
begin
  var Width: UINT := 0;
  var Height: UINT := 0;
  if (AFrame.GetSize(Width, Height) <> S_OK) or (Width = 0) or (Height = 0) then
    Exit(nil);
  Result := AFrame;
  var Longer := Max(Width, Height);
  if Longer > LongestSide then
  begin
    var Scaler: IWICBitmapScaler;
    if (TWic.Factory.CreateBitmapScaler(Scaler) <> S_OK) or
      (Scaler.Initialize(AFrame, Max(1, MulDiv(Width, LongestSide, Longer)), Max(1, MulDiv(Height, LongestSide, Longer)),
        WICBitmapInterpolationModeFant) <> S_OK) then
      Exit(nil);
    Result := Scaler;
  end;
  Result := TWic.Upright(Result, TWic.OrientationOf(AFrame));
end;

{ on white: what is transparent would become black }
function OnWhite(const ASource: IWICBitmapSource): TBitmap;
begin
  Result := nil;
  var Converter: IWICFormatConverter;
  var Width: UINT := 0;
  var Height: UINT := 0;
  if (TWic.Factory.CreateFormatConverter(Converter) <> S_OK) or
    (Converter.Initialize(ASource, GUID_WICPixelFormat32bppPBGRA, WICBitmapDitherTypeNone, nil, 0,
      WICBitmapPaletteTypeCustom) <> S_OK) or (Converter.GetSize(Width, Height) <> S_OK) then
    Exit;
  var Pixels: TBytes;
  var Stride := Integer(Width) * 4;
  SetLength(Pixels, Stride * Integer(Height));
  if Converter.CopyPixels(nil, Stride, Length(Pixels), @Pixels[0]) <> S_OK then
    Exit;
  for var I := 0 to Length(Pixels) div 4 - 1 do
  begin
    var Missing := 255 - Pixels[I * 4 + 3];
    if Missing = 0 then
      Continue;
    for var J := I * 4 to I * 4 + 2 do
      Pixels[J] := Min(255, Pixels[J] + Missing);
    Pixels[I * 4 + 3] := 255;
  end;
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(Width, Height);
  for var I := 0 to Integer(Height) - 1 do
    Move(Pixels[I * Stride], Result.ScanLine[I]^, Stride);
end;

function PictureToSend(const AContent: TBytes): TBytes;
begin
  Result := nil;
  if Length(AContent) = 0 then
    Exit;
  var Source := autofree TBytesStream.Create(AContent);
  var Frame := FrameOf(Source);
  if Frame = nil then
    Exit;
  var Upright := Fitted(Frame);
  if Upright = nil then
    Exit;
  var Bitmap := autofree OnWhite(Upright);
  if Bitmap = nil then
    Exit;
  var Target := autofree TMemoryStream.Create;
  if not TWic.SaveToStream(Bitmap, Target, wfJpeg, 85) then
    Exit;
  SetLength(Result, Target.Size);
  Move(Target.Memory^, Result[0], Target.Size);
end;

end.
