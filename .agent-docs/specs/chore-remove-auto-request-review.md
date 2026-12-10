# Remove the auto-request-review workflow superseded by CODEOWNERS

## Problem Statement

Every pull request starts an `Auto Request Review` run that fails with `startup_failure`
before any job runs. GitHub now restricts `pull_request_target` on public repositories by
default; the run page says "To allow the event trigger, configure an Actions policy". The
failures are noise on every PR, from the earliest run checked (2026-12-09) onwards.

The workflow's only job is to request `mholubinka1` as reviewer, which CODEOWNERS already
does. On Dependabot PRs #468, #469 and #471, the CODEOWNERS request was logged about 11 s
before the workflow's own `pull_request` run made the same request. On the maintainer's own
PRs neither requests anyone, as an author cannot review their own PR.

## Solution

Delete the workflow and its reviewer config. Review requests rely on CODEOWNERS and the
"Require Code Owner Review" ruleset alone, as the earlier hardening spec
(`hotfix-harden-ci-arm64-fork-pr-exposure`) planned once CODEOWNERS was confirmed working
on a real PR.

## User Stories

1. As the maintainer, I want PRs to start no failing `Auto Request Review` runs, so that a
   PR's checks show only real results.
2. As the maintainer, I want to stay requested as reviewer on every Dependabot PR, so that
   dependency updates don't go unnoticed.
3. As the maintainer, I want CODEOWNERS and the Code Owner ruleset left as they are, so that
   review requirements on `master` don't change.

## Implementation Decisions

- Delete the **Auto Request Review workflow** (`necojackarc/auto-request-review@v0.13.0`,
  triggered on `pull_request` and `pull_request_target`) and its **reviewer config**, which
  names only default reviewer `mholubinka1`. Nothing else references either.
- Keep **CODEOWNERS** (`* @mholubinka1`) and the **Require Code Owner Review** ruleset
  unchanged; together they request the code owner on every PR.
- Rejected: dropping only the `pull_request_target` trigger. That stops the failures but
  keeps a duplicate request through a third-party action that has `pull-requests: write`
  and targets deprecated Node 20.
- Rejected: an Actions policy allowing `pull_request_target`. That loosens a security
  default GitHub added on purpose, for a request CODEOWNERS already makes.
- The hardening spec's deferred follow-up is marked done.
- No ADR: a deletion is easy to reverse, and this spec and the hardening spec record why.

## Testing Decisions

- There is no code to test. Behaviour is verified on GitHub, the one seam:
  - after merge, the next PR starts no `Auto Request Review` run (`gh run list --branch
    <its branch>`). This PR itself still starts one: `pull_request_target` runs the
    workflow file from the base branch, which keeps it until merge;
  - after merge, the next Dependabot PR's timeline shows `review_requested` for
    `mholubinka1`, with no `Auto Request Review` run.
- No automated guard against the workflow returning: the user judged it not worth the
  upkeep.
- Prior art: the hardening spec verified CODEOWNERS and the ruleset the same way, through
  real PRs.

## Out of Scope

- Adding tests and format checks to CI (the next, separate change).
- Changing CODEOWNERS, rulesets or Copilot review settings.

## Further Notes

`master` requires no status checks, so removing the workflow cannot block merges.
