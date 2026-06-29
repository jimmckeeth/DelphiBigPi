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
  ThreadedCharacterQueue;

type
  TBigPiGui = class(TForm)
    Label1: TLabel;
    piMemo: TMemo;
    delayTrackBar: TTrackBar;
    ScaledLayout1: TScaledLayout;
    delayLabel: TLabel;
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
    procedure FormShow(Sender: TObject);
    function GetDelay: Double;
    procedure delayTrackBarChange(Sender: TObject);
    procedure footerLabelDblClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure UpdateTimerTimer(Sender: TObject);
    procedure Label1Click(Sender: TObject);
    procedure swPiTauSwitch(Sender: TObject);
  private
    { Private declarations }
    background: TThread;
    lastCount: UInt64;
    fQueue: TCharacterQueue;
    /// Starts streaming the constant currently selected by swPiTau.
    procedure StartGeneration;
    /// Stops the producer thread and releases the queue (safe to call repeatedly).
    procedure StopGeneration;
  public
    { Public declarations }
  end;

var
  BigPiGui: TBigPiGui;

implementation

{$R *.fmx}

uses
  FMX.Text, BigPi, BigPi.BBP;

procedure TBigPiGui.FormCreate(Sender: TObject);
begin
  lastCount := 0;
  labelDigit.Text := '';
end;

procedure TBigPiGui.FormDestroy(Sender: TObject);
begin
  StopGeneration;
end;

procedure TBigPiGui.FormShow(Sender: TObject);
begin
  captionLabel.Text := Caption;
  captionLabel.Visible := True;

  swPiTauSwitch(nil); // sync the π/τ label to the switch's initial state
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
  labelDigit.Text := '';
  labelCount.Text := '0';

  fQueue := TCharacterQueue.Create(10000);

  background := TThread.CreateAnonymousThread(
    procedure begin
      try
        while not TThread.CheckTerminated do
        begin
          var FFirstChunk := True;

          BBPpi(Constant, MaxInt-1, procedure(chunk: TDigits)
            begin
              if TThread.CheckTerminated then
                Abort; // unwind out of BBPpi so the thread stops promptly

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

function TBigPiGui.GetDelay: Double;
begin
  Result := 1;
  if Application.Terminated then Exit;
  Result := delayTrackBar.Value;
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

    labelCount.Text := Format('%.0n', [lastCount + 0.0]);
    labelDigit.Text := digit;
    piMemo.GoToTextEnd;
    piMemo.InsertAfter(piMemo.CaretPosition, digit, [TInsertOption.MoveCaret]);
    piMemo.Repaint;
    if debugLabel.Visible then
      debugLabel.Text := Format('Queue size: %.0n', [fQueue.Count + 0.0]);
    UpdateTimer.Enabled := True;
  end;
end;

procedure TBigPiGui.delayTrackBarChange(Sender: TObject);
begin
  if delayTrackBar.Value < delayTrackBar.Max / 2 then
    delayLabel.Align := TAlignLayout.Right
  else
    delayLabel.Align := TAlignLayout.Left;
  UpdateTimer.Enabled := False;
  UpdateTimer.Interval := Trunc(delayTrackBar.Value * 10);
  UpdateTimer.Enabled := True;
end;

procedure TBigPiGui.footerLabelDblClick(Sender: TObject);
begin
  debugLabel.Visible := not debuglabel.Visible;
end;

end.
