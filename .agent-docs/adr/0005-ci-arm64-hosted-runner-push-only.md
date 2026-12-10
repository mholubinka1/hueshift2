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

## Going back to the Pi

This is not a one-line change. It means:

- registering a new self-hosted runner (pi-desktop `docker/README.md` section 5.1);
- setting `runs-on` back;
- installing `gh` and `jq` on the Pi for the step that waits for older master runs;
- `docker buildx` with the `docker-container` driver for the registry cache, or dropping the
  cache flags, since a single runner keeps local layers anyway.
