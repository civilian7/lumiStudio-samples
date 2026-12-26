unit ClockSettings;

{ 시계의 모양과 창 설정. Application.LoadSettings·SaveSettings 가 published 속성을 settings.json 에 읽고 쓴다. }

interface

uses
  System.Classes, System.UITypes, System.Settings,
  KoreanClockComponent;

type
  [Persistent('settings', 1)]
  TClockSettings = class(TPersistent)
  private
    FActiveColor: TColor;
    FBackgroundColor: TColor;
    FFontName: string;
    FInactiveColor: TColor;
    FStayOnTop: Boolean;
  public
    constructor Create;
    procedure ReadFrom(AClock: TKoreanClock);
    procedure ApplyTo(AClock: TKoreanClock);
  published
    property FontName: string read FFontName write FFontName;
    property BackgroundColor: TColor read FBackgroundColor write FBackgroundColor;
    property ActiveColor: TColor read FActiveColor write FActiveColor;
    property InactiveColor: TColor read FInactiveColor write FInactiveColor;
    { 다른 창보다 늘 위에 - 처음에는 켜져 있다 }
    property StayOnTop: Boolean read FStayOnTop write FStayOnTop;
  end;

implementation

constructor TClockSettings.Create;
begin
  inherited Create;
  FStayOnTop := True;
end;

procedure TClockSettings.ReadFrom(AClock: TKoreanClock);
begin
  FontName := AClock.FontName;
  BackgroundColor := AClock.BackgroundColor;
  ActiveColor := AClock.ActiveColor;
  InactiveColor := AClock.InactiveColor;
end;

procedure TClockSettings.ApplyTo(AClock: TKoreanClock);
begin
  AClock.FontName := FontName;
  AClock.BackgroundColor := BackgroundColor;
  AClock.ActiveColor := ActiveColor;
  AClock.InactiveColor := InactiveColor;
end;

end.
