# Quickstart & Validation Guide: Modular Pi/Tau Computation

This guide proves the feature works end-to-end. It does not contain implementation
code — see `contracts/library-api.md` and `data-model.md` for the interfaces, and
`tasks.md` (after `/speckit-tasks`) for the step-by-step work.

## Prerequisites

- Delphi / RAD Studio with the project group opened (`DelphiBigPi.groupproj`), or a
  RAD Studio command prompt with `msbuild` on the path.
- Submodule initialized: `git submodule update --init` (provides RudysBigNumbers).
- The new units present: `src/BigPi.pas` (common), `src/BigPi.BBP.pas`,
  `src/BigPi.Chudnovsky.pas`.
- Test data present: `Tests/TestData/pi-100k.txt` (existing) and
  `Tests/TestData/tau-prefix.txt` (new, e.g. `6.283185307179586...`).

## Build

```
msbuild Tests\BigPiTests.dproj   /t:Build /p:Config=Debug /p:Platform=Win32
msbuild src\BigPiConsole.dproj    /t:Build /p:Config=Debug /p:Platform=Win32
msbuild src\BigPiFMX.dproj         /t:Build /p:Config=Debug /p:Platform=Win32
```

All three MUST compile with no new warnings. The console and FMX builds confirm the
updated `uses` clauses resolve the split units (Constitution: build gate).

## Run the test suite

Run the produced `BigPiTests.exe` from a directory where `..\..\..\Tests\TestData\`
resolves (the `TestDataFolder` convention). Under CI, build with the `CI` define so
it exits without the pause; for interactive single-test runs use the `TESTINSIGHT`
define and the IDE plugin.

## Validation scenarios

Each scenario maps to spec acceptance criteria and the contract invariants (C-1…C-4).

### V1 — Pi is unchanged (regression gate, FR-009 / C-2)

- **Action**: Run the existing Pi tests (`Check1000Digits` and the `HashCheck`
  cases) for both `BBPpiTest` and `ChudnovskyPiTest`.
- **Expected**: All pass with the **same** hashes and reference digits as before the
  refactor. No Pi hash value in `BigPiHashTestCaseProvider` changes.

### V2 — Tau equals 2 × Pi for each algorithm (FR-003 / C-1)

- **Action**: For each validated digit count, compute Pi and Tau with the **same**
  algorithm and compare.
- **Expected**:
  - BBP: `BBPpi(Tau, n) = BBPpi(Pi, n) * 2` (BigInteger equality).
  - Chudnovsky: `Chudnovsky(Tau, n) = Chudnovsky(Pi, n) * 2` (BigDecimal equality,
    after rounding to `n`).

### V3 — Tau matches an independent reference prefix (FR-002 / SC-001)

- **Action**: Compute Tau to at least the length of `tau-prefix.txt` with each
  algorithm; insert the decimal point for BBP.
- **Expected**: Leading digits equal `tau-prefix.txt` (`6.283185307179586...`),
  confirming the relationship is wired to the correct constant.

### V4 — Tau streams incrementally from the spigot (FR-007 / C-3)

- **Action**: Call `BBPpi(Tau, n, CallBack)` and accumulate chunks; compare to the
  returned `BigInteger`.
- **Expected**: The concatenated streamed digits equal the final result (mirrors the
  existing `CompareCallbackToResult` test, now exercised for Tau), and chunks arrive
  during computation rather than only at the end.

### V5 — Algorithms are independently testable in their own units (FR-005 / SC-004)

- **Action**: Inspect the suite: `BBPpiTests.pas` references `BigPi.BBP` (not
  Chudnovsky) and `BigPiChudnovskyTests.pas` references `BigPi.Chudnovsky` (not BBP);
  each fixture passes on its own.
- **Expected**: Neither algorithm's tests depend on the other; no algorithm logic
  remains in `BigPi.pas`.

### V6 — Decimal-point placement is correct for both constants (FR-004)

- **Action**: Verify the produced strings begin `3.` for Pi and `6.` for Tau and have
  length `Succ(n)`.
- **Expected**: Correct integer digit and point position for each constant.

## Success definition

The feature is validated when V1–V6 all pass, the full DUnitX suite is green, and
all three projects build cleanly — satisfying Success Criteria SC-001…SC-005 (SC-006,
the UI selection, is delivered separately by the user).
