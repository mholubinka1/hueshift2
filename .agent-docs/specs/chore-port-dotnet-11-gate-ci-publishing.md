# Port to .NET 11 and gate CI publishing on format, tests and coverage

## Problem Statement

CI only builds and publishes the image. A commit that breaks formatting or fails a test
still publishes `:latest`, and Watchtower deploys it to the Pi. Format checks and tests run
only in the local `pre-push` hook, which nothing enforces. `agent.md` asks for coverage
enforced at the pipeline level; nothing measures it, and the repo's `check_coverage.sh` is a
leftover GitLab script that cannot run on GitHub.

hueshift2 targets .NET 10 while the maintainer's Mac now has the .NET 11 SDK, which cannot
run the `net10.0` tests. On macOS, 7 `SolarEventProviderTests` also fail whatever the
runtime, because the timezone lookup throws `PlatformNotSupportedException` on anything but
Windows and Linux, so the `pre-push` hook would fail there on every push.

## Solution

hueshift2 moves to .NET 11 for build, tests and the runtime image. Every push runs a format
check and the tests with coverage on Linux; any failure, or line coverage under the floor,
stops that push's image from publishing and the run names the failing check. The floor
starts just under today's coverage and is raised by hand as tests are added. The timezone lookup works on macOS, so the
full suite and the `pre-push` hook pass on the maintainer's Mac.

## User Stories

1. As the maintainer, I want a push whose formatting or tests fail to publish no image, so
   that a broken build never reaches the Pi.
2. As the maintainer, I want every run to report line coverage and fail below a floor, so
   that coverage cannot silently fall.
3. As the maintainer, I want the run to say which check failed, so that I can fix it
   without digging.
4. As the maintainer, I want hueshift2 built and run on .NET 11, so that it matches the SDK
   I develop with.
5. As the maintainer, I want the Pi to run the .NET 11 image healthily through a sync cycle
   after merge, so that the port is proven in production.
6. As the maintainer, I want the full test suite to pass on my Mac, so that the `pre-push`
   hook is usable.

## Implementation Decisions

- **.NET 11 port.** Both projects (the **HueShift2** app and **HueShift2.Tests**) target
  `net11.0`. The app drops its `Microsoft.Extensions.Options` package reference, which .NET
  11 flags as redundant (NU1510). The **Dockerfile** builds on
  `sdk:11.0.101-resolute-arm64v8` and runs on `runtime:11.0.1-resolute-arm64v8`. A new
  **global.json** pins SDK `11.0.101` with `rollForward: latestFeature`; the Mac and the CI
  test job both use it. A trial build on `net11.0` had no errors; the config file format
  and app behaviour do not change.
- **macOS timezone lookup.** In the **Solar Event Provider**, the timezone resolver treats
  macOS like Linux: both resolve IANA zone IDs natively. Windows keeps its IANA-to-Windows
  conversion; other platforms still throw.
- **Coverage gate.** HueShift2.Tests swaps `coverlet.collector` for `coverlet.msbuild`
  (latest stable, 10.1.1) and sets `Threshold` 68 with `ThresholdType` line, so
  `dotnet test /p:CollectCoverage=true` prints a coverage table and fails below 68% of lines.
  The floor lives in one place and applies locally and in CI. `check_coverage.sh` is deleted.
- **CI workflow** (`Docker Build/Publish Image - ARM64`). A new `Format_and_Test` job on
  `ubuntu-24.04` (the tests need no ARM) checks out, installs the SDK from global.json with
  `actions/setup-dotnet`, restores, runs `dotnet format --verify-no-changes`, then the tests
  with coverage, each as its own step so the failing one is named.
  `ARM64_Image_Build_and_Push` gains `needs: Format_and_Test`, so it is skipped unless the
  checks pass. The push-only trigger (ADR 0005), concurrency and the merge-order wait are
  unchanged.
- **Local hooks.** The `pre-push` hook runs the tests with `/p:CollectCoverage=true`, so the
  Mac enforces the same floor. The README hooks table and its .NET SDK prerequisite are
  updated, and ADR 0005's "Left open" note records that CI now runs tests.
- No ADR: each choice is easy to reverse.

## Testing Decisions

- Good tests here check behaviour through public interfaces and real runs, not workflow
  YAML structure.
- **.NET 11 port:** the existing suite and build on `net11.0` locally, the Docker image
  build in CI on the branch, then the Pi health check after merge (no error, fatal or
  unhandled-exception log lines; config loads; at least one sync cycle; memory near usual).
- **macOS timezone:** the 7 existing `SolarEventProviderTests`, run on macOS through the
  public `GetEventsForDate`, are the red tests that go green. No new test.
- **CI gate:** real runs on the branch. A passing run publishes `:dev`. One deliberately
  badly formatted commit shows `Format_and_Test` failing and the image job skipped; it is
  then reverted. The floor is shown failing locally with `/p:Threshold=99`.
- Prior art: the hosted-runner change (ADR 0005) was proven the same way, through real
  branch and `master` runs.

## Out of Scope

- Raising coverage toward `agent.md`'s 80% minimum. Measured on `net11.0`: 68.8% of lines
  (952 of 1,383) and 68.4% of branches. Closing the gap is separate work; until then the
  floor stands below the documented minimum.
- A `pull_request` trigger (ADR 0005 keeps CI push-only).
- Required status checks on `master`.

## Further Notes

- .NET 11 is supported until 2028-11-14.
- The test job adds about 1–2 minutes before the image job starts.
- The first CI run of the gate failed a timing-dependent test in the Local Hue Client Manager: cancelling registration can surface as either an operation-cancelled or a task-cancelled exception. The test now accepts either, so the gate does not block publishing on a race.
