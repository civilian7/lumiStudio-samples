unit PasteForm;

{ Card messages copied from a phone: what is read of them is shown before they are taken in. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.Memo,
  Vcl.DateTimePicker,
  Vcl.Panel,
  Vcl.Grid,
  Vcl.Buttons,
  Ledger.Types,
  Ledger.Store,
  Ledger.Dialogs;
{$ENDREGION}

type
  TPasteWindow = class(TLedgerDialog)
  published
    MessageMemoLabel: TLabel;
    MessageMemo: TMemo;
    DayPickerLabel: TLabel;
    DayPicker: TDateTimePicker;
    SumLabel: TLabel;
    PreviewGrid: TGrid;
    OkButton: TButton;
    CancelButton: TButton;
    procedure TextChange(Sender: TObject);
  private
    FStore: TLedgerStore;
    FLedgerId: Int64;
  protected
    procedure Apply; override;
  end;

{ True when something was received }
function PasteMessages(AStore: TLedgerStore; ALedgerId: Int64): Boolean;

implementation

{$REGION 'uses'}
uses
  Vcl.Clipbrd,
  Ledger.Inbox;
{$ENDREGION}

{$R *.form}

function PasteMessages(AStore: TLedgerStore; ALedgerId: Int64): Boolean;
begin
  var Window := TPasteWindow.Create(nil);
  try
    Window.FStore := AStore;
    Window.FLedgerId := ALedgerId;
    Window.DayPicker.Date := Date;
    { what was copied for this, and nothing else }
    var Copied := Clipboard.AsText;
    for var Preview in PreviewMessages(AStore, ALedgerId, Copied, DayText(Date)) do
      if Preview.Status <> msUnreadable then
      begin
        Window.MessageMemo.Text := Copied;
        Break;
      end;
    Window.TextChange(nil);
    Result := Window.ShowModal = mrOk;
  finally
    Window.Free;
  end;
end;

procedure TPasteWindow.TextChange(Sender: TObject);
begin
  if FStore = nil then
    Exit;
  var Sheet := Default(TSheet);
  Sheet.AddColumn('일자', 22, caCenter);
  Sheet.AddColumn('시각', 13, caCenter);
  Sheet.AddColumn('카드', 34);
  Sheet.AddColumn('구분', 13, caCenter);
  Sheet.AddColumn('금액', 24, caRight);
  Sheet.AddColumn('가맹점', 36);
  Sheet.AddColumn('상태', 26);
  var Counts: array[TMessageStatus] of Integer;
  for var Status := Low(TMessageStatus) to High(TMessageStatus) do
    Counts[Status] := 0;
  for var Preview in PreviewMessages(FStore, FLedgerId, MessageMemo.Text, DayText(DayPicker.Date)) do
  begin
    Inc(Counts[Preview.Status]);
    var Message := Preview.Message;
    if Preview.Status = msUnreadable then
      Sheet.AddRow(['', '', '', '', '', Copy(Message.Original.Replace(#10, ' '), 1, 60), MessageStatusNames[msUnreadable]], rsMuted)
    else
      Sheet.AddRow([Message.UsedOn, Message.UsedAt, Trim(Message.Issuer + ' ' + Message.Tail),
        if Message.Cancelled then '취소' else '승인', if Message.Amount = 0 then Message.ForeignSum else Won(Message.Amount),
        Message.Shop, MessageStatusNames[Preview.Status]], if Preview.Status = msKnown then rsMuted else rsNormal);
  end;
  ShowSheet(PreviewGrid, Sheet);
  SumLabel.Caption := '새 내역 ' + IntToStr(Counts[msNew]) + '건, 이미 받음 ' + IntToStr(Counts[msKnown]) + '건, 읽지 못함 ' +
    IntToStr(Counts[msUnreadable]) + '건';
  OkButton.Enabled := Counts[msNew] > 0;
end;

procedure TPasteWindow.Apply;
begin
  AddMessages(FStore, FLedgerId, MessageMemo.Text, DayText(DayPicker.Date));
end;

end.
