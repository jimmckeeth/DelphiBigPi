{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}
unit BigPiFMXMain;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes,
  System.Variants, FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics,
  FMX.Dialogs, FMX.Controls.Presentation, FMX.StdCtrls, FMX.Edit,
  FMX.Memo.Types, FMX.ScrollBox, FMX.Memo, FMX.EditBox, FMX.SpinBox,
  FMX.Layouts, FMX.Objects, System.Skia, FMX.Skia,
  ThreadedCharacterQueue, FMX.Effects, FMX.Filter.Effects;

type
  TBigPiGui = class(TForm)
    piMemo: TMemo;
    speedTrackBar: TTrackBar;
    ScaledLayout1: TScaledLayout;
    labelCount: TLabel;
    footerLabel: TLabel;
    Layout1: TLayout;
    Layout2: TLayout;
    captionLabel: TLabel;
    StyleBook1: TStyleBook;
    labelDigit: TLabel;
    UpdateTimer: TTimer;
    debugLabel: TLabel;
    Layout3: TLayout;
    swPiTau: TSwitch;
    lblPiTau: TLabel;
    GlowEffect2: TGlowEffect;
    ShadowEffect1: TShadowEffect;
    Image1: TImage;
    Image2: TImage;
    procedure FormShow(Sender: TObject);
    procedure footerLabelDblClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure UpdateTimerTimer(Sender: TObject);
    procedure Label1Click(Sender: TObject);
    procedure swPiTauSwitch(Sender: TObject);
    procedure speedTrackBarDblClick(Sender: TObject);
    procedure speedTrackBarChange(Sender: TObject);
  private
    { Private declarations }
    background: TThread;
    lastCount: UInt64;
    fQueue: TCharacterQueue;
    fRaw: string;     // most-recent raw characters (digits and the single decimal point)
    fMaxChars: Integer; // retained-character cap, sized to the visible area by FitFont
    /// Starts streaming the constant currently selected by swPiTau.
    procedure StartGeneration;
    /// Stops the producer thread and releases the queue (safe to call repeatedly).
    procedure StopGeneration;
    /// Appends one streamed character to the grouped, virtualized, wrapping display.
    procedure AppendDigit(AChar: Char);
    /// Sizes the memo font so ~CTargetGroupsPerRow groups fill the width, and
    /// derives the retained-character cap from the visible area.
    procedure FitFont;
    /// Width of AText rendered in the memo's font family at ASize.
    function MeasureWidth(const AText: string; ASize: Single): Single;
    /// Form OnResize handler — refits the font when the window changes size.
    procedure HandleResize(Sender: TObject);
  public
    { Public declarations }
  end;

var
  BigPiGui: TBigPiGui;

implementation

{$R *.fmx}

uses
  FMX.Text, FMX.TextLayout, System.Math, BigPi, BigPi.BBP;

const
  CQueueThreshold   = 10000; // max characters buffered between the producer and the UI
  CGroupSize        = 5;     // characters per visual group (the decimal point counts)
  CTargetFontSize   = 16.0;  // preferred font size; the actual size only nudges to fill the row
  CFallbackMaxChars = 4000;  // retained-character cap until FitFont computes one from the view

procedure TBigPiGui.FormCreate(Sender: TObject);
begin
  lastCount := 0;
  labelDigit.Text := '';
  fMaxChars := CFallbackMaxChars;
  piMemo.WordWrap := True; // wrap groups to the width; no manual line breaks
  OnResize := HandleResize;
end;

procedure TBigPiGui.FormDestroy(Sender: TObject);
begin
  StopGeneration;
end;

procedure TBigPiGui.FormShow(Sender: TObject);
begin
  captionLabel.Text := Caption;
  captionLabel.Visible := True;

  FitFont;
  StartGeneration;
end;

procedure TBigPiGui.StartGeneration;
begin
  // Choose the constant from the switch: checked = Tau, unchecked = Pi.
  var Constant: TCircleConstant;
  if swPiTau.IsChecked then
    Constant := TCircleConstant.Tau
  else
    Constant := TCircleConstant.Pi;

  // Reset the display for a fresh run.
  lastCount := 0;
  piMemo.Text := '';
  fRaw := '';
  labelDigit.Text := '';
  labelCount.Text := '0';

  fQueue := TCharacterQueue.Create(CQueueThreshold);

  background := TThread.CreateAnonymousThread(
    procedure begin
      try
        while not TThread.CheckTerminated do
        begin
          var FFirstChunk := True;

          // Stream-only: no growing BigInteger is built for the open-ended run.
          BBPpiStream(Constant, MaxInt-1, procedure(chunk: TDigits)
            begin
              if TThread.CheckTerminated then
                Abort; // unwind out of the spigot so the thread stops promptly

              var Digits := DigitsToString(Chunk);

              if FFirstChunk then
              begin
                Digits := InsertDecimalPoint(Digits);
                FFirstChunk := False;
              end;

              fQueue.EnqueueBatch(Digits);
            end
          );
        end;
      except
        on EAbort do
          ; // terminated; thread exits normally
        on EQueueShutdown do
          ; // queue shut down; thread exits normally
        on E: Exception do
        begin
          // Surface any unexpected producer failure on the UI thread.
          var Msg := E.ClassName + ': ' + E.Message;
          TThread.Queue(nil,
            procedure
            begin
              if not Application.Terminated then
                ShowMessage('Computation stopped — ' + Msg);
            end);
        end;
      end;
    end);
  background.FreeOnTerminate := False; // so we can WaitFor in StopGeneration
  background.Start;
  UpdateTimer.Enabled := True;
end;

procedure TBigPiGui.StopGeneration;
begin
  UpdateTimer.Enabled := False;
  if Assigned(background) then
  begin
    background.Terminate;  // the callback's CheckTerminated will Abort out of BBPpi
    if Assigned(fQueue) then
      fQueue.Shutdown;     // also wake the producer if it is parked in EnqueueBatch
    background.WaitFor;    // ensure thread has fully exited before freeing queue
    FreeAndNil(background);
  end;
  FreeAndNil(fQueue);      // a shut-down queue cannot be reused; the next run makes a fresh one
end;

procedure TBigPiGui.Label1Click(Sender: TObject);
begin
  UpdateTimer.Enabled := True;
end;

procedure TBigPiGui.swPiTauSwitch(Sender: TObject);
begin
  if swPiTau.IsChecked then
    lblPiTau.Text := 'τ'
  else
    lblPiTau.Text := 'π';

  // Restart with the newly selected constant once generation is running. During
  // FormShow this is called with the producer not yet started (background = nil),
  // so it only syncs the label; StartGeneration follows.
  if Assigned(background) then
  begin
    StopGeneration;
    StartGeneration;
  end;
end;

procedure TBigPiGui.UpdateTimerTimer(Sender: TObject);
var
  digit: Char;
begin
  if not Assigned(fQueue) then
    Exit; // queue is being (re)created during a Pi/Tau switch

  if FQueue.Count > 0 then
  begin
    UpdateTimer.Enabled := False;
    try
      digit := FQueue.DequeueChar;
    except
      on EQueueShutdown do
        Exit; // leave timer disabled; queue is shutting down
    end;

    if Application.Terminated then
      Exit;

    if not Assigned(Application.MainForm) then
      Exit;

    Inc(lastCount);

    labelCount.Text := Format('%.0n  Digits ', [lastCount + 0.0]);
    labelDigit.Text := digit;
    AppendDigit(digit);
    if debugLabel.Visible then
      debugLabel.Text := Format('Queue size: %.0n', [fQueue.Count + 0.0]);
    UpdateTimer.Enabled := True;
  end;
end;

procedure TBigPiGui.AppendDigit(AChar: Char);
begin
  // Keep only the most-recent characters so the view stays bounded regardless of
  // run length. The memo wraps the grouped text to the width, so there are no hard
  // line breaks — the font size (FitFont) controls how many groups fit per row.
  fRaw := fRaw + AChar;
  if Length(fRaw) > fMaxChars then
    // Trim whole groups from the front so the grouping phase stays stable.
    Delete(fRaw, 1,
      ((Length(fRaw) - fMaxChars + CGroupSize - 1) div CGroupSize) * CGroupSize);

  // Render with a space every CGroupSize characters. The decimal point counts as a
  // character, so every group is the same visual width and wrapping is uniform.
  var sb := TStringBuilder.Create;
  try
    for var i := 1 to Length(fRaw) do
    begin
      sb.Append(fRaw[i]);
      if (i mod CGroupSize = 0) and (i < Length(fRaw)) then
        sb.Append(' ');
    end;
    // Trailing newline so there is always a blank line below the newest digits.
    sb.Append(sLineBreak);
    piMemo.Text := sb.ToString;
  finally
    sb.Free;
  end;

  piMemo.GoToTextEnd;
end;

function TBigPiGui.MeasureWidth(const AText: string; ASize: Single): Single;
begin
  var Layout := TTextLayoutManager.DefaultTextLayout.Create;
  try
    Layout.BeginUpdate;
    try
      Layout.Font.Family := piMemo.TextSettings.Font.Family;
      Layout.Font.Size := ASize;
      Layout.WordWrap := False;
      Layout.Text := AText;
    finally
      Layout.EndUpdate;
    end;
    Result := Layout.Width;
  finally
    Layout.Free;
  end;
end;

procedure TBigPiGui.speedTrackBarChange(Sender: TObject);
begin
  UpdateTimer.Enabled := False;
  UpdateTimer.Interval := Trunc((speedTrackBar.Max - speedTrackBar.Value + 0.1) * 10);
  UpdateTimer.Enabled := True;
end;

procedure TBigPiGui.speedTrackBarDblClick(Sender: TObject);
begin
  // OnDblClick carries no position, so map the cursor into the trackbar's local
  // space and jump to min / middle / max based on which third was tapped.
  var LocalX := speedTrackBar.AbsoluteToLocal(ScreenToClient(Screen.MousePos)).X;
  var Quarter := speedTrackBar.Width / 4;

  if LocalX < Quarter then
    speedTrackBar.Value := speedTrackBar.Min
  else if LocalX > 3 * Quarter then
    speedTrackBar.Value := speedTrackBar.Max;
end;

procedure TBigPiGui.FitFont;
begin
  if piMemo.Width <= 0 then
    Exit;

  var ContentWidth := piMemo.Width - 2 * piMemo.Padding.Left - 8;
  if ContentWidth <= 0 then
    Exit;

  // Width of one group ("00000" + its separating space) at the preferred size.
  var GroupWidth := MeasureWidth(StringOfChar('0', CGroupSize) + ' ', CTargetFontSize);
  if GroupWidth <= 0 then
    Exit;

  // How many whole groups best fill the width at the target size — so a wider
  // window shows proportionally more groups. Rounding to the nearest whole group
  // keeps the font closest to the target.
  var GroupsPerRow := Max(1, Round(ContentWidth / GroupWidth));

  // Nudge the font so those groups fill the width exactly (no right-edge gap),
  // staying near the target size.
  var NewSize := EnsureRange(CTargetFontSize * ContentWidth / (GroupsPerRow * GroupWidth), 8, 200);

  // Keep the font we set from being overridden by the style.
  piMemo.StyledSettings := piMemo.StyledSettings - [TStyledSetting.Size];
  piMemo.TextSettings.Font.Size := NewSize;

  // Retain roughly the characters that fill the visible area (plus a little slack).
  var CharsPerRow := GroupsPerRow * CGroupSize + (GroupsPerRow - 1);
  var LineHeight := NewSize * 1.4;
  var VisibleRows := Ceil(piMemo.Height / LineHeight) + 2;
  fMaxChars := Max(CharsPerRow, VisibleRows * CharsPerRow);
end;

procedure TBigPiGui.HandleResize(Sender: TObject);
begin
  FitFont;
end;

procedure TBigPiGui.footerLabelDblClick(Sender: TObject);
begin
  debugLabel.Visible := not debuglabel.Visible;
end;

end.
