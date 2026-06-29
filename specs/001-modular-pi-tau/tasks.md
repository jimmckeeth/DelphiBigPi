---
description: "Task list for Modular Pi/Tau Computation"
---

# Tasks: Modular Pi/Tau Computation

**Input**: Design documents from `specs/001-modular-pi-tau/`

**Status**: ✅ Implemented and verified on Delphi 37.0 (Delphi 13). See "Implementation
Notes" at the end for adaptations made during execution.

**Tests**: INCLUDED — the project constitution (Principle II, Test-First) makes DUnitX
tests mandatory for all computational code.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: US1 / US2 / US3 (Setup, Foundational, Polish carry no story label)

---

## Phase 1: Setup (Baseline)

- [x] T001 Build all projects (Win32/Debug) and run `BigPiTests.exe`; recorded baseline of 21 passing Pi tests as the regression reference.

**Checkpoint**: ✅ Baseline green (21/21).

---

## Phase 2: Foundational (Unit Split — Blocking Prerequisites)

- [x] T002 Reduced `src/BigPi.pas` to the shared/common unit (`TCircleConstant`, `ScaleOf`, `TDigits`, `TChunkCallBack`, `CallBackChunkSize`, `DigitsToString`, `InsertDecimalPoint`); no algorithm logic remains. Added `{$SCOPEDENUMS ON}`.
- [x] T003 [P] Created `src/BigPi.BBP.pas` with the BBP spigot.
- [x] T004 [P] Created `src/BigPi.Chudnovsky.pas` with the Chudnovsky series.
- [x] T005 Registered new units in `src/BigPiConsole.dproj` and `src/BigPiFMX.dproj`.
- [x] T006 Updated `src/BigPiConsole.dpr` uses; console builds and streams Pi.
- [x] T007 Updated `src/BigPiFMXMain.pas` uses; FMX builds and streams Pi.

**Checkpoint**: ✅ All projects compile; algorithm units depend only on RTL + RudysBigNumbers.

---

## Phase 3: User Story 3 - Preserve existing behavior (Priority: P1) 🎯 Regression Gate

- [x] T008 [US3] Updated `Tests/BigPiTests.dpr` uses to reference the split units (corrected paths to `..\src\`).
- [x] T009 [P] [US3] Updated `Tests/BBPpiTests.pas` uses to `BigPi.BBP`.
- [x] T010 [P] [US3] Updated `Tests/BigPiChudnovskyTests.pas` uses to `BigPi.Chudnovsky`.
- [x] T011 [US3] Ran the full suite: **18 Pi MD5-hash cases + Pi digit checks pass with identical hashes** → Pi is byte-for-byte unchanged (FR-009 proven).

**Checkpoint**: ✅ Pi provably unchanged on the new structure.

---

## Phase 4: User Story 1 - Compute Tau alongside Pi (Priority: P1) 🎯 MVP

- [x] T012 [US1] Added `Tests/TestData/tau-100k.txt` = exactly 2 × `pi-100k.txt` (adapted from the planned short prefix to a full reference — see notes).
- [x] T013 [US1] Added `PiReferenceFile`/`TauReferenceFile` constants in `Tests/BigPiTestsCommon.pas`.
- [x] T014 [P] [US1] Added BBP Tau tests (`CheckTauDigits`, `CompareTauCallbackToResult`).
- [x] T015 [P] [US1] Added Chudnovsky Tau test (`CheckTauDigits`).
- [x] T016 [US1] Made `Chudnovsky` constant-aware (seed `3 * ScaleOf`); Pi-defaulting overload retained.
- [x] T017 [US1] Made `BBPpi` constant-aware (output-transform scaling); Pi-defaulting overload retained.
- [x] T018 [US1] Pinned the spigot's scaled seed; Tau matches `tau-100k.txt` and `2 × Pi` at 1000 digits, streaming preserved. (No iteration needed — the derived seed was correct on the first build.)
- [x] T019 [US1] Full suite green: Tau tests pass, all Pi tests remain green (24/24 full).

**Checkpoint**: ✅ Tau computed directly by both algorithms, streams from the spigot, equals 2 × Pi.

---

## Phase 5: User Story 2 - Understand each algorithm in isolation (Priority: P2)

- [x] T020 [P] [US2] Verified `BigPi.pas` has no algorithm logic; `BBPpiTests` references `BigPi.BBP` only, `BigPiChudnovskyTests` references `BigPi.Chudnovsky` only.
- [x] T021 [US2] Hash provider left Pi-only by design (Tau validated via reference + cross-algorithm comparison per research Decision 5); added `MINIMALTESTS` toggle instead. See notes.

**Checkpoint**: ✅ Algorithms are modular and independently verifiable.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [x] T022 Created `src/BigPi.Diagnostics.pas` — UI-agnostic (no `Writeln`/VCL/FMX), Tau-aware: `TimeComputation`, `CompareAlgorithms`, `HashOf`, `GenerateHashTable`.
- [x] T023 Registered `src/BigPi.Diagnostics.pas` in the **test** project (it is owned/tested there; the lean console no longer needs it — see notes).
- [x] T024 Refactored `src/BigPiConsole.dpr` to a lean streaming demo; removed the uncalled dev helpers (moved to diagnostics) and the dead commented-out lines.
- [x] T025 [P] Added `Tests/BigPiDiagnosticsTests.pas` (compare Pi & Tau, known-hash, hash-table, timing).
- [x] T026 [P] Updated `README.md` (units table + Tau) and `CLAUDE.md` architecture.
- [x] T027 Final: all four projects build clean (Win32/Debug); minimal suite 13/13, full suite 24/24.

---

## Implementation Notes & Deviations

- **Toolchain**: Built/tested with `DelphiBuildDPROJ.ps1` on Delphi 37.0 (Delphi 13).
- **`MINIMALTESTS` directive** (user request): added `Tests/TestConfig.inc` with a
  `{$DEFINE MINIMALTESTS}` toggle that shrinks digit counts (reference checks → 100,
  hash provider → first case only) for a fast dev loop. Currently **enabled**; comment
  it out (or build Release) for full coverage. A one-time full run (24/24) confirmed Pi
  byte-identical and Tau correct at 1000 digits.
- **Tau reference (T012/T014/T015)**: used a full `tau-100k.txt` (= 2 × Pi reference)
  and reference-digit comparison instead of the planned short prefix + exact
  `Tau == 2×Pi` relationship test. Reason: an exact doubled comparison is off-by-one at
  the truncation boundary ~50% of the time; comparing to a true reference (truncation =
  true digits) is rigorous and mirrors the existing Pi tests. The spec explicitly allows
  "established Pi references doubled."
- **Spigot Tau (T017/T018)**: derived a clean output-transform scaling (init `q := scale`,
  `n := 3*scale`; term-generation constant `+2` → `+2*scale`). Byte-identical to Pi at
  `scale = 1`; verified to stream 2π directly. No empirical iteration was needed.
- **Scoped enums**: `TCircleConstant` and `TPiAlgorithm` use `{$SCOPEDENUMS ON}` to avoid
  the member `Chudnovsky`/`Pi` shadowing the same-named routine / `System.Pi`.
- **Console (T023/T024)**: the lean console only streams BBP, so it does not reference
  `BigPi.Chudnovsky` or `BigPi.Diagnostics` (avoids unused units per Constitution IV);
  those are built and tested by the test project. The uncalled dev helpers were removed
  rather than relocated as thin wrappers (they had no caller).
- **`BackgroundPi.pas`**: already deleted by the user (dead code).

---

## Phase 7: Convergence

Appended by `/speckit-converge` from a session review of FMX-app improvements. Original
feature scope (FR-001…FR-011, SC-001…SC-006, US1–US3, plan decisions) remains satisfied;
these tasks extend it per user direction. Chudnovsky callback streaming is explicitly
skipped, and digits-per-second / time-to-N are moved to the Backlog below.

- [x] T028 Remove the unused `GetDelay` function (declaration + body) from `src/BigPiFMXMain.pas` per Constitution IV — dead code MUST be removed (contradicts). **[CRITICAL]**
- [x] T029 Add a stream-only BBP path in `src/BigPi.BBP.pas` that emits digits via the callback **without** accumulating the full `BigInteger` result (constant memory; avoids the O(n²) `Result := Result * 10 + n` growth on long/endless streams), and switch the FMX producer (`StartGeneration` in `src/BigPiFMXMain.pas`) to use it. Keep the existing `BigInteger`-returning overloads for the tests/diagnostics. Per FR-007 (partial). **[HIGH]**
- [x] T030 Virtualize the FMX digit display so long runs stay bounded — cap/window the characters retained in `piMemo` while keeping `labelCount` as the true running total, in `src/BigPiFMXMain.pas`. Per FR-007 (partial). **[MEDIUM]**
- [x] T031 Add readability grouping to the streamed digits (e.g. spaced groups and/or periodic line breaks) in the FMX display (`src/BigPiFMXMain.pas`). Per FR-007 (partial). **[MEDIUM]**
- [x] T032 Marshal producer-thread exceptions other than `EAbort`/`EQueueShutdown` to the UI (via `TThread.Queue`/`Synchronize`) instead of letting the thread die silently, in `src/BigPiFMXMain.pas`. Per user request (partial). **[MEDIUM]**
- [x] T033 Replace the magic `10000` queue threshold with a named constant in `src/BigPiFMXMain.pas`. Per Constitution I (partial). **[LOW]**

### Backlog (deferred — not part of this convergence pass)

- Time-to-N display in the FMX app, using `BigPi.Diagnostics.TimeComputation` and/or a stopwatch over the stream. (The live digits-per-second readout — a rolling 5 s average with ms/tick and digits/tick — has since been implemented; time-to-N remains.)
- Drive the FMX reveal from the cross-platform animation timer (frame-synced, ~60–120 fps) instead of `TTimer` (~50/s OS floor), for a smoother and slightly faster update cadence on all targets (Android/iOS/desktop). Throughput beyond the refresh rate still relies on batching (digits-per-tick); this is a smoothness/cadence upgrade, not a fundamental throughput change.
- Chudnovsky callback streaming ("compute-then-reveal" mode). Explicitly skipped per user direction; recorded so the decision stays traceable. (Chudnovsky is not a spigot, so any callback feed would animate an already-computed result rather than stream live digits.)
