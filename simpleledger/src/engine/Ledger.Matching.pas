unit Ledger.Matching;

{ The same payment is told more than once: by the message of the card, the list of its company, the bank, and by the user who
  wrote it down at once. What waits is laid beside the book and beside the rest, and each finds at most one partner. Nothing
  is put together here; it only becomes the proposal. The design is in docs/import-design.md. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Store,
  Ledger.Inbox;
{$ENDREGION}

{ all that waits, in the order of time }
procedure ProposeAll(AStore: TLedgerStore; ALedgerId: Int64; var AItems: TArray<TInboxItem>);
{ do both name the same shop or person: '(주)가나 상사' and '가나상사 역삼점' }
function NamesAgree(const AName, AOther: string): Boolean;

implementation

{$REGION 'uses'}
uses
  System.Generics.Collections,
  System.RegularExpressions,
  Ledger.Types,
  Ledger.Messages;
{$ENDREGION}

type
  { what an entry of the book was made of }
  TOrigin = record
    Source: TPaymentSource;
    Route: TRoute;
    UsedOn: string;
  end;

  TBooked = record
    EntryId: Int64;
    Day: string;
    { to the business above zero }
    Money: Int64;
    Partner: string;
    Description: string;
    Payment: TPayment;
    Settled: Boolean;
    Origins: TArray<TOrigin>;
  end;

  { an item that was left out }
  TLeftOut = record
    Id: Int64;
    Source: TPaymentSource;
    Route: TRoute;
    UsedOn: string;
    Money: Int64;
    Cancelled: Boolean;
    Reason: TExcludeReason;
    Used: Boolean;
  end;

  { AFirst: of the items; ASecond: of what it is laid beside }
  TMatch = record
    First: Integer;
    Second: Integer;
    Score: Integer;
  end;

  { by the amount }
  TPlaces = TDictionary<Int64, TArray<Integer>>;

  TMatcher = class
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
    FItems: TArray<TInboxItem>;
    { has its proposal from the book or from its partner }
    FDone: TArray<Boolean>;
    FBooked: TArray<TBooked>;
    FLeftOut: TArray<TLeftOut>;
    FMatches: TArray<TMatch>;
    procedure LoadBooked(const AFrom, AUntil: string);
    procedure LoadLeftOut(const AFrom, AUntil: string);
    procedure AddMatch(AFirst, ASecond, AScore: Integer);
    { the best first; the rest of equals stays in its order }
    procedure SortMatches;
    procedure Propose(AIndex: Integer; const ADecision: TDecision);
    function LinkScore(const AItem: TInboxItem; const ABooked: TBooked): Integer;
    procedure FindEntries;
    procedure FindLeftOut;
    procedure FindTwins;
    procedure LearnFrom(AIndex: Integer; const ATwin: TInboxItem);
    procedure FindCancellations(AAnyRoute: Boolean);
    procedure FindTransfers;
    procedure FindSettled;
    function ApprovalKnown(const AItem: TInboxItem): Boolean;
    procedure ProposeRest;
    procedure JoinFates;
  public
    constructor Create(AStore: TLedgerStore; ALedgerId: Int64; const AItems: TArray<TInboxItem>);
    procedure Run;
    property Items: TArray<TInboxItem> read FItems;
  end;

function MoneyOf(const AItem: TInboxItem): Int64;
begin
  Result := if AItem.Incoming then AItem.Amount else -AItem.Amount;
end;

function DaysApart(const ADay, AOther: string): Integer;
begin
  Result := Abs(Round(DayValue(ADay) - DayValue(AOther)));
end;

function DayAfter(const ADay: string; ADays: Integer): string;
begin
  Result := DayText(DayValue(ADay) + ADays);
end;

function BareName(const AName: string): string;
begin
  Result := TRegEx.Replace(NameKey(AName), '\(주\)|㈜|주식회사|\(유\)|유한회사|[^\p{L}\p{N}]', '');
end;

function NamesAgree(const AName, AOther: string): Boolean;
begin
  var First := BareName(AName);
  var Second := BareName(AOther);
  Result := (First = Second) and (First <> '') or
    (Length(First) >= 2) and (Length(Second) >= 2) and ((Pos(First, Second) > 0) or (Pos(Second, First) > 0));
end;

procedure Place(APlaces: TPlaces; AMoney: Int64; AIndex: Integer);
begin
  if not APlaces.TryGetValue(AMoney, var Known) then
    Known := nil;
  APlaces.AddOrSetValue(AMoney, Known + [AIndex]);
end;

function PlacesOf(APlaces: TPlaces; AMoney: Int64): TArray<Integer>;
begin
  if not APlaces.TryGetValue(AMoney, Result) then
    Result := nil;
end;

{ a payment with a check card leaves the account at once: the bank tells it too }
function IsCheckPair(AFirst, ASecond: TSourceKind): Boolean;
begin
  Result := (AFirst = skCheckCard) and (ASecond = skAccount) or (AFirst = skAccount) and (ASecond = skCheckCard);
end;

constructor TMatcher.Create(AStore: TLedgerStore; ALedgerId: Int64; const AItems: TArray<TInboxItem>);
begin
  inherited Create;
  FStore := AStore;
  FLedgerId := ALedgerId;
  FItems := AItems;
  SetLength(FDone, Length(FItems));
end;

procedure TMatcher.LoadBooked(const AFrom, AUntil: string);
begin
  { what is on credit may be paid long after }
  var Query := autofree FStore.Open('''
    SELECT e.id, e.entry_date, CASE WHEN e.kind IN (0, 3) THEN e.amount + e.vat ELSE -e.amount - e.vat END AS money,
      e.partner_name, e.description, e.payment, EXISTS (SELECT 1 FROM received p WHERE p.settles = e.id) AS paid,
      s.id AS source_ref, s.kind AS source_kind, r.route, r.used_on
    FROM entry e LEFT JOIN received_entry x ON x.entry_id = e.id LEFT JOIN received r ON r.id = x.received_id
      LEFT JOIN source s ON s.id = r.source_id
    WHERE e.ledger_id = :ledger AND e.account_code <> 'depreciation' AND e.entry_date <= date(:last, '+3 days')
      AND e.entry_date >= CASE e.payment WHEN 1 THEN date(:first, '-1 year') ELSE date(:first, '-3 days') END
    ORDER BY e.entry_date, e.id
    ''', ['ledger', FLedgerId, 'first', AFrom, 'last', AUntil]);
  while not Query.Eof do
  begin
    var EntryId := Query.Fields[0].AsLargeInt;
    if (Length(FBooked) = 0) or (FBooked[High(FBooked)].EntryId <> EntryId) then
    begin
      var Booked := Default(TBooked);
      Booked.EntryId := EntryId;
      Booked.Day := Query.Fields[1].AsString;
      Booked.Money := Query.Fields[2].AsLargeInt;
      Booked.Partner := Query.Fields[3].AsString;
      Booked.Description := Query.Fields[4].AsString;
      Booked.Payment := TPayment(Query.Fields[5].AsInteger);
      Booked.Settled := Query.Fields[6].AsInteger = 1;
      FBooked := FBooked + [Booked];
    end;
    if not Query.Fields[7].IsNull then
    begin
      var Origin := Default(TOrigin);
      Origin.Source.Id := Query.Fields[7].AsLargeInt;
      Origin.Source.Kind := TSourceKind(Query.Fields[8].AsInteger);
      Origin.Route := TRoute(Query.Fields[9].AsInteger);
      Origin.UsedOn := Query.Fields[10].AsString;
      FBooked[High(FBooked)].Origins := FBooked[High(FBooked)].Origins + [Origin];
    end;
    Query.Next;
  end;
end;

procedure TMatcher.LoadLeftOut(const AFrom, AUntil: string);
begin
  { those that have their partner already are of no other }
  var Query := autofree FStore.Open('''
    SELECT r.id, r.source_id, s.kind, r.route, r.used_on, r.direction, r.cancelled, COALESCE(r.amount, 0) AS won, r.reason
    FROM received r JOIN source s ON s.id = r.source_id
    WHERE s.ledger_id = :ledger AND r.state = 2 AND r.used_on BETWEEN date(:first, '-1 day') AND date(:last, '+1 day')
      AND r.same_as IS NULL AND NOT EXISTS (SELECT 1 FROM received o WHERE o.same_as = r.id AND o.state <> 0)
    ORDER BY r.used_on, r.id
    ''', ['ledger', FLedgerId, 'first', AFrom, 'last', AUntil]);
  while not Query.Eof do
  begin
    var Item := Default(TLeftOut);
    Item.Id := Query.Fields[0].AsLargeInt;
    Item.Source.Id := Query.Fields[1].AsLargeInt;
    Item.Source.Kind := TSourceKind(Query.Fields[2].AsInteger);
    Item.Route := TRoute(Query.Fields[3].AsInteger);
    Item.UsedOn := Query.Fields[4].AsString;
    Item.Cancelled := Query.Fields[6].AsInteger = 1;
    Item.Money := Query.Fields[7].AsLargeInt;
    if (Query.Fields[5].AsInteger = 1) and not Item.Cancelled then
      Item.Money := -Item.Money;
    Item.Reason := TExcludeReason(Query.Fields[8].AsInteger);
    FLeftOut := FLeftOut + [Item];
    Query.Next;
  end;
end;

procedure TMatcher.AddMatch(AFirst, ASecond, AScore: Integer);
begin
  if AScore <= 0 then
    Exit;
  var Candidate: TMatch;
  Candidate.First := AFirst;
  Candidate.Second := ASecond;
  Candidate.Score := AScore;
  FMatches := FMatches + [Candidate];
end;

procedure TMatcher.SortMatches;
begin
  { a score is small: the matches of each go behind those of the higher }
  var Sorted: TArray<TMatch> := nil;
  var Highest := 0;
  for var Candidate in FMatches do
    if Candidate.Score > Highest then
      Highest := Candidate.Score;
  for var I := Highest downto 1 do
    for var Candidate in FMatches do
      if Candidate.Score = I then
        Sorted := Sorted + [Candidate];
  FMatches := Sorted;
end;

procedure TMatcher.Propose(AIndex: Integer; const ADecision: TDecision);
begin
  FItems[AIndex].HasProposal := True;
  FItems[AIndex].Proposal := ADecision;
  FDone[AIndex] := True;
end;

{ 0: not surely the same. An amount alone is only told, by SimilarEntry }
function TMatcher.LinkScore(const AItem: TInboxItem; const ABooked: TBooked): Integer;
begin
  Result := 0;
  for var Origin in ABooked.Origins do
  begin
    { two of one list are two payments }
    if (Origin.Source.Id = AItem.Source.Id) and (Origin.Route = AItem.Route) then
      Exit(0);
    var Apart := DaysApart(Origin.UsedOn, AItem.UsedOn);
    if Apart > 1 then
      Continue;
    if Origin.Source.Id = AItem.Source.Id then
      Result := 30 - Apart * 5
    else if IsCheckPair(Origin.Source.Kind, AItem.Source.Kind) and (NamesAgree(ABooked.Partner, AItem.Counterpart) or
      NamesAgree(ABooked.Description, AItem.Counterpart) or (Pos('체크', AItem.Note) > 0)) then
      Result := 20 - Apart * 5;
  end;
  if (Result > 0) or (Length(ABooked.Origins) > 0) then
  begin
    if (Result > 0) and NamesAgree(ABooked.Partner, AItem.Counterpart) then
      Inc(Result, 3);
    Exit;
  end;

  { written by hand: the same way of paying and the same name }
  var Apart := DaysApart(ABooked.Day, AItem.UsedOn);
  if (Apart <= 3) and (ABooked.Payment = (if AItem.Source.Kind = skAccount then pyTransfer else pyCard)) and
    (NamesAgree(ABooked.Partner, AItem.Counterpart) or NamesAgree(ABooked.Description, AItem.Counterpart)) then
    Result := 10 - Apart;
end;

procedure TMatcher.FindEntries;
begin
  var Places := autofree TPlaces.Create;
  for var I := 0 to High(FBooked) do
    Place(Places, FBooked[I].Money, I);
  FMatches := nil;
  for var I := 0 to High(FItems) do
    if FItems[I].Amount > 0 then
      for var J in PlacesOf(Places, MoneyOf(FItems[I])) do
        AddMatch(I, J, LinkScore(FItems[I], FBooked[J]));
  SortMatches;

  for var Candidate in FMatches do
  begin
    var Item := FItems[Candidate.First];
    { an entry may be told by several, but only once by each }
    if FDone[Candidate.First] or (LinkScore(Item, FBooked[Candidate.Second]) = 0) then
      Continue;
    var Decision := Default(TDecision);
    Decision.EntryId := FBooked[Candidate.Second].EntryId;
    Propose(Candidate.First, Decision);
    var Origin := Default(TOrigin);
    Origin.Source := Item.Source;
    Origin.Route := Item.Route;
    Origin.UsedOn := Item.UsedOn;
    FBooked[Candidate.Second].Origins := FBooked[Candidate.Second].Origins + [Origin];
  end;
end;

{ the message was left out: so is the line of the list that tells the same }
procedure TMatcher.FindLeftOut;
begin
  var Places := autofree TPlaces.Create;
  for var I := 0 to High(FLeftOut) do
    Place(Places, FLeftOut[I].Money, I);
  FMatches := nil;
  for var I := 0 to High(FItems) do
    if not FDone[I] and (FItems[I].Amount > 0) then
      for var J in PlacesOf(Places, MoneyOf(FItems[I])) do
      begin
        var Apart := DaysApart(FItems[I].UsedOn, FLeftOut[J].UsedOn);
        if (FLeftOut[J].Source.Id = FItems[I].Source.Id) and (FLeftOut[J].Route <> FItems[I].Route) and
          (FLeftOut[J].Cancelled = FItems[I].Cancelled) and (Apart <= 1) then
          AddMatch(I, J, 10 - Apart);
      end;
  SortMatches;
  for var Candidate in FMatches do
    if not FDone[Candidate.First] and not FLeftOut[Candidate.Second].Used then
    begin
      Propose(Candidate.First, LeaveOut(FLeftOut[Candidate.Second].Reason));
      FItems[Candidate.First].SameAsId := FLeftOut[Candidate.Second].Id;
      FLeftOut[Candidate.Second].Used := True;
    end;
end;

{ each of two that wait knows what only the other tells }
procedure TMatcher.LearnFrom(AIndex: Integer; const ATwin: TInboxItem);
begin
  FItems[AIndex].TwinId := ATwin.Id;
  FItems[AIndex].Notice := '같은 결제: ' + ATwin.Source.SourceName + (if ATwin.Route = rtFile then ' 파일 ' else ' 문자 ') +
    Copy(ATwin.UsedOn, 6, 5);
  if FItems[AIndex].Amount = 0 then
    FItems[AIndex].Amount := ATwin.Amount;
  if FItems[AIndex].Facts.Vat = Unknown then
    FItems[AIndex].Facts.Vat := ATwin.Facts.Vat;
  if FItems[AIndex].Facts.RegNo = '' then
    FItems[AIndex].Facts.RegNo := ATwin.Facts.RegNo;
  { the card has the shop and the evidence, the bank only the money }
  if (FItems[AIndex].Source.Kind = skAccount) and (ATwin.Source.Kind <> skAccount) then
  begin
    FItems[AIndex].Facts.ByCard := True;
    FItems[AIndex].Facts.UsedOn := ATwin.UsedOn;
    FItems[AIndex].Facts.Shop := ATwin.Counterpart;
  end;
end;

procedure TMatcher.FindTwins;
begin
  var Places := autofree TPlaces.Create;
  for var I := 0 to High(FItems) do
    if not FDone[I] then
      Place(Places, MoneyOf(FItems[I]), I);
  FMatches := nil;
  for var I := 0 to High(FItems) do
  begin
    var Item := FItems[I];
    if FDone[I] then
      Continue;
    if Item.Amount > 0 then
      for var J in PlacesOf(Places, MoneyOf(Item)) do
      begin
        if J <= I then
          Continue;
        var Other := FItems[J];
        var Apart := DaysApart(Item.UsedOn, Other.UsedOn);
        if (Apart > 1) or (Item.Cancelled <> Other.Cancelled) and not IsCheckPair(Item.Source.Kind, Other.Source.Kind) then
          Continue;
        var Named := NamesAgree(Item.Counterpart, Other.Counterpart);
        if Item.Source.Id = Other.Source.Id then
        begin
          if Item.Route <> Other.Route then
            AddMatch(I, J, 30 - Apart * 5 + (if Named then 3 else 0));
        end
        else if IsCheckPair(Item.Source.Kind, Other.Source.Kind) and (Named or
          (Pos('체크', if Item.Source.Kind = skAccount then Item.Note else Other.Note) > 0)) then
          AddMatch(I, J, 20 - Apart * 5 + (if Named then 3 else 0));
      end
    else
      { paid in another currency: the list of the company has the won }
      for var J := 0 to High(FItems) do
      begin
        var Other := FItems[J];
        if not FDone[J] and (Other.Amount > 0) and (Other.Source.Id = Item.Source.Id) and (Other.Route <> Item.Route) and
          (Other.Cancelled = Item.Cancelled) and (DaysApart(Item.UsedOn, Other.UsedOn) <= 1) and
          NamesAgree(Item.Counterpart, Other.Counterpart) then
          AddMatch(I, J, 15 - DaysApart(Item.UsedOn, Other.UsedOn));
      end;
  end;
  SortMatches;
  for var Candidate in FMatches do
    if (FItems[Candidate.First].TwinId = 0) and (FItems[Candidate.Second].TwinId = 0) then
    begin
      var First := FItems[Candidate.First];
      LearnFrom(Candidate.First, FItems[Candidate.Second]);
      LearnFrom(Candidate.Second, First);
    end;
end;

{ a cancellation takes the last approval before it of the same card, shop and amount, and no two take the same }
procedure TMatcher.FindCancellations(AAnyRoute: Boolean);
begin
  for var I := 0 to High(FItems) do
    if FItems[I].Cancelled and not FDone[I] and (FItems[I].PairId = 0) and (FItems[I].Amount > 0) then
      for var J := High(FItems) downto 0 do
      begin
        var Item := FItems[J];
        if Item.Cancelled or FDone[J] or (Item.PairId <> 0) or (Item.Source.Id <> FItems[I].Source.Id) or
          (Item.Amount <> FItems[I].Amount) or (Item.UsedOn > FItems[I].UsedOn) or
          (NameKey(Item.Counterpart) <> NameKey(FItems[I].Counterpart)) then
          Continue;
        { two that are told twice each have their pair on each route }
        var Fits := if AAnyRoute then (Item.TwinId = 0) or (FItems[I].TwinId = 0) else Item.Route = FItems[I].Route;
        if not Fits then
          Continue;
        FItems[I].PairId := Item.Id;
        FItems[J].PairId := FItems[I].Id;
        Break;
      end;
end;

{ out of one account of the user and into another }
procedure TMatcher.FindTransfers;
begin
  var Places := autofree TPlaces.Create;
  for var I := 0 to High(FItems) do
    if not FDone[I] and (FItems[I].Source.Kind = skAccount) and (FItems[I].TwinId = 0) then
      Place(Places, MoneyOf(FItems[I]), I);
  for var I := 0 to High(FItems) do
  begin
    var Item := FItems[I];
    if FDone[I] or (Item.Source.Kind <> skAccount) or (Item.TwinId <> 0) or (Item.PairId <> 0) then
      Continue;
    { the other half may have been left out before this one came }
    for var J := 0 to High(FLeftOut) do
      if not FLeftOut[J].Used and (FLeftOut[J].Reason = erOwnTransfer) and (FLeftOut[J].Money = -MoneyOf(Item)) and
        (FLeftOut[J].Source.Id <> Item.Source.Id) and (DaysApart(FLeftOut[J].UsedOn, Item.UsedOn) <= 1) then
      begin
        FLeftOut[J].Used := True;
        Propose(I, LeaveOut(erOwnTransfer));
        FItems[I].SameAsId := FLeftOut[J].Id;
        Break;
      end;
    if FDone[I] then
      Continue;
    var Best := -1;
    for var J in PlacesOf(Places, -MoneyOf(Item)) do
      if not FDone[J] and (FItems[J].PairId = 0) and (FItems[J].Source.Id <> Item.Source.Id) and
        (DaysApart(FItems[J].UsedOn, Item.UsedOn) <= 1) and
        ((Best < 0) or (DaysApart(FItems[J].UsedOn, Item.UsedOn) < DaysApart(FItems[Best].UsedOn, Item.UsedOn))) then
        Best := J;
    if Best < 0 then
      Continue;
    FItems[I].PairId := FItems[Best].Id;
    FItems[Best].PairId := Item.Id;
    Propose(I, LeaveOut(erOwnTransfer));
    Propose(Best, LeaveOut(erOwnTransfer));
  end;
end;

{ the money of what was sold or bought on credit: it is in the book already }
procedure TMatcher.FindSettled;
begin
  for var I := 0 to High(FItems) do
  begin
    var Item := FItems[I];
    if FDone[I] or (Item.Source.Kind <> skAccount) or (Item.TwinId <> 0) then
      Continue;
    { the oldest is paid first }
    for var J := 0 to High(FBooked) do
      if (FBooked[J].Payment = pyCredit) and not FBooked[J].Settled and (Length(FBooked[J].Origins) = 0) and
        (FBooked[J].Money = MoneyOf(Item)) and (FBooked[J].Day <= Item.UsedOn) and
        (NamesAgree(FBooked[J].Partner, Item.Counterpart) or NamesAgree(FBooked[J].Description, Item.Counterpart)) then
      begin
        FBooked[J].Settled := True;
        var Decision := LeaveOut(erSettled);
        Decision.EntryId := FBooked[J].EntryId;
        Propose(I, Decision);
        Break;
      end;
  end;
end;

{ as the user may have written it: '신한', '신한카드', or only in the name of the source }
function CompanyOf(const ASource: TPaymentSource): string;
begin
  Result := CardCompanyIn(ASource.Issuer + '카드', True);
  if Result = '' then
    Result := CardCompanyIn(ASource.SourceName);
end;

function TMatcher.ApprovalKnown(const AItem: TInboxItem): Boolean;
begin
  for var Item in FItems do
    if not Item.Cancelled and (Item.Source.Id = AItem.Source.Id) and (Item.Amount >= AItem.Amount) and
      (Item.UsedOn <= AItem.UsedOn) and NamesAgree(Item.Counterpart, AItem.Counterpart) then
      Exit(True);
  var Query := autofree FStore.Open('SELECT DISTINCT counterpart FROM received WHERE source_id = :source AND cancelled = 0 ' +
    'AND state = 1 AND amount >= :amount AND used_on <= :day', ['source', AItem.Source.Id, 'amount', AItem.Amount,
    'day', AItem.UsedOn]);
  while not Query.Eof do
  begin
    if NamesAgree(Query.Fields[0].AsString, AItem.Counterpart) then
      Exit(True);
    Query.Next;
  end;
  Result := False;
end;

procedure TMatcher.ProposeRest;
begin
  var Sources := SourcesOf(FStore, FLedgerId);
  var Rules := RulesOf(FStore, FLedgerId);
  for var I := 0 to High(FItems) do
  begin
    var Item := FItems[I];
    if FDone[I] then
      Continue;
    if Item.PairId <> 0 then
      Propose(I, LeaveOut(erCancelled))
    else if Item.Source.Personal then
      Propose(I, LeaveOut(erPrivate))
    else if Item.Cancelled and (Item.Route = rtFile) and not ApprovalKnown(Item) then
    begin
      { in some lists it is the payment itself, which then never was }
      if Item.TwinId = 0 then
        FItems[I].Notice := '승인을 찾지 못한 취소';
    end
    else if FindRule(Rules, Item, var Decision) then
      Propose(I, Decision)
    else if Item.Source.Kind = skAccount then
    begin
      var Company := CardCompanyIn(Item.Counterpart, True);
      if Company = '' then
        Continue;
      if Item.Incoming then
        Propose(I, LeaveOut(erCardSales))
      else
      begin
        { only a card whose payments are received: otherwise they would be missing in the book }
        for var Source in Sources do
          if (Source.Kind = skCreditCard) and (CompanyOf(Source) = Company) then
          begin
            Propose(I, LeaveOut(erCardBill));
            Break;
          end;
        if not FDone[I] and (Item.TwinId = 0) then
          FItems[I].Notice := '카드대금으로 보임: 등록한 ' + Company + ' 없음';
      end;
    end;
  end;

end;

{ a payment told twice has one treatment, and a payment and its cancellation go together with all that tell of them }
procedure TMatcher.JoinFates;
begin
  var Places := autofree TPlaces.Create;
  for var I := 0 to High(FItems) do
    Place(Places, FItems[I].Id, I);
  for var I := 0 to High(FItems) do
    if FItems[I].TwinId <> 0 then
    begin
      var Twin := FItems[PlacesOf(Places, FItems[I].TwinId)[0]];
      if Twin.HasProposal and (not FItems[I].HasProposal or (Twin.PairId <> 0) and (FItems[I].PairId = 0)) then
        Propose(I, Twin.Proposal);
    end;

  for var I := 0 to High(FItems) do
  begin
    var Group: TArray<Int64> := [FItems[I].Id];
    var Position := 0;
    while Position <= High(Group) do
    begin
      var Item := FItems[PlacesOf(Places, Group[Position])[0]];
      for var Other in [Item.PairId, Item.TwinId] do
        if (Other <> 0) and (TArray.IndexOf<Int64>(Group, Other) < 0) then
          Group := Group + [Other];
      Inc(Position);
    end;
    FItems[I].Fate := Copy(Group, 1, Length(Group) - 1);
  end;
end;

procedure TMatcher.Run;
begin
  if Length(FItems) = 0 then
    Exit;
  var First := FItems[0].UsedOn;
  var Last := FItems[High(FItems)].UsedOn;
  LoadBooked(First, Last);
  LoadLeftOut(First, Last);
  FindEntries;
  FindLeftOut;
  FindTwins;
  FindCancellations(False);
  FindCancellations(True);
  FindTransfers;
  FindSettled;
  ProposeRest;
  JoinFates;
end;

procedure ProposeAll(AStore: TLedgerStore; ALedgerId: Int64; var AItems: TArray<TInboxItem>);
begin
  var Matcher := autofree TMatcher.Create(AStore, ALedgerId, AItems);
  Matcher.Run;
  AItems := Matcher.Items;
end;

end.
