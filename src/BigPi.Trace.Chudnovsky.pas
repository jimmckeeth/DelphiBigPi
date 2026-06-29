{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// Instrumented ("traceable") copy of the Chudnovsky series. It runs the identical
/// iteration as <c>BigPi.Chudnovsky</c>, but after the initial seeding and after
/// every loop pass it emits a <c>TChudnovskyStep</c> snapshot of EVERY local
/// variable through a callback. A UI can collect these into a list and let the user
/// scrub backwards/forwards through the computation — in effect a debug view of the
/// algorithm's internal state with rewind.
///
/// This is a deliberately separate unit so the tested production <c>Chudnovsky</c>
/// function stays untouched and free of instrumentation overhead.
/// </summary>
unit BigPi.Trace.Chudnovsky;

interface

uses
  BigPi, Velthuis.BigDecimals, Velthuis.BigIntegers;

type
  /// <summary>
  /// A complete snapshot of the Chudnovsky loop's local state at one point in the
  /// computation. <c>Iteration</c> 0 is the seed state captured before the loop
  /// runs; 1..N are captured at the end of each successive loop pass.
  /// </summary>
  TChudnovskyStep = record
    /// <summary>0 = initial seed snapshot; 1..N = after each loop iteration.</summary>
    Iteration: Integer;
    /// <summary>ScaleOf(AConstant): Pi = 1, Tau = 2 (loop-invariant).</summary>
    Scale: Integer;
    /// <summary>Guard-digit working precision used internally (loop-invariant).</summary>
    InternalPrecision: Integer;
    /// <summary>Current series term <c>t</c> (shrinks toward zero each iteration).</summary>
    T: BigDecimal;
    /// <summary>Running accumulated sum.</summary>
    Sum: BigDecimal;
    /// <summary>Sum from the previous iteration (the convergence comparand).</summary>
    LastSum: BigDecimal;
    /// <summary>Numerator builder.</summary>
    N: BigInteger;
    /// <summary>Denominator builder.</summary>
    D: BigInteger;
    /// <summary>Per-step increment added to <c>N</c> (grows by 8 each pass).</summary>
    Na: UInt64;
    /// <summary>Per-step increment added to <c>D</c> (grows by 32 each pass).</summary>
    Da: UInt64;
    /// <summary>
    /// Count of leading significant digits of <c>Sum</c> that agree with
    /// <c>LastSum</c> — i.e. the digits that have stabilized and can be considered
    /// settled at this iteration. 0 at the seed.
    /// </summary>
    CorrectDigits: Integer;
    /// <summary>
    /// Newly settled digits this iteration: <c>CorrectDigits</c> minus the previous
    /// step's <c>CorrectDigits</c>. Chudnovsky settles roughly 14 digits per pass.
    /// </summary>
    NewCorrectDigits: Integer;
  end;

  /// <summary>Receives one snapshot per traced step as the computation runs.</summary>
  TChudnovskyStepCallBack = reference to procedure(const Step: TChudnovskyStep);

/// <summary>
/// Computes the selected circle constant to <paramref name="Places"/> places using
/// the Chudnovsky series, emitting a full local-variable snapshot through
/// <paramref name="StepCallBack"/> for the seed state and after every iteration.
/// </summary>
function ChudnovskyTrace(AConstant: TCircleConstant; Places: Integer;
  StepCallBack: TChudnovskyStepCallBack): BigDecimal; overload;

/// <summary>Pi-defaulting overload of <c>ChudnovskyTrace</c>.</summary>
function ChudnovskyTrace(Places: Integer;
  StepCallBack: TChudnovskyStepCallBack): BigDecimal; overload;

implementation

uses
  System.Math;

// Counts how many leading significant digits of A agree with B, using their plain
// (non-scientific) decimal representations. The decimal point is skipped but must
// align; comparison stops at the first differing character. With both values
// sharing the same single integer digit and point position, this yields the number
// of settled digits between successive sums.
function MatchingLeadingDigits(const A, B: BigDecimal): Integer;
begin
  var sa := A.ToPlainString;
  var sb := B.ToPlainString;
  Result := 0;
  for var i := 1 to Min(Length(sa), Length(sb)) do
  begin
    if sa[i] <> sb[i] then
      Break;
    if (sa[i] >= '0') and (sa[i] <= '9') then
      Inc(Result);
  end;
end;

function ChudnovskyTrace(Places: Integer;
  StepCallBack: TChudnovskyStepCallBack): BigDecimal;
begin
  Result := ChudnovskyTrace(TCircleConstant.Pi, Places, StepCallBack);
end;

function ChudnovskyTrace(AConstant: TCircleConstant; Places: Integer;
  StepCallBack: TChudnovskyStepCallBack): BigDecimal;
// Mirrors BigPi.Chudnovsky exactly; the only additions are the Emit snapshots.
// Locals are declared in a classic var block (not inline) so the nested Emit
// procedure can capture them.
var
  Scale: Integer;
  internalPrecision: Integer;
  lastSum: BigDecimal;
  t: BigDecimal;
  sum: BigDecimal;
  n: BigInteger;
  d: BigInteger;
  na: UInt64;
  da: UInt64;
  step: TChudnovskyStep;
  prevCorrect: Integer;

  procedure Emit;
  begin
    var correct := MatchingLeadingDigits(sum, lastSum);
    if Assigned(StepCallBack) then
    begin
      step.Scale := Scale;
      step.InternalPrecision := internalPrecision;
      step.T := t;
      step.Sum := sum;
      step.LastSum := lastSum;
      step.N := n;
      step.D := d;
      step.Na := na;
      step.Da := da;
      step.CorrectDigits := correct;
      step.NewCorrectDigits := correct - prevCorrect;
      StepCallBack(step);
      Inc(step.Iteration);
    end;
    prevCorrect := correct;
  end;

begin
  Scale := ScaleOf(AConstant);

  // Use +6 guard digits internally for the running calculation.
  internalPrecision := MaxInt;
  if Places <= MaxInt - 6 then
    internalPrecision := Places + 6;

  t := BigDecimal.Create(3 * Scale);
  sum := BigDecimal.Create(3 * Scale);
  sum.DefaultPrecision := internalPrecision;
  sum.DefaultRoundingMode := rmFloor;
  // The production unit leaves lastSum at its (zero) default; we set it explicitly
  // so the seed snapshot displays a valid 0 and digit-matching is well-defined.
  // This is behavior-equivalent: sum (3*Scale) <> 0 keeps the first loop test true.
  lastSum := BigDecimal.Zero;
  n := BigInteger.One;
  d := BigInteger.Zero;
  na := 0;
  da := 24;

  step.Iteration := 0;
  prevCorrect := 0;
  Emit; // seed snapshot (iteration 0)

  while sum <> lastSum do
  begin
    lastSum := sum;
    n := n + na;
    na := na + 8;
    d := d + da;
    da := da + 32;
    t := ((t * n) / d);
    sum := (sum + t).RoundToPrecision(internalPrecision);
    Emit;
  end;

  Result := sum.RoundToPrecision(Places);
end;

end.
