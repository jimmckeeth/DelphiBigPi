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
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Diagnostics,
  System.Generics.Collections,
  System.Variants, FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics,
  FMX.Dialogs, FMX.Controls.Presentation, FMX.StdCtrls, FMX.Edit,
  FMX.Memo.Types, FMX.ScrollBox, FMX.Memo, FMX.EditBox, FMX.SpinBox,
  FMX.Layouts, FMX.Objects, System.Skia, FMX.Skia,
  ThreadedCharacterQueue, FMX.Effects, FMX.Filter.Effects;

type
  /// A (elapsed-seconds, digit-count) sample for the rolling rate average.
  TRateSample = record
    Secs: Double;
    Count: UInt64;
    constructor Create(ASecs: Double; ACount: UInt64);
  end;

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
    fCaret: TCaretPosition; // end-of-content caret, for incremental appends
    fStopwatch: TStopwatch;      // high-precision timer for the live rate readout
    fRateText: string;           // formatted "N.NN digits/s", refreshed each update
    fLastRateUpdateSecs: Double; // stopwatch seconds at the last readout refresh
    fRateSamples: TList<TRateSample>; // (time, count) samples for the rolling average
    fDigitsPerTick: Integer;     // digits revealed per timer tick (1 = savor each)
    /// Starts streaming the constant currently selected by swPiTau.
    procedure StartGeneration;
    /// Stops the producer thread and releases the queue (safe to call repeatedly).
    procedure StopGeneration;
    /// Appends a batch of streamed characters to the grouped, virtualized display.
    procedure AppendDigits(const AChars: string);
    /// Rebuilds the whole grouped display from fRaw (used after trimming the front).
    procedure RebuildDisplay;
    /// Composes the diagnostic readout: rate, ms/tick, and digits/tick.
    procedure UpdateRateLabel;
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
  CQueueThreshold   = 100000; // characters buffered between the producer and the UI (runway)
  CGroupSize        = 5;      // characters per visual group (the decimal point counts)
  CTargetFontSize   = 16.0;   // preferred font size; the actual size only nudges to fill the row
  CFallbackMaxChars = 4000;   // retained-character cap until FitFont computes one from the view
  CRateUpdate       = 0.5;    // seconds between digits/s readout refreshes
  CRateWindow       = 5.0;    // rolling-average window (seconds) for the digits/s readout
  CSpeedSplit       = 0.8;    // trackbar fraction below which it stays 1 digit/tick (savor each)
  CMaxInterval      = 500;    // ms per tick at the slow end
  CMinInterval      = 20;     // ms per tick at the fast end (timer runs at its floor)
  CMaxPerTick       = 20;     // digits revealed per tick at the very top of the trackbar

constructor TRateSample.Create(ASecs: Double; ACount: UInt64);
begin
  Secs := ASecs;
  Count := ACount;
end;

procedure TBigPiGui.FormCreate(Sender: TObject);
begin
  lastCount := 0;
  labelDigit.Text := '';
  fMaxChars := CFallbackMaxChars;
  fDigitsPerTick := 1;
  fRateSamples := TList<TRateSample>.Create;
  piMemo.WordWrap := True; // wrap groups to the width; no manual line breaks
  OnResize := HandleResize;
end;

procedure TBigPiGui.FormDestroy(Sender: TObject);
begin
  StopGeneration;
  fRateSamples.Free;
end;

procedure TBigPiGui.FormShow(Sender: TObject);
begin
  captionLabel.Text := Caption;
  captionLabel.Visible := True;

  FitFont;
  StartGeneration;

  // Launch at full speed so the benchmark measures the fastest the UI can reveal.
  speedTrackBar.Value := speedTrackBar.Max;
  speedTrackBarChange(nil);
end;

procedure TBigPiGui.StartGeneration;
begin
  // Choose the constant from the switch: checked = Tau, unchecked = Pi.
  var Constant: TCircleConstant;
  if swPiTau.IsChecked then
    Constant := TCircleConstant.Tau
  else
    Constant := TCircleConstant.Pi;

  // Reset the display for a fresh run: one blank line at the bottom, caret at the
  // start of the (empty) content so appends land before that blank line.
  lastCount := 0;
  fRateText := '0.00 digits/s';
  fStopwatch.Reset;
  fRateSamples.Clear;
  fRaw := '';
  piMemo.Text := sLineBreak;
  piMemo.SelStart := 0;
  fCaret := piMemo.CaretPosition;
  labelDigit.Text := '';
  labelCount.Text := '0';
  debugLabel.Visible := True; // keep the live digits/s readout visible

  fQueue := TCharacterQueue.Create(CQueueThreshold);

  background := TThread.CreateAnonymousThread(
    procedure begin
      try
        while not TThread.CheckTerminated do
        begin
          var FFirstChunk := True;

          // Stream-only and unbounded (0): no growing BigInteger, runs until the
          // thread is terminated (the callback then aborts out of the spigot).
          BBPpiStream(Constant, 0, procedure(chunk: TDigits)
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
begin
  if not Assigned(fQueue) then
    Exit; // queue is being (re)created during a Pi/Tau switch
  if fQueue.Count = 0 then
    Exit; // nothing buffered yet; try again next tick

  UpdateTimer.Enabled := False;

  // Dequeue up to fDigitsPerTick characters this tick (1 = savor each digit, more at
  // the fast end to beat the timer's tick-rate floor).
  var batch := '';
  var lastDigit: Char := #0;
  try
    for var i := 1 to fDigitsPerTick do
    begin
      if fQueue.Count = 0 then
        Break;
      lastDigit := fQueue.DequeueChar;
      batch := batch + lastDigit;
    end;
  except
    on EQueueShutdown do
      Exit; // leave timer disabled; queue is shutting down
  end;

  if Application.Terminated then
    Exit;
  if not Assigned(Application.MainForm) then
    Exit;
  if batch = '' then
  begin
    UpdateTimer.Enabled := True;
    Exit;
  end;

  lastCount := lastCount + UInt64(Length(batch));

  // Live reveal rate: a rolling CRateWindow-second average, refreshed every
  // CRateUpdate seconds. We keep (time, count) samples spanning the window and take
  // the rate as the change across the oldest retained sample.
  if not fStopwatch.IsRunning then
  begin
    fStopwatch := TStopwatch.StartNew;
    fLastRateUpdateSecs := 0;
    fRateSamples.Clear;
    fRateSamples.Add(TRateSample.Create(0, lastCount));
  end
  else
  begin
    var nowSecs := fStopwatch.Elapsed.TotalSeconds;
    if nowSecs - fLastRateUpdateSecs >= CRateUpdate then
    begin
      fLastRateUpdateSecs := nowSecs;
      fRateSamples.Add(TRateSample.Create(nowSecs, lastCount));
      // Drop samples that have fallen outside the rolling window.
      while (fRateSamples.Count > 1) and (nowSecs - fRateSamples[0].Secs > CRateWindow) do
        fRateSamples.Delete(0);
      var dt := nowSecs - fRateSamples[0].Secs;
      if dt > 0 then
        fRateText := Format('%.2f digits/s',
          [Double(lastCount - fRateSamples[0].Count) / dt]);
    end;
  end;

  labelCount.Text := Format('%.0n  Digits ', [lastCount + 0.0]);
  labelDigit.Text := lastDigit; // the most recent digit of the batch
  AppendDigits(batch);
  UpdateRateLabel;
  UpdateTimer.Enabled := True;
end;

procedure TBigPiGui.RebuildDisplay;
begin
  // Group fRaw (a space every CGroupSize chars; the decimal point counts so every
  // group is the same width) and keep a trailing blank line below the digits.
  var sb := TStringBuilder.Create;
  try
    for var i := 1 to Length(fRaw) do
    begin
      sb.Append(fRaw[i]);
      if (i mod CGroupSize = 0) and (i < Length(fRaw)) then
        sb.Append(' ');
    end;
    piMemo.Text := sb.ToString + sLineBreak;
    piMemo.SelStart := sb.Length; // end of content, just before the blank line
    fCaret := piMemo.CaretPosition;
  finally
    sb.Free;
  end;
end;

procedure TBigPiGui.AppendDigits(const AChars: string);
begin
  if AChars = '' then
    Exit;

  var startLen := Length(fRaw);
  fRaw := fRaw + AChars; // one concat for the whole batch

  if Length(fRaw) > fMaxChars then
  begin
    // Drop the oldest (off-screen) characters and rebuild. Infrequent, and since we
    // scroll to the end afterwards the visible bottom does not jump.
    var target := fMaxChars - fMaxChars div 4;
    if Length(fRaw) > target then
      Delete(fRaw, 1, Length(fRaw) - target);
    RebuildDisplay;
  end
  else
  begin
    // Fast path: build the grouped suffix for just the new characters (a space after
    // every CGroupSize characters) and insert it in one go — no full rebuild.
    var sb := TStringBuilder.Create;
    try
      for var p := startLen + 1 to Length(fRaw) do
      begin
        sb.Append(fRaw[p]);
        if p mod CGroupSize = 0 then
          sb.Append(' ');
      end;
      piMemo.InsertAfter(fCaret, sb.ToString, [TInsertOption.MoveCaret]);
      fCaret := piMemo.CaretPosition; // MoveCaret left it at the end of the insertion
    finally
      sb.Free;
    end;
  end;

  piMemo.GoToTextEnd; // keep the newest digits (and the blank line) in view
end;

procedure TBigPiGui.UpdateRateLabel;
begin
  // Rolling-window rate (refreshed every CRatePeriod seconds) plus the current timer
  // interval and batch size, so the effect of the controls is visible at a glance.
  debugLabel.Text := Format('%s   |   %d ms/tick   |   %d digits/tick',
    [fRateText, UpdateTimer.Interval, fDigitsPerTick]);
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
  var range := speedTrackBar.Max - speedTrackBar.Min;
  var f := 0.0;
  if range > 0 then
    f := (speedTrackBar.Value - speedTrackBar.Min) / range; // 0..1

  UpdateTimer.Enabled := False;
  if f <= CSpeedSplit then
  begin
    // Slow zone: one digit per tick; the interval eases from slow down to the floor,
    // so each digit appears distinctly.
    fDigitsPerTick := 1;
    var g := f / CSpeedSplit;
    UpdateTimer.Interval := Round(CMaxInterval + (CMinInterval - CMaxInterval) * g);
  end
  else
  begin
    // Fast zone: the timer is already at its floor, so reveal more digits per tick to
    // push past it (individual digits are a blur at this rate anyway).
    UpdateTimer.Interval := CMinInterval;
    var g := (f - CSpeedSplit) / (1 - CSpeedSplit);
    fDigitsPerTick := Max(1, Round(1 + (CMaxPerTick - 1) * g));
  end;
  UpdateTimer.Enabled := True;
  UpdateRateLabel; // reflect the new interval / digits-per-tick immediately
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
