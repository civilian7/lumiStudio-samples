unit MainForm;

interface

uses
  System.SysUtils, System.Classes, System.UITypes, Winapi.Windows, Winapi.Messages,
  Vcl.Graphics, Vcl.Controls, Vcl.Base.Forms, Vcl.Forms, Vcl.Bar,
  KoreanClockComponent, ClockSettings, SettingsDialog;

type
  TFormMain = class(TFramelessForm)
  published
    ClockMenu: TPopupMenu;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    procedure StayOnTopClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
  private
    FKoreanClock: TKoreanClock;
    FSettings: TClockSettings;
    procedure ApplyStayOnTop;
    procedure ClockMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.form}

procedure TFormMain.FormCreate(Sender: TObject);
begin
  // 캡션바 없이 시계만 보인다. 가장자리 크기 조절은 TFramelessForm 이 그대로 맡는다.
  CaptionBar.Visible := False;
  CaptionBarHeight := 0;
  // 창이 만들어질 때 캡션 높이가 더해지므로, 만든 뒤에 정사각형으로 맞춘다.
  HandleNeeded;
  ClientHeight := ClientWidth;

  FKoreanClock := TKoreanClock.Create(Self);
  FKoreanClock.Parent := ContentPanel;
  FKoreanClock.Align := alClient;
  FKoreanClock.PopupMenu := ClockMenu;
  FKoreanClock.OnMouseDown := ClockMouseDown;

  // 시계의 처음 모양이 기본값이고, 저장한 값이 있으면 그것이 이긴다.
  FSettings := TClockSettings.Create;
  FSettings.ReadFrom(FKoreanClock);
  Application.LoadSettings(FSettings);
  FSettings.ApplyTo(FKoreanClock);
  ApplyStayOnTop;

  // 창의 자리와 크기 - 닫을 때는 폼이 스스로 저장한다.
  PositionKey := 'main';
  LoadWindowPosition;
end;

procedure TFormMain.FormDestroy(Sender: TObject);
begin
  FSettings.Free;
end;

// 시계 아무 곳이나 왼쪽 단추로 끌면 창이 움직인다.
procedure TFormMain.ClockMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    ReleaseCapture;
    Perform(WM_NCLBUTTONDOWN, HTCAPTION, 0);
  end;
end;

procedure TFormMain.ApplyStayOnTop;
begin
  FormStyle := if FSettings.StayOnTop then fsStayOnTop else fsNormal;
  ClockMenu.Items.FindByName('StayOnTopItem').Checked := FSettings.StayOnTop;
end;

procedure TFormMain.StayOnTopClick(Sender: TObject);
begin
  FSettings.StayOnTop := not FSettings.StayOnTop;
  ApplyStayOnTop;
  Application.SaveSettings(FSettings);
end;

procedure TFormMain.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure TFormMain.SettingsClick(Sender: TObject);
begin
  if TSettingsDialog.Edit(FKoreanClock) then
  begin
    FSettings.ReadFrom(FKoreanClock);
    Application.SaveSettings(FSettings);
  end;
end;

end.
