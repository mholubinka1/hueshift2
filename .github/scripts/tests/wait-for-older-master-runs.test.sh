#!/usr/bin/env bash
# Tests wait-for-older-master-runs.sh against a fake `gh` that replays scripted answers.
# Run: .github/scripts/tests/wait-for-older-master-runs.test.sh  (needs bash and jq)
set -uo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/wait-for-older-master-runs.sh"
own_run_id=500
failures=0

# Each answer is one gh call's output; the word FAIL makes that call exit 1. The last
# answer repeats once the list runs out.
run_with_answers() {
  local work answer index=0
  work="$(mktemp -d)"
  mkdir "$work/bin" "$work/answers"
  for answer in "$@"; do
    printf '%s' "$answer" > "$work/answers/$index"
    index=$((index + 1))
  done
  cat > "$work/bin/gh" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >> "$FAKE_DIR/calls"
count=$(wc -l < "$FAKE_DIR/calls" | tr -d ' ')
last=$(( $(ls "$FAKE_DIR/answers" | wc -l) - 1 ))
index=$(( count - 1 < last ? count - 1 : last ))
answer="$(cat "$FAKE_DIR/answers/$index")"
[[ "$answer" == FAIL ]] && { echo "gh: HTTP 502" >&2; exit 1; }
printf '%s' "$answer"
FAKE
  chmod +x "$work/bin/gh"

  output="$(PATH="$work/bin:$PATH" FAKE_DIR="$work" GITHUB_REPOSITORY=owner/repo \
    GITHUB_RUN_ID="$own_run_id" POLL_SECONDS=0.1 LIMIT_SECONDS="${LIMIT_SECONDS:-5}" \
    "$script" 2>&1)"
  status=$?
  calls="$(cat "$work/calls" 2>/dev/null)"
  call_count=$(printf '%s\n' "$calls" | grep -c .)
  rm -rf "$work"
}

runs() {
  local entries="" pair
  for pair in "$@"; do
    entries+="${entries:+,}{\"id\":${pair%%:*},\"status\":\"${pair#*:}\"}"
  done
  printf '{"workflow_runs":[%s]}' "$entries"
}

check() {
  local name="$1" condition="$2"
  if eval "$condition"; then
    echo "ok   - $name"
  else
    echo "FAIL - $name ($condition; status=$status calls=$call_count)"
    printf '%s\n' "$output" | sed 's/^/       /'
    failures=$((failures + 1))
  fi
}

run_with_answers "$(runs 500:in_progress)"
check "clear at once when no older run is unfinished" '[[ $status -eq 0 && $call_count -eq 1 ]]'
check "reports clear" '[[ $output == *"clear to push"* ]]'
check "asks for master runs of ci-arm64.yml" \
  '[[ $calls == *"repos/owner/repo/actions/workflows/ci-arm64.yml/runs?branch=master&per_page=100"* ]]'

run_with_answers "$(runs 499:in_progress 500:in_progress)" "$(runs 499:completed 500:in_progress)"
check "waits for an older run, then clears once it finishes" '[[ $status -eq 0 && $call_count -eq 2 ]]'
check "names the run it waits for" '[[ $output == *"older master runs: 499"* ]]'

run_with_answers "$(runs 498:completed 500:in_progress 501:queued 502:in_progress)"
check "ignores completed runs and newer runs" '[[ $status -eq 0 && $call_count -eq 1 ]]'

run_with_answers FAIL "$(runs 500:in_progress)"
check "retries after a failed gh call" '[[ $status -eq 0 && $call_count -eq 2 ]]'

run_with_answers "" "$(runs 500:in_progress)"
check "treats an empty answer as not clear and retries" '[[ $status -eq 0 && $call_count -eq 2 ]]'

run_with_answers '{"message":"Not Found"}' "$(runs 500:in_progress)"
check "treats an answer with no run list as not clear" '[[ $status -eq 0 && $call_count -eq 2 ]]'

LIMIT_SECONDS=1 run_with_answers "$(runs 497:queued 499:in_progress 500:in_progress)"
check "fails after the limit while older runs are unfinished" '[[ $status -eq 1 ]]'
check "the error names the blocking runs" \
  '[[ $output == *"::error::Not pushing: still waiting after 1s for older master runs: 497 499"* ]]'

LIMIT_SECONDS=1 run_with_answers FAIL
check "fails closed after the limit when every check fails" \
  '[[ $status -eq 1 && $output == *"::error::"*"the last check did not succeed"* ]]'

if (( failures > 0 )); then
  echo "$failures check(s) failed"
  exit 1
fi
echo "All checks passed"
