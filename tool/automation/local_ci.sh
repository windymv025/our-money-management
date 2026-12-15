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
#       imports, flutter test, Functions lint/build/tests and Rules tests.
#       No builds, no automation tests, no PR comment.
#
#   local_ci.sh deploy-dev
#       From a clean `main`, deploys what CD would: the `dev` web build to the
#       Cloudflare Worker `ourmoney-dev`, plus Firestore Rules, indexes,
#       Storage rules and Functions to the Firebase project `dev`. Never prod.
#       Needs `wrangler login` (or CLOUDFLARE_API_TOKEN) and firebase-tools
#       signed in.
#
#   local_ci.sh deploy-firebase-dev
#       From a clean `main`, deploys only Firestore Rules, indexes, Storage
#       rules and Functions to `dev` (CD on main deploys the web, not these).
#
# Environment: FIREBASE_TOOLS_VERSION, WRANGLER_VERSION (default: the CI pins),
# OSV_SCANNER (default: osv-scanner on PATH, else ~/go/bin/osv-scanner).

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
# Firestore port (run_epic.sh --batch keeps one running), else starts one.
with_emulator() {
  if curl -s -o /dev/null http://127.0.0.1:8080; then
    bash -c "$1"
  else
    firebase_tools emulators:exec --project demo-ourmoney "$1"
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
    *) step "$name" flutter test --platform chrome test/services/impl/device_lock_web_test.dart ;;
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
  flutter build web --release --dart-define=FLAVOR="$1" --source-maps &&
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
  timeout --kill-after=30s "$EMULATOR_TESTS_TIMEOUT" \
    bash -c "$(declare -f with_emulator firebase_tools); FIREBASE_TOOLS_VERSION=$FIREBASE_TOOLS_VERSION; with_emulator 'npm --prefix functions test && npm --prefix test/rules test'"
  rc=$?
  if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
    echo "TIMEOUT: Functions and Rules tests ran longer than $EMULATOR_TESTS_TIMEOUT"
    kill_test_runners
    return 124
  fi
  return "$rc"
}

# Native node.exe test runners do not always die with their bash parent on
# Windows; stop the leftovers of `node --test` so the next try starts clean.
kill_test_runners() {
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
  chromedriver --port=4444 >"$OUT/chromedriver.log" 2>&1 &
  driver_pid=$!
  sleep 2
  with_emulator \
    "flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d web-server --browser-name=chrome --headless --browser-dimension=390x844@2 --dart-define=FLAVOR=dev"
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

quick() {
  log "quick checks on $(git branch --show-current) at $(git rev-parse --short HEAD)"
  flutter pub get >"$OUT/pub-get.log" 2>&1 && dart run build_runner build >"$OUT/build-runner.log" 2>&1 ||
    { log "setup failed (flutter pub get / build_runner), see $OUT"; exit 1; }
  step "Format" format_check
  step "Analyze" flutter analyze
  step "SDK imports (AD-1)" dart run tool/check_imports.dart
  step "Unit, widget and golden tests" flutter test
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

deploy_dev() {
  [ "$(git branch --show-current)" = main ] || { log "deploy-dev runs on main only"; exit 1; }
  [ -z "$(git status --porcelain)" ] || { log "working tree is not clean"; exit 1; }
  local site_key sentry_dsn
  site_key=$(gh variable get RECAPTCHA_SITE_KEY_DEV 2>/dev/null || true)
  sentry_dsn=$(gh variable get SENTRY_DSN_WEB 2>/dev/null || true)
  log "deploying $(git rev-parse --short HEAD) to dev"
  flutter pub get >"$OUT/pub-get.log" 2>&1 && dart run build_runner build >"$OUT/build-runner.log" 2>&1 || exit 1
  step "Web build for the Worker (dev)" bash -c "flutter build web --release --dart-define=FLAVOR=dev --dart-define=RECAPTCHA_SITE_KEY='$site_key' --dart-define=SENTRY_DSN='$sentry_dsn' --source-maps && bash .github/scripts/move_source_maps.sh"
  [ "$FAILED" -eq 0 ] && step "Deploy Worker ourmoney-dev" npx --yes "wrangler@$WRANGLER_VERSION" deploy
  step "Functions build" bash -c "npm ci --prefix functions --silent && npm --prefix functions run build"
  [ "$FAILED" -eq 0 ] && step "Firebase deploy (dev)" npx --yes "firebase-tools@$FIREBASE_TOOLS_VERSION" deploy \
    --only firestore:rules,firestore:indexes,storage,functions --project dev --non-interactive
  printf '%s\n' "${RESULTS[@]}"
  return "$FAILED"
}

deploy_firebase_dev() {
  [ "$(git branch --show-current)" = main ] || { log "deploy-firebase-dev runs on main only"; exit 1; }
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
  *) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 1 ;;
esac
