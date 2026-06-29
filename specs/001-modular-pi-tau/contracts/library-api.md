# Library Contract: Public Unit Interfaces

This is the contract the computation library exposes to its callers (the console
app, the FMX app, and the test suite). It defines the public `interface` surface
after the refactor. Front-end **selection UI** is out of scope; these are the seams
that UI will call.

## Unit `BigPi` (common / shared)

```pascal
type
  TDigits = array of Byte;
  TChunkCallBack = reference to procedure(Chunk: TDigits);
  TCircleConstant = (Pi, Tau);

const
  CallBackChunkSize = 64;

/// Integer multiplier for the constant relative to Pi (Pi=1, Tau=2).
function ScaleOf(AConstant: TCircleConstant): Integer;

/// Converts a digit-byte buffer to its base-10 string form. (Unchanged.)
function DigitsToString(Digits: TDigits): string;
```

**Contract**:
- `ScaleOf(Pi) = 1`, `ScaleOf(Tau) = 2`.
- `DigitsToString` behavior is unchanged from the current implementation.
- This unit MUST NOT reference VCL, FMX, or any algorithm computation.

## Unit `BigPi.BBP`

```pascal
uses BigPi, Velthuis.BigIntegers;

/// Computes the selected circle constant to `Places` digits using the
/// Bailey–Borwein–Plouffe spigot algorithm. Streams digits via `CallBack`
/// (chunks of CallBackChunkSize) as they are produced.
/// Returns the digit string as a BigInteger (no decimal point).
function BBPpi(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack = nil): BigInteger;

/// Streams the constant's digits via CallBack WITHOUT accumulating the full
/// result — constant memory, no O(n^2) BigInteger growth. For open-ended/long runs.
/// Places = 0 streams indefinitely (until the callback raises, e.g. on termination).
procedure BBPpiStream(AConstant: TCircleConstant; Places: UInt64;
  CallBack: TChunkCallBack);
```

**Contract**:
- `BBPpi(Pi, n)` returns **exactly** the value the current `BBPpi(n)` returns, with
  identical streaming chunks (FR-009). *(Back-compat note: if an overload without a
  constant parameter is retained for callers, it MUST default to `Pi`.)*
- `BBPpi(Tau, n) = BBPpi(Pi, n) × 2` for all `n` (FR-003).
- Streaming is incremental for both constants; the scale is applied inside the
  spigot, never by doubling emitted digits (FR-007, research Decision 4).
- `Length(Result.ToString) = n`.
- `BBPpiStream(c, n, cb)` emits exactly the same digit chunks as `BBPpi(c, n, cb)`
  but builds no BigInteger result — used by the FMX live stream for bounded memory
  on open-ended runs (FR-007). The result-returning overloads remain for the tests
  and diagnostics, which need `.ToString`.

## Unit `BigPi.Chudnovsky`

```pascal
uses BigPi, Velthuis.BigDecimals;

/// Computes the selected circle constant to `Places` digits using the
/// Chudnovsky series. Returns a BigDecimal including the leading integer digit.
function Chudnovsky(AConstant: TCircleConstant; Places: Integer): BigDecimal;
```

**Contract**:
- `Chudnovsky(Pi, n)` returns **exactly** the value the current `Chudnovsky(n)`
  returns (FR-009). *(If an overload without a constant is retained, it defaults to
  `Pi`.)*
- `Chudnovsky(Tau, n) = Chudnovsky(Pi, n) × 2`, rounded to `n` places (FR-003).
- `Length(Result.ToString) = Succ(n)`.

## Cross-unit invariants

| ID | Invariant |
|----|-----------|
| C-1 | For each algorithm and digit count, `Tau` output equals `Pi` output × 2. |
| C-2 | `Pi` outputs and their MD5 hashes are byte-identical to the pre-refactor library. |
| C-3 | The BBP spigot streams digit chunks incrementally for both Pi and Tau. |
| C-4 | `BigPi`, `BigPi.BBP`, `BigPi.Chudnovsky` depend only on the RTL and RudysBigNumbers. |

These invariants are the acceptance contract verified by the tests described in
`quickstart.md`.
