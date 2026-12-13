<!-- bmad:context -->
<!-- Verified 2026-11-27 against 65fad96. Managed by bmad-project-context; edits inside this block are replaced on refresh. Keep anything you want preserved outside the markers. -->

## OurMoney

Family finance app replacing Money Manager (Realbyte) for a Vietnamese household: Flutter (Android + web in P1), Firebase (offline-first Firestore, Cloud Functions in TypeScript), Cloudflare hosting. No app code exists yet; Story 1.1 creates the scaffold. Planning lives in `_bmad-output/planning-artifacts/`, and its architecture spine is the binding technical contract.

## Policy

- Never push to `main`; work on a branch and merge through a PR only after CI passes. The `main` ruleset requires a PR with one review and the CI check; only Vuong's admin account bypasses them, for PR merges only (`gh pr merge --admin`), never for a direct push. A merge to `main` triggers CD to the test environment (Firebase project `dev`).
- CI/CD workflows use path filters so docs-only changes (`docs/`, `_bmad-output/`, `*.md`) trigger nothing; any code change triggers them.
- Every feature ships with unit tests; code that talks to an external system also gets integration tests; finished features get automation tests (`integration_test`).
- Integration and automation tests run on the Firebase Emulator Suite or mocks, never on the `dev`/`prod` projects or other live services.
- Before opening a PR: every test passes, `/security-review` is run, and temp files, scratch output and anything without lasting value are deleted.
- Before opening a PR, the automation tests pass on a local Android emulator or device against the Firebase Emulator (see "Running and verifying"); CI has no Android emulator. Exception, decided by Vuong on 2026-12-06: a `run_epic.sh --batch` epic runs them on web only (locally in its QA step, then in CI); the full Android run happens in one go with `--android-qa` every few epics and before each Play release. CI runs the same tests on web (headless Chrome) and posts their screenshots as a GIF in a PR comment; tests call `takeScreenshot` (`integration_test/support/screenshots.dart`) at the steps worth seeing.
- Ask Vuong before any destructive or risky command: force push, `git reset --hard`, history rewrite, deleting files outside the task, any `firebase deploy` to `prod` (deploys to `dev` are pre-authorized: do them, then report), data deletion, Play uploads, cloud resource or billing changes.
- Commit messages in English, Conventional Commits (`type(scope): summary`).
- Never commit generated files (`*.g.dart`, `*.freezed.dart`, `*.mocks.dart`, build output); keep them in `.gitignore` and regenerate them.
- Never put secrets in the app or the repo; Functions secrets go in Secret Manager.

## Where things are

- Sources, in precedence order when they disagree (under `_bmad-output/planning-artifacts/`): `prds/prd-our-money-management-2026-11-24/prd.md` → `architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md` → `ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md` and `DESIGN.md` → mockups. The spine overrides the PRD addendum and `docs/tong-quan-ky-thuat.md` on technical points.
- Stories: `_bmad-output/planning-artifacts/epics.md`; status: `_bmad-output/implementation-artifacts/sprint-status.yaml`.
- Before editing `lib/domain/ledger/`, `lib/data/firestore/`, `firestore.rules`, `storage.rules` or `functions/`, read spine AD-3 to AD-6, AD-12 and AD-20 to AD-22. Before editing `lib/domain/nutrition/` or `lib/data/firestore/nutrition/`, also read AD-35 and AD-36.
- Also read AD-30 before editing `lib/domain/events/`, and AD-10 and AD-31 before editing `lib/domain/money/` or `functions/src/market-prices/`.

## Running and verifying

- Toolchain: Flutter 3.50.1 / Dart 3.14.0, pinned in `pubspec.yaml` and CI; Node 24 (CI runs firebase-tools and wrangler on it; `functions/` and `test/rules/` are npm packages run on it, set up with `npm ci --prefix functions` and `npm ci --prefix test/rules`).
- Setup: `flutter pub get` (also generates `lib/l10n/gen/` from the ARB files), then `dart run build_runner build` (build_runner 2.17 no longer takes `--delete-conflicting-outputs`).
- Checks, same as CI: `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `flutter analyze`, `dart run tool/check_imports.dart`, `flutter test` (`--update-goldens` after an intended UI change).
- Run per flavor: Android `flutter run --flavor dev` or `--flavor prod`; web has no `--flavor`, so `flutter run -d chrome --dart-define=FLAVOR=dev`.
- Emulator (project `demo-ourmoney`, needs Java 21; never the global `firebase`): `npx firebase-tools@15.37.0 emulators:start --project demo-ourmoney`, then add `--dart-define=USE_EMULATOR=true` to a `dev` run (optional `EMULATOR_HOST`; `prod` with the flag stops with a `StateError`). Projects, web dart-defines (`RECAPTCHA_SITE_KEY`, `SENTRY_DSN`) and the console checklist: `docs/firebase-environments.md`.
- Build: `flutter build appbundle --flavor dev --release --obfuscate --split-debug-info=build/symbols/dev` (symbols per flavor); `flutter build web --release --dart-define=FLAVOR=prod --source-maps`.
- Automation tests always run against the Emulator, which must be running: `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` on an Android emulator or device (required before a PR, except in `--batch` epics; see Policy). Web, as CI runs it: start `chromedriver --port=4444`, then wrap `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d web-server --browser-name=chrome --headless --browser-dimension=390x844@2 --dart-define=FLAVOR=dev` in the same `emulators:exec`; screenshots land in `build/e2e_screenshots/`, and `dart run tool/make_e2e_gif.dart build/e2e_screenshots build/e2e/demo.gif` joins them.
- Rules tests live in `test/rules/` (`@firebase/rules-unit-testing`, Emulator); every rule needs one. Commands use `defineCommand` (`functions/src/command/`), which checks sign-in and writes `server_updated_at`, one filtered `audit_log` row and a structured log; their tests call the handler through `firebase-functions-test` on the Firestore Emulator.
- Rules and Commands, run before a PR (CI jobs for them are added by hand later): `npm --prefix functions run lint`, `npm --prefix functions run build`, then on the Emulator `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"`. With an Emulator already running (the `run_epic.sh` gate starts one, and `--batch` keeps one running for the whole story loop), run the two `npm --prefix ... test` commands directly and never start a second one with `emulators:exec` or `emulators:start`; the tests default to the ports in `firebase.json`.
- While implementing or fixing, run only the tests that cover the files you changed: `flutter test test/<path>_test.dart`, `node --test test/<name>.test.ts` inside `functions/`, `node --test --test-concurrency=1 <name>.test.ts` inside `test/rules/`. Run the full suites (`flutter test` and both `npm --prefix ... test`) once when the change is complete and once more after review fixes, not after every edit. A spec's Verification section lists each full command once.

## Conventions that differ from defaults

- Follow the spine's Ports & Adapters layout (`lib/app|presentation|domain|data|services`), Riverpod `@riverpod` codegen and freezed; ignore the `flutter-apply-architecture-best-practices` skill (no ChangeNotifier MVVM, no `ui/` folder).
- State: follow `docs/riverpod-guide.md` when adding or changing a provider, a screen or a list (derived data in providers, never in `build`; rows never watch the whole ledger; `.select`; lazy lists). Code review checks its section 9 checklist and reports each miss as a finding.
- Only `lib/data/` and `lib/services/impl/` import Firebase, AdMob or RevenueCat SDKs; `domain/` is pure Dart and returns `Result<T, Failure>` instead of throwing.
- All ledger writes go from a use case through `LedgerWriter`; screens read the household's single `LedgerStore`, never their own Firestore query.
- Icons come from `material_symbols_icons` (`Symbols.<name>_rounded`); the theme sets weight 300 and fill 0, a selected nav item passes `fill: 1`. Never Flutter `Icons.*` in `lib/` (`tool/check_imports.dart` fails on it). The one exception is category icons: Phosphor duotone through `DuotoneIcon` and the catalog in `lib/presentation/categories/category_icons.dart`.
- Money is a signed integer in the currency's minor unit plus a currency code, never `double`. The code is ISO 4217 or a gold code `XAU-<CHI|LUONG|GRAM>-<uuid v7>` (spine AD-31); minor digits come from the code, only in `domain/money/`. FX rates and gold prices are decimal strings (`fx_to_main`, `to_fx_to_main`) converted only by `domain/money/` functions.
- Market prices (`market_prices/latest`) are suggestions only: a household's current rate changes only by the owner's Apply or auto-apply setting (read through `effectiveRate`), and stored transactions never change.
- Group by `occurred_on` (`YYYY-MM-DD`); `occurred_at` is for sorting only, never for deriving the date.
- Never store derived values (balances, totals, net worth, carry-over); compute them in pure `domain/` functions and decide visibility and balance effect only via `ledgerVisibility` / `balanceContribution`.
- IDs are app-generated UUID v7 strings (UUID v5 only in the AD-7 cases), never Firestore auto-IDs or document references.
- Ledger documents use `edited_at` and `server_updated_at`, never `updated_at`; delete softly (`deleted_at`), hard-delete only inside a Command.
- `households/{hid}/private/{membership_id}/…` is readable by that membership only, with no exception for the owner; only `LedgerWriter` picks the zone and sets the `pf:` alias.
- Analytics, push, logs and error reports never carry amounts, notes, or account, category or fund names; nor meal data (food or dish names, quantities, kcal, weights, body measurements, profile names).
- Use Firestore `limit` only on non-ledger queries; never truncate data that feeds `LedgerStore`.
- Code, comments, identifiers and tests use plain, common English; UI strings go only through ARB (`vi`, `en`). Terms: Hộ = household, Thành viên = member, Chủ hộ = owner, Tài khoản tiền = account, Quỹ chung/riêng = shared/private fund, Giao dịch = transaction, Thu/Chi/Chuyển khoản = income/expense/transfer, Danh mục = category, Kỳ = period, Ngân sách = budget, Sổ = book, Định kỳ = recurring, Trả góp = installment, Đám tiệc = event, Khách mời = guest, Tiền mừng = gift money, Tài khoản vàng = gold account, Loại vàng = gold type, Giá quy đổi = conversion price, Giá thị trường = market price, Ăn uống = meals (code feature `nutrition`), Thực phẩm = food, Thực đơn = meal plan, Hồ sơ ăn uống = nutrition profile.
- Money Manager parity: for shared features, an explicit PRD statement wins; otherwise match Money Manager Android 4.13.3. Never "fix" the PRD's intentional differences, and never apply parity to OurMoney-only parts (household, roles, private funds, plans, AI).
- Story keys in `sprint-status.yaml` keep Vietnamese diacritics; after editing `epics.md`, rerun `bmad-sprint-planning` instead of hand-editing keys.

## Known pitfalls

- Never `git add -f` / `--force`: generated files (`*.g.dart`, `*.freezed.dart`, `*.mocks.dart`, `lib/l10n/gen/`) and `build/` are ignored on purpose. On 12/12/2026 an Epic 19 review session force-added 46 of them to `main`, so every later `build_runner` run left the tree dirty and stopped the pipeline.
- The family's real meal-planning workbook (`local/fitness/`, gitignored) is never committed, copied into fixtures, read by tests or logged; nutrition tests use the synthetic workbook from `test/fixtures/nutrition/generate_sample.py`.
- `dev` holds test data only; `prod` holds the family's real data from the first P1 release. Never write test data to `prod` or point tests or scripts at it; a deploy to `prod` is an "Ask Vuong" action. See `docs/firebase-environments.md`, "What each project holds".
- Use only this project's `bmad-*` skills; the user-wide `elcai-method:*` skills show up too but are not used here, and `install-elcai-method` would overwrite `_bmad/`.

<!-- /bmad:context -->

## Unattended story pipeline

- `tool/automation/run_epic.sh <epic>` (Git Bash) runs an epic's stories in order, one PR per story, with no human: `bmad-build-auto` → pre-PR gate (`/security-review`, the CI checks, Android automation tests) → push and PR → up to 3 CI-fix sessions → squash merge → CI on `main` → next story. `--dry-run` shows the next story; logs go to `build/automation/`.
- Every AI step is a fresh `claude -p` session limited by `tool/automation/claude-settings.json`. Those sessions never push, open, edit or merge PRs, switch branches or edit `.github/`; the script does the git and GitHub steps, and stops if a session changed the branch or any remote branch. A story that needs a workflow change is finished by hand.
- `--batch` runs the whole epic on one branch `auto/epic-<n>` and one PR: per story `bmad-build-auto` → quick checks (`tool/automation/local_ci.sh quick`) → mark done, with no follow-up review session per story; then once `/security-review` → `/bmad-code-review` of the epic diff (the only review pass) → `/bmad-qa-generate-e2e-tests` with screenshots, the Linux goldens and the web automation run (the Android run only with `--android-qa`) → one PR for the epic (no PR per story) → CI on GitHub, with up to 3 fix sessions → squash merge → CI on `main` (its CD deploys the `dev` web) → `local_ci.sh deploy-firebase-dev` deploys Rules, indexes and Functions to `dev`.
- In `--batch`, a story's build session runs only the tests of the files it changed and updates only Windows goldens: no full suites (quick checks run them right after), no Android or web automation tests and no Linux goldens (the epic QA step runs them once). These rules come from `BATCH_BUILD_RULES` in `run_epic.sh` and override the spec's Verification section there.
- Speed-ups (13/12/2026): after a batch story, `local_ci.sh quick` skips the Functions and Rules steps when nothing under `functions/`, `test/rules/`, the Rules, indexes or `firebase.json` changed since the last story; the epic QA step runs the full `flutter test` no more (quick checks and CI do). In CI the jobs run in parallel, and a push to `main` whose tree is exactly a pull request head that passed CI skips the tests and builds and only deploys.
- `--through <story>` (e.g. `--through 5.5`) ends the run at that story, so an epic whose last story waits on manual steps can ship the rest: later stories stay as they are, and the review, QA and PR cover only the stories up to it.
- `LOCAL_CI=1` (only when GitHub Actions cannot run, e.g. out of minutes) replaces GitHub Actions: `tool/automation/local_ci.sh check <pr>` runs every `ci.yml` job on this machine and posts the results and GIF on the PR; after the merge, `local_ci.sh deploy-dev` deploys the `dev` web build (needs `wrangler login`) and Rules, indexes and Functions to `dev`.
- Vuong authorizes this script, and only it, to push `auto/story-*` and `auto/epic-*` branches and to squash-merge their PRs once CI (or, with `LOCAL_CI=1`, local CI) passes. Everything else in the "Ask Vuong" list still needs Vuong.
- It stops for a human when a story is blocked or needs an "Ask Vuong" action, the gate fails, CI fails 3 times, the PR conflicts with `main`, or `main` goes red. Fix the cause on the story branch, commit, and rerun; it resumes from the branch, the spec status and any open PR.
- Needs `gh`, `claude`, `jq`, `flutter`, `adb` and `chromedriver` on the PATH, and a running Android emulator or device (`ANDROID_DEVICE` to choose one) except for `--batch` without `--android-qa`.
