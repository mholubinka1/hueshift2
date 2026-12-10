> Work complete — PR ready to merge.

# Issues: chore-port-dotnet-11-gate-ci-publishing

## Port to .NET 11

**GitHub issue**: #476

**Blocked by**: None

**User stories**: 4, 5

### What to build

Move the HueShift2 app and HueShift2.Tests to `net11.0`, drop the `Microsoft.Extensions.Options`
reference that .NET 11 flags as redundant, build the image on the .NET 11 SDK image and run it
on the .NET 11 runtime image, and pin SDK 11.0.101 in a new global.json. Update the README's
.NET SDK prerequisite. Proven by the local build, the branch image build, and the Pi after merge.

### Acceptance criteria

- [x] Given both projects target net11.0 and global.json pins 11.0.101, when the solution is built, then it builds with no errors and no NU1510 warning.
- [x] Given the Dockerfile uses the .NET 11 SDK and runtime images, when CI builds the image on the branch, then it pushes an arm64 :dev.
- [ ] Given the change is merged and the Pi runs the new :latest, when a sync cycle has passed, then its logs show no error, fatal or unhandled-exception lines, the config loads, and memory is near its usual level.

---

## Resolve timezones on macOS

**GitHub issue**: #477

**Blocked by**: #476

**User stories**: 6

### What to build

Make the Solar Event Provider's timezone resolver treat macOS like Linux, resolving IANA zone
IDs natively, so the 7 SolarEventProviderTests that throw `PlatformNotSupportedException` on
macOS pass and the full suite runs on the maintainer's Mac.

### Acceptance criteria

- [x] Given the Solar Event Provider runs on macOS with an IANA zone configured, when events for a date are requested, then it returns them instead of throwing.
- [x] Given the full suite runs on macOS, when the tests run, then all of them pass.

---

## Gate image publishing on format, tests and coverage

**GitHub issue**: #478

**Blocked by**: #476

**User stories**: 1, 2, 3

### What to build

Add a `Format_and_Test` job to the ARM64 workflow that installs the SDK from global.json,
checks formatting and runs the tests with coverage, each as a named step; make the image job
need it. Swap coverlet.collector for coverlet.msbuild with a 68% line floor in the test
project, run the `pre-push` hook's tests with coverage, delete `check_coverage.sh`, and update
the README hooks table and ADR 0005's "Left open" note.

### Acceptance criteria

- [x] Given a push with clean formatting, passing tests and coverage at or above the floor, when CI runs, then Format_and_Test passes, reports line coverage, and the image publishes.
- [x] Given a push with a formatting violation, when CI runs, then the format step fails and the image job is skipped.
- [x] Given line coverage below the floor, when the tests run with coverage, then the run fails and names the threshold.

---
