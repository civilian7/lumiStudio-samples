unit PhoneForm;

{ Receipts photographed with a phone: it scans the code, takes the pictures in its browser, and they come here
  as long as this window is open. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.ComboBox,
  Vcl.Buttons,
  Vcl.Barcode,
  Ledger.Types,
  Ledger.Store,
  Ledger.PhoneLink;
{$ENDREGION}

type
  TPhoneWindow = class(TForm)
  published
    PageCode: TBarcode;
    GuideLabel: TLabel;
    AddressLabel: TLabel;
    AddressCombo: TComboBox;
    CountLabel: TLabel;
    FirewallLabel: TLabel;
    CloseButton: TButton;
    procedure AddressChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FLink: TPhoneLink;
    FAdded: Integer;
    procedure OpenLink;
    function Keep(const AContent: TBytes; const AExtension: string): string;
  end;

{ how many were added. AAddresses: those of this PC to choose from }
function ReceiveFromPhone(AStore: TLedgerStore; ALedgerId: Int64; const AAddresses: TArray<string>): Integer;

implementation

{$REGION 'uses'}
uses
  Ledger.Dialogs,
  Ledger.Receipts;
{$ENDREGION}

{$R *.form}

function ReceiveFromPhone(AStore: TLedgerStore; ALedgerId: Int64; const AAddresses: TArray<string>): Integer;
begin
  Result := 0;
  if Length(AAddresses) = 0 then
  begin
    ShowNote('이 PC가 와이파이나 공유기에 연결되어 있지 않습니다.');
    Exit;
  end;
  var Window := TPhoneWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    FillCombo(Window.AddressCombo, AAddresses, 0);
    Window.AddressLabel.Visible := Length(AAddresses) > 1;
    Window.AddressCombo.Visible := Length(AAddresses) > 1;
    Window.OpenLink;
    if Assigned(Window.FLink) then
      Window.ShowModal;
    Result := Window.FAdded;
  finally
    Window.FLink.Free;
    Window.Free;
  end;
end;

procedure TPhoneWindow.OpenLink;
begin
  FreeAndNil(FLink);
  PageCode.Visible := False;
  if Guarded(procedure
    begin
      FLink := TPhoneLink.Create(AddressCombo.Text, Keep);
    end) then
  begin
    PageCode.Data := FLink.Url;
    PageCode.Visible := True;
  end;
end;

procedure TPhoneWindow.AddressChange(Sender: TObject);
begin
  if Assigned(FStore) then
    OpenLink;
end;

function TPhoneWindow.Keep(const AContent: TBytes; const AExtension: string): string;
begin
  if not AddReceipt(FStore, FLedgerId, '휴대폰 ' + FormatDateTime('yyyy-mm-dd hhnnss', Now) + AExtension, AContent) then
    Exit('이미 있는 사진입니다.');
  Inc(FAdded);
  CountLabel.Caption := '받은 사진 ' + IntToStr(FAdded) + '장';
  Result := '보냈습니다.';
end;

end.
