unit Ledger.PhoneLink;

{ Pictures from a phone in the same network. The phone's browser opens a page of this PC and sends what it
  takes there; nothing is installed on it and nothing goes over the internet.

  - It listens on one address, only while a TPhoneLink lives.
  - The address of the page has a random part that is new each time; without it there is no page.
  - The page can only send. Nothing of the ledger can be read through it.
  - OnPicture runs on the main thread, and the phone is told what came of it. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Net.HttpServer.Base,
  Net.HttpServer;
{$ENDREGION}

type
  { keeps a picture, on the main thread; what the phone shows. ELedgerError refuses it }
  TPictureEvent = reference to function(const AContent: TBytes; const AExtension: string): string;

  TPhoneLink = class
  private
    FServer: IHttpServer;
    FOnPicture: TPictureEvent;
    FUrl: string;
    FStopping: Integer;
    { the requests that wait for the main thread }
    FRunning: Integer;
    procedure SendPage(const AResponse: IHttpResponse);
    procedure Receive(const AResponse: IHttpResponse; const AContent: TBytes);
    procedure Answer(const AResponse: IHttpResponse; AStatus: Integer; const AText: string);
    procedure WaitForRequests;
  public
    { ELedgerError when AAddress cannot be listened on }
    constructor Create(const AAddress: string; const AOnPicture: TPictureEvent);
    destructor Destroy; override;
    { the page for the phone }
    property Url: string read FUrl;
  end;

{ the addresses of this PC in private networks, Wi-Fi first; those of virtual adapters only when there are no others }
function PhoneAddresses: TArray<string>;
{ what kind of picture the bytes are, with the dot; '' none }
function ExtensionOf(const AContent: TBytes): string;

implementation

{$REGION 'uses'}
uses
  System.SyncObjs,
  System.Types,
  System.Crypt,
  Net.IpUtils,
  Net.NetworkInterfaces,
  Ledger.Types,
  Ledger.Attachments;
{$ENDREGION}

const
  FirstPort = 48210;
  LastPort = 48229;
  { more at once than any phone sends }
  MostRequests = 8;
  LongestWait = 20000;

type
  { one picture between the thread of its request and the main thread }
  IPictureJob = interface
    procedure Run;
    { False when the main thread did not come to it in time, or the link stops }
    function WaitUntilDone(AStopping: PInteger): Boolean;
    function Status: Integer;
    function Text: string;
  end;

  TPictureJob = class(TInterfacedObject, IPictureJob)
  private
    FOnPicture: TPictureEvent;
    FContent: TBytes;
    FExtension: string;
    { who came first: 0 nobody, 1 the main thread, 2 the request, which gave up }
    FTaken: Integer;
    FDone: TEvent;
    FStatus: Integer;
    FText: string;
  public
    constructor Create(const AOnPicture: TPictureEvent; const AContent: TBytes; const AExtension: string);
    destructor Destroy; override;
    procedure Run;
    function WaitUntilDone(AStopping: PInteger): Boolean;
    function Status: Integer;
    function Text: string;
  end;

constructor TPictureJob.Create(const AOnPicture: TPictureEvent; const AContent: TBytes; const AExtension: string);
begin
  inherited Create;
  FOnPicture := AOnPicture;
  FContent := AContent;
  FExtension := AExtension;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TPictureJob.Destroy;
begin
  FDone.Free;
  inherited Destroy;
end;

procedure TPictureJob.Run;
begin
  if AtomicCmpExchange(FTaken, 1, 0) <> 0 then
    Exit;
  try
    FText := FOnPicture(FContent, FExtension);
    FStatus := 200;
  except
    on E: ELedgerError do
    begin
      FStatus := 422;
      FText := E.Message;
    end;
    on E: Exception do
    begin
      FStatus := 500;
      FText := '저장하지 못했습니다.';
    end;
  end;
  FDone.SetEvent;
end;

function TPictureJob.WaitUntilDone(AStopping: PInteger): Boolean;
begin
  var Waited := 0;
  while FDone.WaitFor(50) <> wrSignaled do
  begin
    Inc(Waited, 50);
    if ((Waited >= LongestWait) or (AtomicCmpExchange(AStopping^, 0, 0) <> 0)) and
      (AtomicCmpExchange(FTaken, 2, 0) = 0) then
      Exit(False);
  end;
  Result := True;
end;

function TPictureJob.Status: Integer;
begin
  Result := FStatus;
end;

function TPictureJob.Text: string;
begin
  Result := FText;
end;

function ExtensionOf(const AContent: TBytes): string;
begin
  var StartsWith := function(AAt: Integer; const ABytes: array of Byte): Boolean
    begin
      Result := Length(AContent) >= AAt + Length(ABytes);
      for var I := 0 to High(ABytes) do
        Result := Result and (AContent[AAt + I] = ABytes[I]);
    end;
  Result := if StartsWith(0, [$FF, $D8, $FF]) then '.jpg'
    else if StartsWith(0, [$89, $50, $4E, $47]) then '.png'
    else if StartsWith(0, [$52, $49, $46, $46]) and StartsWith(8, [$57, $45, $42, $50]) then '.webp'
    { ftyp hei., hev., mif1 }
    else if StartsWith(4, [$66, $74, $79, $70, $68, $65]) or StartsWith(4, [$66, $74, $79, $70, $6D, $69, $66]) then '.heic'
    else '';
end;

function PhoneAddresses: TArray<string>;
begin
  Result := nil;
  var Ranked: array[0..2] of TArray<string>;
  for var Adapter in TNetworkInterfaces.GetAll do
  begin
    if (Adapter.Status <> nsUp) or Adapter.IsLoopback then
      Continue;
    var IsVirtual := False;
    for var Mark in ['virtual', 'hyper-v', 'vmware', 'vpn', 'tap-', 'wireguard', 'wintun', 'bluetooth'] do
      if Adapter.Description.ToLower.Contains(Mark) then
        IsVirtual := True;
    var Rank := if IsVirtual or not (Adapter.NicType in [ntWifi, ntEthernet]) then 2
      else if Adapter.NicType = ntWifi then 0 else 1;
    for var Unicast in Adapter.Unicast do
      if Unicast.IsIPv4 and TIpAddress.TryParse(Unicast.IpAddress, var Address) and Address.IsPrivate then
        Ranked[Rank] := Ranked[Rank] + [Unicast.IpAddress];
  end;
  Result := Ranked[0] + Ranked[1];
  if Result = nil then
    Result := Ranked[2];
end;

{ ---- TPhoneLink ---- }

constructor TPhoneLink.Create(const AAddress: string; const AOnPicture: TPictureEvent);
begin
  inherited Create;
  FOnPicture := AOnPicture;
  var Path := '/r/';
  for var Part in TCrypt.RandomBytes(16) do
    Path := Path + IntToHex(Part, 2).ToLower;

  for var Port := FirstPort to LastPort do
  begin
    var Server: IHttpServer := THttpServer.Create(2, False);
    Server.MaxPostDataSize := LargestFile;
    Server.Get(Path, procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        SendPage(AResponse);
      end);
    Server.Post(Path, procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        var Content: TBytes := nil;
        if ARequest.BodyType = btBinary then
        begin
          var Body := ARequest.Body as TStream;
          SetLength(Content, Body.Size);
          Body.Position := 0;
          if Length(Content) > 0 then
            Body.ReadBuffer(Content[0], Length(Content));
        end;
        Receive(AResponse, Content);
      end);
    Server.Listen(AAddress, Port);
    Server.Start;
    if Server.Active then
    begin
      FServer := Server;
      FUrl := 'http://' + AAddress + ':' + IntToStr(Port) + Path;
      Exit;
    end;
    Server.Stop;
  end;
  raise ELedgerError.Create(AAddress + ' 주소로 휴대폰을 기다릴 수 없습니다.');
end;

destructor TPhoneLink.Destroy;
begin
  AtomicExchange(FStopping, 1);
  { those that wait are answered first, then no more come }
  WaitForRequests;
  if Assigned(FServer) then
    FServer.Stop;
  WaitForRequests;
  FServer := nil;
  inherited Destroy;
end;

procedure TPhoneLink.WaitForRequests;
begin
  while AtomicCmpExchange(FRunning, 0, 0) <> 0 do
    Sleep(10);
end;

procedure TPhoneLink.Answer(const AResponse: IHttpResponse; AStatus: Integer; const AText: string);
begin
  AResponse.StatusCode := AStatus;
  AResponse.ContentType := 'text/plain; charset=utf-8';
  AResponse.Header['Cache-Control'] := 'no-store';
  AResponse.Send(AText);
end;

procedure TPhoneLink.SendPage(const AResponse: IHttpResponse);
begin
  var Stream := autofree TResourceStream.Create(HInstance, 'PHONEPAGE', RT_RCDATA);
  var Page: TBytes;
  SetLength(Page, Stream.Size);
  Stream.ReadBuffer(Page[0], Length(Page));
  AResponse.StatusCode := 200;
  AResponse.ContentType := 'text/html; charset=utf-8';
  AResponse.Header['Cache-Control'] := 'no-store';
  AResponse.Header['Referrer-Policy'] := 'no-referrer';
  AResponse.Header['X-Content-Type-Options'] := 'nosniff';
  AResponse.Header['Content-Security-Policy'] := 'default-src ''none''; img-src blob:; connect-src ''self''; ' +
    'style-src ''unsafe-inline''; script-src ''unsafe-inline''; frame-ancestors ''none''; base-uri ''none''';
  AResponse.Send(Page);
end;

{ on a thread of the server, which must not wait: the waiting is done on another }
procedure TPhoneLink.Receive(const AResponse: IHttpResponse; const AContent: TBytes);
begin
  var Extension := ExtensionOf(AContent);
  if Extension = '' then
  begin
    Answer(AResponse, 415, '사진이 아닙니다.');
    Exit;
  end;
  if (AtomicIncrement(FRunning) > MostRequests) or (AtomicCmpExchange(FStopping, 0, 0) <> 0) then
  begin
    AtomicDecrement(FRunning);
    Answer(AResponse, 503, 'PC가 받지 못했습니다.');
    Exit;
  end;
  var Job: IPictureJob := TPictureJob.Create(FOnPicture, AContent, Extension);
  TThread.CreateAnonymousThread(procedure
    begin
      try
        TThread.Queue(nil, procedure
          begin
            Job.Run;
          end);
        if Job.WaitUntilDone(@FStopping) then
          Answer(AResponse, Job.Status, Job.Text)
        else
          Answer(AResponse, 503, 'PC가 받지 못했습니다.');
      finally
        AtomicDecrement(FRunning);
      end;
    end).Start;
end;

end.
