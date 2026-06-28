# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

<!-- SPECKIT START -->
For additional context about technologies to be used, project structure,
shell commands, and other important information, read the current plan
at specs/001-modular-pi-tau/plan.md
<!-- SPECKIT END -->

## Project Overview

Delphi Big Pi is an academic/technical demo that computes digits of Pi using two
algorithms built on [Rudy's Big Numbers Library](https://github.com/TurboPack/RudysBigNumbers)
for arbitrary-precision arithmetic. The project's governing principles (clarity,
test-first discipline, algorithmic provenance) live in
`.specify/memory/constitution.md` — read it before making non-trivial changes.

## Build & Test

This is a Delphi (Object Pascal) project. There is no shell-script build; projects
are built with the RAD Studio IDE or `msbuild` against the `.dproj` files.

- **Open everything together**: `DelphiBigPi.groupproj` (console + FMX + tests).
- **Build a project from the command line** (run from a RAD Studio command prompt
  so `rsvars.bat` / the Delphi `msbuild` targets are on the path):

  ```
  msbuild Tests\BigPiTests.dproj /t:Build /p:Config=Debug /p:Platform=Win32
  ```

  Swap in `src\BigPiConsole.dproj` or `src\BigPiFMX.dproj` for the other targets.

- **Run the full test suite**: build `Tests\BigPiTests.dpr`, then run the produced
  `BigPiTests.exe`. As a console runner it executes all DUnitX fixtures and writes
  an NUnit-compatible XML log. The working directory must let it resolve
  `TestDataFolder` (`..\..\..\Tests\TestData\`, see `BigPiTestsCommon.pas`), which
  holds the `pi-100k.txt` reference digits.

- **Conditional defines that change test behavior**:
  - `TESTINSIGHT` — builds the suite to run under the TestInsight IDE plugin
    (`TestInsight.DUnitX.RunRegisteredTests`) instead of the console runner. Use
    this to run/filter a single test interactively from the IDE.
  - `CI` — suppresses the "press Enter to quit" pause so the runner exits cleanly
    in automation.

- **Running a single test**: DUnitX has no built-in name filter in this setup. To
  iterate on one test, either run it via TestInsight in the IDE, or temporarily
  narrow the fixtures. Note the hash-based cases are deliberately throttled: the
  `TPiHashProvider` constructor registers only the *first half* of `CPiHashes`
  (the faster, smaller digit counts), and `BBPpiTest.HashCheck` early-exits above
  10000 digits — adjust these if you need the larger cases.

## Architecture

The computation is fully decoupled from presentation, which is what makes the same
core testable from a console, an FMX GUI, and the DUnitX suite.

### Core algorithms — split units

The library is split so each algorithm is self-contained and independently testable:

- `src/BigPi.pas` — **shared** unit only (no algorithm logic): `TCircleConstant =
  (Pi, Tau)` (scoped enum), `ScaleOf` (Pi=1, Tau=2), `TDigits`, `TChunkCallBack`,
  `CallBackChunkSize`, `DigitsToString`, `InsertDecimalPoint`.
- `src/BigPi.BBP.pas` — `BBPpi(AConstant, Places, CallBack)` Bailey–Borwein–Plouffe
  **spigot**. Returns a `BigInteger` of digits (no point). The `TChunkCallBack` is
  invoked with `TDigits` buffers of `CallBackChunkSize` (64) as digits are produced
  — the streaming hook every UI uses. A `Pi`-defaulting overload preserves the
  original signature.
- `src/BigPi.Chudnovsky.pas` — `Chudnovsky(AConstant, Places)` series returning a
  `BigDecimal`; `Places + 6` internal precision, `rmFloor`, iterate until the sum
  stabilizes, round to `Places`. `Pi`-defaulting overload provided.
- `src/BigPi.Diagnostics.pas` — UI-agnostic tooling (timing, BBP-vs-Chudnovsky
  comparison, hash-table generation) that **returns data** rather than printing.

**Tau is computed directly**, not by doubling a finished Pi result: the series seeds
its running sum with `3 * ScaleOf` (3→Pi, 6→Tau); the spigot folds the scale into
its output transform (initial `q := scale`, `n := 3*scale`, and the term-generation
constant `+2` becomes `+2*scale`). At `scale = 1` both are byte-identical to the
original Pi code.

Reference correctness is asserted against `pi-100k.txt` / `tau-100k.txt`
(`CheckPiDigits`/`CheckTauDigits`) and precomputed Pi MD5 hashes
(`BigPiHashTestCaseProvider.pas`). `tau-100k.txt` is exactly `2 ×` the Pi reference.
When changing algorithm behavior, those references are the source of truth — do not
regenerate hashes from the implementation's own output. Define `MINIMALTESTS` in
`Tests/TestConfig.inc` to shrink digit counts for a fast dev loop (comment it out for
full coverage).

### Streaming to the UI — producer/consumer

Both UIs run `BBPpi` on a background thread and stream digits to the UI through the
callback. The two front ends differ in how they hand digits across the thread
boundary:

- **Console** (`src/BigPiConsole.dpr`) — writes digits directly in the callback
  with a `Sleep(10)` to visibly "stream" them. This file also contains the
  benchmarking/diagnostic helpers (`TimeBBPPi`, `TimeChudnovskyPi`, `CompareDigits`
  / `GenValueTable` to cross-check BBP vs Chudnovsky, `HashPi` / `GenBBBPPiHashTable`
  to regenerate the hash table). The `main` block selects which to run.
- **FMX GUI** (`src/BigPiFMXMain.pas`, cross-platform) — the compute thread enqueues
  digit batches into a `TCharacterQueue`; a UI `TTimer` dequeues one digit per tick
  and appends it to the memo, with a trackbar controlling the delay. This decouples
  compute speed from render speed and provides backpressure.

`src/ThreadedCharacterQueue.pas` is the bounded, thread-safe queue underpinning the
FMX path: a `TCriticalSection` plus two manual-reset `TEvent`s (not-empty /
not-full) give blocking `EnqueueBatch` / `DequeueChar` with a `Threshold`-based
backpressure limit, and `Shutdown` raises `EQueueShutdown` to unblock waiters for
clean teardown (see `FormDestroy`'s shutdown → `Terminate` → `WaitFor` sequence).

> Note: `src/BackgroundPi.pas` (`TBackgroundPi`) is an earlier/alternative thread
> implementation referencing an `FUIUpdater` that isn't wired up; the FMX form uses
> `TThread.CreateAnonymousThread` directly instead. Treat the anonymous-thread path
> in `BigPiFMXMain.pas` as the live one.

## Dependencies

- `lib/RudysBigNumbers` is a git **submodule**. After cloning, run
  `git submodule update --init`. All `BigInteger` / `BigDecimal` arithmetic must go
  through this library (`Velthuis.BigIntegers`, `Velthuis.BigDecimals`); do not
  reimplement big-number math.
