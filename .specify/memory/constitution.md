<!--
SYNC IMPACT REPORT
==================
Version change: (template/unversioned) → 1.0.0
Bump rationale: Initial ratification of the project constitution. All template
placeholders replaced with concrete, project-specific governance for the Delphi
Big Pi academic/technical demonstration.

Modified principles: N/A (initial adoption)
Added sections:
  - Core Principles (5 principles): Clarity & Readability First; Test-First
    Discipline (NON-NEGOTIABLE); Algorithmic Correctness & Provenance;
    Maintainability & Simplicity; Cross-Platform Portability
  - Technology & Code Standards
  - Development Workflow & Quality Gates
  - Governance
Removed sections: None

Templates requiring updates:
  ✅ .specify/templates/plan-template.md   — Constitution Check gate is generic;
       aligns with these principles, no edit required.
  ✅ .specify/templates/spec-template.md   — No mandatory-section changes needed.
  ✅ .specify/templates/tasks-template.md  — Test tasks remain optional per
       template; this constitution makes unit tests mandatory for algorithmic
       code, which plan/tasks authors must honor when generating tasks.
  ✅ README.md                             — Consistent; no edits required.

Follow-up TODOs: None. RATIFICATION_DATE set to initial adoption date.
-->

# Delphi Big Pi Constitution

Delphi Big Pi is an academic and technical demonstration of high-precision Pi
computation (BBP and Chudnovsky algorithms) built on Rudy's Big Numbers Library.
Because its primary audience is people learning from the code, **the code itself
is the deliverable**: it must teach as clearly as it computes.

## Core Principles

### I. Clarity & Readability First

Code is written to be read and understood by people studying the algorithms.

- Identifiers MUST be descriptive and reflect the mathematical or domain concept
  they represent (e.g., `HexDigitOfPi`, not `h`); single-letter names are
  permitted ONLY where they mirror established mathematical notation in the
  referenced formula, and that mapping MUST be documented nearby.
- Each unit, class, and non-trivial routine MUST carry a comment explaining its
  purpose and, for algorithmic code, the formula or technique it implements with
  a reference to the source (paper, Wikipedia, or named algorithm).
- Code MUST follow consistent, idiomatic Object Pascal formatting matching the
  surrounding source; clever or obscure constructs MUST be rejected in favor of
  the most legible equivalent.

**Rationale**: The project's value is pedagogical. A reader must be able to map
the published mathematics to the source without guesswork.

### II. Test-First Discipline (NON-NEGOTIABLE)

Algorithmic and computational code is proven correct by automated tests.

- Every algorithm and public computational routine MUST have DUnitX unit tests
  validating known-correct outputs (e.g., known hexadecimal/decimal digits of
  Pi) before that code is considered complete.
- Tests MUST be written or updated alongside the code in the same change; a
  feature that changes computational behavior without a corresponding test is
  incomplete.
- Tests MUST include boundary and edge cases (e.g., digit index 0, large indices,
  precision limits) and MUST assert against independently verifiable reference
  values, never against the implementation's own prior output.
- The full DUnitX suite MUST pass before any change is merged.

**Rationale**: Numerical algorithms fail silently. Verifiable tests against known
digits of Pi are the only credible proof of correctness for a demo whose entire
claim is "this computes Pi."

### III. Algorithmic Correctness & Provenance

Every computation MUST be traceable to its mathematical source.

- Each algorithm implementation MUST cite the formula it realizes and explain
  any deviation from the canonical form.
- Arbitrary-precision arithmetic MUST go through Rudy's Big Numbers Library;
  native floating-point types MUST NOT be used where precision matters, and any
  precision/rounding decision MUST be documented.
- Known correct reference values MUST be the basis for verification, and the
  source of those reference values MUST be recorded in or near the test.

**Rationale**: An academic demo that is subtly wrong is worse than none; clear
provenance lets reviewers and learners independently confirm correctness.

### IV. Maintainability & Simplicity

The simplest design that satisfies the requirement wins.

- Shared logic MUST live in reusable units consumed by the console, FMX, and
  test projects rather than being duplicated across them.
- Each unit MUST have a single, clear responsibility; the algorithms MUST be
  decoupled from presentation (console output, FMX UI) so they can be tested in
  isolation.
- Added complexity (extra abstraction, generalization, dependencies) MUST be
  justified by a concrete present need, not a hypothetical future one (YAGNI).
- Dead code, commented-out blocks, and unused units MUST be removed rather than
  retained.

**Rationale**: A small, well-factored codebase stays understandable and lets
contributors extend it without fear of breaking unrelated parts.

### V. Cross-Platform Portability

Shared and FMX code MUST run on every platform the demo targets.

- Computational and shared units MUST NOT depend on platform-specific or
  VCL-only APIs; platform-specific code MUST be confined to the relevant
  project (e.g., console-only output stays in the console project).
- The FMX project MUST remain buildable and functional across the platforms FMX
  supports; changes MUST NOT introduce desktop-only assumptions into shared code.

**Rationale**: Demonstrating the same algorithm running anywhere reinforces the
lesson that the mathematics is independent of platform.

## Technology & Code Standards

- **Language/Toolchain**: Object Pascal (Delphi), using features (generics,
  anonymous methods) supported by recent Delphi versions.
- **Arbitrary precision**: Rudy's Big Numbers Library (`lib/RudysBigNumbers`,
  BSD 2-Clause), included as a submodule; do not reimplement big-number math.
- **Testing framework**: DUnitX (`Tests/BigPiTests`).
- **Project layout**: `src/BigPiConsole` (console), `src/BigPiFMX` (cross-platform
  UI), `Tests/BigPiTests` (suite); the `BigPiGroup.groupproj` builds all together.
- **Licensing**: Project code is GPLv3; third-party attributions MUST be
  preserved.

## Development Workflow & Quality Gates

- **Build gate**: All affected projects (console, FMX, tests) MUST compile
  without errors or new warnings before a change is merged.
- **Test gate**: The DUnitX suite MUST pass; new computational behavior requires
  new or updated tests (Principle II).
- **Review gate**: Every change MUST be reviewed for compliance with the Core
  Principles — especially clarity (I), test coverage (II), and correctness
  provenance (III) — before merge.
- **Documentation gate**: User-facing or structural changes MUST keep `README.md`
  and relevant in-code documentation accurate in the same change.

## Governance

This constitution supersedes ad-hoc practices for the Delphi Big Pi project. When
a guideline here conflicts with convenience, this document wins.

- **Amendments**: Changes to this constitution MUST be made via a documented
  pull request describing the change and its rationale, and MUST be approved by a
  project maintainer before taking effect.
- **Versioning**: This constitution is versioned with semantic versioning —
  MAJOR for incompatible governance changes or principle removals/redefinitions,
  MINOR for newly added principles or materially expanded guidance, PATCH for
  clarifications and non-semantic refinements.
- **Compliance review**: Reviewers MUST verify each change against the Core
  Principles and Quality Gates. Justified, documented exceptions are permitted
  only when recorded in the change description with a rationale; unjustified
  complexity MUST be rejected.
- **Runtime guidance**: Day-to-day contributor guidance lives in `README.md` and
  `CLAUDE.md`; those files MUST stay consistent with this constitution.

**Version**: 1.0.0 | **Ratified**: 2026-06-28 | **Last Amended**: 2026-06-28
