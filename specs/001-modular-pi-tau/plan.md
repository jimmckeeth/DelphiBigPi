# Implementation Plan: Modular Pi/Tau Computation

**Branch**: `001-modular-pi-tau` | **Date**: 2026-06-28 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/001-modular-pi-tau/spec.md`

## Summary

Split the two Pi algorithms out of the single `BigPi.pas` catch-all into one
self-contained unit each (BBP spigot, Chudnovsky series), keeping shared types and
helpers in a thin common unit. Add a `TCircleConstant = (Pi, Tau)` selector so both
algorithms can produce Tau (= 2 × Pi) as well as Pi. Pi results and the live
streaming behavior must remain byte-for-byte unchanged; Tau correctness is anchored
to the Pi references via the exact `Tau = 2 × Pi` relationship plus a reference
prefix. Scope of this plan is **code, libraries, and tests only** — the user will
add the Pi/Tau selection controls in the console and FMX applications.

## Technical Context

**Language/Version**: Object Pascal (Delphi), recent versions (inline `var`,
generics, anonymous methods already in use).

**Primary Dependencies**: Rudy's Big Numbers Library (`Velthuis.BigIntegers`,
`Velthuis.BigDecimals`) — git submodule under `lib/RudysBigNumbers`. No new
third-party dependencies.

**Storage**: N/A (computation only). Reference digits in `Tests/TestData/`.

**Testing**: DUnitX (`Tests/BigPiTests.dpr`), console runner with optional
TestInsight; MD5 hash + reference-file validation; data-driven via
`TTestDataProvider`.

**Target Platform**: Win32 console (`BigPiConsole`) and FMX cross-platform GUI
(`BigPiFMX`); shared algorithm units must stay platform-neutral.

**Project Type**: Desktop demo with a shared computation library and two front ends.

**Performance Goals**: No regression. The BBP spigot MUST retain incremental
digit-by-digit streaming (the demo's headline behavior); Tau must stream the same
way Pi does.

**Constraints**: Pi digit values and verification hashes MUST be identical
pre/post refactor (FR-009). All large-number arithmetic stays in RudysBigNumbers
(FR-010). Shared/algorithm units MUST NOT reference VCL or FMX.

**Scale/Scope**: Three small computation units, two front-end producer call sites
updated to pass the selected constant, and an extended DUnitX suite. UI selection
controls are explicitly out of scope for this plan.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Assessment |
|-----------|------------|
| I. Clarity & Readability First | PASS — algorithms split into dedicated, descriptively named units; `TCircleConstant` names the concept; formula citations retained near each algorithm. |
| II. Test-First Discipline | PASS — Tau tests are written alongside the code and assert against reference values (Tau prefix + `Tau = 2 × Pi` relationship over the existing validated digit counts); full suite must pass. |
| III. Algorithmic Correctness & Provenance | PASS — BBP and Chudnovsky formula references kept; Tau defined and documented as 2 × Pi; all arithmetic via RudysBigNumbers; Tau reference provenance recorded in tests. |
| IV. Maintainability & Simplicity | PASS — shared types/helpers consolidated in one common unit, each algorithm decoupled and independently testable; no duplicated logic; constant handled by a single small enum + scale helper (YAGNI: no general "constant framework"). |
| V. Cross-Platform Portability | PASS — common/BBP/Chudnovsky units depend only on RTL + RudysBigNumbers; presentation stays in the app projects. |

**Result**: No violations. Complexity Tracking not required.

## Project Structure

### Documentation (this feature)

```text
specs/001-modular-pi-tau/
├── plan.md              # This file
├── spec.md              # Feature specification
├── research.md          # Phase 0 output (design decisions)
├── data-model.md        # Phase 1 output (entities & types)
├── quickstart.md        # Phase 1 output (build/test validation guide)
├── contracts/
│   └── library-api.md   # Public unit interfaces (the library contract)
└── checklists/
    └── requirements.md  # Spec quality checklist
```

### Source Code (repository root)

```text
src/
├── BigPi.pas              # COMMON unit (kept name): TDigits, TChunkCallBack,
│                          #   CallBackChunkSize, DigitsToString,
│                          #   TCircleConstant + scale/decimal-point helpers.
│                          #   No algorithm computation remains here (FR-005).
├── BigPi.BBP.pas          # NEW: BBP spigot algorithm, constant-aware + streaming.
├── BigPi.Chudnovsky.pas   # NEW: Chudnovsky series algorithm, constant-aware.
├── BigPiConsole.dpr       # Updated `uses`; producer passes selected constant.
├── BigPiFMXMain.pas       # Updated `uses`; producer passes selected constant.
└── ThreadedCharacterQueue.pas  # Unchanged.
                           # (BackgroundPi.pas removed — was dead code.)

Tests/
├── BBPpiTests.pas              # Pi tests retained; + Tau tests for BBP.
├── BigPiChudnovskyTests.pas    # Pi tests retained; + Tau tests for Chudnovsky.
├── BigPiHashTestCaseProvider.pas  # Made constant-aware (Pi reused; Tau via 2×Pi).
├── BigPiTestsCommon.pas        # TestDataFolder; + Tau reference prefix constant.
├── BigPiTests.dpr              # Updated `uses` for the new units.
└── TestData/
    ├── pi-100k.txt             # Existing Pi reference (unchanged).
    └── tau-prefix.txt          # NEW: short Tau reference prefix (sanity anchor).
```

**Structure Decision**: Keep the existing single-project layout and the `BigPi.pas`
filename to minimize churn for callers that only use `DigitsToString`/`TDigits`,
but demote it to a pure shared-types/helpers unit. Move each algorithm into its own
dotted-namespace unit (`BigPi.BBP`, `BigPi.Chudnovsky`). Both front ends and the
test project update their `uses` clauses to reference the new units.

## Complexity Tracking

No constitution violations; no entries required.
