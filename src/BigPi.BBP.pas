{===============================================

 Delphi Big Pi — Computing Pi in Delphi
 https://github.com/jimmckeeth/DelphiPi

 Licensed under GNU General Public License v3.0 (GPLv3)
 Copyright © 2023-2026 by James McKeeth

 Uses Rudy's Big Numbers Library (BSD 2-Clause)
 https://github.com/TurboPack/RudysBigNumbers

================================================}

/// <summary>
/// Bailey–Borwein–Plouffe (BBP) style unbounded spigot computation of Pi (or Tau).
/// This is an integer-based streaming algorithm that emits the decimal digits of
/// the constant one at a time, without needing to compute later digits first.
/// </summary>
unit BigPi.BBP;

interface

uses
  BigPi, Velthuis.BigIntegers;

/// <summary>
/// Computes Pi to <paramref name="Places"/> decimal digits using the BBP spigot.
/// </summary>
/// <param name="Places">The number of digits to compute.</param>
/// <param name="CallBack">Optional callback receiving chunks of digits as produced.</param>
/// <returns>A BigInteger whose decimal string is the digits of Pi (no point).</returns>
function BBPpi(Places: UInt64; CallBack: TChunkCallBack = nil): BigInteger; overload;

/// <summary>
/// Computes the selected circle constant to <paramref name="Places"/> digits using
/// the BBP spigot. The constant's scale factor (Pi = 1, Tau = 2) is folded into the
/// spigot's output transform, so the algorithm streams the digits of the chosen
/// constant directly — it does not double a finished Pi result.
/// </summary>
/// <param name="AConstant">Pi or Tau.</param>
/// <param name="Places">The number of digits to compute.</param>
/// <param name="CallBack">Optional callback receiving chunks of digits as produced.</param>
/// <returns>A BigInteger whose decimal string is the digits of the constant.</returns>
function BBPpi(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack = nil): BigInteger; overload;

/// <summary>
/// Streams the digits of the selected constant through <paramref name="CallBack"/>
/// WITHOUT accumulating the full result. Use this for open-ended / very long runs
/// (e.g. the live UI): it runs in constant memory and avoids the O(n^2) cost of
/// building an ever-growing BigInteger, which the result-returning overloads incur.
/// </summary>
/// <param name="AConstant">Pi or Tau.</param>
/// <param name="Places">The number of digits to stream, or 0 to stream
/// indefinitely (until the callback raises, e.g. on thread termination).</param>
/// <param name="CallBack">Required callback receiving chunks of digits as produced.</param>
procedure BBPpiStream(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack);

implementation

// Bailey-Borwein-Plouffe (Gibbons unbounded spigot) algorithm to calculate Pi.
// https://en.wikipedia.org/wiki/Bailey%E2%80%93Borwein%E2%80%93Plouffe_formula
//
// The spigot streams the digits of a value defined by an accumulated linear-
// fractional transform. To stream Tau = 2 * Pi directly, the output transform is
// scaled by ScaleOf(AConstant): the leading state (q, n) and the constant term in
// the term-generation step carry the factor, while every recurrence is otherwise
// identical. At scale = 1 (Pi) this is byte-for-byte the original algorithm.
//
// `Accumulate` controls whether the digits are also folded into the BigInteger
// Result. Callers that only want the streamed digits pass False to skip the
// growing `Result * 10 + digit` accumulation (constant memory, no O(n^2) cost).
function RunSpigot(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack; Accumulate: Boolean): BigInteger;
begin
  Result := 0;

  var Scale := ScaleOf(AConstant);

  var Unbounded := Places = 0; // Places = 0 => stream until the callback aborts
  var idx: UInt64 := 0;
  var q := BigInteger.Create(Scale);     // output transform numerator, scaled
  var r := BigInteger.Zero;
  var t := BigInteger.One;
  var k := BigInteger.One;
  var n := BigInteger.Create(3 * Scale); // first-digit estimate of the constant
  var l := BigInteger.Create(3);

  var buffer: TDigits;
  SetLength(buffer, CallbackChunkSize);
  var bufferIdx: Integer := 0;

  while True do
  begin
    if 4 * q + r - t < n * t then
    begin
      var Digit := n.AsInt64; // n is a single base-10 digit

      if Accumulate then
        Result := Result * 10 + Digit;

      if Assigned(Callback) then
      begin
        buffer[bufferIdx] := Digit;
        Inc(bufferIdx);
        // When the chunk fills, hand it to the callback and start a fresh chunk.
        if bufferIdx = CallbackChunkSize then
        begin
          Callback(buffer);
          bufferIdx := 0;
        end;
      end;

      if not Unbounded then
      begin
        Inc(idx);
        if idx >= Places then
          Break;
      end;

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
    end;
  end;

  // Flush any remaining partial chunk.
  if (bufferIdx > 0) and Assigned(CallBack) then
  begin
    SetLength(buffer, bufferIdx);
    CallBack(buffer);
  end;
end;

function BBPpi(Places: UInt64; CallBack: TChunkCallBack = nil): BigInteger;
begin
  // Pi is the default constant; preserves the original behavior exactly.
  Result := BBPpi(TCircleConstant.Pi, Places, CallBack);
end;

function BBPpi(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack = nil): BigInteger;
begin
  Result := RunSpigot(AConstant, Places, CallBack, True);
end;

procedure BBPpiStream(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack);
begin
  // Stream only — discard the (unaccumulated) BigInteger result. Places = 0 streams
  // indefinitely.
  RunSpigot(AConstant, Places, CallBack, False);
end;

end.
