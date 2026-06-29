unit VisiblePiMain;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  System.Generics.Collections, System.Math,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, System.Rtti, FMX.Grid.Style, FMX.StdCtrls, FMX.Controls.Presentation, FMX.ScrollBox, FMX.Grid,
  FMX.TabControl, FMX.Layouts, FMX.Memo.Types, FMX.Memo,
  BigPi, BigPi.Trace.Chudnovsky, Velthuis.BigDecimals, Velthuis.BigIntegers;

type
  TForm38 = class(TForm)
    TabControl1: TTabControl;
    tabChudnovsky: TTabItem;
    tabBBP: TTabItem;
    TrackBar1: TTrackBar;
    Layout1: TLayout;
    gridChudnovsky: TStringGrid;
    Layout2: TLayout;
    Layout3: TLayout;
    TrackBar2: TTrackBar;
    colIteration: TStringColumn;
    Splitter1: TSplitter;
    Label1: TLabel;
    memSum: TMemo;
    Label2: TLabel;
    memLastSum: TMemo;
    Label3: TLabel;
    memChudT: TMemo;
    procedure gridChudnovskySelChanged(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure TrackBar1Change(Sender: TObject);
  private
    FChudSteps: TList<TChudnovskyStep>;
    FUpdating: Boolean;
    procedure SetupChudColumns;
    procedure PopulateChudGrid;
    procedure ShowChudStep(Index: Integer);
    procedure StartChudnovsky(AConstant: TCircleConstant; Places: Integer);
  public
    { Public declarations }
  end;

var
  Form38: TForm38;

implementation

{$R *.fmx}

const
  // The non-large scalar values shown as grid columns. The large BigDecimals
  // (Sum, LastSum, T) are shown in the memos via ShowChudStep instead.
  CChudHeaders: array[0..8] of string =
    ('Iter', 'Scale', 'IntPrec', 'N', 'D', 'Na', 'Da', 'Correct', '+New');
  CChudWidths: array[0..8] of Single =
    (35, 6, 6, 60, 60, 45, 45, 50, 45);

procedure TForm38.FormCreate(Sender: TObject);
begin
  FChudSteps := TList<TChudnovskyStep>.Create;
  SetupChudColumns;
  StartChudnovsky(TCircleConstant.Pi, 1000);
end;

procedure TForm38.FormDestroy(Sender: TObject);
begin
  FChudSteps.Free;
end;

procedure TForm38.SetupChudColumns;
begin
  gridChudnovsky.ClearColumns;
  while gridChudnovsky.ColumnCount < Length(CChudHeaders) do
    TStringColumn.Create(gridChudnovsky).Parent := gridChudnovsky;
  for var i := 0 to High(CChudHeaders) do
  begin
    gridChudnovsky.Columns[i].Header := CChudHeaders[i];
    gridChudnovsky.Columns[i].Width := CChudWidths[i];
    gridChudnovsky.Columns[i].HorzAlign := TTextAlign.Trailing;
    gridChudnovsky.Columns[i].HeaderSettings.TextSettings.HorzAlign := TTextAlign.Center;
  end;
end;

procedure TForm38.StartChudnovsky(AConstant: TCircleConstant; Places: Integer);
begin
  TThread.CreateAnonymousThread(
    procedure
    var
      Steps: TList<TChudnovskyStep>;
    begin
      Steps := TList<TChudnovskyStep>.Create;
      // Collect every step snapshot off the UI thread, then hand ownership of the
      // finished list to the form on the main thread.
      ChudnovskyTrace(AConstant, Places,
        procedure(const Step: TChudnovskyStep)
        begin
          Steps.Add(Step);
        end);
      TThread.Queue(nil,
        procedure
        begin
          FChudSteps.Free;
          FChudSteps := Steps; // ownership transferred to the form
          PopulateChudGrid;
        end);
    end).Start;
end;

procedure TForm38.PopulateChudGrid;
begin
  gridChudnovsky.RowCount := FChudSteps.Count;
  for var i := 0 to FChudSteps.Count - 1 do
  begin
    var s := FChudSteps[i];
    gridChudnovsky.Cells[0, i] := s.Iteration.ToString;
    gridChudnovsky.Cells[1, i] := s.Scale.ToString;
    gridChudnovsky.Cells[2, i] := s.InternalPrecision.ToString;
    gridChudnovsky.Cells[3, i] := s.N.ToString;
    gridChudnovsky.Cells[4, i] := s.D.ToString;
    gridChudnovsky.Cells[5, i] := s.Na.ToString;
    gridChudnovsky.Cells[6, i] := s.Da.ToString;
    gridChudnovsky.Cells[7, i] := s.CorrectDigits.ToString;
    gridChudnovsky.Cells[8, i] := s.NewCorrectDigits.ToString;
  end;

  TrackBar1.Min := 0;
  TrackBar1.Max := Max(0, FChudSteps.Count - 1);
  TrackBar1.Frequency := 1;

  if FChudSteps.Count > 0 then
  begin
    FUpdating := True;
    try
      TrackBar1.Value := 0;
      gridChudnovsky.SelectRow(0);
    finally
      FUpdating := False;
    end;
    ShowChudStep(0);
  end;
end;

procedure TForm38.ShowChudStep(Index: Integer);
begin
  if (Index < 0) or (Index >= FChudSteps.Count) then
    Exit;
  var s := FChudSteps[Index];
  memSum.Text := s.Sum.ToPlainString;
  memLastSum.Text := s.LastSum.ToPlainString;
  memChudT.Text := s.T.ToPlainString;
end;

procedure TForm38.TrackBar1Change(Sender: TObject);
begin
  if FUpdating or (FChudSteps = nil) then
    Exit;
  var idx := Round(TrackBar1.Value);
  FUpdating := True;
  try
    gridChudnovsky.SelectRow(idx);
  finally
    FUpdating := False;
  end;
  ShowChudStep(idx);
end;

procedure TForm38.gridChudnovskySelChanged(Sender: TObject);
begin
  if FUpdating or (FChudSteps = nil) then
    Exit;
  var idx := gridChudnovsky.Selected;
  if (idx < 0) or (idx >= FChudSteps.Count) then
    Exit;
  FUpdating := True;
  try
    TrackBar1.Value := idx;
  finally
    FUpdating := False;
  end;
  ShowChudStep(idx);
end;

end.
