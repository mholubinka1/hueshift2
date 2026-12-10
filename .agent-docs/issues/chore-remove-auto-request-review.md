> PR #475 ready to merge. The acceptance criteria are checked on GitHub after merge.

# Issues: chore-remove-auto-request-review

## Remove the auto-request-review workflow

**GitHub issue**: #474

**Blocked by**: None

**User stories**: 1, 2, 3

### What to build

Delete the Auto Request Review workflow and its reviewer config. Every PR starts a
`pull_request_target` run of it that GitHub now refuses (`startup_failure`), and its only
job, requesting `mholubinka1` as reviewer, is already done by CODEOWNERS and the Require
Code Owner Review ruleset. Mark the hardening spec's deferred follow-up as done.

### Acceptance criteria

- [ ] Given the change is merged, when the next PR is opened, then no Auto Request Review run starts for it.
- [ ] Given the change is merged, when Dependabot next opens a PR, then its timeline shows mholubinka1 requested as reviewer, with no Auto Request Review run.
- [ ] Given the change is merged, when CODEOWNERS and the rulesets on master are inspected, then they are unchanged.

---
