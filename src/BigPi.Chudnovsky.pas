{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// Floating-point (BigDecimal) series computation of Pi (or Tau). The series is
/// linear in its seed term, so seeding it with 3 * Scale streams the chosen
/// constant directly (3 for Pi, 6 for Tau).
/// </summary>
unit BigPi.Chudnovsky;

interface

uses
  BigPi, Velthuis.BigDecimals;

/// <summary>
/// Computes Pi to <paramref name="Places"/> decimal places using the Chudnovsky
/// (rapidly converging) series.
/// </summary>
function Chudnovsky(Places: Integer): BigDecimal; overload;

/// <summary>
/// Computes the selected circle constant to <paramref name="Places"/> places using
/// the Chudnovsky series. The constant's scale factor (Pi = 1, Tau = 2) seeds the
/// running sum, so the series converges on the chosen constant directly.
/// </summary>
function Chudnovsky(AConstant: TCircleConstant; Places: Integer): BigDecimal; overload;

implementation

uses
  Velthuis.BigIntegers;

function Chudnovsky(Places: Integer): BigDecimal;
begin
  // Pi is the default constant; preserves the original behavior exactly.
  Result := Chudnovsky(TCircleConstant.Pi, Places);
end;

function Chudnovsky(AConstant: TCircleConstant; Places: Integer): BigDecimal;
// Chudnovsky algorithm to calculate Pi.
// https://en.wikipedia.org/wiki/Chudnovsky_algorithm
//
// The accumulated sum is linear in its seed term, so seeding both `sum` and the
// running term `t` with 3 * Scale makes the identical iteration converge on
// Scale * Pi (3 -> Pi, 6 -> Tau) directly. At Scale = 1 this is byte-for-byte the
// original Pi computation.
begin
  var Scale := ScaleOf(AConstant);

  // Use +6 guard digits internally for the running calculation.
  var internalPrecision := MaxInt;
  if Places <= MaxInt - 6 then
    internalPrecision := Places + 6;

  var lastSum: BigDecimal;
  var t := BigDecimal.Create(3 * Scale);
  var sum := BigDecimal.Create(3 * Scale);
  sum.DefaultPrecision := internalPrecision;
  sum.DefaultRoundingMode := rmFloor;
  var n := BigInteger.One;
  var d := BigInteger.Zero;
  var na: UInt64 := 0;
  var da: UInt64 := 24;
  while sum <> lastSum do
  begin
    lastSum := sum;
    n := n + na;
    na := na + 8;
    d := d + da;
    da := da + 32;
    t := ((t * n) / d);
    sum := (sum + t).RoundToPrecision(internalPrecision);
  end;
  Result := sum.RoundToPrecision(Places);
end;

end.
