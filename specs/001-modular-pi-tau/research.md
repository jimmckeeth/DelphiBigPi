# Phase 0 Research: Modular Pi/Tau Computation

This document records the design decisions that resolve the open questions in the
Technical Context. There were no `NEEDS CLARIFICATION` markers in the spec; the
research below resolves the non-obvious *implementation* decisions the refactor and
Tau support require.

## Decision 1 — Unit decomposition and naming

**Decision**: Three computation units using Delphi dotted-namespace names:

- `BigPi.pas` — **common/shared** unit (filename kept): `TDigits`,
  `TChunkCallBack`, `CallBackChunkSize`, `DigitsToString`, the new
  `TCircleConstant = (Pi, Tau)`, and small helpers for the constant's integer
  scale factor and decimal-point placement. Contains **no** algorithm computation.
- `BigPi.BBP.pas` — the Bailey–Borwein–Plouffe spigot algorithm.
- `BigPi.Chudnovsky.pas` — the Chudnovsky series algorithm.

**Rationale**: FR-005 requires each algorithm in its own self-contained unit with
no algorithm logic left in a catch-all. Keeping the `BigPi.pas` *filename* for the
shared unit avoids breaking the many callers that already `uses BigPi` only for
`DigitsToString`/`TDigits`, while still satisfying FR-005 because the algorithms
move out. Dotted names group the family in the IDE and read clearly (Principle I).

**Alternatives considered**:
- Rename the shared unit to `BigPi.Common.pas` and delete `BigPi.pas`: cleaner
  conceptually but forces edits to every caller and the FMX `.fmx`/`.dproj` for no
  functional gain — rejected as unnecessary churn (Principle IV / YAGNI).
- A single unit with both algorithms behind an enum: violates FR-005 — rejected.

## Decision 2 — Modeling the constant (Pi vs Tau)

**Decision**: `TCircleConstant = (Pi, Tau)` in the common unit, with a helper that
maps the constant to its integer **scale factor** (`Pi → 1`, `Tau → 2`). Tau is
defined as `2 × Pi` and produced by scaling the same algorithms, never by a
separate Tau formula.

**Rationale**: Matches the spec's assumption and FR-003 (`Tau = exactly 2 × Pi`).
A single enum + scale lookup is the simplest expression of the concept and keeps
the algorithms parameterized rather than duplicated (Principle IV). The demo's
pedagogical value is the shared algorithms, reinforced by deriving Tau from them
(Principle III).

**Alternatives considered**: A general "arbitrary multiple/constant" abstraction —
rejected as speculative generality (YAGNI); only Pi and Tau are required.

## Decision 3 — Producing Tau from the Chudnovsky series

**Decision**: Compute the series as today, then multiply the resulting `BigDecimal`
by the scale factor and round to `Places`. Internal precision stays `Places + 6`
with `rmFloor`, exactly as the current implementation.

**Rationale**: `BigDecimal` multiplication by a small integer is exact and trivial;
`6.2831853...` has the same single-integer-digit shape as Pi, so existing
`.ToString` length expectations (`Succ(Digits)`) are unchanged. Clearly correct,
minimal change (Principles I, III).

**Alternatives considered**: Re-deriving a Tau series — unnecessary and harder to
verify; rejected.

## Decision 4 — Producing Tau from the BBP spigot **while preserving streaming**

This is the central technical risk. The current spigot is an unbounded streaming
(Rabinowitz–Wagon / Gibbons style) algorithm that emits **one base-10 digit at a
time** through the callback. Tau's digits cannot be obtained by doubling Pi's
emitted digits individually, because doubling causes carries that propagate
*backward* into already-emitted digits (e.g. Pi `...8979` doubled is not the
digit-wise double). So the scale factor must be applied **inside** the spigot, not
to its output stream.

**Decision**: Fold the constant's scale factor into the spigot so it streams the
digits of the selected constant directly:

- The spigot maintains a linear-fractional transformation whose value is Pi. The
  scale factor is applied to that transformation's **numerator** at initialization
  (equivalently, the leading integer term: Pi starts at `3` with factor 1; Tau
  streams `6.2831853...`). The per-step digit-extraction and state recurrence are
  otherwise unchanged, so each emitted value remains a single base-10 digit of the
  scaled constant and streaming is preserved (FR-007).
- The public entry point becomes
  `BBPpi(AConstant: TCircleConstant; Places: UInt64; CallBack: TChunkCallBack = nil): BigInteger`.
  For `Pi` the behavior is **identical** to today (FR-009).

**Verification strategy** (how we know it is correct): the Tau spigot output is
asserted against the existing, trusted Pi data via the exact relationship
`BBP(Tau, n) = BBP(Pi, n) × 2` for every validated digit count, plus a fixed Tau
reference prefix (`6.283185307...`). This makes correctness checkable without
hand-maintaining a second large hash table.

**Direct computation is required (no fallback)** — resolved by clarification
(Session 2026-06-28, FR-011). Post-operation doubling of a computed Pi result is
**not** permitted; the scale MUST be folded into the spigot so it streams Tau
directly. The compute-then-double approach previously considered as a safety net is
withdrawn. The exact initial state for the scaled transform is pinned empirically
against the `tau-prefix.txt` anchor and the `Tau == 2 × Pi` relationship tests,
which catch a wrong seed on the first run; if the naive seed needs adjustment, the
correct state is derived rather than abandoning direct streaming.

**Rationale**: Keeps the spigot's headline streaming behavior for both constants,
preserves Pi byte-for-byte, and pins correctness to already-trusted data
(Principles II, III). Computing Tau directly is more pedagogically honest for an
academic demo than doubling a finished Pi value (Principles I, III); the bounded
seed-tuning risk is fully guarded by the Tau tests.

## Decision 5 — Tau test data and provenance

**Decision**: Do **not** hand-maintain a parallel Tau MD5 hash table or a 100k Tau
digit file. Validate Tau with:

1. **Relationship tests** — for each algorithm and each existing validated digit
   count, assert `Tau == Pi × 2` (BBP: `BigInteger`; Chudnovsky: `BigDecimal`).
2. **Reference-prefix test** — assert the leading digits of Tau from each algorithm
   match a short, independently-sourced `tau-prefix.txt` (`6.283185307179586...`).

The `TPiHashProvider` is generalized to a constant-aware provider (or reused as-is
for Pi while Tau leans on the relationship + prefix), so the existing Pi hash cases
are untouched (FR-009).

**Rationale**: The relationship test gives full-length Tau coverage at every Pi
digit count for free, with the Pi references as the single source of truth
(Principle III). The prefix test is an independent external anchor proving the
relationship is wired to the right constant. This is far more maintainable than a
duplicated hash table (Principle IV) and records Tau provenance explicitly.

**Alternatives considered**: Generating a full Tau hash table mirroring Pi —
redundant given the relationship test and a maintenance burden; rejected.

## Decision 6 — Front-end call sites (in-scope vs out-of-scope)

**Decision**: This feature updates the **producer call sites** in
`BigPiConsole.dpr` and `BigPiFMXMain.pas` only (the dead `BackgroundPi.pas` has been
removed) to (a) fix `uses` clauses for the new units and (b) pass a `TCircleConstant`
through to the algorithm. The actual **selection UI controls** (console prompt/arg,
FMX toggle) are **out of scope** — the user will add them. The producers will
accept the constant from whatever the user wires up; until then they default to
`Pi`, preserving current behavior.

**Rationale**: Honors the user's instruction to focus on code, libraries, and
tests while leaving a clean seam (a `TCircleConstant` parameter) for the UI work.

## Resolved unknowns summary

| Question | Resolution |
|----------|------------|
| How to split the units without breaking callers | Keep `BigPi.pas` as shared unit; add `BigPi.BBP`, `BigPi.Chudnovsky` (Decision 1) |
| How to model Pi vs Tau | `TCircleConstant = (Pi, Tau)` + integer scale factor (Decision 2) |
| Tau via Chudnovsky | Multiply `BigDecimal` result by scale, round to `Places` (Decision 3) |
| Tau via BBP without losing streaming | Scale inside the spigot transformation (direct, no post-double fallback — FR-011) (Decision 4) |
| Tau correctness data | `Tau == 2 × Pi` relationship tests + external prefix anchor (Decision 5) |
| Front-end scope | Producer seams only; selection UI is the user's (Decision 6) |
