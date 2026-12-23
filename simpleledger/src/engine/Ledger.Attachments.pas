unit Ledger.Attachments;

{ The receipts themselves: pictures and PDF files kept in the ledger's file, so that its PIN and its backups are theirs too. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Ledger.Types,
  Ledger.Store;
{$ENDREGION}

type
  TAttachment = record
    Id: Int64;
    EntryId: Int64;
    FileName: string;
    Size: Int64;
    AddedAt: string;
    function IsPicture: Boolean;
  end;

  { what is to be done with the files of an entry when it is saved }
  TFileChanges = record
    { with their folders }
    Added: TArray<string>;
    Removed: TArray<Int64>;
    function IsNothing: Boolean;
  end;

const
  LargestFile = 20 * 1024 * 1024;
  { nothing that could run }
  PictureTypes = '.jpg|.jpeg|.png|.gif|.bmp|.webp|.heic|.tif|.tiff';
  AttachmentFilter = '사진과 PDF|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.webp;*.heic;*.tif;*.tiff;*.pdf';

function AttachmentsOf(AStore: TLedgerStore; AEntryId: Int64): TArray<TAttachment>;
procedure AttachFile(AStore: TLedgerStore; AEntryId: Int64; const AFileName: string);
function IsPictureName(const AFileName: string): Boolean;
{ what AttachFile would refuse }
procedure CheckFile(const AFileName: string);
procedure SaveFiles(AStore: TLedgerStore; AEntryId: Int64; const AChanges: TFileChanges);
function ContentOf(AStore: TLedgerStore; AAttachmentId: Int64): TBytes;
procedure DeleteAttachment(AStore: TLedgerStore; AId: Int64);
{ how many files an entry has, by its id; entries without any are not in it. The caller frees it }
function AttachmentCounts(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TDictionary<Int64, Integer>;
function SizeText(ASize: Int64): string;

implementation

{$REGION 'uses'}
uses
  System.IOUtils;
{$ENDREGION}

function IsOneOf(const AFileName, ATypes: string): Boolean;
begin
  var Extension := LowerCase(ExtractFileExt(AFileName));
  Result := (Extension <> '') and (Pos('|' + Extension + '|', '|' + ATypes + '|') > 0);
end;

function IsPictureName(const AFileName: string): Boolean;
begin
  Result := IsOneOf(AFileName, PictureTypes);
end;

function TAttachment.IsPicture: Boolean;
begin
  Result := IsPictureName(FileName);
end;

function AttachmentsOf(AStore: TLedgerStore; AEntryId: Int64): TArray<TAttachment>;
begin
  Result := nil;
  var Query := autofree AStore.Open('SELECT id, name, size, added_at FROM attachment WHERE entry_id = :entry ORDER BY id',
    ['entry', AEntryId]);
  while not Query.Eof do
  begin
    var Attachment: TAttachment;
    Attachment.Id := Query.Fields[0].AsLargeInt;
    Attachment.EntryId := AEntryId;
    Attachment.FileName := Query.Fields[1].AsString;
    Attachment.Size := Query.Fields[2].AsLargeInt;
    Attachment.AddedAt := Query.Fields[3].AsString;
    Result := Result + [Attachment];
    Query.Next;
  end;
end;

function TFileChanges.IsNothing: Boolean;
begin
  Result := (Length(Added) = 0) and (Length(Removed) = 0);
end;

procedure CheckFile(const AFileName: string);
begin
  var ShortName := ExtractFileName(AFileName);
  if not IsOneOf(AFileName, PictureTypes + '|.pdf') then
    raise ELedgerError.Create('"' + ShortName + '"은 사진이나 PDF가 아닙니다.');
  if not FileExists(AFileName) then
    raise ELedgerError.Create('파일이 없습니다: ' + AFileName);
  { asked before it is read: a film would fill the memory }
  var Size := TFile.GetSize(AFileName);
  if Size = 0 then
    raise ELedgerError.Create('"' + ShortName + '"은 빈 파일입니다.');
  if Size > LargestFile then
    raise ELedgerError.Create('"' + ShortName + '"은 ' + SizeText(Size) + '입니다. ' + SizeText(LargestFile) + '까지 붙일 수 있습니다.');
end;

procedure SaveFiles(AStore: TLedgerStore; AEntryId: Int64; const AChanges: TFileChanges);
begin
  AStore.Atomic(procedure
    begin
      for var Id in AChanges.Removed do
        DeleteAttachment(AStore, Id);
      for var FileName in AChanges.Added do
        AttachFile(AStore, AEntryId, FileName);
    end);
end;

procedure AttachFile(AStore: TLedgerStore; AEntryId: Int64; const AFileName: string);
begin
  CheckFile(AFileName);
  AStore.ExecWithBytes('INSERT INTO attachment (entry_id, name, size, content) VALUES (:entry, :name, :size, :content)',
    ['entry', AEntryId, 'name', ExtractFileName(AFileName), 'size', TFile.GetSize(AFileName)], 'content',
    TFile.ReadAllBytes(AFileName));
end;

function ContentOf(AStore: TLedgerStore; AAttachmentId: Int64): TBytes;
begin
  var Query := autofree AStore.Open('SELECT content FROM attachment WHERE id = :id', ['id', AAttachmentId]);
  if Query.IsEmpty then
    raise ELedgerError.Create('없는 첨부 파일입니다.');
  Result := Query.Fields[0].AsBytes;
end;

procedure DeleteAttachment(AStore: TLedgerStore; AId: Int64);
begin
  AStore.Exec('DELETE FROM attachment WHERE id = :id', ['id', AId]);
end;

function AttachmentCounts(AStore: TLedgerStore; ALedgerId: Int64; const AFrom, AUntil: string): TDictionary<Int64, Integer>;
begin
  Result := TDictionary<Int64, Integer>.Create;
  var Query := autofree AStore.Open('SELECT a.entry_id, COUNT(*) FROM attachment a JOIN entry e ON e.id = a.entry_id ' +
    'WHERE e.ledger_id = :ledger AND e.entry_date BETWEEN :first AND :last GROUP BY a.entry_id',
    ['ledger', ALedgerId, 'first', AFrom, 'last', AUntil]);
  while not Query.Eof do
  begin
    Result.Add(Query.Fields[0].AsLargeInt, Query.Fields[1].AsInteger);
    Query.Next;
  end;
end;

function SizeText(ASize: Int64): string;
begin
  Result := if ASize >= 1024 * 1024 then Format('%.1fMB', [ASize / 1024 / 1024]) else IntToStr((ASize + 1023) div 1024) + 'KB';
end;

end.
