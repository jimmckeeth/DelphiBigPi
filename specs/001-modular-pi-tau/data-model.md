# Phase 1 Data Model: Modular Pi/Tau Computation

This project is computation-only; "entities" here are the types and their
invariants that flow between the common unit, the two algorithm units, and the
front ends. All large-number types come from RudysBigNumbers.

## Type: `TCircleConstant`

**Defined in**: `BigPi.pas` (common unit)

```pascal
type TCircleConstant = (Pi, Tau);
```

| Aspect | Detail |
|--------|--------|
| Purpose | Selects which circle constant an algorithm produces. |
| Values | `Pi` (3.14159…), `Tau` (6.28318…). |
| Scale factor | `Pi → 1`, `Tau → 2` (Tau = 2 × Pi). Exposed via a helper, e.g. `function ScaleOf(AConstant: TCircleConstant): Integer;`. |
| Integer-part digits | Both Pi and Tau have exactly one whole-number digit, so decimal-point insertion at position 1 is correct for both. |
| Default | `Pi` — preserves existing behavior wherever a constant is not yet supplied (FR-009). |

**Validation rules**:
- An algorithm called with `Pi` MUST return exactly today's result (FR-009).
- An algorithm called with `Tau` MUST return exactly `2 ×` its `Pi` result for the
  same digit count and algorithm (FR-003).

## Type: `TDigits` (unchanged)

**Defined in**: `BigPi.pas`

```pascal
type TDigits = array of Byte;
```

Ordered base-10 digits (each `0..9`). Produced incrementally by the BBP spigot and
converted to text by `DigitsToString`. Unchanged by this feature.

## Type: `TChunkCallBack` (unchanged)

**Defined in**: `BigPi.pas`

```pascal
type TChunkCallBack = reference to procedure(Chunk: TDigits);
```

Streaming hook invoked with `CallBackChunkSize` (64) digits at a time, with a final
partial chunk flushed at completion. Unchanged signature; it now carries the digits
of whichever constant the spigot was asked to produce.

## Computation: BBP spigot result

**Produced by**: `BigPi.BBP.pas`

| Aspect | Detail |
|--------|--------|
| Return type | `BigInteger` — the digit string of the selected constant with no decimal point (caller inserts `.` at position 1). |
| Streaming | Emits digits via `TChunkCallBack` as computed; MUST remain incremental for both Pi and Tau (FR-007). |
| Constant handling | Scale folded **inside** the spigot transformation, not applied per emitted digit (carry-safe — see research Decision 4). |
| Length invariant | `Length(value.ToString) = Places`; with inserted point, `Succ(Places)`. |

## Computation: Chudnovsky series result

**Produced by**: `BigPi.Chudnovsky.pas`

| Aspect | Detail |
|--------|--------|
| Return type | `BigDecimal` — the selected constant including the leading `6.`/`3.`. |
| Precision | Internal `Places + 6`, `rmFloor`; iterate until the running sum stabilizes; round to `Places`. Unchanged from today. |
| Constant handling | Multiply the converged `BigDecimal` by the scale factor, then round to `Places` (research Decision 3). |
| Length invariant | `Length(value.ToString) = Succ(Places)` (one integer digit + point + `Places` fractional). |

## Relationships & invariants (cross-cutting)

- **Tau ≡ 2 × Pi** for both algorithms at every digit count — the primary
  correctness invariant and the basis of the relationship tests (FR-003, FR-006).
- **Pi immutability** — every Pi value and MD5 hash currently asserted remains
  identical (FR-009).
- **Library boundary** — all `BigInteger`/`BigDecimal` arithmetic stays in
  RudysBigNumbers (FR-010); the algorithm units depend only on RTL + RudysBigNumbers
  and never on VCL/FMX (Constitution V).
