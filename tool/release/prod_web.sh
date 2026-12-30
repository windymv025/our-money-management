#!/usr/bin/env bash
# Releases the `prod` web app by hand (docs/firebase-environments.md, "Web
# release on prod"). `prod` holds the family's real data: every deploy is an
# "Ask Vuong" action and needs --confirm-prod.
#
#   prod_web.sh check             read only: what is still missing
#   prod_web.sh build             builds build/web-prod, deploys nothing
#   prod_web.sh deploy-firebase --confirm-prod
#       Firestore Rules and indexes, Storage rules and Functions
#   prod_web.sh deploy-web --confirm-prod
#       builds, then deploys the Cloudflare Worker `ourmoney`
#
# Deploys run only from a clean checkout of origin/main. Public build values
# come from the repository variables RECAPTCHA_SITE_KEY_PROD (required),
# SENTRY_DSN_WEB and WEB_PUSH_VAPID_KEY_PROD (optional).
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
PROJECT=ourmoney-prod
BUILD_DIR=build/web-prod
SECRETS=(MCP_TOKEN_PEPPER PROMO_CODE_PEPPER REVENUECAT_WEBHOOK_SECRET)
FIREBASE=(npx --yes firebase-tools@15.37.0)
WRANGLER=(npx --yes wrangler@4.159.0)

die() { echo "prod_web: $*" >&2; exit 1; }
variable() { gh variable get "$1" 2>/dev/null || true; }

require_confirm() {
  [ "${1:-}" = --confirm-prod ] || die "$PROJECT holds real data: add --confirm-prod (an \"Ask Vuong\" action)"
}

require_released_main() {
  [ -z "$(git status --porcelain)" ] || die "the working tree is not clean"
  git fetch --quiet origin main
  [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || die "HEAD is not origin/main"
}

# What AdSense checks on the site: who may sell its ads (ads.txt) and which
# account owns it (a meta tag; the ad script itself loads only behind the gate).
adsense_site_files() {
  local client=$1 dir=$2
  echo "google.com, ${client#ca-}, DIRECT, f08c47fec0942fa0" >"$dir/ads.txt"
  sed -i "s|<meta charset=\"UTF-8\">|&\n  <meta name=\"google-adsense-account\" content=\"$client\">|" "$dir/index.html"
  grep -q google-adsense-account "$dir/index.html" || die "could not add the AdSense meta tag"
}

build() {
  local site_key name adsense_client
  adsense_client=$(variable ADSENSE_CLIENT)
  [ -z "$adsense_client" ] || [[ "$adsense_client" =~ ^ca-pub-[0-9]{10,20}$ ]] || die "ADSENSE_CLIENT is not a ca-pub- ID"
  site_key=$(variable RECAPTCHA_SITE_KEY_PROD)
  [ -n "$site_key" ] || die "repository variable RECAPTCHA_SITE_KEY_PROD is not set; the prod web app does not start without it"
  for name in SENTRY_DSN_WEB WEB_PUSH_VAPID_KEY_PROD; do
    [ -n "$(variable "$name")" ] || echo "prod_web: warning: $name is not set or could not be read" >&2
  done
  flutter pub get
  dart run build_runner build
  flutter build web --release --wasm --source-maps --output="$BUILD_DIR" \
    --dart-define=FLAVOR=prod \
    --dart-define=RECAPTCHA_SITE_KEY="$site_key" \
    --dart-define=SENTRY_DSN="$(variable SENTRY_DSN_WEB)" \
    --dart-define=WEB_PUSH_VAPID_KEY="$(variable WEB_PUSH_VAPID_KEY_PROD)" \
    --dart-define=ADSENSE_CLIENT="$adsense_client" \
    --dart-define=ADSENSE_SLOT_BANNER="$(variable ADSENSE_SLOT_BANNER)"
  [ -z "$adsense_client" ] || adsense_site_files "$adsense_client" "$BUILD_DIR"
  bash .github/scripts/move_source_maps.sh "$BUILD_DIR"
}

check() {
  local missing=0 tmp secret
  report() { if [ "$1" = 0 ]; then echo "ok       $2"; else echo "MISSING  $2"; missing=1; fi; }
  tmp=$(mktemp -d)
  # Each lookup is an independent network call, so they run at the same time.
  for secret in "${SECRETS[@]}"; do
    "${FIREBASE[@]}" functions:secrets:describe "$secret" --project "$PROJECT" >"$tmp/$secret" 2>&1 &
  done
  "${FIREBASE[@]}" firestore:backups:schedules:list --project "$PROJECT" --json >"$tmp/backups" 2>&1 &
  node -e 'require("node:dns/promises").resolveNs("wmv.io.vn").then((ns) => console.log(ns.join("\n")), () => {})' >"$tmp/ns" 2>&1 &
  "${FIREBASE[@]}" functions:list --project "$PROJECT" --json >"$tmp/functions" 2>&1 &
  wait
  grep -q 'ns\.cloudflare\.com' "$tmp/ns"; report $? "domain wmv.io.vn served by Cloudflare"
  [ -n "$(variable RECAPTCHA_SITE_KEY_PROD)" ]; report $? "repository variable RECAPTCHA_SITE_KEY_PROD"
  for secret in "${SECRETS[@]}"; do
    grep -q ENABLED "$tmp/$secret"; report $? "Functions secret $secret"
  done
  grep -q '1209600s' "$tmp/backups"; report $? "daily Firestore backup kept for 14 days"
  grep -q '"recordConsent"' "$tmp/functions"; report $? "Functions deployed"
  ! grep -q 'RELEASE-GATE' web/privacy/index.html; report $? "privacy policy without RELEASE-GATE marks"
  rm -r "$tmp"
  echo "Not checked here: App Check, authorized domains, Remote Config, config/app (see the doc)."
  return "$missing"
}

case "${1:-}" in
  # The checks report failures themselves instead of stopping at the first.
  check) set +e; check ;;
  build) build ;;
  deploy-firebase)
    require_confirm "${2:-}"
    require_released_main
    npm ci --prefix functions --silent
    "${FIREBASE[@]}" deploy --project "$PROJECT" --non-interactive \
      --only firestore:rules,firestore:indexes,storage,functions
    ;;
  deploy-web)
    require_confirm "${2:-}"
    require_released_main
    build
    "${WRANGLER[@]}" deploy --config wrangler.prod.jsonc
    ;;
  *) die "usage: prod_web.sh check | build | deploy-firebase --confirm-prod | deploy-web --confirm-prod" ;;
esac
