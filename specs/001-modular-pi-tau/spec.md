# Feature Specification: Modular Pi/Tau Computation

**Feature Branch**: `001-modular-pi-tau`

**Created**: 2026-06-28

**Status**: Draft

**Input**: User description: "Refactor this code to be more maintainable, easier to understand, and follow best practices. Split BPI and Chudnovsky into their own units. Add support for generating Tau in addition to pi."

## Clarifications

### Session 2026-06-28

- Q: Can the algorithms be updated to compute Tau directly, without a post-operation
  double of Pi? → A: Yes, both can. Tau MUST be computed **directly** within each
  algorithm — the series by scaling its seed term (3 → 6), the BBP spigot by scaling
  its output transform — so it streams/computes Tau's digits directly. Post-operation
  doubling of a computed Pi result is **not** an acceptable implementation. The
  `Tau = 2 × Pi` equality remains the correctness property used to verify the result.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Compute Tau alongside Pi (Priority: P1)

A learner exploring the demo wants to generate the digits of Tau (the circle
constant equal to two times Pi) using the same spigot and series algorithms the
project already uses for Pi, so they can study how the constant they choose flows
through each algorithm.

**Why this priority**: Adding Tau is the only net-new user-visible capability in
this feature; it is the primary reason the work delivers value beyond internal
cleanup. It is independently demonstrable.

**Independent Test**: Request Tau to a fixed number of digits from each algorithm
and confirm the produced digits match known reference digits of Tau (e.g.,
6.283185307...), and that they equal twice the Pi value the same algorithm
produces.

**Acceptance Scenarios**:

1. **Given** a requested digit count, **When** the user computes Tau with the
   spigot (digit-extraction) algorithm, **Then** the returned digits match the
   known reference digits of Tau for that count.
2. **Given** a requested digit count, **When** the user computes Tau with the
   series (rapidly-converging) algorithm, **Then** the returned digits match the
   known reference digits of Tau for that count.
3. **Given** the same digit count, **When** the user computes both Pi and Tau with
   the same algorithm, **Then** the Tau value equals exactly twice the Pi value.
4. **Given** a choice of constant, **When** the user selects Pi or Tau in a front-end
   application, **Then** the application streams the digits of the selected constant.

---

### User Story 2 - Understand each algorithm in isolation (Priority: P2)

A developer studying or extending the project wants each Pi algorithm to live in
its own clearly named, self-contained unit so they can read, test, and modify one
algorithm without wading through the other.

**Why this priority**: Separation is the structural backbone that makes the Tau
addition and all future maintenance tractable, but it produces no new end-user
output on its own, so it ranks below the user-facing Tau capability.

**Independent Test**: Open the project and confirm the spigot algorithm and the
series algorithm each reside in their own dedicated unit, each compiles and is
exercised independently by its own tests, with no algorithm logic remaining in a
shared catch-all unit.

**Acceptance Scenarios**:

1. **Given** the refactored project, **When** a developer locates the spigot
   algorithm, **Then** it resides in its own dedicated unit separate from the
   series algorithm.
2. **Given** the refactored project, **When** a developer locates the series
   algorithm, **Then** it resides in its own dedicated unit separate from the
   spigot algorithm.
3. **Given** either algorithm's unit, **When** its tests are run, **Then** they
   validate that algorithm independently of the other.

---

### User Story 3 - Preserve existing behavior through the refactor (Priority: P1)

Anyone using the existing console, cross-platform GUI, or test suite expects Pi
computation, streaming output, and verified correctness to keep working exactly as
before after the code is reorganized.

**Why this priority**: A refactor that regresses existing functionality is a net
loss; preserving current behavior is a non-negotiable gate that ranks equal to the
new capability.

**Independent Test**: Run the existing Pi-focused scenarios (digit counts validated
against reference digits and hashes, streaming output in the apps) and confirm
identical results before and after the refactor.

**Acceptance Scenarios**:

1. **Given** the refactored project, **When** Pi is computed to any previously
   validated digit count, **Then** the digits and their hashes match the existing
   reference values.
2. **Given** the refactored project, **When** the front-end applications run,
   **Then** Pi digits stream to the display as they did before.
3. **Given** the refactored project, **When** the full automated test suite runs,
   **Then** all previously passing checks still pass.

---

### Edge Cases

- What happens when zero digits are requested for Pi or Tau?
- How does the system behave at the maximum supported digit count for each algorithm?
- How is the integer part handled when the constant has a different number of
  whole-number digits (Pi begins "3.", Tau begins "6.") so the decimal point is
  placed correctly for each?
- What happens when a front-end switches between Pi and Tau mid-computation?

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST compute the digits of Pi using both the
  digit-extraction spigot algorithm and the rapidly-converging series algorithm,
  preserving the results currently produced.
- **FR-002**: The system MUST compute the digits of Tau using both the
  digit-extraction spigot algorithm and the rapidly-converging series algorithm.
- **FR-003**: For any given digit count and algorithm, the computed Tau value MUST
  equal exactly twice the computed Pi value.
- **FR-004**: The system MUST place the decimal point correctly for each constant,
  accounting for Pi and Tau having different integer parts.
- **FR-005**: The spigot algorithm and the series algorithm MUST each reside in
  their own dedicated, self-contained unit, with no algorithm computation logic
  remaining in a shared catch-all unit.
- **FR-006**: Each algorithm unit MUST be independently testable, and the test
  suite MUST validate Pi and Tau for each algorithm against known reference values.
- **FR-007**: The system MUST continue to expose the existing streaming
  (chunked/incremental) output behavior so front-end applications can display
  digits as they are produced.
- **FR-008**: Front-end applications MUST allow the user to select whether Pi or
  Tau is generated.
- **FR-009**: The refactor MUST NOT change the externally observable results of
  existing Pi computations, including digit values and their verification hashes.
- **FR-010**: All shared arbitrary-precision arithmetic MUST continue to be sourced
  from the existing big-number library rather than reimplemented.
- **FR-011**: Tau MUST be computed directly within each algorithm by scaling the
  algorithm's own seed/transform (series: seed term 3 → 6; spigot: scale the output
  transform), NOT by doubling a previously computed Pi result. The `Tau = 2 × Pi`
  relationship (FR-003) is a property to verify, not the method of computation.

### Key Entities *(include if feature involves data)*

- **Circle Constant**: The mathematical constant being generated — either Pi or
  Tau (Tau = 2 × Pi). Characterized by its integer part and the stream of
  fractional digits.
- **Algorithm**: A method of generating a circle constant — the digit-extraction
  spigot method or the rapidly-converging series method. Each has a target digit
  count and a precision behavior.
- **Digit Stream**: The ordered sequence of computed digits delivered incrementally
  in chunks, consumed by front-end displays and by verification routines.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Both algorithms produce Tau digits that match published reference
  digits of Tau for every validated digit count (matching the digit counts already
  validated for Pi).
- **SC-002**: For every validated digit count, each algorithm's Tau output is
  exactly twice its Pi output.
- **SC-003**: 100% of the Pi correctness checks that pass before the refactor
  continue to pass after it, with identical digit and hash values.
- **SC-004**: Each of the two algorithms resides in its own unit and is covered by
  tests that can be run and reasoned about without reference to the other algorithm.
- **SC-005**: A developer can locate and read the complete implementation of either
  algorithm in a single dedicated unit without encountering the other algorithm's
  logic.
- **SC-006**: Users of each front-end application can choose Pi or Tau and see the
  digits of their chosen constant stream to the display.

## Assumptions

- "BPI" in the request refers to the BBP (Bailey–Borwein–Plouffe) spigot algorithm
  already present in the project; "Chudnovsky" refers to the existing series
  algorithm.
- Tau is defined as 2 × Pi and is produced by each algorithm computing Tau's digits
  directly — by scaling the algorithm's seed/transform, not by a separate
  Tau-specific formula and not by post-doubling a computed Pi value (see FR-011); the
  demo's pedagogical value lies in the shared algorithms.
- Reference digits and verification hashes for Tau will be derived from
  independently published values (or from the established Pi references doubled),
  not from this project's own output.
- The set of digit counts used to validate Tau mirrors the set already used to
  validate Pi.
- Both front-end applications (the console application and the cross-platform GUI)
  expose the Pi/Tau choice; the exact selection mechanism is an implementation
  detail left to planning.
- Existing public computation entry points may be reorganized across units, but the
  observable numeric results for Pi remain unchanged (FR-009).

## Dependencies

- The existing arbitrary-precision big-number library remains the source of all
  large-number arithmetic.
- The existing automated test framework and reference data continue to be used and
  are extended to cover Tau.
