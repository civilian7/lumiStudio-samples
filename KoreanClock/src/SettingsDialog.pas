unit SettingsDialog;

{ 시계의 글꼴과 색 세 가지를 한 창에서 바꾼다. 글꼴을 고르거나, 단추로 바꿀 곳을 고르고 팔레트에서 색을 누르면 미리보기 시계에 바로 보인다.
  확인을 누르면 모두 한꺼번에 시계에 적용되고, 취소하면 아무것도 바뀌지 않는다. }

interface

uses
  System.Classes, System.UITypes,
  Vcl.Forms, Vcl.Buttons, Vcl.ColorButton, Vcl.FontComboBox, Vcl.DialogFooter,
  KoreanClockComponent;

type
  TSettingsDialog = class(TDialog)
  private
    FFontCombo: TFontComboBox;
    FPalette: TColorPalette;
    FPreview: TKoreanClock;
    FTarget: TSegmentedButton;
    procedure Build(AClock: TKoreanClock);
    procedure ColorPick(ASender: TObject; AColor: TColor);
    procedure CopyLook(ASource, ADest: TKoreanClock);
    procedure FontChange(Sender: TObject; const AName: string);
    procedure TargetChange(Sender: TObject);
  public
    { 확인을 눌러 시계가 바뀌었으면 True }
    class function Edit(AClock: TKoreanClock): Boolean; static;
  end;

implementation

uses
  Winapi.Windows;

const
  PAD = 20;
  GAP = 12;
  COLUMN_WIDTH = 240;
  ROW_HEIGHT = 32;

  { FTarget 의 차례 }
  TARGET_BACKGROUND = 0;
  TARGET_ACTIVE = 1;
  TARGET_INACTIVE = 2;

function AddFont(const ALogFont: TLogFontW; const AMetric: TTextMetricW; AType: DWORD; AData: LPARAM): Integer; stdcall;
begin
  var Name := string(ALogFont.lfFaceName);
  var List := TStringList(AData);
  // '@' 로 시작하는 이름은 세로쓰기용이다.
  if (Name <> '') and (Name[1] <> '@') and (List.IndexOf(Name) < 0) then
    List.Add(Name);
  Result := 1;
end;

// 한글이 든 글꼴만 담는다. 한글이 없는 글꼴은 골라도 시계 글자가 바뀌지 않는다.
procedure ListHangulFonts(AItems: TStrings);
begin
  var Names := TStringList.Create;
  var DC := GetDC(0);
  try
    var LogFont := Default(TLogFontW);
    LogFont.lfCharSet := HANGEUL_CHARSET;
    EnumFontFamiliesExW(DC, @LogFont, @AddFont, LPARAM(Names), 0);
    Names.Sort;
    AItems.Assign(Names);
  finally
    ReleaseDC(0, DC);
    Names.Free;
  end;
end;

class function TSettingsDialog.Edit(AClock: TKoreanClock): Boolean;
begin
  var Dialog := TSettingsDialog.CreateNew(nil);
  try
    Dialog.Build(AClock);
    Result := Dialog.ShowModal = mrOk;
    if Result then
      Dialog.CopyLook(Dialog.FPreview, AClock);
  finally
    Dialog.Free;
  end;
end;

procedure TSettingsDialog.Build(AClock: TKoreanClock);
begin
  Caption := '설정';

  FFontCombo := TFontComboBox.Create(Self);
  FFontCombo.Parent := Self;

  FTarget := TSegmentedButton.Create(Self);
  FTarget.Parent := Self;
  FTarget.Items.Add('배경');
  FTarget.Items.Add('켜진 글자');
  FTarget.Items.Add('꺼진 글자');

  FPalette := TColorPalette.Create(Self);
  FPalette.Parent := Self;

  // 미리보기는 오른쪽 글꼴·단추·팔레트를 합친 높이의 정사각형이다. 팔레트 크기는 팔레트가 스스로 정한다.
  var Side := Sc((ROW_HEIGHT + GAP) * 2) + FPalette.Height;
  var ColumnLeft := Sc(PAD) + Side + Sc(PAD);

  FPreview := TKoreanClock.Create(Self);
  FPreview.Parent := Self;
  FPreview.SetBounds(Sc(PAD), Sc(PAD), Side, Side);
  CopyLook(AClock, FPreview);

  FFontCombo.SetBounds(ColumnLeft, Sc(PAD), Sc(COLUMN_WIDTH), Sc(ROW_HEIGHT));
  ListHangulFonts(FFontCombo.Items);
  FFontCombo.SelectedFont := FPreview.FontName;
  FTarget.SetBounds(ColumnLeft, Sc(PAD + ROW_HEIGHT + GAP), Sc(COLUMN_WIDTH), Sc(ROW_HEIGHT));
  FPalette.Left := ColumnLeft + (Sc(COLUMN_WIDTH) - FPalette.Width) div 2;
  FPalette.Top := Sc(PAD + (ROW_HEIGHT + GAP) * 2);

  FFontCombo.OnFontChange := FontChange;
  FTarget.OnChange := TargetChange;
  FPalette.OnPick := ColorPick;
  FPalette.OnPreview := ColorPick;
  TargetChange(FTarget);

  var Footer := TDialogFooter.Create(Self, [dbOK, dbCancel]);
  Footer.Parent := Self;

  ClientWidth := ColumnLeft + Sc(COLUMN_WIDTH + PAD);
  ClientHeight := Sc(PAD) + Side + Sc(PAD) + Footer.Height;
end;

procedure TSettingsDialog.CopyLook(ASource, ADest: TKoreanClock);
begin
  ADest.FontName := ASource.FontName;
  ADest.BackgroundColor := ASource.BackgroundColor;
  ADest.ActiveColor := ASource.ActiveColor;
  ADest.InactiveColor := ASource.InactiveColor;
end;

procedure TSettingsDialog.FontChange(Sender: TObject; const AName: string);
begin
  if AName <> '' then
    FPreview.FontName := AName;
end;

// 바꿀 곳을 고르면 팔레트가 그곳의 지금 색을 가리킨다.
procedure TSettingsDialog.TargetChange(Sender: TObject);
begin
  case FTarget.SelectedIndex of
    TARGET_BACKGROUND: FPalette.Selected := FPreview.BackgroundColor;
    TARGET_ACTIVE: FPalette.Selected := FPreview.ActiveColor;
    TARGET_INACTIVE: FPalette.Selected := FPreview.InactiveColor;
  end;
end;

procedure TSettingsDialog.ColorPick(ASender: TObject; AColor: TColor);
begin
  case FTarget.SelectedIndex of
    TARGET_BACKGROUND: FPreview.BackgroundColor := AColor;
    TARGET_ACTIVE: FPreview.ActiveColor := AColor;
    TARGET_INACTIVE: FPreview.InactiveColor := AColor;
  end;
  FPalette.Selected := AColor;
end;

end.
