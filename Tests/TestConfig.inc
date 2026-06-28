{ ============================================================================
  Test configuration toggles for Delphi Big Pi.

  MINIMALTESTS — when DEFINED, the suite exercises only the smallest digit
  counts so the build/test cycle stays fast during active development.
  Comment out the define below (or run a full pass) to restore full coverage.

  This is a temporary development convenience; remove the define for CI / release
  validation so the larger digit counts are exercised.
  ============================================================================ }

{$DEFINE MINIMALTESTS}
