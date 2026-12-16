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
# session that the branch is unchanged and no remote branch moved except
# main and the auto/* branches of other runs (guard_after_session).
#
# The script stops (exit 2) and leaves the branch as it is when a story is
# blocked, a gate fails, CI fails MAX_CI_FIXES times in a row, a merge-fix
# session cannot resolve a conflict with main, or main goes red after a
# merge. Fix the cause, commit on the story branch, and run the script again:
# it resumes from the branch, the spec status and the open PR.
#
# --batch runs the whole epic on one branch (auto/epic-<n>) and one PR:
#
#   for each story: bmad-build-auto -> quick checks (local_ci.sh quick:
#   format, analyze, imports, the flutter tests related to the story's
#   changes, Functions and Rules tests when the backend changed; up to
#   MAX_CI_FIXES fix sessions) -> mark done, commit, push the branch (backup).
#   A story's build session runs only the tests of what it changed: no full
#   suites, no Android automation tests, no Linux goldens (BATCH_BUILD_RULES).
#   There is no follow-up review session per story: the epic review below
#   is the only review pass.
#   then once: the quick checks with every flutter test (QUICK_FULL=1, plus
#   the Functions and Rules tests when the epic changed the backend; same
#   fix sessions) -> /security-review -> /bmad-code-review of the epic diff, fixing
#   findings -> /bmad-qa-generate-e2e-tests with screenshots, the Linux
#   goldens and the web automation tests (headless Chrome, as CI runs them;
#   the Android run only with --android-qa) -> merge origin/main in (a
#   merge-fix session resolves conflicts, then the quick checks run again)
#   -> one PR for the epic -> CI on GitHub (up to MAX_CI_FIXES fix sessions;
#   main merged in again whenever the PR conflicts) -> squash merge -> CI on
#   main (its CD deploys the dev web) -> Firebase deploy of Rules, indexes and
#   Functions to dev (one lane at a time, under a lock in
#   ../automation/locks next to the worktrees).
#   With LOCAL_CI=1 the PR is checked locally instead. It resumes from
#   the branch, the sprint status on it, the "chore(epic-<n>): ... done"
#   marker commits and an open PR.
#
# Usage (Git Bash, from anywhere in the repo):
#   tool/automation/run_epic.sh <epic-number> [--batch] [--android-qa] [--max-stories N] [--through STORY] [--dry-run]
#
# --android-qa (with --batch) also runs every automation test on the Android
# device in the epic QA step. Without it the QA step runs them on web only.
# Use it every few epics and before each Play release (the Android tests are
# run in one go then, not per epic).
#
# --through STORY (e.g. 5.5) ends the epic at that story: later stories are
# left as they are, and in --batch the review, QA and PR cover only the
# stories up to it. Use it when a last story waits on manual steps.
#
# Environment:
#   ANDROID_DEVICE      device id for the automation tests (default: first
#                       device listed by `adb devices`); not needed in
#                       --batch without --android-qa
#   MAX_CI_FIXES        CI fix sessions per story (default 3)
#   MAX_TURNS           turn limit per claude session (default 300)
#   MAX_BUDGET_USD      cost limit per claude session (default: none)
#   PERMISSION_MODE     claude permission mode (default bypassPermissions;
#                       the deny rules in claude-settings.json still apply)
#   CLAUDE_MODEL        model for every session (default: the CLI default)
#   LOCAL_CI            1 = GitHub Actions cannot run: check each PR with
#                       tool/automation/local_ci.sh (results and GIF posted on
#                       the PR), merge on a local pass, then deploy main to
#                       dev with `local_ci.sh deploy-dev` instead of waiting
#                       for CI on main
#   LANE                0 (default) or 1: lets a second run work on another
#                       epic at the same time, from a second worktree (for
#                       example ../om-lane1, on its own branch). Lane 1 shifts
#                       every Emulator port by one (firebase.lane1.json,
#                       written by local_ci.sh, no Emulator UI), exports
#                       FIRESTORE_EMULATOR_HOST, FIREBASE_AUTH_EMULATOR_HOST
#                       and FIREBASE_STORAGE_EMULATOR_HOST, runs chromedriver
#                       on 4445 and the app with
#                       --dart-define=EMULATOR_PORT_OFFSET=1. It never checks
#                       out main (the first worktree has it): it works from
#                       a detached origin/main (MAIN_REF). Each lane stops
#                       only its own Emulator and test processes; deploys to
#                       dev wait for each other.

set -euo pipefail

# Bash reads a script while it runs, and this one switches branches. Run from
# a copy so a checkout can never change the code being executed.
if [ -z "${RUN_EPIC_COPY:-}" ]; then
  copy=$(mktemp "${TMPDIR:-/tmp}/run_epic.XXXXXX")
  cp "$0" "$copy"
  cp "$(dirname "$0")/local_ci.sh" "$copy.local_ci"
  RUN_EPIC_COPY=1 LOCAL_CI_SCRIPT="$copy.local_ci" exec bash "$copy" "$@"
fi
LOCAL_CI=${LOCAL_CI:-0}
EMULATOR_PID=""
DEPLOY_LOCK=""
trap '! declare -F stop_emulator >/dev/null || stop_emulator; [ -z "$DEPLOY_LOCK" ] || rm -rf "$DEPLOY_LOCK"; rm -f "$0" "$LOCAL_CI_SCRIPT" 2>/dev/null || true' EXIT

usage() {
  awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"
  exit 1
}

EPIC=""
MAX_STORIES=0
DRY_RUN=0
BATCH=0
THROUGH=""
ANDROID_QA=0
while [ $# -gt 0 ]; do
  case "$1" in
    --max-stories) MAX_STORIES=$2; shift 2 ;;
    --through) THROUGH=$2; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --batch) BATCH=1; shift ;;
    --android-qa) ANDROID_QA=1; shift ;;
    -h|--help) usage ;;
    [0-9]*) EPIC=$1; shift ;;
    *) usage ;;
  esac
done
[ -n "$EPIC" ] || usage
# The story number inside the epic that --through stops at (5.5 -> 5).
THROUGH_NUM=""
if [ -n "$THROUGH" ]; then
  [[ "$THROUGH" =~ ^$EPIC\.([0-9]+)$ ]] || { echo "--through must be a story of epic $EPIC, like $EPIC.3" >&2; exit 1; }
  THROUGH_NUM=${BASH_REMATCH[1]}
fi

LANE=${LANE:-0}
[[ "$LANE" =~ ^[0-9]$ ]] || { echo "LANE must be a digit from 0 to 9, not '$LANE'" >&2; exit 1; }
export LANE
# The ref every "since main" expression uses. Lane 0 keeps a local main up to
# date; a lane in another worktree cannot check main out (a branch lives in
# one worktree only), so it uses origin/main, fetched by sync_main.
if [ "$LANE" = 0 ]; then MAIN_REF=main; else MAIN_REF=origin/main; fi
CHROMEDRIVER_PORT=$((4444 + LANE))
# Extra flutter flags for the app in this lane (the Emulator ports).
LANE_DART_DEFINES=""
EMULATOR_CONFIG=""
if [ "$LANE" != 0 ]; then
  LANE_DART_DEFINES=" --dart-define=EMULATOR_PORT_OFFSET=$LANE"
  EMULATOR_CONFIG=firebase.lane$LANE.json
  export FIRESTORE_EMULATOR_HOST=127.0.0.1:$((8080 + LANE))
  export FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:$((9099 + LANE))
  export FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:$((9199 + LANE))
  # The Storage Emulator keeps its uploads in <temp>/firebase/storage/blobs
  # and deletes that folder when it stops, so a lane with the shared temp
  # folder would lose the uploads of another lane's running Emulator: each
  # lane other than 0 gets its own temp folder, next to the worktrees.
  LANE_TMP=$(dirname "$(git rev-parse --show-toplevel)")/automation/tmp-lane$LANE
  mkdir -p "$LANE_TMP" && export TEMP=$LANE_TMP TMP=$LANE_TMP TMPDIR=$LANE_TMP
fi
# What every session of another lane must do differently (prepended to
# UNATTENDED_RULES); empty in lane 0.
LANE_NOTE=""
if [ "$LANE" != 0 ]; then
  LANE_NOTE="This is automation lane $LANE: another run works in another worktree at the same time, with its own
Firebase Emulator on the ports of firebase.json and chromedriver on port 4444. Never use, stop or kill those, and
never kill processes by name (taskkill /IM, pkill, Stop-Process -Name): stop only processes you started, by their
PID. This lane's Emulator uses $EMULATOR_CONFIG (every port one higher; FIRESTORE_EMULATOR_HOST,
FIREBASE_AUTH_EMULATOR_HOST and FIREBASE_STORAGE_EMULATOR_HOST are set for the npm tests). Build and run the app
with$LANE_DART_DEFINES (flutter drive and flutter test integration_test), and run chromedriver on port
$CHROMEDRIVER_PORT with flutter drive --driver-port=$CHROMEDRIVER_PORT.
"
fi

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
  for tool in git gh claude jq flutter adb npx java curl chromedriver; do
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

# The remote branch heads a session must leave alone: this run's own branch
# and every branch except main, ci-media (CI updates it) and auto/* (another
# lane pushes its epic branch and merges into main meanwhile).
remote_heads() {
  git ls-remote --heads origin |
    awk -v own="refs/heads/$BRANCH" '$2 == own || $2 !~ /^refs\/heads\/(main|ci-media|auto\/.*)$/' | sort
}

# Tripwire: a session must not change branch or push to a guarded branch.
guard_after_session() {
  local heads_before=$1
  local branch
  branch=$(git branch --show-current)
  [ "$branch" = "$BRANCH" ] || stop "a claude session switched the branch to '$branch' (expected $BRANCH)"
  [ "$(remote_heads)" = "$heads_before" ] || stop "a remote branch changed during a claude session; check origin now"
}

# Brings this worktree to the latest main: lane 0 checks out main and pulls;
# another lane fetches and detaches at origin/main.
sync_main() {
  if [ "$LANE" = 0 ]; then
    git switch -q main
    git pull -q --ff-only
  else
    git fetch -q origin main
    git switch -q --detach origin/main
  fi
}

# ---------------------------------------------------------- sprint status

# Prints "<key> <status>" for the first story of the epic that is not done,
# ignoring stories after --through.
next_story() {
  awk -v epic="$EPIC" -v through="$THROUGH_NUM" '
    /^development_status:/ { ds = 1; next }
    ds && $0 ~ ("^  " epic "-[0-9]+[a-z]*-") {
      key = $1; sub(/:$/, "", key)
      split(key, part, "-")
      if (through != "" && part[2] + 0 > through + 0) exit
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

UNATTENDED_RULES="${LANE_NOTE}This is an unattended run: no human will answer questions, so never wait for input.
Run subagents and long commands in the foreground and wait for them in the same turn: this session ends
as soon as your turn ends, so never end it to wait for a background task's notification.
Follow AGENTS.md. Never push, never open, edit or merge pull requests, never switch branches.
If the work needs anything from the AGENTS.md 'Ask Vuong' list or a manual step outside the repo
(creating cloud or Firebase projects, consoles, secrets, billing, store uploads), stop and report it."

# Extra rules for the build sessions in --batch mode. The script runs the
# flutter tests related to each story right after it (local_ci.sh quick,
# with fix sessions), every flutter test and the Functions and Rules tests
# once after the last story (the full-tests phase), and the automation tests
# and Linux goldens once per epic (epic QA), so a story's build session runs
# only the tests of what it changed. That was most of a story's time: each
# build ran the Android tests 2-3 times (~10 min each), the full flutter test
# many times (~5 min each) and the Linux goldens in WSL (~10 min).
BATCH_BUILD_RULES=""
if [ "$BATCH" = 1 ]; then
  BATCH_BUILD_RULES="
Batch mode (these rules override the spec's Verification section and AGENTS.md on what to run here, and apply to
every subagent you start: put them in each subagent's prompt):
- Never run the Android or web automation tests (flutter test integration_test, flutter drive). Write or update the
  tests in integration_test/ as the story needs and check them with flutter analyze only; the epic QA step runs them
  once for the whole epic. In the spec's Verification section, mark that line 'deferred to epic QA'.
- Never run the full suites (flutter test with no path, npm --prefix functions test, npm --prefix test/rules test):
  this script runs the tests related to your changes right after this session, and every test once after the
  last story, and starts a fix session if one fails. Run only the tests that cover the files you changed
  (flutter test test/<path>_test.dart ..., node --test <file>), plus flutter analyze.
- Goldens: update only the Windows goldens of the screens you changed (flutter test --update-goldens <file>). Never
  generate Linux goldens (WSL or Docker) here; the epic QA step does that once for the whole epic.
- Always run the story's own review step (step-04): it is where the work gets committed. Even if you skip any part of
  it, end with every change committed (English, Conventional Commits, naming the story) and a clean working tree;
  this script stops on uncommitted changes."
fi

# ------------------------------------------------------------------ steps

# The open PR whose head is $BRANCH in this repository. The repo is public,
# so anyone can open a PR from a fork with the same branch name; such PRs
# are never picked up, watched or merged by this script.
own_pr() {
  local own='[.[] | select(.isCrossRepository == false)][0].number // empty'
  gh pr list --head "$BRANCH" --state open --json number,isCrossRepository --jq "$own"
}


checkout_story_branch() {
  if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git switch "$BRANCH"
  elif git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git switch --track "origin/$BRANCH"
  else
    git switch -c "$BRANCH" "$MAIN_REF"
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

$UNATTENDED_RULES In that case HALT with status blocked and name the manual step as the blocking condition.$BATCH_BUILD_RULES"
      ;;
    *)
      run_claude build "/bmad-build-auto $SPEC

$UNATTENDED_RULES In that case HALT with status blocked and name the manual step as the blocking condition.$BATCH_BUILD_RULES"
      ;;
  esac

  SPEC=$(find_spec)
  [ -n "$SPEC" ] || stop "bmad-build-auto left no spec for story $LABEL; see $LOG_DIR/$NUM-build.json and any bmad-build-auto-result-*.md in $SPEC_DIR"
  status=$(spec_field "$SPEC" status)

  # A -p session ends when its turn ends, even while a background subagent
  # is still working ("waiting for the subagent's report"). The spec keeps
  # its place, so a new session resumes from it.
  local resume=0
  while [ "$status" = in-progress ] || [ "$status" = in-review ]; do
    resume=$((resume + 1))
    [ "$resume" -le 2 ] || break
    log "story $LABEL is '$status' after the build session; resuming ($resume/2)"
    run_claude "build-resume-$resume" "/bmad-build-auto $SPEC

$UNATTENDED_RULES In that case HALT with status blocked and name the manual step as the blocking condition.
Run subagents synchronously and wait for them in this same turn; this session ends when your turn ends.$BATCH_BUILD_RULES"
    status=$(spec_field "$SPEC" status)
  done
  if [ "$status" != done ]; then
    stop "story $LABEL ended with status '$status': $(grep -m1 -i 'blocking condition' "$SPEC" || echo "see $SPEC")"
  fi

  # One follow-up review pass when build-auto asks for it, except in --batch,
  # where the epic review is the only review pass.
  if [ "$(spec_field "$SPEC" followup_review_recommended)" = true ] && [ "$BATCH" = 1 ]; then
    log "story $LABEL: follow-up review recommended; left to the epic review (--batch)"
  elif [ "$(spec_field "$SPEC" followup_review_recommended)" = true ]; then
    run_claude review-followup "/bmad-build-auto $SPEC

$UNATTENDED_RULES$BATCH_BUILD_RULES"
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

EMULATOR_PORTS="$((8080 + LANE)) $((9099 + LANE)) $((9199 + LANE))" # Firestore, Auth, Storage

port_answers() { curl -s -o /dev/null "http://127.0.0.1:$1"; }

# Where the sessions find this lane's Emulator, for their prompts.
emulator_ports_note() {
  if [ "$LANE" = 0 ]; then
    echo "ports from firebase.json"
  else
    echo "lane $LANE: ports from $EMULATOR_CONFIG, Firestore $((8080 + LANE)), Auth $((9099 + LANE)), Functions $((5001 + LANE)), Storage $((9199 + LANE)); FIRESTORE_EMULATOR_HOST, FIREBASE_AUTH_EMULATOR_HOST and FIREBASE_STORAGE_EMULATOR_HOST point there"
  fi
}

start_emulator() {
  [ -f firebase.json ] || return 0
  local port
  if [ "$LANE" != 0 ]; then
    bash "$LOCAL_CI_SCRIPT" lane-config >>"$LOG_DIR/$NUM-emulator.log" 2>&1 ||
      stop "cannot write $EMULATOR_CONFIG; see $LOG_DIR/$NUM-emulator.log"
  fi
  for port in $EMULATOR_PORTS; do
    ! port_answers "$port" ||
      stop "port $port is already in use (a leftover Firebase Emulator?); stop it and rerun"
  done
  log "starting the Firebase Emulator Suite (demo-ourmoney${EMULATOR_CONFIG:+, $EMULATOR_CONFIG})"
  npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" emulators:start ${EMULATOR_CONFIG:+--config "$EMULATOR_CONFIG"} --project demo-ourmoney >>"$LOG_DIR/$NUM-emulator.log" 2>&1 &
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

# In --batch mode one Emulator runs for the whole story loop: every build,
# fix and quick-check run reuses it instead of paying a cold start for each
# emulators:exec. epic_qa starts its own after the loop.
start_shared_emulator() {
  [ -n "$(next_story)" ] || return 0
  [ -f firebase.json ] || return 0
  local num_before=${NUM:-}
  NUM=epic-$EPIC
  start_emulator
  NUM=$num_before
  export OURMONEY_SHARED_EMULATOR=1
  BASE_UNATTENDED_RULES=$UNATTENDED_RULES
  # Prepended: the prompts end with "$UNATTENDED_RULES In that case ...",
  # which must keep following the 'Ask Vuong' sentence.
  UNATTENDED_RULES="The Firebase Emulator Suite (demo-ourmoney, $(emulator_ports_note)) is already running for this
whole run and is shared by every session. Run the Functions and Rules tests directly
(npm --prefix functions test, npm --prefix test/rules test, or one file as AGENTS.md shows) and the
automation tests directly against it. Never run emulators:exec or emulators:start, and never stop it.
$UNATTENDED_RULES"
}

# A fresh Emulator for each build and each quick-check run: a test killed
# mid-transaction can leave Firestore locks behind ("Transaction lock
# timeout"), and then clearFirestore fails with HTTP 500 for every later run.
restart_shared_emulator() {
  [ "${OURMONEY_SHARED_EMULATOR:-}" = 1 ] || return 0
  local num_before=${NUM:-} port waited=0
  stop_emulator
  free_emulator_ports
  for port in $EMULATOR_PORTS; do
    while port_answers "$port"; do
      sleep 2
      waited=$((waited + 2))
      [ "$waited" -lt 60 ] || stop "port $port is still in use after stopping the Emulator"
    done
  done
  NUM=epic-$EPIC
  start_emulator
  NUM=$num_before
}

# Under Git Bash the Java emulators can outlive the npx tree that started
# them; kill whatever still listens on this lane's Emulator ports (never the
# ports of another lane).
free_emulator_ports() {
  command -v powershell.exe >/dev/null 2>&1 || return 0
  local ports=4000,4400,4500,5001,8080,9099,9150,9199 n=$LANE
  [ "$LANE" = 0 ] ||
    ports=$((4400 + n)),$((4500 + n)),$((5001 + n)),$((8080 + n)),$((9099 + n)),$((9150 + n)),$((9199 + n)),$((9299 + n)),$((9499 + n))
  powershell.exe -NoProfile -Command "Get-NetTCPConnection -State Listen -LocalPort $ports -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique | ForEach-Object { taskkill /T /F /PID \$_ 2>\$null | Out-Null }" >/dev/null 2>&1 || true
}

stop_shared_emulator() {
  [ "${OURMONEY_SHARED_EMULATOR:-}" = 1 ] || return 0
  stop_emulator
  free_emulator_ports
  unset OURMONEY_SHARED_EMULATOR
  # The review, QA and CI-fix sessions after the loop have no shared Emulator.
  UNATTENDED_RULES=$BASE_UNATTENDED_RULES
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

  run_claude gate "You are the pre-PR gate for branch $BRANCH (story $LABEL, spec $SPEC). Base: $MAIN_REF.
Do these in order:
Do all the steps in this one session; do not stop after any of them.
1. Read the security review of this branch against $MAIN_REF in $report (already done; do not run /security-review).
   Fix every high or medium finding it lists and commit the fix.
2. Run every check from AGENTS.md 'Running and verifying' that CI runs (format, analyze, imports, flutter test),
   plus the automation tests on the connected Android device: flutter test integration_test --flavor dev -d $device$LANE_DART_DEFINES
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
  PR=$(own_pr)
  [ -n "$PR" ] || stop "opened a PR for $BRANCH but cannot find it in this repository"
  log "PR #$PR opened: $title"
}

# True when the diff range ("a...b" or "a b") touches only paths CI ignores.
only_docs_changed() {
  # shellcheck disable=SC2086 # the range may be two words on purpose
  [ -z "$(git diff --name-only $1 | grep -v -E '^(docs/|_bmad-output/)|\.md$' || true)" ]
}

# Waits for every CI run of a commit. Returns 1 and sets FAILED_RUNS on failure.
# $2 is the diff range that decides whether "no CI run" is expected.
# Only runs of this repo's own workflows count: GitHub-managed runs (event
# "dynamic", such as Dependabot updates or code scanning) can fail for reasons
# unrelated to the commit, e.g. a security advisory with no patched version.
wait_ci() {
  local sha=$1 range=$2 ids="" i id
  for i in $(seq 1 20); do
    ids=$(gh run list --commit "$sha" --json databaseId,event       --jq '.[] | select(.event != "dynamic") | .databaseId')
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

# LOCAL_CI=1: runs the CI jobs here and posts the results on the PR.
local_ci_passes() {
  local out=$LOG_DIR/$NUM-local-ci.log
  log "local CI for PR #$PR ($(git rev-parse --short HEAD)), log: $out"
  if bash "$LOCAL_CI_SCRIPT" check "$PR" >"$out" 2>&1; then
    FAILED_RUNS=""
    return 0
  fi
  FAILED_RUNS=" local CI (see $out and build/local-ci/*.log)"
  return 1
}

ci_with_fixes() {
  local attempt=0 head ok merges=0
  while :; do
    # GitHub runs no CI on a PR that conflicts with main: merge main in first.
    if [ "$(pr_mergeable)" = CONFLICTING ]; then
      merges=$((merges + 1))
      [ "$merges" -le 3 ] || stop "PR #$PR still conflicts with main after $((merges - 1)) merges"
      log "PR #$PR conflicts with main; merging origin/main into $BRANCH"
      update_from_main
    fi
    head=$(git rev-parse HEAD)
    if [ "$LOCAL_CI" = 1 ]; then
      local_ci_passes && ok=1 || ok=0
      require_clean_tree
    else
      wait_ci "$head" "origin/main...HEAD" && ok=1 || ok=0
    fi
    if [ "$ok" = 1 ]; then
      log "CI passed for PR #$PR"
      return 0
    fi
    attempt=$((attempt + 1))
    [ "$attempt" -le "$MAX_CI_FIXES" ] || stop "CI still failing on PR #$PR after $MAX_CI_FIXES fixes (runs:$FAILED_RUNS)"

    log "CI failed (runs:$FAILED_RUNS); fix attempt $attempt/$MAX_CI_FIXES"
    local how="Failed run ids:$FAILED_RUNS. Read the failures with 'gh run view <id> --log-failed' (and 'gh pr checks $PR')."
    [ "$LOCAL_CI" = 1 ] && how="The CI jobs ran locally with tool/automation/local_ci.sh:$FAILED_RUNS. Read the failing step logs there."
    run_claude "ci-fix-$attempt" "CI failed on pull request #$PR (branch $BRANCH, story $LABEL, spec $SPEC).
$how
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

# The PR's mergeable state (MERGEABLE, CONFLICTING or UNKNOWN), waiting a
# minute for GitHub to work it out. A PR that is only behind main is
# MERGEABLE: it needs nothing.
pr_mergeable() {
  local state="" i
  for i in 1 2 3 4 5 6; do
    state=$(gh pr view "$PR" --json mergeable --jq .mergeable)
    [ "$state" != UNKNOWN ] && break
    sleep 10
  done
  echo "$state"
}

# Merges origin/main into $BRANCH. A conflict goes to a merge-fix session,
# which resolves it keeping both sides and commits the merge. Then the quick
# checks run once for what the merge brought in, and the branch is pushed.
update_from_main() {
  local before conflicts
  git fetch -q origin main
  if git merge-base --is-ancestor origin/main HEAD; then
    log "$BRANCH already contains origin/main"
    return 0
  fi
  require_clean_tree
  before=$(git rev-parse HEAD)
  if git merge -q --no-edit origin/main >>"$RUN_LOG" 2>&1; then
    log "merged origin/main into $BRANCH"
  else
    conflicts=$(git diff --name-only --diff-filter=U | tr '\n' ' ')
    log "merging origin/main into $BRANCH conflicts in: $conflicts; starting a merge-fix session"
    run_claude merge-fix "Branch $BRANCH (epic $EPIC) is in the middle of 'git merge origin/main', which stopped on conflicts in:
$conflicts
1. Resolve every conflict keeping both sides: the work of this branch and what main brought in. Typical cases: both
   sides added keys to lib/l10n/app_*.arb (keep all keys, valid JSON, the same keys in every ARB file), both added
   steps or sections to integration_test/app_test.dart (keep both, in a sensible order, with no duplicated helper
   names), and _bmad-output/implementation-artifacts/sprint-status.yaml (keep every story key, each with the most
   advanced status of the two sides). Never drop a change of either side unless it is an exact duplicate.
2. Run flutter pub get, dart run build_runner build, dart format on the changed Dart files, flutter analyze and
   dart run tool/check_imports.dart, and the flutter tests related to the conflicted files. Fix what fails.
3. Finish the merge with git add and git commit --no-edit (no git merge --abort, no rebase, no reset), and leave the
   working tree clean.

$UNATTENDED_RULES
The last line of your reply must be exactly 'MERGE: DONE' or 'MERGE: FAIL <reason>'."
    [ "$(last_line)" = "MERGE: DONE" ] || stop "the merge-fix session for $BRANCH gave up: $(last_line)"
    [ ! -e "$(git rev-parse --git-path MERGE_HEAD)" ] || stop "the merge-fix session left the merge of origin/main unfinished"
    require_clean_tree
    git merge-base --is-ancestor origin/main HEAD || stop "after the merge-fix session, $BRANCH does not contain origin/main"
    log "merge-fix session resolved the conflicts with origin/main"
  fi
  quick_gate "$before"
  git push -q origin "$BRANCH"
}

merge_pr() {
  local state="" sha merges=0
  while :; do
    state=$(pr_mergeable)
    [ "$state" = CONFLICTING ] || break
    # main moved on (another lane merged) while CI ran.
    merges=$((merges + 1))
    [ "$merges" -le 3 ] || break
    log "PR #$PR conflicts with main; merging origin/main into $BRANCH"
    update_from_main
    ci_with_fixes
  done
  [ "$state" = MERGEABLE ] || stop "PR #$PR is not mergeable (state: $state)"

  # Merge only the commit CI checked. The `main` ruleset needs a review;
  # Vuong's account (admin) bypasses it for pull request merges only, which
  # gh does with --admin. The script merges only after CI passed.
  gh pr merge "$PR" --squash --delete-branch --admin --match-head-commit "$(git rev-parse HEAD)" \
    >>"$RUN_LOG" 2>&1 || stop "merging PR #$PR failed (or its head moved after CI)"
  log "PR #$PR merged"
  sync_main
  git branch -D "$BRANCH" >/dev/null 2>&1 || true

  sha=$(gh pr view "$PR" --json mergeCommit --jq .mergeCommit.oid)
  if [ "$LOCAL_CI" = 1 ]; then
    log "deploying main (${sha:0:7}) to dev"
    with_deploy_lock bash "$LOCAL_CI_SCRIPT" deploy-dev >"$LOG_DIR/$NUM-deploy-dev.log" 2>&1 ||
      stop "deploying main to dev failed after merging PR #$PR; see $LOG_DIR/$NUM-deploy-dev.log"
    log "deployed main (${sha:0:7}) to dev"
    return 0
  fi
  wait_ci "$sha" "$sha^ $sha" || stop "CI failed on main after merging PR #$PR (runs:$FAILED_RUNS); main is red"
  log "CI passed on main (${sha:0:7})"
  # CD deploys only the dev web; an epic also brings Rules and Functions.
  if [ "$BATCH" = 1 ]; then
    log "deploying Rules, indexes and Functions of main (${sha:0:7}) to dev"
    with_deploy_lock bash "$LOCAL_CI_SCRIPT" deploy-firebase-dev >"$LOG_DIR/$NUM-deploy-dev.log" 2>&1 ||
      stop "deploying Rules and Functions to dev failed after merging PR #$PR; see $LOG_DIR/$NUM-deploy-dev.log"
    log "deployed Rules, indexes and Functions to dev"
  fi
}

# Runs "$@" while holding the cross-lane deploy lock, a folder under
# ../automation/locks (next to the worktrees), so two lanes never deploy to
# dev at once. Waits up to 30 minutes for it; a lock whose owner process is
# gone is taken over. The EXIT trap removes it if the script dies.
LOCK_DIR=${AUTOMATION_LOCK_DIR:-$(dirname "$ROOT")/automation/locks}
with_deploy_lock() {
  local lock=$LOCK_DIR/deploy-dev waited=0 owner rc
  mkdir -p "$LOCK_DIR"
  until mkdir "$lock" 2>/dev/null; do
    owner=$(cat "$lock/pid" 2>/dev/null || true)
    if [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; then
      log "removing a stale deploy lock (process $owner is gone)"
      rm -rf "$lock"
      continue
    fi
    [ "$waited" -lt 1800 ] || stop "waited 30 minutes for the deploy lock $lock ($(cat "$lock/owner" 2>/dev/null || echo 'owner unknown')); remove it if no deploy runs"
    [ "$waited" -gt 0 ] || log "waiting for the deploy lock ($(cat "$lock/owner" 2>/dev/null || echo 'owner unknown'))"
    sleep 15
    waited=$((waited + 15))
  done
  DEPLOY_LOCK=$lock
  echo $$ >"$lock/pid"
  echo "lane $LANE, epic $EPIC, $ROOT, since $(date '+%F %T')" >"$lock/owner"
  rc=0
  "$@" || rc=$?
  rm -rf "$lock"
  DEPLOY_LOCK=""
  return "$rc"
}

# ------------------------------------------------------------ batch mode

# Runs the quick checks after a story; a claude session fixes failures.
# $1 (optional) is the commit the changes are counted from.
quick_gate() {
  local attempt=0 hangs=0 out
  # local_ci.sh quick runs only the flutter tests related to what changed
  # since the last story was marked done (or since main), and skips the
  # Functions and Rules steps when nothing they test changed since then.
  QUICK_BASE=${1:-}
  [ -n "$QUICK_BASE" ] || QUICK_BASE=$(git log -1 --format=%H --grep='^chore(sprint): mark story ' "$MAIN_REF..HEAD")
  [ -n "$QUICK_BASE" ] || QUICK_BASE=$(git merge-base "$MAIN_REF" HEAD)
  export QUICK_BASE
  while :; do
    out=$LOG_DIR/$NUM-quick-$attempt.log
    restart_shared_emulator
    log "quick checks for story $LABEL (log: $out)"
    if bash "$LOCAL_CI_SCRIPT" quick >"$out" 2>&1; then
      require_clean_tree
      log "quick checks passed for story $LABEL"
      return 0
    fi
    require_clean_tree
    # A hung Emulator test (local_ci.sh exits it with 124) is not a code
    # failure: retry on a fresh Emulator, up to twice, without a fix session.
    if grep -q 'Functions and Rules tests (Emulator): FAIL (exit 124)' "$out" && [ "$hangs" -lt 2 ]; then
      hangs=$((hangs + 1))
      log "story $LABEL: the Emulator tests hung; retrying on a fresh Emulator ($hangs/2)"
      continue
    fi
    attempt=$((attempt + 1))
    [ "$attempt" -le "$MAX_CI_FIXES" ] ||
      stop "quick checks still failing for story $LABEL after $MAX_CI_FIXES fixes; see $out"
    run_claude "quick-fix-$attempt" "The quick checks failed on branch $BRANCH after story $LABEL of epic $EPIC (spec $SPEC).
Summary: $out. The logs of each step are in build/local-ci/*.log.
Find the root cause, fix it, rerun the failing checks until they pass, and commit (English, Conventional Commits).
Never weaken, skip or delete tests or checks. Use --update-goldens only when the failure is an intended UI change of this epic.

$UNATTENDED_RULES
The last line of your reply must be exactly 'FIX: DONE' or 'FIX: FAIL <reason>'."
    [ "$(last_line)" = "FIX: DONE" ] || stop "quick-check fix for story $LABEL gave up: $(last_line)"
    require_clean_tree
  done
}

# Marks the story done on the epic branch and pushes the branch as a backup.
# A branch push without a PR starts no workflow (ci.yml runs on PRs and main).
mark_story_done() {
  set_status "$KEY" done
  grep -q "^  epic-$EPIC: backlog" "$STATUS_FILE" && set_status "epic-$EPIC" in-progress
  git add "$STATUS_FILE"
  git diff --cached --quiet || git commit -q -m "chore(sprint): mark story $LABEL done"
  git push -q -u origin "$BRANCH"
  log "story $LABEL done on $BRANCH"
}

# The epic's spec files, without those after --through.
epic_specs() {
  local f n
  for f in "$SPEC_DIR"/spec-"$EPIC"-*.md; do
    [ -e "$f" ] || continue
    n=$(basename "$f" | sed -E "s/^spec-$EPIC-([0-9]+).*/\1/")
    [ -z "$THROUGH_NUM" ] || [ "$n" -le "$THROUGH_NUM" ] || continue
    printf '%s ' "$f"
  done
}

# Tells the epic sessions which stories are out of scope with --through.
scope_note() {
  [ -n "$THROUGH" ] || return 0
  printf '\nThis run ends epic %s at story %s: later stories are not part of it. Their spec files and plan commits may be on the branch; leave them as they are, do not review, test or implement them, and say in the PR text that they follow in a later PR.' "$EPIC" "$THROUGH"
}

# Phase markers are empty commits, so a rerun skips finished epic phases.
phase_done() { [ -n "$(git log "$MAIN_REF..HEAD" --format=%s -F --grep "chore(epic-$EPIC): $1 done")" ]; }

# Every flutter test, and the Functions and Rules tests when the epic changed
# the backend, once after the last story (the stories ran only the related
# tests); the same fix sessions as after a story.
epic_full_tests() {
  local label=$LABEL
  LABEL="epic $EPIC (full suites)"
  export QUICK_FULL=1
  quick_gate "$(git merge-base "$MAIN_REF" HEAD)"
  unset QUICK_FULL
  LABEL=$label
}
mark_phase() { git commit -q --allow-empty -m "chore(epic-$EPIC): $1 done"; }

epic_review() {
  local report=$LOG_DIR/epic-$EPIC-security-review.md
  run_claude security "/security-review"
  printf '%s\n' "$CLAUDE_RESULT" >"$report"
  [ -s "$report" ] || stop "the security review wrote no report to $report"
  require_clean_tree

  run_claude review "Review all of epic $EPIC on branch $BRANCH against $MAIN_REF (the diff $MAIN_REF...HEAD). Its stories are in: $SPEC$(scope_note)
1. Run /bmad-code-review on that diff.
2. In this same session, fix every high or medium finding from it and from the security review in $report, and commit
   each fix. Fix low findings when cheap; list the rest, with reasons, in $REVIEW_NOTES.
   Decide as the specs, AGENTS.md and the architecture spine say; never wait for answers.
3. Run flutter analyze and flutter test, fix failures, and leave the working tree clean.

$UNATTENDED_RULES
The last line of your reply must be exactly 'REVIEW: PASS' or 'REVIEW: FAIL <reason>'."
  [ "$(last_line)" = "REVIEW: PASS" ] || stop "the review of epic $EPIC did not pass: $(last_line)"
  require_clean_tree
  mark_phase review
}

epic_qa() {
  local device="" run_step evidence
  if [ "$ANDROID_QA" = 1 ]; then
    device=$(android_device)
    [ -n "$device" ] || stop "no Android emulator or device connected (start one, or set ANDROID_DEVICE)"
    run_step="2. Run them on the connected Android device: flutter test integration_test --flavor dev -d $device$LANE_DART_DEFINES
   Then run them on web as in step 2b. Fix failures in the tests or the app, and commit. Never weaken, skip or
   delete tests to make them pass."
    evidence="including the Android and web runs"
  else
    run_step="2. Run them on web as CI does (step 2b); no Android run in this epic (the Android tests run in one go
   every few epics and before a Play release, with --android-qa). Fix failures in the tests or the app, and commit.
   Never weaken, skip or delete tests to make them pass."
    evidence="including the web run, and that the Android run was not part of this epic"
  fi
  start_emulator
  run_claude qa "/bmad-qa-generate-e2e-tests for the user-facing features of epic $EPIC on branch $BRANCH. Stories: $SPEC$(scope_note)
Do all of this in this one session:
1. Add or extend automation tests in integration_test/ so every user-facing flow of the epic is covered end to end,
   calling takeScreenshot (integration_test/support/screenshots.dart) at the steps worth seeing. They run against the
   Firebase Emulator Suite, which this script already started; never start or stop it yourself.
$run_step
2b. Web run: start chromedriver --port=$CHROMEDRIVER_PORT in the background, then run flutter drive
   --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d web-server
   --browser-name=chrome --headless --browser-dimension=390x844@2 --dart-define=FLAVOR=dev$( [ "$LANE" = 0 ] || printf ' --driver-port=%s%s' "$CHROMEDRIVER_PORT" "$LANE_DART_DEFINES" ); stop chromedriver after.
   The web run takes about 25 minutes and stops at the first failure, so every extra run is costly. Before each run,
   run flutter analyze on integration_test/ so a compile error never costs a run. After a failure, before rerunning,
   search app_test.dart for every other step the epic's changes make stale (lists, rows, columns, counts, labels,
   chips) and fix them all in one go.
3. The story sessions updated only the Windows goldens. For every golden test whose Windows golden changed in
   $MAIN_REF...HEAD (test/**/goldens/windows/), regenerate its Linux golden once (test/**/goldens/linux/, in WSL as
   earlier epics did), check it is the intended change, and commit. GitHub CI compares against the Linux goldens.
4. Run format, analyze and the imports check, and flutter test only for the test files that cover what this session
   changed. Do not run the full flutter test: this script ran it after the last story, and GitHub CI runs it
   again on the pull request.
5. Delete scratch output; leave the working tree clean (English, Conventional Commits).
6. Write the pull request text to $EPIC_PR_BODY: line 1 is the title 'feat(epic-$EPIC): <summary>' (Conventional
   Commits, English, at most 70 characters), line 2 is empty, then the body in English: one line per story, what
   changed and why, the test evidence (commands and results, $evidence), the review and security
   results, and the deferred items from $REVIEW_NOTES if it exists.
   End the body with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)

$UNATTENDED_RULES
The last line of your reply must be exactly 'QA: PASS' or 'QA: FAIL <reason>'."
  stop_emulator
  [ "$(last_line)" = "QA: PASS" ] || stop "QA of epic $EPIC did not pass: $(last_line)"
  require_clean_tree
  [ -s "$EPIC_PR_BODY" ] || stop "the QA session wrote no PR text to $EPIC_PR_BODY"
  mark_phase qa
}

open_epic_pr() {
  local title
  title=$(head -1 "$EPIC_PR_BODY" | tr -d '\r')
  tail -n +3 "$EPIC_PR_BODY" >"$EPIC_PR_BODY.tail"
  # main may have moved on (another lane merged its epic) since the branch
  # started: bring it in now, so the PR starts without conflicts.
  update_from_main
  git push -q -u origin "$BRANCH"
  gh pr create --base main --head "$BRANCH" --title "$title" --body-file "$EPIC_PR_BODY.tail" >>"$RUN_LOG"
  PR=$(own_pr)
  [ -n "$PR" ] || stop "opened a PR for $BRANCH but cannot find it in this repository"
  log "PR #$PR opened: $title"
}

run_batch() {
  local count=0
  BRANCH=auto/epic-$EPIC
  EPIC_PR_BODY=build/automation/epic-$EPIC-pr-body.md
  REVIEW_NOTES=build/automation/epic-$EPIC-review-deferred.md
  if [ "$DRY_RUN" = 1 ]; then
    read -r KEY STATUS < <(next_story) || true
    log "dry run (batch): branch $BRANCH; next story on this checkout: ${KEY:-none} ${STATUS:-}; Android device '$(android_device)'"
    exit 0
  fi
  require_clean_tree
  sync_main

  PR=$(own_pr)
  checkout_story_branch
  if git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git pull -q --ff-only origin "$BRANCH"
  fi
  if [ -n "$PR" ]; then
    log "resuming open PR #$PR"
  else
    git merge -q --no-edit "$MAIN_REF" || stop "merging $MAIN_REF into $BRANCH conflicts; resolve it by hand, commit, rerun"
    start_shared_emulator
    while :; do
      KEY=""
      STATUS=""
      read -r KEY STATUS < <(next_story) || true
      [ -n "${KEY:-}" ] || break
      NUM=$(printf '%s' "$KEY" | grep -o -E '^[0-9]+-[0-9]+[a-z]*')
      LABEL=${NUM/-/.}
      log "next story: $LABEL ($STATUS) on $BRANCH"
      [ "$STATUS" != review ] || stop "story $LABEL is 'review': finish it by hand and mark it done"
      restart_shared_emulator
      build_story
      quick_gate
      mark_story_done
      count=$((count + 1))
      if [ "$MAX_STORIES" -gt 0 ] && [ "$count" -ge "$MAX_STORIES" ]; then
        log "reached --max-stories $MAX_STORIES; rerun to continue the epic"
        exit 0
      fi
    done
    stop_shared_emulator
    [ "$(git rev-list --count "$MAIN_REF..HEAD")" -gt 0 ] || { log "epic $EPIC: nothing to merge"; exit 0; }
  fi

  NUM=epic-$EPIC
  LABEL="epic $EPIC"
  SPEC=$(epic_specs)
  if [ -z "$PR" ]; then
    phase_done full-tests || { epic_full_tests; mark_phase full-tests; }
    phase_done review || epic_review
    phase_done qa || epic_qa
    open_epic_pr
  fi
  ci_with_fixes
  merge_pr
  log "epic $EPIC${THROUGH:+ through story $THROUGH} merged and deployed to dev. Next: ${THROUGH:+the later stories, then }bmad-retrospective."
}

# ------------------------------------------------------------------- main

require_tools
log "epic $EPIC: unattended run$([ "$BATCH" = 1 ] && echo ' (batch)' || true), logs in $LOG_DIR"
if [ "$BATCH" = 1 ]; then
  run_batch
  exit 0
fi

done_count=0
while :; do
  if [ "$DRY_RUN" = 0 ]; then
    require_clean_tree
    sync_main
  fi

  KEY=""
  STATUS=""
  read -r KEY STATUS < <(next_story) || true
  if [ -z "${KEY:-}" ]; then
    log "epic $EPIC: every story${THROUGH:+ through $THROUGH} is done. Next: ${THROUGH:+the later stories, then }bmad-retrospective."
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

  PR=$(own_pr)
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
