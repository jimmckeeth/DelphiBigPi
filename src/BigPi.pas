{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// Shared types and helpers for the Delphi Big Pi demo. This unit deliberately
/// contains NO algorithm computation — the BBP spigot lives in BigPi.BBP and the
/// Chudnovsky series lives in BigPi.Chudnovsky. Both algorithms depend on the
/// declarations here so the front ends and tests can stay algorithm-agnostic.
/// </summary>
unit BigPi;

interface

// Scoped enums so members must be qualified (TCircleConstant.Pi). This avoids
// injecting an unqualified `Pi` that would shadow System.Pi, and keeps the
// constant names from colliding with same-named routines elsewhere.
{$SCOPEDENUMS ON}

type
  /// <summary>
  /// A circle constant the algorithms can produce. Tau is defined as 2 * Pi, so
  /// the two members differ only by an integer scale factor (see <c>ScaleOf</c>).
  /// </summary>
  TCircleConstant = (Pi, Tau);

  /// <summary>
  /// A sequence of decimal digits (each 0..9), as produced by the BBP spigot.
  /// </summary>
  TDigits = array of Byte;

  /// <summary>
  /// A callback that receives chunks of computed digits as they are produced,
  /// enabling incremental (streaming) display.
  /// </summary>
  TChunkCallBack = reference to procedure(Chunk: TDigits);

const
  /// <summary>Number of digits delivered per streaming callback invocation.</summary>
  CallBackChunkSize = 64;

/// <summary>
/// The integer multiplier of a circle constant relative to Pi: Pi = 1, Tau = 2.
/// Algorithms fold this factor into their own seed/transform so they compute the
/// selected constant directly (never by doubling a finished Pi result).
/// </summary>
function ScaleOf(AConstant: TCircleConstant): Integer;

/// <summary>
/// Converts an array of digits (bytes) to its base-10 string representation.
/// </summary>
function DigitsToString(Digits: TDigits): string;

/// <summary>
/// Inserts the decimal point after the leading integer digit. Both Pi (3.14…)
/// and Tau (6.28…) have exactly one integer digit, so the point always follows
/// the first character.
/// </summary>
function InsertDecimalPoint(const ADigits: string): string;

implementation

uses
  System.SysUtils;

function ScaleOf(AConstant: TCircleConstant): Integer;
begin
  case AConstant of
    TCircleConstant.Tau: Result := 2;
  else
    Result := 1; // Pi
  end;
end;

function DigitsToString(Digits: TDigits): string;
begin
  SetLength(Result, Length(Digits));
  for var idx := Low(Digits) to High(Digits) do
    Result[idx + 1] := Char(Digits[idx] + Ord('0'));
end;

function InsertDecimalPoint(const ADigits: string): string;
begin
  Result := ADigits.Insert(1, '.');
end;

end.
