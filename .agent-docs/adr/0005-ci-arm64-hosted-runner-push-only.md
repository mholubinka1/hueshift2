# ARM64 CI runs on GitHub-hosted ARM, still push-only

Supersedes [ADR-0003](0003-ci-arm64-push-only-trigger.md).

`ci-arm64.yml` ran on `hueshift-runner`, the last self-hosted runner on the Pi. It now runs
on `ubuntu-24.04-arm`, which builds the same native `linux/arm64` image the Pi runs. The job
name `ARM64_Image_Build_and_Push` is unchanged. `mholubinka1/bromley-bin-reminder` made the
same move first (its spec `.agent-docs/specs/chore/hosted-arm-runner.md`).

The trigger stays `push` on all branches, with no `pull_request`. ADR-0003 chose push-only to
keep fork code off the self-hosted runner. That reason no longer applies, because no
workflow runs on the Pi now. Push-only is kept for another reason: every PR here comes from a
branch in this repo, so adding `pull_request` would build every PR twice. The move also
stops Dependabot branch code running on the Pi, since Dependabot branches push and so build
too.

Hosted runners start with an empty layer cache. The build uses a registry cache at
`<image>:buildcache` (`mode=max`) through a `docker-container` builder from
`docker/setup-buildx-action`. The `type=gha` cache was rejected: the build is a plain command
inside `nick-fields/retry`, which doesn't get the cache tokens. Watchtower follows `:latest`
only, so it ignores `:buildcache`. The retry step's timeout went from 5 to 15 minutes to
allow for a build with an empty cache. The `Docker info` debug step was dropped: on a fresh
hosted runner it shows nothing useful.

## Manual runs

`workflow_dispatch` (no inputs) republishes without a code change, e.g. to pick up a patched
base image. A manual run builds with `--no-cache`, so it is a real rebuild rather than a
replay of cached layers; it still writes a fresh cache. On master it publishes `:latest`
after the same wait as a push. On any other branch it pushes `:dev`, which nothing deploys,
so it can prove a build without a throwaway commit.

## Publishing `:latest` in merge order

The Pi runner ran one job at a time, so master builds published in order. Hosted runners run
them in parallel, and an older, slower run could leave `:latest` on an older image.

- Concurrency is keyed on `run_id` for master and on the ref for other branches. Each master
  run has a group of its own and is never cancelled or held pending; superseded branch runs
  are cancelled. A single shared group with `cancel-in-progress: false` was rejected because
  GitHub keeps only one pending run per group, so the middle of three quick merges would be
  dropped. Keying on the commit SHA was rejected for the same reason: a push and two manual
  runs of one commit would drop the middle one.
- Before pushing, a master run waits until every older master run of the workflow has
  finished (`.github/scripts/wait-for-older-master-runs.sh`), polling the Actions API every
  20 s. It counts runs of every event, since manual runs publish too. It fails closed: a
  failed or empty API answer counts as "not clear yet", and after 30 minutes it exits 1
  naming the blocking runs, so nothing is pushed. The job needs `actions: read` for this.
- The script is tested by `.github/scripts/tests/wait-for-older-master-runs.test.sh`, which
  runs it against a fake `gh`. The `pre-push` hook runs it; CI does not, as it only builds.

Known limits:

1. Re-running a superseded master run still overwrites `:latest` with its older image,
   because the older runs it waits for have all finished by then.
2. Only the newest 100 master runs are checked.
3. All branches share `:dev`, so parallel branch builds can overwrite each other's push.
   Accepted, because nothing deploys `:dev`.
4. The 30 minute limit is shorter than an older run's worst case (its own wait plus three
   15 minute build attempts). A newer run that gives up pushes nothing; the next commit or a
   manual run publishes it.

## Rollout (2026-12-10)

- PR #472 merged. The merge run and a manual `master` run both built on `ubuntu-24.04-arm`,
  the wait step reported clear, and `:latest` was published as `arm64`. A cold build takes
  about a minute; a cached one, a few seconds.
- The Pi was updated to `:latest` (`sha256:40f6e836…`) at once rather than waiting for
  Watchtower, and ran cleanly through the 18:00 sunset transition.
- `hueshift-runner` was then unregistered and removed from the Pi, leaving no self-hosted
  runners there. That freed its service (~130 MiB RAM) and 1.5 GB of disk; the Pi's
  available memory went from 1,337 MB to 1,664 MB.

Left open: line coverage is below `agent.md`'s 80% minimum.

Since closed: CI checks formatting and runs the tests with a 68% line-coverage floor before
publishing (spec `chore-port-dotnet-11-gate-ci-publishing`), and `auto_request_review.yml`,
which failed to start on every `pull_request_target` run, was removed because CODEOWNERS
already requests reviews (spec `chore-remove-auto-request-review`).

## Going back to the Pi

This is not a one-line change. It means:

- registering a new self-hosted runner (pi-desktop `docker/README.md` section 5.1);
- setting `runs-on` back;
- installing `gh` and `jq` on the Pi for the step that waits for older master runs;
- `docker buildx` with the `docker-container` driver for the registry cache, or dropping the
  cache flags, since a single runner keeps local layers anyway.
