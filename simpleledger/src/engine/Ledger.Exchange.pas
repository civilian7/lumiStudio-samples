unit Ledger.Exchange;

{ Excel files: sheets out, partners and entries in. The columns are found by their headings, so that the files of the Tax
  Service's own program (saved as .xlsx) come in as well as ours. The result of each row is written back in the file. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Ledger.Types,
  Ledger.Store,
  Ledger.Accounts;
{$ENDREGION}

type
  TImportResult = record
    Added: Integer;
    { already in the book }
    Skipped: Integer;
    Failed: Integer;
  end;

procedure ExportSheets(const ASheets: array of TSheet; const AFileName: string);

{ empty files with the headings, and the words a column takes on a second sheet }
procedure WritePartnerTemplate(const AFileName: string);
procedure WriteEntryTemplate(AStore: TLedgerStore; const AFileName: string);

{ rows that cannot be read are left out and say why in the file; the others are added }
function ImportPartners(AStore: TLedgerStore; const AFileName: string): TImportResult;
function ImportEntries(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): TImportResult;

{ the cells of the first sheet as text, a day with its time as yyyy-mm-dd hh:nn:ss }
function ReadWorkbook(const AFileName: string): TArray<TArray<string>>;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  Data.Excel.Xlsx.Book;
{$ENDREGION}

const
  ResultHeading = '처리결과';
  AddedText = '등록 OK';
  SkippedText = '중복: 이미 장부에 있음';
  FailedText = '입력실패 : ';

procedure PutText(ASheet: TXlsxSheet; ARow, AColumn: Integer; const AText: string);
begin
  var Cell := ASheet.CellForWrite(ARow, AColumn);
  Cell.Kind := xckStr;
  Cell.Str := AText;
end;

{ amounts as numbers, so that Excel can add them up }
procedure PutValue(ASheet: TXlsxSheet; ARow, AColumn: Integer; const AText: string; AAlign: TCellAlign);
begin
  if AText = '' then
    Exit;
  if (AAlign = caRight) and TryParseWon(AText, var Amount) then
  begin
    var Cell := ASheet.CellForWrite(ARow, AColumn);
    Cell.Kind := xckInt;
    Cell.Int := Amount;
  end
  else
    PutText(ASheet, ARow, AColumn, AText);
end;

{ the names of sheets have 31 letters and none of these }
function SheetNameOf(const ATitle: string; ABook: TXlsxBook): string;
begin
  var Plain := ATitle;
  for var Mark in ['\', '/', '?', '*', '[', ']', ':'] do
    Plain := Plain.Replace(Mark, ' ');
  Plain := Trim(Copy(Plain, 1, 28));
  Result := Plain;
  var Copies := 1;
  while ABook.IndexOfSheet(Result) >= 0 do
  begin
    Inc(Copies);
    Result := Plain + ' ' + IntToStr(Copies);
  end;
end;

procedure ExportSheets(const ASheets: array of TSheet; const AFileName: string);
begin
  var Book := autofree TXlsxBook.CreateNew(AFileName);
  var First := True;
  for var Sheet in ASheets do
  begin
    if Length(Sheet.Columns) = 0 then
      Continue;
    var SheetName := SheetNameOf(Sheet.Title, Book);
    if First then
      Book.RenameSheet(Book.Sheet(0).Name, SheetName)
    else
      Book.AddSheet(SheetName);
    First := False;

    var Target := Book.Sheet(Book.IndexOfSheet(SheetName));
    var RowNo := 1;
    PutText(Target, RowNo, 1, Sheet.Title);
    for var Line in Sheet.HeadLines do
    begin
      Inc(RowNo);
      PutText(Target, RowNo, 1, Line);
    end;
    Inc(RowNo, 2);
    for var I := 0 to High(Sheet.Columns) do
      PutText(Target, RowNo, I + 1, if Sheet.Columns[I].Group = '' then Sheet.Columns[I].Caption
        else Sheet.Columns[I].Group + ' ' + Sheet.Columns[I].Caption);
    for var Row in Sheet.Rows do
    begin
      Inc(RowNo);
      for var I := 0 to High(Row.Cells) do
        PutValue(Target, RowNo, I + 1, Row.Cells[I], Sheet.Columns[I].Align);
    end;
    for var Line in Sheet.FootLines do
    begin
      Inc(RowNo);
      PutText(Target, RowNo, 1, Line);
    end;
  end;
  Book.Save;
end;

procedure WriteTemplate(const AFileName, ASheetName: string; const AHeadings: array of string; const AWords: TArray<string>);
begin
  var Book := autofree TXlsxBook.CreateNew(AFileName);
  Book.RenameSheet(Book.Sheet(0).Name, ASheetName);
  for var I := 0 to High(AHeadings) do
    PutText(Book.Sheet(0), 1, I + 1, AHeadings[I]);
  if Length(AWords) > 0 then
  begin
    Book.AddSheet('입력값');
    var Words := Book.Sheet(Book.IndexOfSheet('입력값'));
    for var I := 0 to High(AWords) do
    begin
      var Parts := AWords[I].Split(['|']);
      for var J := 0 to High(Parts) do
        PutText(Words, I + 1, J + 1, Parts[J]);
    end;
  end;
  Book.Save;
end;

procedure WritePartnerTemplate(const AFileName: string);
begin
  WriteTemplate(AFileName, '거래처', [ResultHeading, '거래처상호', '사업자등록번호'], nil);
end;

procedure WriteEntryTemplate(AStore: TLedgerStore; const AFileName: string);
begin
  var Words: TArray<string> := ['계정과목_대|계정과목_소'];
  for var Choice in AccountChoices(AStore, [ekIncome, ekExpense]) do
    Words := Words + [EntryKindNames[Choice.Kind] + '|' + (if Choice.SubId <> 0 then Choice.SubName else Choice.Caption)];
  Words := Words + ['', '비고(증빙)'];
  for var Evidence := Low(TEvidence) to High(TEvidence) do
    Words := Words + [EvidenceNames[Evidence]];
  Words := Words + ['', '결제'];
  for var Payment := Low(TPayment) to High(TPayment) do
    Words := Words + [PaymentNames[Payment]];
  WriteTemplate(AFileName, '장부', [ResultHeading, '날짜', '계정과목_대', '계정과목_소', '거래내용', '거래처', '금액', '부가세',
    '비고', '결제', '메모'], Words);
end;

{ a cell as text; a date as yyyy-mm-dd, with its time when that is wanted }
function CellText(ABook: TXlsxBook; ASheet: TXlsxSheet; ARow, AColumn: Integer; AWithTime: Boolean = False): string;
begin
  Result := '';
  if AColumn = 0 then
    Exit;
  var Cell := ASheet.FindCell(ARow, AColumn);
  if Cell = nil then
    Exit;
  case Cell.Kind of
    xckStr: Result := Trim(Cell.Str);
    xckShared: Result := Trim(ABook.SharedString(Cell.Int));
    xckInt, xckFloat:
      begin
        var Value: Double := if Cell.Kind = xckInt then Cell.Int else Cell.Num;
        if ABook.IsDateStyle(Cell.Style) then
        begin
          var Moment: TDateTime := Value + (if ABook.Date1904 then 1462 else 0);
          if not AWithTime or (Frac(Value) = 0) then
            Result := DayText(Moment)
          else if Value < 1 then
            Result := FormatDateTime('hh":"nn":"ss', Moment)
          else
            Result := DayText(Moment) + FormatDateTime(' hh":"nn":"ss', Moment);
        end
        else if Cell.Kind = xckInt then
          Result := IntToStr(Cell.Int)
        else
          Result := XlsxFormatG15(Value);
      end;
  else
  end;
end;

type
  { a sheet with headings: the first row that has the wanted one }
  TImportTable = record
    Book: TXlsxBook;
    Sheet: TXlsxSheet;
    HeadingRow: Integer;
    ResultColumn: Integer;
    { 0 when there is no such column; a heading may go on, as in '날짜(필수)' }
    function ColumnOf(const AHeading: string): Integer;
    function Text(ARow, AColumn: Integer): string;
    procedure SetResult(ARow: Integer; const AText: string);
  end;

function TImportTable.ColumnOf(const AHeading: string): Integer;
begin
  for var I := 1 to Sheet.MaxCol do
    if Text(HeadingRow, I).Replace(' ', '').StartsWith(AHeading) then
      Exit(I);
  Result := 0;
end;

function TImportTable.Text(ARow, AColumn: Integer): string;
begin
  Result := CellText(Book, Sheet, ARow, AColumn);
end;

procedure TImportTable.SetResult(ARow: Integer; const AText: string);
begin
  PutText(Sheet, ARow, ResultColumn, AText);
end;

function OpenTable(ABook: TXlsxBook; const AWanted: string): TImportTable;
begin
  Result.Book := ABook;
  for var I := 0 to ABook.SheetCount - 1 do
    if ABook.Sheet(I).IsWorksheet then
    begin
      Result.Sheet := ABook.Sheet(I);
      Result.Sheet.Load;
      for var J := 1 to 20 do
      begin
        Result.HeadingRow := J;
        if (J <= Result.Sheet.MaxRow) and (Result.ColumnOf(AWanted) > 0) then
        begin
          Result.ResultColumn := Result.ColumnOf(ResultHeading);
          if Result.ResultColumn = 0 then
          begin
            Result.ResultColumn := Result.Sheet.MaxCol + 1;
            PutText(Result.Sheet, J, Result.ResultColumn, ResultHeading);
          end;
          Exit;
        end;
      end;
    end;
  raise ELedgerError.Create('"' + AWanted + '" 열이 있는 시트가 없습니다. 양식을 저장해 그 열에 맞추어 적으십시오.');
end;

function OpenBook(const AFileName: string): TXlsxBook;
begin
  if not SameText(ExtractFileExt(AFileName), '.xlsx') then
    raise ELedgerError.Create('.xlsx 파일만 읽습니다. .xls 파일은 엑셀에서 .xlsx로 저장하십시오.');
  Result := TXlsxBook.Open(AFileName);
end;

function ReadWorkbook(const AFileName: string): TArray<TArray<string>>;
begin
  var Book := autofree TXlsxBook.Open(AFileName);
  for var I := 0 to Book.SheetCount - 1 do
    if Book.Sheet(I).IsWorksheet then
    begin
      var Sheet := Book.Sheet(I);
      Sheet.Load;
      SetLength(Result, Sheet.MaxRow);
      for var J := 1 to Sheet.MaxRow do
      begin
        SetLength(Result[J - 1], Sheet.MaxCol);
        for var K := 1 to Sheet.MaxCol do
          Result[J - 1][K - 1] := CellText(Book, Sheet, J, K, True);
      end;
      Exit;
    end;
  raise ELedgerError.Create('시트가 없는 파일입니다.');
end;

{ the results are of use only in the file; one that is open in Excel does not undo what was added }
procedure SaveResults(ABook: TXlsxBook);
begin
  try
    ABook.Save;
  except
    on E: Exception do
      raise ELedgerError.Create('등록은 끝났지만 처리결과를 파일에 쓰지 못했습니다. ' + E.Message);
  end;
end;

function ImportPartners(AStore: TLedgerStore; const AFileName: string): TImportResult;
begin
  Result := Default(TImportResult);
  var Book := autofree OpenBook(AFileName);
  var Table := OpenTable(Book, '거래처상호');
  var NameColumn := Table.ColumnOf('거래처상호');
  var RegNoColumn := Table.ColumnOf('사업자등록번호');
  for var I := Table.HeadingRow + 1 to Table.Sheet.MaxRow do
  begin
    var Partner: TPartner;
    Partner.Id := 0;
    Partner.PartnerName := Table.Text(I, NameColumn);
    Partner.RegNo := Table.Text(I, RegNoColumn);
    if ((Partner.PartnerName = '') and (Partner.RegNo = '')) or (Table.Text(I, Table.ResultColumn) = AddedText) then
      Continue;
    try
      AStore.SavePartner(Partner);
      Table.SetResult(I, AddedText);
      Inc(Result.Added);
    except
      on E: ELedgerError do
      begin
        Table.SetResult(I, FailedText + E.Message);
        Inc(Result.Failed);
      end;
    end;
  end;
  SaveResults(Book);
end;

function KindNamed(const AText: string; out AKind: TEntryKind): Boolean;
begin
  for var Kind := ekIncome to ekExpense do
    if AText = EntryKindNames[Kind] then
    begin
      AKind := Kind;
      Exit(True);
    end;
  Result := False;
end;

function EvidenceNamed(const AText: string; out AEvidence: TEvidence): Boolean;
begin
  for var Evidence := Low(TEvidence) to High(TEvidence) do
    if (AText = EvidenceNames[Evidence]) or ((AText <> '') and (AText = EvidenceMarks[Evidence])) then
    begin
      AEvidence := Evidence;
      Exit(True);
    end;
  Result := False;
end;

function ImportEntries(AStore: TLedgerStore; ALedgerId: Int64; const AFileName: string): TImportResult;
begin
  Result := Default(TImportResult);
  var BusinessId := AStore.LedgerOf(ALedgerId).BusinessId;
  var Book := autofree OpenBook(AFileName);
  var Table := OpenTable(Book, '날짜');
  var DayColumn := Table.ColumnOf('날짜');
  var KindColumn := Table.ColumnOf('계정과목_대');
  var AccountColumn := Table.ColumnOf('계정과목_소');
  var DescriptionColumn := Table.ColumnOf('거래내용');
  { '거래처' only: the partner file's heading begins with it too }
  var PartnerColumn := Table.ColumnOf('거래처');
  var AmountColumn := Table.ColumnOf('금액');
  var VatColumn := Table.ColumnOf('부가세');
  var EvidenceColumn := Table.ColumnOf('비고');
  var PaymentColumn := Table.ColumnOf('결제');
  var MemoColumn := Table.ColumnOf('메모');
  if (KindColumn = 0) or (AccountColumn = 0) or (DescriptionColumn = 0) or (AmountColumn = 0) or (EvidenceColumn = 0) then
    raise ELedgerError.Create('계정과목_대, 계정과목_소, 거래내용, 금액, 비고 열이 모두 있어야 합니다.');

  for var I := Table.HeadingRow + 1 to Table.Sheet.MaxRow do
  begin
    if ((Table.Text(I, DayColumn) = '') and (Table.Text(I, AmountColumn) = '')) or
      (Table.Text(I, Table.ResultColumn) = AddedText) then
      Continue;
    try
      var Entry := Default(TEntry);
      Entry.LedgerId := ALedgerId;
      if not TryParseDay(Table.Text(I, DayColumn), Entry.EntryDate) then
        raise ELedgerError.Create('날짜가 맞지 않습니다.');
      if not KindNamed(Table.Text(I, KindColumn), Entry.Kind) then
        raise ELedgerError.Create('계정과목_대는 수입 또는 비용입니다.');
      if not ChoiceNamed(AStore, Table.Text(I, AccountColumn), Entry.Kind, var Account) then
        raise ELedgerError.Create('없는 계정과목입니다.');
      Entry.AccountCode := Account.AccountCode;
      Entry.SubId := Account.SubId;
      Entry.Description := Table.Text(I, DescriptionColumn);
      Entry.PartnerName := Table.Text(I, PartnerColumn);
      if not TryParseWon(Table.Text(I, AmountColumn), Entry.Amount) then
        raise ELedgerError.Create('금액이 맞지 않습니다.');
      if not EvidenceNamed(Table.Text(I, EvidenceColumn), Entry.Evidence) then
        raise ELedgerError.Create('비고의 증빙 이름이 맞지 않습니다.');

      Entry.Payment := if Entry.Evidence = evCard then pyCard else pyCash;
      var PaymentText := Table.Text(I, PaymentColumn);
      if PaymentText <> '' then
      begin
        var Known := False;
        for var Payment := Low(TPayment) to High(TPayment) do
          if PaymentText = PaymentNames[Payment] then
          begin
            Entry.Payment := Payment;
            Known := True;
          end;
        if not Known then
          raise ELedgerError.Create('결제가 맞지 않습니다.');
      end;

      var VatText := Table.Text(I, VatColumn);
      if VatText = '' then
        Entry.Vat := UsualVat(AStore.VatTypeOn(BusinessId, Entry.EntryDate), Entry.Kind, Entry.Evidence, Entry.Amount)
      else if not TryParseWon(VatText, Entry.Vat) then
        raise ELedgerError.Create('부가세가 맞지 않습니다.');
      Entry.Memo := Table.Text(I, MemoColumn);

      { a file that comes in twice must not double the book }
      if AStore.HasEntryLike(Entry) then
      begin
        Table.SetResult(I, SkippedText);
        Inc(Result.Skipped);
        Continue;
      end;
      AStore.SaveEntry(Entry);
      Table.SetResult(I, AddedText);
      Inc(Result.Added);
    except
      on E: ELedgerError do
      begin
        Table.SetResult(I, FailedText + E.Message);
        Inc(Result.Failed);
      end;
    end;
  end;
  SaveResults(Book);
end;

end.
