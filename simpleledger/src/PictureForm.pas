unit PictureForm;

{ A receipt that is a picture. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.ImageBox;
{$ENDREGION}

type
  TPictureWindow = class(TForm)
  published
    Picture: TImageBox;
  end;

{ False when Windows cannot read this kind of picture }
function ShowPicture(const ACaption: string; const AContent: TBytes): Boolean;

implementation

{$R *.form}

function ShowPicture(const ACaption: string; const AContent: TBytes): Boolean;
begin
  var Window := autofree TPictureWindow.Create(nil);
  Window.Caption := ACaption;
  Window.Picture.Data := AContent;
  Result := Window.Picture.ImageWidth > 0;
  if Result then
    Window.ShowModal;
end;

end.
