unit ReaderForm;

{ Whether and how receipts are read with Claude. It is off until the user has seen what goes out and agreed. The choice
  is of this PC and its user, not of the ledger file; the key is kept by Windows. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.CheckControls,
  Vcl.Panel,
  Vcl.Buttons,
  AI.Client,
  Ledger.Types,
  Ledger.Store,
  Ledger.ReceiptReader,
  Ledger.Dialogs;
{$ENDREGION}

type
  TReaderWindow = class(TLedgerDialog)
  published
    NoneRadio: TRadioButton;
    CodeRadio: TRadioButton;
    CodeStateLabel: TLabel;
    CodeCheckButton: TButton;
    ApiRadio: TRadioButton;
    KeyEdit: TEdit;
    KeyCheckButton: TButton;
    KeyStateLabel: TLabel;
    KeyPageButton: TButton;
    DeleteKeyButton: TButton;
    CareLabel: TLabel;
    CareCombo: TComboBox;
    PriceLabel: TLabel;
    PriceValue: TLabel;
    SentLabel: TLabel;
    SentValue: TLabel;
    KeptLabel: TLabel;
    KeptValue: TLabel;
    TakerLabel: TLabel;
    TakerValue: TLabel;
    AgreeCheck: TCheckBox;
    OkButton: TButton;
    CancelButton: TButton;
    procedure ServiceClick(Sender: TObject);
    procedure CheckClick(Sender: TObject);
    procedure KeyPageClick(Sender: TObject);
    procedure DeleteKeyClick(Sender: TObject);
  private
    FAgreed: TReaderService;
    FClient: TAiClient;
    function Service: TReaderService;
    procedure ShowService;
    procedure ShowKey;
  protected
    procedure Apply; override;
  public
    destructor Destroy; override;
  end;

{ False when it was called off }
function EditReader(AStore: TLedgerStore): Boolean;
{ as it was chosen; rvNone until it is }
function ChosenService: TReaderService;
function ChosenCare: TReaderCare;
function ProviderOf(AService: TReaderService): IAiProvider;

implementation

{$REGION 'uses'}
uses
  System.ShellExecute,
  Vcl.Base.Forms,
  AI.Claude,
  AI.ClaudeCode;
{$ENDREGION}

{$R *.form}

const
  ServiceSetting = 'receipts.reader';
  CareSetting = 'receipts.model';
  ServiceWords: array[TReaderService] of string = ('', 'claude-code', 'api');
  CareWords: array[TReaderCare] of string = ('exact', 'cheap');
  KeyName = 'claude-api-key';
  KeyPage = 'https://platform.claude.com/settings/keys';

function ChosenService: TReaderService;
begin
  var Word := Application.Config.ReadString(ServiceSetting, '');
  Result := rvNone;
  for var Service := rvClaudeCode to rvApi do
    if ServiceWords[Service] = Word then
      Result := Service;
end;

function ChosenCare: TReaderCare;
begin
  Result := if Application.Config.ReadString(CareSetting, '') = CareWords[rcCheap] then rcCheap else rcExact;
end;

{ '' none }
function SavedKey: string;
begin
  if not Application.Secrets.Read(KeyName, Result) then
    Result := '';
end;

function ProviderWithKey(const AKey: string): IAiProvider;
begin
  Result := TClaudeProvider.Create(
    function: string
    begin
      Result := AKey;
    end);
end;

function ProviderOf(AService: TReaderService): IAiProvider;
begin
  Result := if AService = rvClaudeCode then TClaudeCodeProvider.Create as IAiProvider else ProviderWithKey(SavedKey);
end;

function EditReader(AStore: TLedgerStore): Boolean;
begin
  var Window := autofree TReaderWindow.Create(nil);
  Window.FAgreed := ChosenService;
  FillCombo(Window.CareCombo, ['정확하게 (Opus 5.6)', '싸게 (Sonnet 5.6)'], Ord(ChosenCare));
  Window.PriceValue.Caption := DollarText(PriceOfMonth(AStore, Copy(DayText(Date), 1, 7)));
  case Window.FAgreed of
    rvClaudeCode: Window.CodeRadio.Checked := True;
    rvApi: Window.ApiRadio.Checked := True;
  else
    Window.NoneRadio.Checked := True;
  end;
  Window.ShowKey;
  Window.ShowService;
  Result := Window.ShowModal = mrOk;
end;

destructor TReaderWindow.Destroy;
begin
  { no answer comes to a window that is gone }
  FClient.Free;
  inherited;
end;

function TReaderWindow.Service: TReaderService;
begin
  Result := if CodeRadio.Checked then rvClaudeCode else if ApiRadio.Checked then rvApi else rvNone;
end;

procedure TReaderWindow.ServiceClick(Sender: TObject);
begin
  ShowService;
end;

{ what goes out is not the same for both, and each is agreed to by itself }
procedure TReaderWindow.ShowService;
begin
  CodeCheckButton.Enabled := Service = rvClaudeCode;
  KeyEdit.Enabled := Service = rvApi;
  KeyCheckButton.Enabled := Service = rvApi;
  CareCombo.Enabled := Service <> rvNone;
  SentValue.Caption := '고른 영수증 사진, 비용 계정과목의 이름. 사진에 찍힌 이름과 번호도 함께 나갑니다.' +
    (if Service = rvClaudeCode then ' Claude Code가 임시 폴더의 경로와 Windows 버전을 덧붙입니다.' else '');
  TakerValue.Caption := 'Anthropic(미국). ' + (if Service = rvClaudeCode then
    '보관 기간과 학습에 쓰는지는 로그인한 계정의 설정과 약관을 따릅니다.' else
    '보관 기간과 학습에 쓰는지는 API 키를 만든 계정의 약관을 따릅니다.');
  AgreeCheck.Enabled := Service <> rvNone;
  AgreeCheck.Checked := (Service <> rvNone) and (Service = FAgreed);
end;

procedure TReaderWindow.ShowKey;
begin
  var Key := SavedKey;
  KeyStateLabel.Caption := if Key = '' then '저장된 키 없음' else '저장된 키 …' + Copy(Key, Length(Key) - 3, 4);
  DeleteKeyButton.Enabled := Key <> '';
end;

{ asks nothing and costs nothing }
procedure TReaderWindow.CheckClick(Sender: TObject);
begin
  var Checked := Service;
  var StateLabel := if Checked = rvClaudeCode then CodeStateLabel else KeyStateLabel;
  var Key := Trim(KeyEdit.Text);
  StateLabel.Caption := '확인하는 중...';
  FreeAndNil(FClient);
  FClient := TAiClient.Create(if (Checked = rvApi) and (Key <> '') then ProviderWithKey(Key) else ProviderOf(Checked));
  FClient.CheckKeyAsync(
    procedure(const AAnswer: IAiAnswer)
    begin
      StateLabel.Caption := case AAnswer.Outcome of
        aoDone: if Checked = rvClaudeCode then '로그인되어 있습니다.' else '맞는 키입니다.';
        aoNotInstalled: '설치되어 있지 않습니다.';
        aoKeyRejected: if Checked = rvClaudeCode then '로그인되어 있지 않습니다.' else '맞지 않는 키입니다.';
        aoOffline: '연결할 수 없습니다.';
      else '확인하지 못했습니다.';
    end);
end;

procedure TReaderWindow.KeyPageClick(Sender: TObject);
begin
  SCShellExecute(KeyPage);
end;

procedure TReaderWindow.DeleteKeyClick(Sender: TObject);
begin
  if not Confirm('이 PC에 저장된 API 키를 지울까요?') then
    Exit;
  Application.Secrets.Delete(KeyName);
  ShowKey;
end;

procedure TReaderWindow.Apply;
begin
  var Key := Trim(KeyEdit.Text);
  if (Service = rvApi) and (Key = '') and (SavedKey = '') then
    raise ELedgerError.Create('API 키를 넣으십시오.');
  if (Service <> rvNone) and not AgreeCheck.Checked then
    raise ELedgerError.Create('영수증 사진을 보내는 데 동의해야 쓸 수 있습니다.');
  if (Service = rvApi) and (Key <> '') then
    Application.Secrets.Write(KeyName, Key);
  Application.Config.WriteString(ServiceSetting, ServiceWords[Service]);
  Application.Config.WriteString(CareSetting, CareWords[TReaderCare(CareCombo.ItemIndex)]);
end;

end.
