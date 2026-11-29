#!/usr/bin/env bash
# Runs the stories of one epic without a human, one story per pull request:
#
#   bmad-build-auto (plan, implement, review, commit)
#   -> pre-PR gate (/security-review, every check, Android automation tests)
#   -> push + PR -> CI (up to MAX_CI_FIXES fix sessions) -> squash merge
#   -> CI on main -> next story
#
# Every AI step is a fresh `claude -p` session, limited by
# tool/automation/claude-settings.json. Claude never pushes, opens or merges
# PRs, or switches branches: this script does, and it checks after every
# session that the branch and the remote `main` are unchanged.
#
# The script stops (exit 2) and leaves the branch as it is when a story is
# blocked, a gate fails, CI fails MAX_CI_FIXES times in a row, the PR
# conflicts with main, or main goes red after a merge. Fix the cause, commit
# on the story branch, and run the script again: it resumes from the branch,
# the spec status and the open PR.
#
# Usage (Git Bash, from anywhere in the repo):
#   tool/automation/run_epic.sh <epic-number> [--max-stories N] [--dry-run]
#
# Environment:
#   ANDROID_DEVICE      device id for the automation tests (default: first
#                       device listed by `adb devices`)
#   MAX_CI_FIXES        CI fix sessions per story (default 3)
#   MAX_TURNS           turn limit per claude session (default 300)
#   MAX_BUDGET_USD      cost limit per claude session (default: none)
#   PERMISSION_MODE     claude permission mode (default bypassPermissions;
#                       the deny rules in claude-settings.json still apply)
#   CLAUDE_MODEL        model for every session (default: the CLI default)

set -euo pipefail

# Bash reads a script while it runs, and this one switches branches. Run from
# a copy so a checkout can never change the code being executed.
if [ -z "${RUN_EPIC_COPY:-}" ]; then
  copy=$(mktemp "${TMPDIR:-/tmp}/run_epic.XXXXXX")
  cp "$0" "$copy"
  RUN_EPIC_COPY=1 exec bash "$copy" "$@"
fi
EMULATOR_PID=""
trap 'stop_emulator; rm -f "$0" 2>/dev/null || true' EXIT

usage() {
  awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"
  exit 1
}

EPIC=""
MAX_STORIES=0
DRY_RUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --max-stories) MAX_STORIES=$2; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    [0-9]*) EPIC=$1; shift ;;
    *) usage ;;
  esac
done
[ -n "$EPIC" ] || usage

MAX_CI_FIXES=${MAX_CI_FIXES:-3}
MAX_TURNS=${MAX_TURNS:-300}
PERMISSION_MODE=${PERMISSION_MODE:-bypassPermissions}

ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"

STATUS_FILE=_bmad-output/implementation-artifacts/sprint-status.yaml
SPEC_DIR=_bmad-output/implementation-artifacts
SETTINGS=tool/automation/claude-settings.json
LOG_DIR=build/automation/epic-$EPIC-$(date +%Y%m%d-%H%M%S)
mkdir -p "$LOG_DIR"
RUN_LOG=$LOG_DIR/run.log

EXTRA_CLAUDE_ARGS=()
[ -n "${MAX_BUDGET_USD:-}" ] && EXTRA_CLAUDE_ARGS+=(--max-budget-usd "$MAX_BUDGET_USD")
[ -n "${CLAUDE_MODEL:-}" ] && EXTRA_CLAUDE_ARGS+=(--model "$CLAUDE_MODEL")

# State of the story in progress.
KEY=""
NUM=""
LABEL=""
BRANCH=""
SPEC=""
PR=""
CLAUDE_RESULT=""
FAILED_RUNS=""

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$RUN_LOG"; }

stop() {
  log "STOP: $*"
  log "Logs: $LOG_DIR"
  exit 2
}

# ---------------------------------------------------------------- checks

require_tools() {
  local tool
  for tool in git gh claude jq flutter adb npx java curl; do
    command -v "$tool" >/dev/null || stop "'$tool' is not on PATH"
  done
  gh auth status >/dev/null 2>&1 || stop "gh is not logged in (run: gh auth login)"
}

require_clean_tree() {
  [ -z "$(git status --porcelain)" ] || stop "working tree is not clean on $(git branch --show-current)"
}

android_device() {
  if [ -n "${ANDROID_DEVICE:-}" ]; then
    echo "$ANDROID_DEVICE"
  else
    adb devices | awk '{ sub(/\r$/, "") } NR > 1 && $2 == "device" { print $1; exit }'
  fi
}

# Every remote branch head except ci-media, which CI itself updates.
remote_heads() { git ls-remote --heads origin | grep -v 'refs/heads/ci-media$' | sort; }

# Tripwire: a session must not change branch or push to any remote branch.
guard_after_session() {
  local heads_before=$1
  local branch
  branch=$(git branch --show-current)
  [ "$branch" = "$BRANCH" ] || stop "a claude session switched the branch to '$branch' (expected $BRANCH)"
  [ "$(remote_heads)" = "$heads_before" ] || stop "a remote branch changed during a claude session; check origin now"
}

# ---------------------------------------------------------- sprint status

# Prints "<key> <status>" for the first story of the epic that is not done.
next_story() {
  awk -v epic="$EPIC" '
    /^development_status:/ { ds = 1; next }
    ds && $0 ~ ("^  " epic "-[0-9]+[a-z]*-") {
      key = $1; sub(/:$/, "", key)
      if ($2 != "done") { print key, $2; exit }
    }
  ' "$STATUS_FILE"
}

set_status() {
  local key=$1 value=$2
  sed -i "s/^  ${key}: .*/  ${key}: ${value}/" "$STATUS_FILE"
  sed -i "s/^last_updated: .*/last_updated: $(date '+%m-%d-%Y %H:%M')/" "$STATUS_FILE"
}

# ------------------------------------------------------------------ specs

find_spec() { ls -t "$SPEC_DIR"/spec-"$NUM"-*.md 2>/dev/null | head -1 || true; }

# Reads one field from a spec's YAML frontmatter, without quotes.
spec_field() {
  awk -v field="$2" '
    NR == 1 && /^---/ { fm = 1; next }
    fm && /^---/ { exit }
    fm && $1 == field ":" {
      sub("^[^:]*:[ ]*", ""); gsub(/^["\047]|["\047][ ]*$/, ""); print; exit
    }
  ' "$1"
}

# ----------------------------------------------------------------- claude

run_claude() {
  local name=$1 prompt=$2
  shift 2
  local out=$LOG_DIR/$NUM-$name.json
  local heads_before rc=0 cost
  heads_before=$(remote_heads)
  log "claude [$name] started (log: $out)"
  # MSYS_NO_PATHCONV stops Git Bash from turning "/skill" into a Windows path.
  MSYS_NO_PATHCONV=1 claude -p "$prompt" \
    --settings "$SETTINGS" \
    --permission-mode "$PERMISSION_MODE" \
    --max-turns "$MAX_TURNS" \
    --output-format json \
    "${EXTRA_CLAUDE_ARGS[@]}" "$@" >"$out" 2>"$out.err" || rc=$?
  guard_after_session "$heads_before"
  CLAUDE_RESULT=$(jq -r '.result // ""' "$out" 2>/dev/null || true)
  cost=$(jq -r '.total_cost_usd // empty' "$out" 2>/dev/null || true)
  log "claude [$name] finished: exit=$rc cost=\$${cost:-?}"
  [ "$rc" -eq 0 ] || stop "claude [$name] failed (exit $rc); see $out.err"
}

# The verdict is the last non-empty line of the session's reply.
last_line() { printf '%s\n' "$CLAUDE_RESULT" | sed '/^[[:space:]]*$/d' | tail -1 | tr -d '\r'; }

UNATTENDED_RULES="This is an unattended run: no human will answer questions, so never wait for input.
Follow AGENTS.md. Never push, never open, edit or merge pull requests, never switch branches.
If the work needs anything from the AGENTS.md 'Ask Vuong' list or a manual step outside the repo
(creating cloud or Firebase projects, consoles, secrets, billing, store uploads), stop and report it."

# ------------------------------------------------------------------ steps

checkout_story_branch() {
  if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git switch "$BRANCH"
  elif git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git switch --track "origin/$BRANCH"
  else
    git switch -c "$BRANCH" main
  fi
  log "branch: $BRANCH"
}

build_story() {
  local status=""
  SPEC=$(find_spec)
  [ -n "$SPEC" ] && status=$(spec_field "$SPEC" status)

  case "$status" in
    done)
      log "spec already done: $SPEC"
      ;;
    blocked)
      stop "spec is blocked: $SPEC (unblock it, set status ready-for-dev, commit, rerun)"
      ;;
    "")
      run_claude build "/bmad-build-auto Story $LABEL of epic $EPIC, as written in _bmad-output/planning-artifacts/epics.md (sprint-status key: $KEY). Lead the spec slug with '$NUM-'.

$UNATTENDED_RULES In that case HALT with status blocked and name the manual step as the blocking condition."
      ;;
    *)
      run_claude build "/bmad-build-auto $SPEC

$UNATTENDED_RULES In that case HALT with status blocked and name the manual step as the blocking condition."
      ;;
  esac

  SPEC=$(find_spec)
  [ -n "$SPEC" ] || stop "bmad-build-auto left no spec for story $LABEL; see $LOG_DIR/$NUM-build.json and any bmad-build-auto-result-*.md in $SPEC_DIR"
  status=$(spec_field "$SPEC" status)
  if [ "$status" != done ]; then
    stop "story $LABEL ended with status '$status': $(grep -m1 -i 'blocking condition' "$SPEC" || echo "see $SPEC")"
  fi

  # One follow-up review pass when build-auto asks for it.
  if [ "$(spec_field "$SPEC" followup_review_recommended)" = true ]; then
    run_claude review-followup "/bmad-build-auto $SPEC

$UNATTENDED_RULES"
    status=$(spec_field "$SPEC" status)
    [ "$status" = done ] || stop "follow-up review of $LABEL ended with status '$status'; see $SPEC"
    [ "$(spec_field "$SPEC" followup_review_recommended)" = true ] &&
      log "WARNING: a second follow-up review is still recommended for $LABEL; going on"
  fi
  require_clean_tree
}

# The automation tests always run against the Firebase Emulator Suite
# (project demo-ourmoney, never a real project). This script starts it, so
# the claude sessions never need to run firebase-tools themselves.
FIREBASE_TOOLS_VERSION=15.37.0

EMULATOR_PORTS="8080 9099 9199" # Firestore, Auth, Storage

port_answers() { curl -s -o /dev/null "http://127.0.0.1:$1"; }

start_emulator() {
  [ -f firebase.json ] || return 0
  local port
  for port in $EMULATOR_PORTS; do
    ! port_answers "$port" ||
      stop "port $port is already in use (a leftover Firebase Emulator?); stop it and rerun"
  done
  log "starting the Firebase Emulator Suite (demo-ourmoney)"
  npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" emulators:start --project demo-ourmoney >>"$LOG_DIR/$NUM-emulator.log" 2>&1 &
  EMULATOR_PID=$!
  local waited=0 ready
  while :; do
    ready=true
    for port in $EMULATOR_PORTS; do
      port_answers "$port" || ready=false
    done
    [ "$ready" = true ] && break
    sleep 2
    waited=$((waited + 2))
    kill -0 "$EMULATOR_PID" 2>/dev/null ||
      stop "the Firebase Emulator exited; see $LOG_DIR/$NUM-emulator.log"
    [ "$waited" -lt 180 ] ||
      stop "the Firebase Emulator did not start in 180 s; see $LOG_DIR/$NUM-emulator.log"
  done
}

# Stops the whole process tree: under Git Bash, killing the npx PID alone
# leaves the Java emulators running and holding the ports.
stop_emulator() {
  [ -n "$EMULATOR_PID" ] || return 0
  if [ -f "/proc/$EMULATOR_PID/winpid" ]; then
    taskkill //T //F //PID "$(cat "/proc/$EMULATOR_PID/winpid")" >/dev/null 2>&1 || true
  else
    pkill -P "$EMULATOR_PID" 2>/dev/null || true
    kill "$EMULATOR_PID" 2>/dev/null || true
  fi
  wait "$EMULATOR_PID" 2>/dev/null || true
  EMULATOR_PID=""
}

pre_pr_gate() {
  local device body=$LOG_DIR/$NUM-pr-body.md report=$LOG_DIR/$NUM-security-review.md
  device=$(android_device)
  [ -n "$device" ] || stop "no Android emulator or device connected (start one, or set ANDROID_DEVICE)"

  # /security-review ends the session with its report, so it gets a session
  # of its own; the gate session then reads the report and fixes findings.
  run_claude security "/security-review"
  printf '%s\n' "$CLAUDE_RESULT" >"$report"
  [ -s "$report" ] || stop "the security review wrote no report to $report"
  require_clean_tree

  start_emulator

  run_claude gate "You are the pre-PR gate for branch $BRANCH (story $LABEL, spec $SPEC). Base: main.
Do these in order:
Do all the steps in this one session; do not stop after any of them.
1. Read the security review of this branch against main in $report (already done; do not run /security-review).
   Fix every high or medium finding it lists and commit the fix.
2. Run every check from AGENTS.md 'Running and verifying' that CI runs (format, analyze, imports, flutter test),
   plus the automation tests on the connected Android device: flutter test integration_test --flavor dev -d $device
   (this script already runs the Firebase Emulator Suite for them; never start or stop it yourself).
   Fix failures and commit. Never weaken, skip or delete tests or checks to make them pass.
3. Delete temp files and scratch output with no lasting value. Never delete tracked files that this story did not add.
4. Leave the working tree clean: every change committed (English, Conventional Commits).
5. Write the pull request text to $body: line 1 is the title (Conventional Commits, English, at most 70 characters,
   ending with '(Story $LABEL)'), line 2 is empty, then the body in English: what changed and why, the test evidence
   (commands and results, including the Android run), the security review result, and any deferred items.
   End the body with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)

$UNATTENDED_RULES
The last line of your reply must be exactly 'GATE: PASS' or 'GATE: FAIL <reason>'."

  stop_emulator
  case "$(last_line)" in
    "GATE: PASS") ;;
    *) stop "pre-PR gate for $LABEL did not pass: $(last_line)" ;;
  esac
  require_clean_tree
  [ -s "$body" ] || stop "the gate wrote no PR text to $body"
}

open_pr() {
  local body=$LOG_DIR/$NUM-pr-body.md title
  set_status "$KEY" done
  grep -q "^  epic-$EPIC: backlog" "$STATUS_FILE" && set_status "epic-$EPIC" in-progress
  git add "$STATUS_FILE"
  git diff --cached --quiet || git commit -q -m "chore(sprint): mark story $LABEL done"

  title=$(head -1 "$body" | tr -d '\r')
  tail -n +3 "$body" >"$body.tail"
  git push -q -u origin "$BRANCH"
  gh pr create --base main --head "$BRANCH" --title "$title" --body-file "$body.tail" >>"$RUN_LOG"
  PR=$(gh pr view "$BRANCH" --json number --jq .number)
  log "PR #$PR opened: $title"
}

# True when the diff range ("a...b" or "a b") touches only paths CI ignores.
only_docs_changed() {
  # shellcheck disable=SC2086 # the range may be two words on purpose
  [ -z "$(git diff --name-only $1 | grep -v -E '^(docs/|_bmad-output/)|\.md$' || true)" ]
}

# Waits for every CI run of a commit. Returns 1 and sets FAILED_RUNS on failure.
# $2 is the diff range that decides whether "no CI run" is expected.
wait_ci() {
  local sha=$1 range=$2 ids="" i id
  for i in $(seq 1 20); do
    ids=$(gh run list --commit "$sha" --json databaseId --jq '.[].databaseId')
    [ -n "$ids" ] && break
    sleep 15
  done
  if [ -z "$ids" ]; then
    only_docs_changed "$range" && { log "no CI run for ${sha:0:7} (docs-only change)"; return 0; }
    stop "no CI run started for ${sha:0:7} after 5 minutes"
  fi
  FAILED_RUNS=""
  for id in $ids; do
    log "waiting for CI run $id (${sha:0:7})"
    run_passed "$id" || FAILED_RUNS="$FAILED_RUNS $id"
  done
  [ -z "$FAILED_RUNS" ]
}

# Waits for one run and reads its real result. `gh run watch` can exit early on
# a network or API error while the run is still going, so its exit code alone
# is not trusted: the run's status is checked and the watch resumed until done.
run_passed() {
  local id=$1 tries=0 state=""
  while [ "$tries" -lt 20 ]; do
    gh run watch "$id" --interval 30 >/dev/null 2>&1 || true
    state=$(gh run view "$id" --json status,conclusion --jq '.status + " " + .conclusion' 2>/dev/null) || state=""
    case "$state" in
      "completed success" | "completed skipped" | "completed neutral") return 0 ;;
      completed*) return 1 ;;
    esac
    tries=$((tries + 1))
    log "CI run $id not finished yet (${state:-status unknown}); watching again"
    sleep 30
  done
  log "CI run $id: gave up after $tries watch attempts"
  return 1
}

ci_with_fixes() {
  local attempt=0 head
  while :; do
    head=$(git rev-parse HEAD)
    if wait_ci "$head" "origin/main...HEAD"; then
      log "CI passed for PR #$PR"
      return 0
    fi
    attempt=$((attempt + 1))
    [ "$attempt" -le "$MAX_CI_FIXES" ] || stop "CI still failing on PR #$PR after $MAX_CI_FIXES fixes (runs:$FAILED_RUNS)"
    [ "$(gh pr view "$PR" --json mergeable --jq .mergeable)" != CONFLICTING ] || stop "PR #$PR conflicts with main"

    log "CI failed (runs:$FAILED_RUNS); fix attempt $attempt/$MAX_CI_FIXES"
    run_claude "ci-fix-$attempt" "CI failed on pull request #$PR (branch $BRANCH, story $LABEL, spec $SPEC).
Failed run ids:$FAILED_RUNS. Read the failures with 'gh run view <id> --log-failed' (and 'gh pr checks $PR').
Find the root cause, fix it, rerun the matching checks locally until they pass, and commit (English, Conventional Commits).
Never weaken, skip or delete tests or checks. Use --update-goldens only when the failure is an intended UI change of this story.

$UNATTENDED_RULES
The last line of your reply must be exactly 'FIX: DONE' or 'FIX: FAIL <reason>'."

    case "$(last_line)" in
      "FIX: DONE") ;;
      *) stop "CI fix for PR #$PR gave up: $(last_line)" ;;
    esac
    require_clean_tree
    [ "$(git rev-parse HEAD)" != "$head" ] || stop "CI fix session made no commit for PR #$PR"
    git push -q origin "$BRANCH"
  done
}

merge_pr() {
  local state="" i sha
  for i in 1 2 3 4 5 6; do
    state=$(gh pr view "$PR" --json mergeable --jq .mergeable)
    [ "$state" != UNKNOWN ] && break
    sleep 10
  done
  [ "$state" = MERGEABLE ] || stop "PR #$PR is not mergeable (state: $state)"

  # Merge only the commit CI checked.
  gh pr merge "$PR" --squash --delete-branch --match-head-commit "$(git rev-parse HEAD)" \
    >>"$RUN_LOG" 2>&1 || stop "merging PR #$PR failed (or its head moved after CI)"
  log "PR #$PR merged"
  git switch -q main
  git pull -q --ff-only
  git branch -D "$BRANCH" >/dev/null 2>&1 || true

  sha=$(gh pr view "$PR" --json mergeCommit --jq .mergeCommit.oid)
  wait_ci "$sha" "$sha^ $sha" || stop "CI failed on main after merging PR #$PR (runs:$FAILED_RUNS); main is red"
  log "CI passed on main (${sha:0:7})"
}

# ------------------------------------------------------------------- main

require_tools
log "epic $EPIC: unattended run, logs in $LOG_DIR"

done_count=0
while :; do
  if [ "$DRY_RUN" = 0 ]; then
    require_clean_tree
    git switch -q main
    git pull -q --ff-only
  fi

  KEY=""
  STATUS=""
  read -r KEY STATUS < <(next_story) || true
  if [ -z "${KEY:-}" ]; then
    log "epic $EPIC: every story is done. Next: run bmad-retrospective."
    break
  fi
  NUM=$(printf '%s' "$KEY" | grep -o -E '^[0-9]+-[0-9]+[a-z]*')
  LABEL=${NUM/-/.}
  BRANCH=auto/story-$NUM
  log "next story: $LABEL ($STATUS) -> $BRANCH"

  if [ "$DRY_RUN" = 1 ]; then
    log "dry run: Android device '$(android_device)'; stopping before any change"
    exit 0
  fi
  [ "$STATUS" != review ] || stop "story $LABEL is 'review' on main: finish its PR by hand and mark it done"

  PR=$(gh pr list --head "$BRANCH" --state open --json number --jq '.[0].number // empty')
  if [ -n "$PR" ]; then
    log "resuming open PR #$PR"
    checkout_story_branch
    git pull -q --ff-only
  else
    checkout_story_branch
    build_story
    pre_pr_gate
    open_pr
  fi
  ci_with_fixes
  merge_pr

  done_count=$((done_count + 1))
  if [ "$MAX_STORIES" -gt 0 ] && [ "$done_count" -ge "$MAX_STORIES" ]; then
    log "reached --max-stories $MAX_STORIES"
    break
  fi
done
log "finished: $done_count story(ies) merged"
