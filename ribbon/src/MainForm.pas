unit MainForm;

{ An Office-style ribbon. The tabs, groups and items, the quick access tool bar and the backstage are all in
  MainForm.form; the code here only answers what was clicked, and shows it in the list under the editor. }

interface

uses
  System.SysUtils, System.Classes, System.Types, Vcl.Direct2D, Vcl.Base.Forms, Vcl.Forms, Vcl.Ribbon, Vcl.Backstage, Vcl.Bar, Vcl.ComboBox, Vcl.ListBox,
  Vcl.Memo, Vcl.Panel, Vcl.Labels, Vcl.Buttons, Vcl.StatusBar, Vcl.Themes, Vcl.Ribbon.Theme;

type
  TRibbonWindow = class(TFramelessForm)
  published
    Ribbon: TRibbon;
    FontCombo: TComboBox;
    SizeCombo: TComboBox;
    StatusBar: TStatusBar;
    LogList: TListBox;
    Editor: TMemo;
    Backstage: TBackstage;
    InfoPage: TPanel;
    InfoTitle: TLabel;
    InfoText: TLabel;
    NewPage: TPanel;
    NewTitle: TLabel;
    NewBlank: TButton;
    PasteMenu: TPopupMenu;
    procedure WindowCreate(Sender: TObject);
    procedure RibbonItemClick(ASender: TObject; AItem: TRibbonItem);
    procedure RibbonGroupLauncherClick(ASender: TObject; AGroup: TRibbonGroup);
    procedure RibbonTabChange(Sender: TObject);
    procedure RibbonDrawGalleryCell(ASender: TObject; AItem: TRibbonItem; AChoice: Integer; ACanvas: TD2DCanvas;
      const ARect: TRect; var AHandled: Boolean);
    procedure FontComboChange(Sender: TObject);
    procedure BackstageItemClick(ASender: TObject; AItem: TBackstageItem);
    procedure NewBlankClick(Sender: TObject);
    procedure PasteMenuClick(Sender: TObject);
  private
    procedure Log(const AText: string);
    function TableTab: TRibbonTab;
    procedure ShowTableTools(AShow: Boolean);
    procedure PickAlignment(AItem: TRibbonItem);
  end;

var
  RibbonWindow: TRibbonWindow;

implementation

{$R *.form}

const
  TableContext = '표 도구';

procedure TRibbonWindow.WindowCreate(Sender: TObject);
begin
  Log('시작');
end;

{ The style gallery shows each style's name written in that style, as Word does. }
procedure TRibbonWindow.RibbonDrawGalleryCell(ASender: TObject; AItem: TRibbonItem; AChoice: Integer; ACanvas: TD2DCanvas;
  const ARect: TRect; var AHandled: Boolean);
begin
  var StyleName := AItem.Choices[AChoice];
  var FontName := Font.Name;
  var FontSize := Font.Size;
  var Bold := False;
  var Italic := False;

  if StyleName.StartsWith('제목') then
  begin
    FontSize := Font.Size + 5 - StrToIntDef(StyleName.Substring(3), 3);
    Bold := StyleName = '제목 1';
  end
  else if (StyleName = '인용') or (StyleName = '강조') or (StyleName = '부제') then
    Italic := True
  else if StyleName = '굵게' then
    Bold := True
  else if StyleName = '코드' then
    FontName := 'Consolas';

  ACanvas.SetFont(FontName, FontSize, Bold, Italic);
  var TextSize := ACanvas.MeasureText(StyleName);
  ACanvas.DrawText(StyleName, ARect.Left + (ARect.Width - Round(TextSize.cx)) div 2,
    ARect.Top + (ARect.Height - Round(TextSize.cy)) div 2, RibbonColor(rcItemText));
  AHandled := True;
end;

procedure TRibbonWindow.Log(const AText: string);
begin
  LogList.Items.Add(AText);
  LogList.SelectedIndex := LogList.Items.Count - 1;
  LogList.EnsureItemVisible(LogList.SelectedIndex);
  StatusBar.Panels[0].Text := AText;
end;

function TRibbonWindow.TableTab: TRibbonTab;
begin
  Result := nil;

  for var I := 0 to Ribbon.Tabs.Count - 1 do
  begin
    if Ribbon.Tabs[I].ContextName = TableContext then
    begin
      Exit(Ribbon.Tabs[I]);
    end;
  end;
end;

{ a contextual tab comes and goes with what is selected: here, with the table }
procedure TRibbonWindow.ShowTableTools(AShow: Boolean);
begin
  var Tab := TableTab;
  if Tab = nil then
  begin
    Exit;
  end;

  Tab.Visible := AShow;

  if AShow then
  begin
    Ribbon.ActiveTabIndex := Tab.Index;
  end
  else
  if Ribbon.ActiveTabIndex = Tab.Index then
  begin
    Ribbon.ActiveTabIndex := 0;
  end;
end;

{ the three alignment toggles are one choice: the ribbon turns the clicked one over, the others go off here }
procedure TRibbonWindow.PickAlignment(AItem: TRibbonItem);
begin
  var Items := AItem.Group.Items;

  for var I := 0 to Items.Count - 1 do
  begin
    if Items[I].Caption.EndsWith('맞춤') then
    begin
      Items[I].Checked := Items[I] = AItem;
    end;
  end;
end;

procedure TRibbonWindow.RibbonItemClick(ASender: TObject; AItem: TRibbonItem);
begin
  var Text := AItem.Caption;

  if AItem.Kind = rikToggle then
  begin
    if AItem.Caption.EndsWith('맞춤') then
    begin
      PickAlignment(AItem);
    end;

    Text := Text + ' = ' + BoolToStr(AItem.Checked, True);
  end;

  if (AItem.ChoiceIndex >= 0) and (AItem.Kind in [rikGallery, rikDropdown]) then
  begin
    Text := Text + ': ' + AItem.Choices[AItem.ChoiceIndex];
  end;

  Log(Text);

  if AItem.Caption = '표' then
  begin
    ShowTableTools(True);
  end
  else
  if AItem.Caption = '표 지우기' then
  begin
    ShowTableTools(False);
  end
  else
  if AItem.Caption = '실행 기록' then
  begin
    LogList.Visible := AItem.Checked;
  end
  else
  if AItem.Caption = '상태 표시줄' then
  begin
    StatusBar.Visible := AItem.Checked;
  end
  else
  if AItem.Caption = '어두운 테마' then
  begin
    if AItem.Checked then
    begin
      SetTheme(ttDark);
    end
    else
    begin
      SetTheme(ttLight);
    end;
  end;
end;

procedure TRibbonWindow.RibbonGroupLauncherClick(ASender: TObject; AGroup: TRibbonGroup);
begin
  Log(AGroup.Caption + ' 대화상자');
end;

procedure TRibbonWindow.RibbonTabChange(Sender: TObject);
begin
  if Ribbon.ActiveTab <> nil then
  begin
    Log('탭: ' + Ribbon.ActiveTab.Caption);
  end;
end;

procedure TRibbonWindow.FontComboChange(Sender: TObject);
begin
  Log('글꼴: ' + FontCombo.Text + ' ' + SizeCombo.Text);
end;

procedure TRibbonWindow.BackstageItemClick(ASender: TObject; AItem: TBackstageItem);
begin
  Log('파일: ' + AItem.Caption);

  if AItem.Caption = '끝내기' then
  begin
    Close;
  end;
end;

procedure TRibbonWindow.NewBlankClick(Sender: TObject);
begin
  Editor.Lines.Clear;
  Backstage.Close;
  Log('새 문서');
end;

procedure TRibbonWindow.PasteMenuClick(Sender: TObject);
begin
  Log('붙여넣기 메뉴: ' + (Sender as TMenuItem).Caption);
end;

end.
