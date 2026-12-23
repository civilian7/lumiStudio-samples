unit Ledger.Pasting;

{ Pictures on the clipboard: files copied in Explorer, or a picture copied from a page, a messenger or the screen. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

function CopiedFiles: TArray<string>;
{ as a file, AExtension its kind; nil when there is none }
function CopiedPicture(out AExtension: string): TBytes;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.Graphics,
  Vcl.Clipbrd,
  Vcl.Wic;
{$ENDREGION}

function CopiedFiles: TArray<string>;
begin
  Result := nil;
  if not Clipboard.HasFormat(CF_HDROP) then
    Exit;
  Clipboard.Open;
  try
    var Drop := HDROP(Clipboard.GetAsHandle(CF_HDROP));
    if Drop = 0 then
      Exit;
    for var I := 0 to Integer(DragQueryFileW(Drop, $FFFFFFFF, nil, 0)) - 1 do
    begin
      var FileName := '';
      SetLength(FileName, DragQueryFileW(Drop, I, nil, 0));
      DragQueryFileW(Drop, I, PWideChar(FileName), Length(FileName) + 1);
      Result := Result + [FileName];
    end;
  finally
    Clipboard.Close;
  end;
end;

function CopiedPicture(out AExtension: string): TBytes;
begin
  Result := nil;
  { as it was made, where the program that copied it gives that }
  AExtension := '.png';
  var PngFormat := TClipboard.RegisterFormat('PNG');
  if Clipboard.HasFormat(PngFormat) then
    Result := Clipboard.GetBytes(PngFormat);
  if (Result <> nil) or not Clipboard.HasFormat(CF_DIB) then
    Exit;
  { a .bmp file is a header and what the clipboard has. (JPEG: the fourth byte of such a picture is often 0, which a
    PNG would take for transparent) }
  AExtension := '.jpg';
  var Dib := Clipboard.GetBytes(CF_DIB);
  if Length(Dib) < SizeOf(TBitmapInfoHeader) then
    Exit;
  var Info := PBitmapInfoHeader(@Dib[0]);
  var Colors := if Info^.biClrUsed <> 0 then Info^.biClrUsed
    else if Info^.biBitCount <= 8 then DWORD(1) shl Info^.biBitCount else 0;
  if (Info^.biCompression = BI_BITFIELDS) and (Info^.biSize = SizeOf(TBitmapInfoHeader)) then
    Inc(Colors, 3);
  var Header := Default(TBitmapFileHeader);
  Header.bfType := $4D42;
  Header.bfOffBits := SizeOf(Header) + Info^.biSize + Colors * SizeOf(DWORD);
  Header.bfSize := SizeOf(Header) + DWORD(Length(Dib));
  var Bytes: TBytes := nil;
  SetLength(Bytes, Header.bfSize);
  Move(Header, Bytes[0], SizeOf(Header));
  Move(Dib[0], Bytes[SizeOf(Header)], Length(Dib));
  var Picture := autofree TWic.LoadFromBytes(Bytes);
  if Picture = nil then
    Exit;
  var Stream := autofree TBytesStream.Create;
  if TWic.SaveToStream(Picture, Stream, wfJpeg, 92) then
    Result := Copy(Stream.Bytes, 0, Stream.Size);
end;

end.
