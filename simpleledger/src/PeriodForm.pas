unit PeriodForm;

{ The days a list is to show. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Panel,
  Vcl.Buttons,
  Vcl.DateTimePicker,
  Ledger.Types,
  Ledger.Dialogs;
{$ENDREGION}

type
  TPeriodWindow = class(TLedgerDialog)
  published
    FirstPickerLabel: TLabel;
    FirstPicker: TDateTimePicker;
    LastPickerLabel: TLabel;
    LastPicker: TDateTimePicker;
    OkButton: TButton;
    CancelButton: TButton;
  private
    FFirst: string;
    FLast: string;
  protected
    procedure Apply; override;
  end;

{ False when it was called off }
function ChoosePeriod(var AFirst, ALast: string): Boolean;

implementation

{$R *.form}

function ChoosePeriod(var AFirst, ALast: string): Boolean;
begin
  var Window := autofree TPeriodWindow.Create(nil);
  Window.FirstPicker.Date := DayValue(AFirst);
  Window.LastPicker.Date := DayValue(ALast);
  Result := Window.ShowModal = mrOk;
  if Result then
  begin
    AFirst := Window.FFirst;
    ALast := Window.FLast;
  end;
end;

procedure TPeriodWindow.Apply;
begin
  FFirst := DayText(FirstPicker.Date);
  FLast := DayText(LastPicker.Date);
  if FLast < FFirst then
    raise ELedgerError.Create('끝나는 날이 시작하는 날보다 빠릅니다.');
end;

end.
