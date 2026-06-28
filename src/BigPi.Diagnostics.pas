{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// UI-agnostic diagnostics for the Pi/Tau algorithms: timing, cross-algorithm
/// digit comparison, and hash-table generation. These helpers RETURN data rather
/// than printing it, so any front end (console, FMX, tests) can present the
/// results however it likes. This unit must not reference VCL or FMX.
/// </summary>
unit BigPi.Diagnostics;

interface

uses
  BigPi;

// Scoped enums so `TPiAlgorithm.Chudnovsky` does not shadow the Chudnovsky routine.
{$SCOPEDENUMS ON}

type
  /// <summary>Which algorithm to exercise.</summary>
  TPiAlgorithm = (BBP, Chudnovsky);

  /// <summary>Outcome of comparing the two algorithms' digits for a constant.</summary>
  TDigitComparison = record
    IsMatch: Boolean;
    /// 1-based index of the first differing digit; 0 when IsMatch is True.
    FirstMismatchIndex: Integer;
    BBPDigit: Char;
    ChudnovskyDigit: Char;
  end;

  /// <summary>A digit count paired with the MD5 hash of that many digits.</summary>
  TConstantHash = record
    Digits: UInt64;
    Hash: string;
  end;

/// <summary>
/// Produces the decimal string (with the leading point, e.g. "3.14…"/"6.28…") of
/// the constant computed by the chosen algorithm.
/// </summary>
function ConstantToString(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): string;

/// <summary>Elapsed ticks to compute the constant with the chosen algorithm.</summary>
function TimeComputation(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): Int64;

/// <summary>
/// Computes the constant with both algorithms and reports the first digit (if any)
/// at which they differ.
/// </summary>
function CompareAlgorithms(AConstant: TCircleConstant; Places: Integer): TDigitComparison;

/// <summary>MD5 hash of the constant's digits for the chosen algorithm.</summary>
function HashOf(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): TConstantHash;

/// <summary>
/// Builds a table of (digit count, MD5 hash) pairs for the given counts — useful
/// for (re)generating the reference data that the test suite verifies against.
/// </summary>
function GenerateHashTable(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  const Counts: array of UInt64): TArray<TConstantHash>;

implementation

uses
  System.SysUtils, System.Diagnostics, System.Hash, System.Math,
  BigPi.BBP, BigPi.Chudnovsky,
  Velthuis.BigIntegers, Velthuis.BigDecimals;

function ConstantToString(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): string;
begin
  case AAlgorithm of
    TPiAlgorithm.BBP:
      // BBP returns the digits as an integer; insert the leading decimal point.
      Result := InsertDecimalPoint(BBPpi(AConstant, Places).ToString);
  else
    // Chudnovsky returns a BigDecimal whose ToString already includes the point.
    Result := Chudnovsky(AConstant, Places).ToString;
  end;
end;

function TimeComputation(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): Int64;
begin
  var sw := TStopwatch.StartNew;
  case AAlgorithm of
    TPiAlgorithm.BBP:        BBPpi(AConstant, Places);
    TPiAlgorithm.Chudnovsky: Chudnovsky(AConstant, Places);
  end;
  sw.Stop;
  Result := sw.ElapsedTicks;
end;

function CompareAlgorithms(AConstant: TCircleConstant; Places: Integer): TDigitComparison;
begin
  var bbp := ConstantToString(TPiAlgorithm.BBP, AConstant, Places);
  var chud := ConstantToString(TPiAlgorithm.Chudnovsky, AConstant, Places);

  var len := Min(Length(bbp), Length(chud));
  for var idx := 1 to len do
    if bbp[idx] <> chud[idx] then
    begin
      Result.IsMatch := False;
      Result.FirstMismatchIndex := idx;
      Result.BBPDigit := bbp[idx];
      Result.ChudnovskyDigit := chud[idx];
      Exit;
    end;

  Result.IsMatch := True;
  Result.FirstMismatchIndex := 0;
  Result.BBPDigit := #0;
  Result.ChudnovskyDigit := #0;
end;

function HashOf(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  Places: Integer): TConstantHash;
begin
  Result.Digits := Places;
  Result.Hash := THashMD5.GetHashString(ConstantToString(AAlgorithm, AConstant, Places));
end;

function GenerateHashTable(AAlgorithm: TPiAlgorithm; AConstant: TCircleConstant;
  const Counts: array of UInt64): TArray<TConstantHash>;
begin
  SetLength(Result, Length(Counts));
  for var idx := 0 to High(Counts) do
    Result[idx] := HashOf(AAlgorithm, AConstant, Counts[idx]);
end;

end.
