unit ReaderTests;

{ Receipts read by a pretended service: what is sent, what is kept and when it stops. Nothing leaves this PC. }

interface

{$REGION 'uses'}
uses
  InboxTests;
{$ENDREGION}

procedure RunReaderTests(const AFolder: string; ACheck: TCheckProc);

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Json,
  AI.Client,
  AI.Testing,
  Vcl.Graphics,
  Vcl.Wic,
  Ledger.Types,
  Ledger.Store,
  Ledger.Readings,
  Ledger.Receipts,
  Ledger.ReceiptReader,
  Ledger.Pictures;
{$ENDREGION}

const
  Slip = '{"document":"card_slip","receipt_count":1,"shop":"별다방","reg_no":null,"date":"2026-12-20","time":null,"total":11000,' +
    '"supply":10000,"vat":1000,"tax_free":null,"cancelled":false,"paid":true,"card_company":null,"card_tail":null,' +
    '"approval_no":null,"cash_receipt_use":null,"summary":null,"account":"supplies","unclear":[]}';

type
  { a book with receipts, and a reader that asks the pretended service }
  TReaderTest = class
    Store: TLedgerStore;
    LedgerId: Int64;
    Fake: TFakeAiProvider;
    { keeps Fake }
    Provider: IAiProvider;
    Reader: TReceiptReader;
    Told: Integer;
    Ends: Integer;
    Problem: string;
    constructor Create(const AFileName: string; AReceipts: Integer; AService: TReaderService = rvApi);
    destructor Destroy; override;
    function Ids: TArray<Int64>;
    function State(AIndex: Integer): TReceiptState;
    { until nothing is left }
    procedure Finish;
  end;

var
  Check: TCheckProc;

procedure Pump(AMilliseconds: Integer);
begin
  for var I := 1 to AMilliseconds div 5 do
    CheckSynchronize(5);
end;

constructor TReaderTest.Create(const AFileName: string; AReceipts: Integer; AService: TReaderService);
begin
  inherited Create;
  DeleteFile(AFileName);
  Store := TLedgerStore.Create(AFileName);
  var Business := Default(TBusiness);
  Business.TradeName := '시험 상회';
  Business.OpenedOn := '2020-01-01';
  Store.SaveBusiness(Business);
  var Ledger := Default(TLedger);
  Ledger.BusinessId := Business.Id;
  Ledger.IncomeType := 40;
  Store.SaveLedger(Ledger);
  LedgerId := Ledger.Id;
  for var I := 1 to AReceipts do
    AddReceipt(Store, LedgerId, IntToStr(I) + '.png', TEncoding.UTF8.GetBytes('picture ' + IntToStr(I)));
  Fake := TFakeAiProvider.Create;
  Provider := Fake;
  Reader := TReceiptReader.Create(Store, AService, rcExact, Provider,
    function(const AContent: TBytes): TBytes
    begin
      { a JPEG by its first bytes; the third cannot be opened }
      if TEncoding.UTF8.GetString(AContent) = 'picture 3' then
        Exit(nil);
      Result := TBytes([$FF, $D8, $FF, $E0]) + AContent;
    end);
  Reader.OnRead := procedure(AReceiptId: Int64)
    begin
      Inc(Told);
    end;
  Reader.OnEnd := procedure(const AProblem: string)
    begin
      Inc(Ends);
      Problem := AProblem;
    end;
end;

destructor TReaderTest.Destroy;
begin
  Reader.Free;
  Store.Free;
  inherited;
end;

function TReaderTest.Ids: TArray<Int64>;
begin
  Result := nil;
  for var Receipt in ReceiptsOf(Store, LedgerId, rlWaiting) do
    Result := Result + [Receipt.Id];
end;

function TReaderTest.State(AIndex: Integer): TReceiptState;
begin
  Result := ReceiptsOf(Store, LedgerId, rlWaiting)[AIndex].State;
end;

procedure TReaderTest.Finish;
begin
  for var I := 1 to 1000 do
    if Reader.Left > 0 then
      CheckSynchronize(5);
end;

procedure TestRequest(const AFile: string);
begin
  var Test := autofree TReaderTest.Create(AFile, 2);
  Test.Fake.AddAnswer(Slip, 6000, 500);
  Test.Fake.AddAnswer(Slip, 6000, 500);
  Test.Reader.Read(Test.Ids);
  Check(Test.Reader.Left = 2, 'both are being read');
  Test.Finish;
  Check((Test.Told = 2) and (Test.Ends = 1) and (Test.Problem = ''), 'told of each, and of the end once');
  Check(Test.State(0) = rsRead, 'read');
  var Receipt := ReceiptsOf(Test.Store, Test.LedgerId, rlWaiting)[0];
  Check((Receipt.Reading.Total = 11000) and (Receipt.Reading.Shop = '별다방') and (Receipt.Reading.AccountCode = 'supplies'),
    'what was read is kept');

  var Question := Test.Fake.Question(0);
  Check(Question.Model = 'claude-opus-5-6', 'the exact model');
  Check((Length(Question.Parts) = 2) and (Question.Parts[0].Kind = apPicture) and (Question.Parts[1].Kind = apText),
    'the picture first');
  var Sent := Question.Instructions + Question.Schema + Question.Parts[1].Text;
  Check((Pos('시험 상회', Sent) = 0) and (Pos('.png', Sent) = 0), 'nothing of the business is sent');
  Check(Pos('supplies = ', Question.Instructions) > 0, 'the accounts by their names');
  var Schema := autofree TJsonObject.Parse(Question.Schema) as TJsonObject;
  Check(Schema.A['required'].Count = Schema.O['properties'].Count, 'every field is required');
  Check(Pos('"supplies"', Question.Schema) > 0, 'the accounts to choose from');
  Check(Pos('"depreciation"', Question.Schema) = 0, 'not depreciation');

  { 12,000 tokens in, 1,000 out }
  var Month := Copy(DayText(Date), 1, 7);
  Check(Abs(PriceOfMonth(Test.Store, Month) - 0.068) < 0.00001, 'the price of the month');
  Check(PriceOfMonth(Test.Store, '2020-01') = 0, 'none in another month');
  Check((DollarText(0) = '$0') and (DollarText(0.004) = '$0.01 미만') and (DollarText(1.234) = '약 $1.23'), 'dollars in words');
end;

procedure TestOutcomes(const AFile: string);
begin
  { these say something of the one receipt }
  for var Outcome in [aoTruncated, aoRefused, aoSchemaFailed, aoInvalid] do
  begin
    var Test := autofree TReaderTest.Create(AFile, 2);
    Test.Fake.AddFailure(Outcome);
    Test.Fake.AddAnswer(Slip);
    Test.Reader.Read(Test.Ids);
    Test.Finish;
    Check((Test.State(0) = rsUnreadable) and (Test.State(1) = rsRead) and (Test.Problem = ''),
      'one that cannot be read does not stop the next: ' + IntToStr(Ord(Outcome)));
  end;

  { and these of all: the rest are not asked about, and wait as before }
  for var Outcome in [aoKeyRejected, aoNotInstalled, aoNoCredit, aoBusy, aoOffline, aoTimedOut] do
  begin
    var Test := autofree TReaderTest.Create(AFile, 6);
    Test.Fake.AddFailure(Outcome);
    Test.Fake.AddFailure(Outcome);
    Test.Reader.Read(Test.Ids);
    Test.Finish;
    Check((Test.Fake.QuestionCount = 2) and (Test.Ends = 1) and (Test.Problem <> ''), 'stops: ' + IntToStr(Ord(Outcome)));
    Check((Test.State(0) = rsUnread) and (Test.State(5) = rsUnread), 'they still wait: ' + IntToStr(Ord(Outcome)));
  end;

  { a limit of the user's own comes as invalid each time }
  var Limited := autofree TReaderTest.Create(AFile, 6);
  for var I := 1 to 6 do
    Limited.Fake.AddFailure(aoInvalid);
  Limited.Reader.Read(Limited.Ids);
  Limited.Finish;
  Check((Limited.Fake.QuestionCount <= 3) and (Limited.Problem <> '') and (Limited.State(5) = rsUnread), 'declined twice stops');

  Check(ReaderProblem(rvClaudeCode, aoKeyRejected) <> ReaderProblem(rvApi, aoKeyRejected), 'signing in is not a key');
end;

procedure TestUnopened(const AFile: string);
begin
  var Test := autofree TReaderTest.Create(AFile, 4, rvClaudeCode);
  for var I := 1 to 3 do
    Test.Fake.AddAnswer(Slip);
  Test.Reader.Read(Test.Ids);
  Test.Finish;
  Check((Test.State(2) = rsUnreadable) and (Test.State(3) = rsRead), 'a picture that cannot be opened');
  Check((Test.Fake.QuestionCount = 3) and (Pos('1장', Test.Problem) > 0), 'is not sent, but told');
  Check(PriceOfMonth(Test.Store, Copy(DayText(Date), 1, 7)) = 0, 'Claude Code is not paid by the token');
end;

procedure TestCancel(const AFile: string);
begin
  var Test := autofree TReaderTest.Create(AFile, 5);
  Test.Fake.HoldsBack := True;
  for var I := 1 to 6 do
    Test.Fake.AddAnswer(Slip);
  var Ids := Test.Ids;
  Test.Reader.Read(Ids);
  Test.Reader.Read(Ids);
  Check(Test.Fake.WaitForQuestions(2) and (Test.Reader.Left = 5), 'the same receipts are asked about once');
  Check(Test.Reader.IsReading(Ids[0]) and Test.Reader.IsReading(Ids[4]), 'also those whose turn has not come');
  Test.Reader.Cancel;
  Check((Test.Reader.Left = 0) and not Test.Reader.IsReading(Ids[0]), 'cancelled at once');
  Pump(100);
  Check((Test.Fake.QuestionCount = 2) and (Test.State(0) = rsUnread) and (Test.State(4) = rsUnread), 'they wait as before');

  { asked again: the end of the first question is not taken for that of the second }
  Test.Reader.Read([Ids[0]]);
  Check(Test.Fake.WaitForQuestions(3) and Test.Reader.IsReading(Ids[0]), 'asked again');
  Pump(50);
  Check(Test.Reader.IsReading(Ids[0]), 'still being read');

  { thrown away while it is read }
  DiscardReceipt(Test.Store, Ids[0]);
  Test.Fake.Release(2);
  Test.Finish;
  Check(ReceiptOf(Test.Store, Ids[0]).State = rsDiscarded, 'one that was thrown away stays so');
end;

procedure TestEditedBefore(const AFile: string);
begin
  var Test := autofree TReaderTest.Create(AFile, 1);
  var Receipt := ReceiptsOf(Test.Store, Test.LedgerId, rlWaiting)[0];
  var Edited := DraftsOf(Test.Store, [Receipt])[0];
  Edited.Shop := '별다방 본점';
  Edited.Total := 12000;
  KeepReading(Test.Store, Receipt.Id, Slip, 'test');
  var Draft := DraftWithReading(Test.Store, ReceiptOf(Test.Store, Receipt.Id), Edited);
  Check((Draft.Shop = '별다방 본점') and (Draft.Total = 12000), 'what the user wrote stays');
  Check((Draft.Day = '2026-12-20') and (Draft.Vat = 1000) and (Draft.Evidence = Ord(evCard)), 'the rest is filled in');
  Check((Draft.AccountCode = 'supplies') and (Draft.AccountOrigin = aoReader), 'with the proposed account');

  Edited.AccountCode := 'purchase';
  Edited.AccountOrigin := aoNone;
  Edited.Vat := 900;
  Draft := DraftWithReading(Test.Store, ReceiptOf(Test.Store, Receipt.Id), Edited);
  Check((Draft.AccountCode = 'purchase') and (Draft.Vat = 900), 'unless the user has chosen one');
end;

procedure TestPictures;
begin
  var Bitmap := autofree TBitmap.Create;
  Bitmap.PixelFormat := pf32bit;
  Bitmap.SetSize(4000, 1000);
  Bitmap.Canvas.Brush.Color := clRed;
  Bitmap.Canvas.FillRect(Rect(0, 0, 4000, 1000));
  var Stream := autofree TBytesStream.Create;
  TWic.SaveToStream(Bitmap, Stream, wfPng);
  var Sent := PictureToSend(Copy(Stream.Bytes, 0, Stream.Size));
  Check(PictureMediaType(Sent) = 'image/jpeg', 'sent as a JPEG');
  var Shown := autofree TWic.LoadFromBytes(Sent);
  Check((Shown.Width = LongestSide) and (Shown.Height = 644), 'made smaller');
  Check(PictureToSend(TEncoding.UTF8.GetBytes('no picture')) = nil, 'no picture');
  Check(PictureToSend(nil) = nil, 'nothing');
end;

procedure RunReaderTests(const AFolder: string; ACheck: TCheckProc);
begin
  Check := ACheck;
  var FileName := TPath.Combine(AFolder, 'reader.db');
  TestRequest(FileName);
  TestOutcomes(FileName);
  TestUnopened(FileName);
  TestCancel(FileName);
  TestEditedBefore(FileName);
  TestPictures;
end;

end.
