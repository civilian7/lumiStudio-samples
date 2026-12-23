unit PinWindows;

{ The PIN of a protected ledger file: opening with it, choosing it, changing it and taking it away.
  The PIN is the key of the file: there is nothing else to compare it with. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

{ nil when the user gave up; a file without protection is opened at once }
function OpenLedger(const AFileName: string): TLedgerStore;

procedure EditPin(AStore: TLedgerStore);

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  System.DateUtils,
  System.IniFiles,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.PinDialog,
  Ledger.Dialogs;
{$ENDREGION}

const
  FreeTries = 5;
  FirstWait = 30;
  LongestWait = 600;
  ProtectCaption = '장부 보호';
  WrongPin = 'PIN이 맞지 않습니다.';

{ the failures outlive the program, which would otherwise only have to be started again }
function OpenSettings: TIniFile;
begin
  ForceDirectories(Application.Paths.Data);
  Result := TIniFile.Create(IncludeTrailingPathDelimiter(Application.Paths.Data) + 'unlock.ini');
end;

function SecondsLeft: Integer;
begin
  var Settings := autofree OpenSettings;
  var Count := Settings.ReadInteger('unlock', 'failures', 0);
  Result := 0;
  if Count < FreeTries then
    Exit;
  var Wait := FirstWait;
  for var I := FreeTries + 1 to Count do
    if Wait < LongestWait then
      Wait := Wait * 2;
  if Wait > LongestWait then
    Wait := LongestWait;
  var Since := DateTimeToUnix(Now, False) - StrToInt64Def(Settings.ReadString('unlock', 'last', ''), 0);
  { a clock set back does not make it longer }
  if (Since >= 0) and (Since < Wait) then
    Result := Wait - Integer(Since);
end;

procedure CountFailure;
begin
  var Settings := autofree OpenSettings;
  Settings.WriteInteger('unlock', 'failures', Settings.ReadInteger('unlock', 'failures', 0) + 1);
  Settings.WriteString('unlock', 'last', IntToStr(DateTimeToUnix(Now, False)));
end;

procedure ForgetFailures;
begin
  var Settings := autofree OpenSettings;
  Settings.EraseSection('unlock');
end;

function OpenLedger(const AFileName: string): TLedgerStore;
begin
  if not NeedsPassword(AFileName) then
    Exit(TLedgerStore.Create(AFileName));
  var Store: TLedgerStore := nil;
  var Request := Default(TPinRequest);
  Request.Caption := '간편장부 열기';
  Request.Heading := ExtractFileName(AFileName);
  Request.PinLabel := 'PIN';
  Request.Digits := PinLength;
  Request.OnBlockSeconds := SecondsLeft;
  Request.OnCheck := function(const APin: string): string
    begin
      Result := '';
      try
        Store := TLedgerStore.Create(AFileName, APin);
        ForgetFailures;
      except
        on ELedgerLocked do
        begin
          CountFailure;
          Result := WrongPin;
        end;
        on Problem: ELedgerError do
          Result := Problem.Message;
      end;
    end;
  TPinDialog.Execute(Request, var Pin);
  Result := Store;
end;

{ the file and the copies of the last week, which tell as much; what was done }
function ChangePin(AStore: TLedgerStore; const ACurrent, APin: string): string;
begin
  AStore.ChangePassword(APin);
  var Changed := 0;
  var Left: TArray<string> := nil;
  for var Backup in DailyBackups(AStore.FileName) do
    try
      if Reencrypt(Backup, ACurrent, APin) <> '' then
        Left := Left + [ExtractFileName(Backup) + '.old'];
      Inc(Changed);
    except
      on ELedgerError do
        Left := Left + [ExtractFileName(Backup)];
    end;

  Result := if AStore.IsProtected then '이제 이 장부를 열 때마다 PIN을 묻습니다.' else '이제 묻지 않고 장부를 엽니다.';
  if Changed > 0 then
    Result := Result + sLineBreak + '자동 백업 ' + IntToStr(Changed) + '개에도 똑같이 적용했습니다.';
  if Length(Left) > 0 then
    Result := Result + sLineBreak + '적용하지 못한 백업: ' + string.Join(', ', Left);
  if AStore.IsProtected then
    Result := Result + sLineBreak + '직접 저장한 백업과 엑셀 파일은 바뀌지 않습니다.';
end;

procedure EditPin(AStore: TLedgerStore);
begin
  var Current := '';
  if AStore.IsProtected and (TPinDialog.Execute(ProtectCaption, '지금 PIN', Current, function(const APin: string): string
    begin
      Result := if AStore.IsPassword(APin) then '' else WrongPin;
    end) <> mrOk) then
    Exit;

  var Request := Default(TPinRequest);
  Request.Caption := ProtectCaption;
  Request.PinLabel := '새 PIN';
  Request.Note := '잊으면 장부를 열 수 없고 되찾을 방법도 없습니다.';
  Request.Digits := PinLength;
  Request.OptionCaption := if AStore.IsProtected then '보호 해제' else '';
  Request.OnCheck := ProblemOfPin;
  var Chosen := '';
  var Again := '';
  repeat
    var Answer := TPinDialog.Execute(Request, Chosen);
    if Answer = mrNo then
      Break;
    if (Answer <> mrOk) or (TPinDialog.Execute(ProtectCaption, '새 PIN 한 번 더', Again) <> mrOk) then
      Exit;
    { the first may be the one that was mistyped }
    Request.ErrorText := '두 PIN이 서로 다릅니다. 다시 정하십시오.';
  until Again = Chosen;

  Guarded(procedure
    begin
      ShowNote(ChangePin(AStore, Current, Chosen));
    end);
end;

end.
