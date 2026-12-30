#!/usr/bin/env bash
# Runs the CI workflow's checks on this machine, for when GitHub Actions cannot
# run (for example, the account is out of Actions minutes).
#
#   local_ci.sh check [<pr-number>]
#       Runs every job of .github/workflows/ci.yml on the current checkout:
#       format, analyze, imports, flutter test, the FLAVOR test, osv-scanner,
#       Android AAB (dev, prod), web (dev, prod), Functions lint/build/tests,
#       Rules tests, and the web automation tests on the Emulator. With a PR
#       number it also posts one comment on the PR with the results and the
#       screenshot GIF (pushed to the ci-media branch, like CI does).
#       Exit 0 only when every step passed. Logs: build/local-ci/.
#
#   local_ci.sh quick
#       The fast subset for each story of a --batch epic run: format, analyze,
#       imports, the flutter tests related to what changed since QUICK_BASE
#       (all of them with QUICK_FULL=1, without QUICK_BASE, or when a shared
#       file changed), Functions lint/build/tests and Rules tests (only when
#       the backend changed since QUICK_BASE). No builds, no automation
#       tests, no PR comment.
#
#   local_ci.sh deploy-dev
#       From a clean `main` (or, in lane 1, a detached HEAD at origin/main),
#       deploys what CD would: the `dev` web build to the
#       Cloudflare Worker `ourmoney-dev`, plus Firestore Rules, indexes,
#       Storage rules and Functions to the Firebase project `dev`. Never prod.
#       Needs `wrangler login` (or CLOUDFLARE_API_TOKEN) and firebase-tools
#       signed in.
#
#   local_ci.sh deploy-firebase-dev
#       From a clean `main` (or origin/main, as above), deploys only Firestore Rules, indexes, Storage
#       rules and Functions to `dev` (CD on main deploys the web, not these).
#
#   local_ci.sh lane-config
#       Writes firebase.lane<LANE>.json (gitignored) for LANE >= 1.
#
# Environment: FIREBASE_TOOLS_VERSION, WRANGLER_VERSION (default: the CI pins),
# OSV_SCANNER (default: osv-scanner on PATH, else ~/go/bin/osv-scanner),
# QUICK_BASE and QUICK_FULL (quick, above), LANE (below).
#
# LANE (default 0) lets a second worktree run its checks while the first one
# runs (run_epic.sh sets it). Lane 0 uses the ports of firebase.json. Lane n
# shifts every Emulator port by n through firebase.lane<n>.json (written from
# firebase.json, Emulator UI off), exports FIRESTORE_EMULATOR_HOST,
# FIREBASE_AUTH_EMULATOR_HOST and FIREBASE_STORAGE_EMULATOR_HOST for the npm
# tests, runs chromedriver on 4444+n and builds the app with
# --dart-define=EMULATOR_PORT_OFFSET=n.

set -uo pipefail

FIREBASE_TOOLS_VERSION=${FIREBASE_TOOLS_VERSION:-15.37.0}
WRANGLER_VERSION=${WRANGLER_VERSION:-4.159.0}
REPO=${GITHUB_REPOSITORY:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}

ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT" || exit 1
OUT=build/local-ci
mkdir -p "$OUT"

# The Firestore Emulator needs a short temp path for its unix socket on Windows.
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:--Djdk.net.unixdomain.tmpdir=C:\\Temp}" ;;
esac

log() { echo "[$(date +%H:%M:%S)] $*"; }

LANE=${LANE:-0}
[[ "$LANE" =~ ^[0-9]$ ]] || { echo "LANE must be a digit from 0 to 9, not '$LANE'" >&2; exit 1; }
FIRESTORE_PORT=$((8080 + LANE))
CHROMEDRIVER_PORT=$((4444 + LANE))
EMULATOR_CONFIG="" # lane 0: firebase.json, the firebase-tools default
LANE_DART_DEFINES=""
if [ "$LANE" != 0 ]; then
  EMULATOR_CONFIG=firebase.lane$LANE.json
  LANE_DART_DEFINES="--dart-define=EMULATOR_PORT_OFFSET=$LANE"
  export FIRESTORE_EMULATOR_HOST=127.0.0.1:$FIRESTORE_PORT
  export FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:$((9099 + LANE))
  export FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:$((9199 + LANE))
  # The Storage Emulator keeps its uploads in <temp>/firebase/storage/blobs
  # and deletes that folder when it stops, so a lane with the shared temp
  # folder would lose the uploads of another lane's running Emulator: each
  # lane other than 0 gets its own temp folder, next to the worktrees.
  LANE_TMP=$(dirname "$ROOT")/automation/tmp-lane$LANE
  mkdir -p "$LANE_TMP" && export TEMP=$LANE_TMP TMP=$LANE_TMP TMPDIR=$LANE_TMP
fi

# firebase.lane<n>.json: firebase.json with every Emulator port shifted by n,
# the hub, logging, eventarc, tasks and Firestore websocket ports pinned (their
# defaults would collide with lane 0), and no Emulator UI. It sits next to
# firebase.json, so the functions source and the rules paths still resolve.
write_lane_config() {
  [ "$LANE" != 0 ] || return 0
  jq --argjson n "$LANE" '
    .emulators |= (
      with_entries(if (.value | type) == "object" and (.value.port | type) == "number"
                   then .value.port += $n else . end)
      | .ui = { enabled: false }
      | .hub = { port: (4400 + $n) }
      | .logging = { port: (4500 + $n) }
      | .eventarc = { port: (9299 + $n) }
      | .tasks = { port: (9499 + $n) }
      | .firestore.websocketPort = (9150 + $n)
    )' firebase.json >"$EMULATOR_CONFIG.tmp" && mv "$EMULATOR_CONFIG.tmp" "$EMULATOR_CONFIG"
}
write_lane_config || { echo "cannot write $EMULATOR_CONFIG" >&2; exit 1; }

RESULTS=()
FAILED=0

# step <name> <command...>: runs one check, logs to $OUT/<slug>.log.
step() {
  local name=$1 slug start rc
  shift
  slug=$(printf '%s' "$name" | tr 'A-Z ' 'a-z-' | tr -cd 'a-z0-9-')
  start=$(date +%s)
  log "$name ..."
  "$@" >"$OUT/$slug.log" 2>&1
  rc=$?
  local secs=$(($(date +%s) - start))
  if [ "$rc" -eq 0 ]; then
    RESULTS+=("| $name | ✅ pass | ${secs}s |")
    log "$name: pass (${secs}s)"
  else
    RESULTS+=("| $name | ❌ fail | ${secs}s |")
    FAILED=1
    log "$name: FAIL (exit $rc), see $OUT/$slug.log"
    tail -20 "$OUT/$slug.log"
  fi
  return 0
}

firebase_tools() { npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" "$@"; }

# Runs a command against the Emulator: reuses one that already answers on the
# Firestore port of this lane (run_epic.sh --batch keeps one running), else
# starts one.
with_emulator() {
  if curl -s -o /dev/null "http://127.0.0.1:$FIRESTORE_PORT"; then
    bash -c "$1"
  else
    firebase_tools emulators:exec ${EMULATOR_CONFIG:+--config "$EMULATOR_CONFIG"} --project demo-ourmoney "$1"
  fi
}

# Browser-only tests (@TestOn('browser')). `flutter test --platform chrome`
# hangs while loading on this Windows machine, even for an empty test, so
# there the step is reported as skipped; GitHub Actions (Linux) runs it.
browser_tests() {
  local name="Browser tests (Web Locks)"
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*)
      RESULTS+=("| $name | ⏭️ skipped on Windows | 0s |")
      log "$name: skipped (flutter test --platform chrome hangs on Windows)"
      ;;
    *) step "$name" flutter test --platform chrome test/services/impl/device_lock_web_test.dart test/services/impl/adsense_ads_service_web_test.dart ;;
  esac
}

osv() {
  local bin=${OSV_SCANNER:-}
  [ -n "$bin" ] || bin=$(command -v osv-scanner || true)
  [ -n "$bin" ] || bin=$HOME/go/bin/osv-scanner
  [ -x "$bin" ] || [ -x "$bin.exe" ] || { echo "osv-scanner not found (go install github.com/google/osv-scanner/v2/cmd/osv-scanner@v2.7.1)"; return 1; }
  "$bin" scan source --lockfile=pubspec.lock
}

# xargs keeps each command line under the Windows length limit.
format_check() { git ls-files -z '*.dart' | xargs -0 -n 50 -s 6000 dart format --output=none --set-exit-if-changed; }

build_aab() {
  flutter build appbundle --flavor "$1" --release --obfuscate --split-debug-info="build/symbols/$1"
}

build_web() {
  flutter build web --release --wasm --dart-define=FLAVOR="$1" --source-maps &&
    bash .github/scripts/move_source_maps.sh
}

functions_checks() {
  npm ci --prefix functions --silent &&
    npm --prefix functions run lint &&
    npm --prefix functions run build
}

# A Functions test against a loaded Emulator can hang for good (seen in
# delete_household.test.ts on 2026-12-06: the run sat for 14 hours). The step
# stops after EMULATOR_TESTS_TIMEOUT and exits 124 (GNU timeout), which
# run_epic.sh reads as "retry on a fresh Emulator" rather than a code failure.
EMULATOR_TESTS_TIMEOUT=${EMULATOR_TESTS_TIMEOUT:-25m}
emulator_tests() {
  local rc
  npm ci --prefix test/rules --silent || return
  run_with_timeout "$EMULATOR_TESTS_TIMEOUT" \
    bash -c "$(declare -f with_emulator firebase_tools); FIREBASE_TOOLS_VERSION=$FIREBASE_TOOLS_VERSION; FIRESTORE_PORT=$FIRESTORE_PORT; EMULATOR_CONFIG=$EMULATOR_CONFIG; with_emulator 'npm --prefix functions test && npm --prefix test/rules test'"
  rc=$?
  if [ "$rc" -eq 124 ]; then
    echo "TIMEOUT: Functions and Rules tests ran longer than $EMULATOR_TESTS_TIMEOUT"
    kill_test_runners
    return 124
  fi
  return "$rc"
}

# Runs "$@" for at most $1 (90, 90s, 25m or 1h, as `timeout` takes it) and
# returns 124 when the time runs out, after killing the command's whole
# process tree (kill_tree). Native node.exe test runners do not die with
# their bash parent on Windows; the tree kill reaches them while their parent
# links still hold, and touches nothing outside this command, such as the
# test runners of another lane.
run_with_timeout() {
  local limit=$1 secs pid waited=0
  shift
  case "$limit" in
    *h) secs=$((${limit%h} * 3600)) ;;
    *m) secs=$((${limit%m} * 60)) ;;
    *s) secs=${limit%s} ;;
    *) secs=$limit ;;
  esac
  "$@" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge "$secs" ]; then
      kill_tree "$pid"
      wait "$pid" 2>/dev/null
      return 124
    fi
    sleep 2
    waited=$((waited + 2))
  done
  wait "$pid"
}

# Kills a process and everything it started: by its Windows PID under Git
# Bash (taskkill /T), else child by child.
kill_tree() {
  local child
  if [ -f "/proc/$1/winpid" ]; then
    taskkill //T //F //PID "$(cat "/proc/$1/winpid")" >/dev/null 2>&1 || true
  else
    for child in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$child"; done
  fi
  kill -9 "$1" 2>/dev/null || true
}

# True when the Firestore Emulator of another lane (1 to 9) answers.
other_lane_active() {
  local n
  for n in 1 2 3 4 5 6 7 8 9; do
    [ "$n" = "$LANE" ] && continue
    curl -s -o /dev/null --max-time 2 "http://127.0.0.1:$((8080 + n))" && return 0
  done
  return 1
}

# A last sweep for leftovers of `node --test` that escaped the tree kill, so
# the next try starts clean. It matches every such process on the machine,
# so it runs only in lane 0 and only while no other lane runs.
kill_test_runners() {
  [ "$LANE" = 0 ] || return 0
  if other_lane_active; then
    log "another lane is running: no machine-wide sweep of node --test processes"
    return 0
  fi
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*)
      powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='node.exe'\" | Where-Object { \$_.CommandLine -match '--test' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }" >/dev/null 2>&1 || true
      ;;
    *) pkill -f 'node .*--test' 2>/dev/null || true ;;
  esac
}

e2e_web() {
  local driver_pid rc
  rm -rf build/e2e_screenshots build/e2e
  chromedriver --port="$CHROMEDRIVER_PORT" >"$OUT/chromedriver.log" 2>&1 &
  driver_pid=$!
  sleep 2
  with_emulator \
    "flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d web-server --browser-name=chrome --headless --browser-dimension=390x844@2 --dart-define=FLAVOR=dev${LANE_DART_DEFINES:+ --driver-port=$CHROMEDRIVER_PORT $LANE_DART_DEFINES}"
  rc=$?
  kill "$driver_pid" 2>/dev/null || true
  dart run tool/make_e2e_gif.dart build/e2e_screenshots build/e2e/demo.gif || true
  return "$rc"
}

# Pushes the GIF and screenshots to ci-media/pr-<n>/<sha>/ (the same layout as
# .github/scripts/publish_e2e_media.sh) and prints the raw URL base.
publish_media() {
  local pr=$1 sha=$2 work dir
  work=$(mktemp -d)
  rmdir "$work"
  dir="pr-$pr"
  if git fetch -q --depth=1 origin ci-media 2>/dev/null; then
    git worktree add -q --detach "$work" FETCH_HEAD
  else
    git worktree add -q --orphan -b ci-media "$work"
  fi
  rm -rf "${work:?}/$dir"
  mkdir -p "$work/$dir/$sha"
  [ -f build/e2e/demo.gif ] && cp build/e2e/demo.gif "$work/$dir/$sha/"
  cp build/e2e_screenshots/*.png "$work/$dir/$sha/" 2>/dev/null || true
  git -C "$work" add -A
  if ! git -C "$work" diff --cached --quiet; then
    git -C "$work" commit -q -m "e2e media for PR #$pr at $sha (local CI)"
    git -C "$work" push -q origin HEAD:refs/heads/ci-media
  fi
  git worktree remove --force "$work"
  echo "https://github.com/$REPO/raw/ci-media/$dir/$sha"
}

post_comment() {
  local pr=$1 sha raw body status
  sha=$(git rev-parse --short=7 HEAD)
  raw=$(publish_media "$pr" "$sha")
  body=$OUT/pr-comment.md
  if [ "$FAILED" -eq 0 ]; then status='✅ all checks passed'; else status='❌ some checks failed'; fi
  {
    echo '<!-- local-ci -->'
    echo "### Local CI: $status at \`$sha\`"
    echo
    echo 'GitHub Actions could not run, so the jobs of `.github/workflows/ci.yml` ran on the developer machine (`tool/automation/local_ci.sh check`).'
    echo
    echo '| Step | Result | Time |'
    echo '|---|---|---|'
    printf '%s\n' "${RESULTS[@]}"
    echo
    if [ -f build/e2e/demo.gif ]; then
      echo '#### Automation tests on web (headless Chrome, Firebase Emulator)'
      echo
      echo "![Automation test run]($raw/demo.gif)"
      echo
      echo '<details><summary>Screenshots</summary>'
      echo
      for shot in build/e2e_screenshots/*.png; do
        [ -e "$shot" ] || continue
        shot=$(basename "$shot")
        echo "**${shot%.png}**"
        echo
        echo "<img src=\"$raw/$shot\" width=\"260\">"
        echo
      done
      echo '</details>'
    else
      echo '_No screenshots were taken in this run._'
    fi
    echo
    echo 'The Android automation tests ran on a local emulator in the pre-PR gate.'
  } >"$body"
  gh pr comment "$pr" --body-file "$body" >/dev/null && log "posted the results on PR #$pr"
}

check() {
  local pr=${1:-}
  log "local CI on $(git branch --show-current) at $(git rev-parse --short HEAD)"
  flutter pub get >"$OUT/pub-get.log" 2>&1 && dart run build_runner build >"$OUT/build-runner.log" 2>&1 ||
    { log "setup failed (flutter pub get / build_runner), see $OUT"; exit 1; }

  step "Format" format_check
  step "Analyze" flutter analyze
  step "SDK imports (AD-1)" dart run tool/check_imports.dart
  step "Unit, widget and golden tests" flutter test
  step "FLAVOR dart-define test" flutter test --dart-define=FLAVOR=prod test/app/current_flavor_test.dart
  browser_tests
  step "Dependency vulnerabilities (osv-scanner)" osv
  step "Functions lint and build" functions_checks
  step "Functions and Rules tests (Emulator)" emulator_tests
  step "Web build (dev)" build_web dev
  step "Web build (prod)" build_web prod
  step "Android AAB (dev)" build_aab dev
  step "Android AAB (prod)" build_aab prod
  step "Automation tests (web, screenshots)" e2e_web

  printf '%s\n' "${RESULTS[@]}" >"$OUT/summary.md"
  [ -z "$pr" ] || post_comment "$pr"
  [ "$FAILED" -eq 0 ] && log "local CI passed" || log "local CI FAILED"
  return "$FAILED"
}

# True unless QUICK_BASE (set by run_epic.sh after each batch story) names a
# commit and nothing the Functions and Rules steps test changed since then,
# committed or not. Without QUICK_BASE the steps always run.
backend_changed() {
  [ -n "${QUICK_BASE:-}" ] && git rev-parse -q --verify "$QUICK_BASE^{commit}" >/dev/null || return 0
  local files
  files=$( { git diff --name-only "$QUICK_BASE" HEAD; git status --porcelain | cut -c4-; } 2>/dev/null)
  printf '%s\n' "$files" | grep -q -E '^(functions/|test/rules/|firestore\.rules$|storage\.rules$|firestore\.indexes\.json$|firebase\.json$)'
}

# The files changed since QUICK_BASE, committed or not (untracked included).
changed_since_base() {
  { git diff --name-only "$QUICK_BASE" HEAD; git diff --name-only HEAD; git ls-files --others --exclude-standard; } 2>/dev/null | sort -u
}

# True when the ARB files differ from QUICK_BASE (committed or not) only by
# new keys: every removed line comes back unchanged, but for the comma that
# a new key after it adds.
arb_additions_only() {
  local diff removed added
  diff=$(git diff "$QUICK_BASE" -- 'lib/l10n/*.arb' 2>/dev/null) || return 1
  removed=$(printf '%s\n' "$diff" | grep '^-' | grep -v '^---' | sed -e 's/^-//' -e 's/,[[:space:]]*$//' | sort -u)
  [ -n "$removed" ] || return 0
  added=$(printf '%s\n' "$diff" | grep '^+' | grep -v '^+++' | sed -e 's/^+//' -e 's/,[[:space:]]*$//' | sort -u)
  [ -z "$(comm -23 <(printf '%s\n' "$removed") <(printf '%s\n' "$added"))" ]
}

# Runs the test files listed in $1 in as few `flutter test` calls as the
# Windows command line allows.
run_listed_tests() { tr '\n' '\0' <"$1" | xargs -0 -s 6000 flutter test; }

# The flutter test step of `quick`: only the tests related to the changes
# since QUICK_BASE (tool/select_tests.dart picks them), or all of them with
# QUICK_FULL=1, without a valid QUICK_BASE, or when a shared file changed
# (ARB files count as shared unless they only gained keys).
quick_flutter_tests() {
  local name="Unit, widget and golden tests" list=$OUT/selected-tests.txt reason="" count arb=()
  if [ "${QUICK_FULL:-0}" = 1 ]; then
    reason="QUICK_FULL=1"
  elif [ -z "${QUICK_BASE:-}" ] || ! git rev-parse -q --verify "$QUICK_BASE^{commit}" >/dev/null; then
    reason="no valid QUICK_BASE"
  elif ! { arb_additions_only && arb=(--arb-additions-only); changed_since_base | dart run tool/select_tests.dart "${arb[@]}" >"$list" 2>"$OUT/select-tests.log"; }; then
    reason="the test selection failed, see $OUT/select-tests.log"
  elif head -1 "$list" | grep -q '^full: '; then
    reason=$(head -1 "$list" | cut -c7-)
  fi
  if [ -n "$reason" ]; then
    log "$name: every test ($reason)"
    step "$name" flutter test
    return 0
  fi
  count=$(grep -c . "$list")
  if [ "$count" -eq 0 ]; then
    log "$name: no test file is related to the changes since ${QUICK_BASE:0:8}"
    RESULTS+=("| $name | ⏭️ no related tests | 0s |")
    return 0
  fi
  log "$name: $count test file(s) related to the changes since ${QUICK_BASE:0:8} (list: $list)"
  step "$name" run_listed_tests "$list"
}

quick() {
  log "quick checks on $(git branch --show-current) at $(git rev-parse --short HEAD)"
  flutter pub get >"$OUT/pub-get.log" 2>&1 && dart run build_runner build >"$OUT/build-runner.log" 2>&1 ||
    { log "setup failed (flutter pub get / build_runner), see $OUT"; exit 1; }
  step "Format" format_check
  step "Analyze" flutter analyze
  step "SDK imports (AD-1)" dart run tool/check_imports.dart
  quick_flutter_tests
  browser_tests
  if backend_changed; then
    step "Functions lint and build" functions_checks
    step "Functions and Rules tests (Emulator)" emulator_tests
  else
    log "Functions lint and build: skipped (no change under functions/, test/rules/ or the Rules since ${QUICK_BASE:0:8})"
    log "Functions and Rules tests (Emulator): skipped (same reason)"
    RESULTS+=("| Functions lint and build | ⏭️ skipped, no backend change | 0s |" "| Functions and Rules tests (Emulator) | ⏭️ skipped, no backend change | 0s |")
  fi
  printf '%s
' "${RESULTS[@]}" >"$OUT/summary.md"
  [ "$FAILED" -eq 0 ] && log "quick checks passed" || log "quick checks FAILED"
  return "$FAILED"
}

# True on branch main, or on a detached HEAD at origin/main (a second lane's
# worktree cannot check out main while the first one has it).
on_main() {
  [ "$(git branch --show-current)" = main ] && return 0
  [ -z "$(git branch --show-current)" ] &&
    [ "$(git rev-parse HEAD)" = "$(git rev-parse -q --verify origin/main)" ]
}

deploy_dev() {
  on_main || { log "deploy-dev runs on main (or a detached HEAD at origin/main) only"; exit 1; }
  [ -z "$(git status --porcelain)" ] || { log "working tree is not clean"; exit 1; }
  local site_key sentry_dsn
  site_key=$(gh variable get RECAPTCHA_SITE_KEY_DEV 2>/dev/null || true)
  sentry_dsn=$(gh variable get SENTRY_DSN_WEB 2>/dev/null || true)
  log "deploying $(git rev-parse --short HEAD) to dev"
  flutter pub get >"$OUT/pub-get.log" 2>&1 && dart run build_runner build >"$OUT/build-runner.log" 2>&1 || exit 1
  step "Web build for the Worker (dev)" bash -c "flutter build web --release --wasm --dart-define=FLAVOR=dev --dart-define=RECAPTCHA_SITE_KEY='$site_key' --dart-define=SENTRY_DSN='$sentry_dsn' --source-maps && bash .github/scripts/move_source_maps.sh"
  [ "$FAILED" -eq 0 ] && step "Deploy Worker ourmoney-dev" npx --yes "wrangler@$WRANGLER_VERSION" deploy
  step "Functions build" bash -c "npm ci --prefix functions --silent && npm --prefix functions run build"
  [ "$FAILED" -eq 0 ] && step "Firebase deploy (dev)" npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" deploy \
    --only firestore:rules,firestore:indexes,storage,functions --project dev --non-interactive
  printf '%s\n' "${RESULTS[@]}"
  return "$FAILED"
}

deploy_firebase_dev() {
  on_main || { log "deploy-firebase-dev runs on main (or a detached HEAD at origin/main) only"; exit 1; }
  [ -z "$(git status --porcelain)" ] || { log "working tree is not clean"; exit 1; }
  log "deploying Rules, indexes and Functions of $(git rev-parse --short HEAD) to dev"
  step "Functions build" bash -c "npm ci --prefix functions --silent && npm --prefix functions run build"
  [ "$FAILED" -eq 0 ] && step "Firebase deploy (dev)" npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" deploy \
    --only firestore:rules,firestore:indexes,storage,functions --project dev --non-interactive
  printf '%s\n' "${RESULTS[@]}"
  return "$FAILED"
}

case "${1:-}" in
  check) shift; check "$@" ;;
  quick) quick ;;
  deploy-dev) deploy_dev ;;
  deploy-firebase-dev) deploy_firebase_dev ;;
  lane-config) [ "$LANE" != 0 ] && log "wrote $EMULATOR_CONFIG" || log "lane 0 uses firebase.json" ;;
  *) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 1 ;;
esac
