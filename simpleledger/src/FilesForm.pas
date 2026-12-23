unit FilesForm;

{ The receipts of an entry. What is added and deleted here is done when the entry is saved. }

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
  Vcl.Grid,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs,
  Ledger.Attachments;
{$ENDREGION}

type
  TFilesWindow = class(TLedgerDialog)
  published
    FilesGrid: TGrid;
    AddButton: TButton;
    OpenButton: TButton;
    DeleteButton: TButton;
    OkButton: TButton;
    CancelButton: TButton;
    procedure AddClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FStore: TLedgerStore;
    { those that stay; the files to be added come after them in the list }
    FKept: TArray<TAttachment>;
    FChanges: TFileChanges;
    procedure Fill;
  protected
    procedure Apply; override;
  end;

{ AEntryId 0 has none yet; False when it was called off }
function EditFiles(AStore: TLedgerStore; AEntryId: Int64; var AChanges: TFileChanges): Boolean;
{ how many there will be }
function FileCount(AStore: TLedgerStore; AEntryId: Int64; const AChanges: TFileChanges): Integer;
{ copies that were made for other programs to show }
procedure DeleteShownFiles;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.ShellExecute,
  Vcl.Dialogs,
  PictureForm;
{$ENDREGION}

{$R *.form}

function KeptOf(AStore: TLedgerStore; AEntryId: Int64; const AChanges: TFileChanges): TArray<TAttachment>;
begin
  Result := nil;
  if AEntryId = 0 then
    Exit;
  for var Attachment in AttachmentsOf(AStore, AEntryId) do
  begin
    var Goes := False;
    for var Id in AChanges.Removed do
      Goes := Goes or (Id = Attachment.Id);
    if not Goes then
      Result := Result + [Attachment];
  end;
end;

function FileCount(AStore: TLedgerStore; AEntryId: Int64; const AChanges: TFileChanges): Integer;
begin
  Result := Length(KeptOf(AStore, AEntryId, AChanges)) + Length(AChanges.Added);
end;

function EditFiles(AStore: TLedgerStore; AEntryId: Int64; var AChanges: TFileChanges): Boolean;
begin
  var Window := autofree TFilesWindow.Create(nil);
  Window.FStore := AStore;
  Window.FChanges := AChanges;
  Window.FKept := KeptOf(AStore, AEntryId, AChanges);
  Window.Fill;
  Result := Window.ShowModal = mrOk;
  if Result then
    AChanges := Window.FChanges;
end;

function ShownFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(TPath.GetTempPath) + 'SimpleLedgerFiles';
end;

procedure DeleteShownFiles;
begin
  try
    if TDirectory.Exists(ShownFolder) then
      TDirectory.Delete(ShownFolder, True);
  except
    { still open in another program: deleted the next time }
    on EInOutError do
      Exit;
    on EOSError do
      Exit;
  end;
end;

procedure TFilesWindow.Fill;
begin
  var Sheet := Default(TSheet);
  Sheet.AddColumn('파일', 58);
  Sheet.AddColumn('크기', 18, caRight);
  Sheet.AddColumn('붙인 날', 24, caCenter);
  for var Attachment in FKept do
    Sheet.AddRow([Attachment.FileName, SizeText(Attachment.Size), Copy(Attachment.AddedAt, 1, 10)]);
  for var FileName in FChanges.Added do
    Sheet.AddRow([ExtractFileName(FileName), SizeText(TFile.GetSize(FileName)), '']);
  ShowSheet(FilesGrid, Sheet);
  SelectionChanged(nil);
end;

procedure TFilesWindow.SelectionChanged(Sender: TObject);
begin
  OpenButton.Enabled := (FilesGrid.Row >= 0) and (FilesGrid.Row < Length(FKept) + Length(FChanges.Added));
  DeleteButton.Enabled := OpenButton.Enabled;
end;

procedure TFilesWindow.AddClick(Sender: TObject);
begin
  var Dialog := autofree TOpenDialog.Create(nil);
  Dialog.Filter := AttachmentFilter;
  Dialog.Options := Dialog.Options + [ofAllowMultiSelect, ofFileMustExist];
  if not Dialog.Execute then
    Exit;
  Guarded(procedure
    begin
      for var FileName in Dialog.Files do
      begin
        CheckFile(FileName);
        FChanges.Added := FChanges.Added + [FileName];
      end;
    end);
  Fill;
end;

procedure ShowOutside(const AFileName: string);
begin
  if not SCShellExecute(AFileName) then
    raise ELedgerError.Create('이 파일을 열 프로그램이 없습니다: ' + ExtractFileName(AFileName));
end;

procedure TFilesWindow.OpenClick(Sender: TObject);
begin
  if not OpenButton.Enabled then
    Exit;
  Guarded(procedure
    begin
      var Place := FilesGrid.Row - Length(FKept);
      if Place >= 0 then
      begin
        ShowOutside(FChanges.Added[Place]);
        Exit;
      end;
      var Attachment := FKept[FilesGrid.Row];
      var Content := ContentOf(FStore, Attachment.Id);
      { a picture is shown here, and leaves no copy outside of the ledger }
      if Attachment.IsPicture and ShowPicture(Attachment.FileName, Content) then
        Exit;
      var Folder := TPath.Combine(ShownFolder, IntToStr(Attachment.Id));
      ForceDirectories(Folder);
      var FileName := TPath.Combine(Folder, Attachment.FileName);
      TFile.WriteAllBytes(FileName, Content);
      ShowOutside(FileName);
    end);
end;

procedure TFilesWindow.DeleteClick(Sender: TObject);
begin
  if not DeleteButton.Enabled then
    Exit;
  var Place := FilesGrid.Row - Length(FKept);
  if Place >= 0 then
    Delete(FChanges.Added, Place, 1)
  else
  begin
    FChanges.Removed := FChanges.Removed + [FKept[FilesGrid.Row].Id];
    Delete(FKept, FilesGrid.Row, 1);
  end;
  Fill;
end;

{ the entry's window saves them }
procedure TFilesWindow.Apply;
begin
end;

end.
