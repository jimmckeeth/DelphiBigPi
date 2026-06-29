{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// Instrumented ("traceable") copy of the BBP (Gibbons unbounded spigot) algorithm.
/// It runs the identical recurrence as <c>BigPi.BBP</c>, but emits a <c>TBBPStep</c>
/// snapshot of EVERY local variable through a callback: once for the initial seed
/// state, and once per loop pass — tagged with which branch (digit emission vs.
/// term generation) the pass took. A UI can collect these into a list and let the
/// user scrub backwards/forwards through the computation, a debug view of the
/// spigot's internal state with rewind.
///
/// Kept separate from the tested production <c>BBPpi</c> so that hot path stays
/// free of instrumentation. Note the production unit's chunk-buffer locals
/// (<c>buffer</c>, <c>bufferIdx</c>) are callback plumbing, not algorithm state, so
/// they are intentionally absent here — the per-step callback replaces them.
/// </summary>
unit BigPi.Trace.BBP;

interface

uses
  BigPi, Velthuis.BigIntegers;

type
  /// <summary>Which path through the spigot loop a step represents.</summary>
  TBBPBranch = (
    /// <summary>The pre-loop seed snapshot (Step 0).</summary>
    Seed,
    /// <summary>Digit-emission branch: a finished decimal digit was produced.</summary>
    Emit,
    /// <summary>Term-generation branch: the series state was advanced.</summary>
    Generate);

  /// <summary>
  /// A complete snapshot of the BBP spigot's local state at one point in the
  /// computation. The BigInteger fields hold the spigot state; on an
  /// <c>Emit</c> step they are the state that PRODUCED <c>Digit</c> (captured
  /// before the state advances), on a <c>Generate</c> step they are the state
  /// AFTER the term advance.
  /// </summary>
  TBBPStep = record
    /// <summary>Loop-pass counter: 0 = seed snapshot, then 1..N.</summary>
    Step: Integer;
    /// <summary>Which branch this step took.</summary>
    Branch: TBBPBranch;
    /// <summary>True only on an <c>Emit</c> step, when <c>Digit</c> is meaningful.</summary>
    HasDigit: Boolean;
    /// <summary>The emitted base-10 digit (valid when <c>HasDigit</c>); else -1.</summary>
    Digit: Integer;
    /// <summary>Count of digits emitted so far (including this one on Emit steps).</summary>
    DigitIndex: UInt64;
    /// <summary>ScaleOf(AConstant): Pi = 1, Tau = 2 (loop-invariant).</summary>
    Scale: Integer;
    /// <summary>Output transform numerator.</summary>
    Q: BigInteger;
    /// <summary>Output transform remainder.</summary>
    R: BigInteger;
    /// <summary>Output transform denominator.</summary>
    T: BigInteger;
    /// <summary>Term index.</summary>
    K: BigInteger;
    /// <summary>Current single-digit estimate of the constant.</summary>
    N: BigInteger;
    /// <summary>Term-generation odd multiplier (3, 5, 7, ...).</summary>
    L: BigInteger;
  end;

  /// <summary>Receives one snapshot per traced step as the computation runs.</summary>
  TBBPStepCallBack = reference to procedure(const Step: TBBPStep);

/// <summary>
/// Streams the digits of the selected constant via the BBP spigot, emitting a full
/// local-variable snapshot through <paramref name="StepCallBack"/> for the seed
/// state and every loop pass. Returns the accumulated digits as a BigInteger (as
/// <c>BBPpi</c> does). <paramref name="Places"/> = 0 streams indefinitely (until the
/// callback raises, e.g. on thread termination).
/// </summary>
function BBPpiTrace(AConstant: TCircleConstant; Places: UInt64;
  StepCallBack: TBBPStepCallBack): BigInteger; overload;

/// <summary>Pi-defaulting overload of <c>BBPpiTrace</c>.</summary>
function BBPpiTrace(Places: UInt64;
  StepCallBack: TBBPStepCallBack): BigInteger; overload;

implementation

function BBPpiTrace(Places: UInt64;
  StepCallBack: TBBPStepCallBack): BigInteger;
begin
  Result := BBPpiTrace(TCircleConstant.Pi, Places, StepCallBack);
end;

function BBPpiTrace(AConstant: TCircleConstant; Places: UInt64;
  StepCallBack: TBBPStepCallBack): BigInteger;
// Mirrors BigPi.BBP's RunSpigot recurrence exactly; the only additions are the Emit
// snapshots. Locals are declared in a classic var block (not inline) so the nested
// Emit procedure can capture them.
var
  Scale: Integer;
  Unbounded: Boolean;
  idx: UInt64;
  q, r, t, k, n, l: BigInteger;
  step: TBBPStep;

  procedure Emit(ABranch: TBBPBranch; AHasDigit: Boolean; ADigit: Integer);
  begin
    if not Assigned(StepCallBack) then
      Exit;
    step.Branch := ABranch;
    step.HasDigit := AHasDigit;
    step.Digit := ADigit;
    step.DigitIndex := idx;
    step.Scale := Scale;
    step.Q := q;
    step.R := r;
    step.T := t;
    step.K := k;
    step.N := n;
    step.L := l;
    StepCallBack(step);
    Inc(step.Step);
  end;

begin
  Result := 0;

  Scale := ScaleOf(AConstant);
  Unbounded := Places = 0; // Places = 0 => stream until the callback aborts
  idx := 0;
  q := BigInteger.Create(Scale);     // output transform numerator, scaled
  r := BigInteger.Zero;
  t := BigInteger.One;
  k := BigInteger.One;
  n := BigInteger.Create(3 * Scale); // first-digit estimate of the constant
  l := BigInteger.Create(3);

  step.Step := 0;
  Emit(TBBPBranch.Seed, False, -1); // seed snapshot (step 0)

  while True do
  begin
    if 4 * q + r - t < n * t then
    begin
      var Digit := n.AsInt64; // n is a single base-10 digit
      Result := Result * 10 + Digit;
      Inc(idx);

      // Snapshot the state that produced this digit, before advancing.
      Emit(TBBPBranch.Emit, True, Digit);

      if not Unbounded and (idx >= Places) then
        Break;

      var LNewR := 10 * (r - n * t);
      n := (10 * (3 * q + r)) div t - 10 * n;
      q := q * 10;
      r := LNewR;
    end
    else
    begin
      var LNewR := (2 * q + r) * l;
      // Term-generation digit estimate. The standalone constant carries the scale
      // factor (2 * Scale) so the q = Scale * q_pi, r = Scale * r_pi invariant holds
      // and the emitted digits are those of the scaled constant.
      var LNewN := (q * (7 * k) + 2 * Scale + (r * l)) div (t * l);
      q := q * k;
      t := t * l;
      l := l + 2;
      k := k + 1;
      n := LNewN;
      r := LNewR;

      // Snapshot the advanced state produced by this term-generation step.
      Emit(TBBPBranch.Generate, False, -1);
    end;
  end;
end;

end.
