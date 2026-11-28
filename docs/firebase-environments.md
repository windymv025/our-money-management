# Firebase environments and Emulator

Story 1.2. Binding decisions: architecture spine AD-15, AD-16, AD-17, AD-18.

## Projects

| | `dev` | `prod` |
| --- | --- | --- |
| Firebase project ID | `ourmoney-dev` (number 1082539481188) | `ourmoney-prod` (number 1029321711137) |
| Alias in `.firebaserc` | `dev` | `prod` |
| Android app | `com.ourmoney.app.dev` | `com.ourmoney.app` |
| Web app | one web app | one web app |
| Region | `asia-southeast1` (Firestore `(default)`, Storage, Functions) | `asia-southeast1` |
| Plan, budget | Blaze, 5 USD/month, alerts at 50/90/100% | Blaze, 20 USD/month, alerts at 50/90/100% |
| App Check | monitor only until Story 1.5, then enforce | enforced from the start |
| Used by | flavor `dev` (Android `--flavor dev`, web `FLAVOR=dev`), the web preview on Cloudflare | flavor `prod` |

The Emulator uses project `demo-ourmoney` (alias `emulator`, also
`default`, so a `firebase` command without `--project` never touches a real
project). The `demo-`
prefix means no real project exists: nothing can reach `dev` or `prod`, and CI
needs no credentials.

Client configuration is committed: `lib/services/impl/firebase/firebase_options_{dev,prod}.dart`
and `android/app/src/{dev,prod}/google-services.json`. These are public
identifiers, protected by App Check, Security Rules and API key restrictions.
Regenerate them with `flutterfire configure` only if the apps change.

## How the app picks its backend

`main()` resolves the flavor, then `currentBackendTarget(flavor)`
(`lib/services/backend_target.dart`):

| Build | Backend |
| --- | --- |
| `--flavor dev` | project `ourmoney-dev`, App Check debug provider |
| `--flavor prod` / web `FLAVOR=prod` | project `ourmoney-prod`, App Check Play Integrity (Android) / reCAPTCHA Enterprise (web) |
| `--flavor dev --dart-define=USE_EMULATOR=true` | project `demo-ourmoney` on the Emulator, no App Check |
| `FLAVOR=prod` + `USE_EMULATOR=true` | does not start: `StateError` before `runApp` |

Emulator host: `EMULATOR_HOST` if given, otherwise `10.0.2.2` on Android
(the Android emulator's address for the development machine) and
`localhost` on web. Ports: Auth 9099, Firestore 8080, Functions 5001,
Storage 9199, Emulator UI 4000 (`firebase.json`). The `dev` Android build
allows plain HTTP only to `10.0.2.2`, `localhost` and `127.0.0.1`
(`android/app/src/dev/res/xml/network_security_config.xml`); on a physical
device use `adb reverse tcp:8080 tcp:8080` (and the other ports) with
`EMULATOR_HOST=localhost`.

`FirebaseBackendInitializer` (`lib/services/impl/firebase/`) does the work;
`app/bootstrap.dart` only sees the `BackendInitializer` interface. If
initialization fails or takes more than 15 seconds, the error goes to the
`ErrorReporter` and the app still opens.

On Android the native `FirebaseInitProvider` is removed from the manifest, so
the default Firebase app is always created from Dart with the options of the
flavor (or of `demo-ourmoney`), never from `google-services.json` at process
start. Side effect: a native crash before Dart starts is not reported.

Web build settings come from dart-defines, never from the repo:

- `RECAPTCHA_SITE_KEY`: reCAPTCHA Enterprise site key for App Check on web.
  Without it, `dev` uses the App Check debug provider; `prod` fails to
  initialize with a `StateError` naming `RECAPTCHA_SITE_KEY` (reported to the
  `ErrorReporter`), because `prod` enforces App Check and would reject every
  request.
- `SENTRY_DSN`: Sentry project for web error reports. Without it, web error
  reports are dropped (a warning is logged).

CI reads them from the repository variables `RECAPTCHA_SITE_KEY_DEV` and
`SENTRY_DSN_WEB`.

## Running the Emulator

The global `firebase` command is not used; firebase-tools is pinned and run
through `npx`. The Firestore and Storage emulators need Java 21.

```sh
# Emulator Suite with the UI at http://localhost:4000
npx firebase-tools@15.37.0 emulators:start --project demo-ourmoney

# App against the Emulator
flutter run --flavor dev --dart-define=USE_EMULATOR=true
flutter run -d chrome --dart-define=FLAVOR=dev --dart-define=USE_EMULATOR=true

# Automation tests (Android emulator or device), as before a PR
npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"
```

Automation tests always start on the Emulator: `integration_test/app_test.dart`
sets the Emulator target itself and does not read `USE_EMULATOR` (it reads
`EMULATOR_HOST`, for a physical device with `adb reverse`). The
`emulators:exec` command above starts the Emulator, runs the tests and stops
it again; run without it, the tests fail. The placeholder `firestore.rules` and
`storage.rules` deny everything; the real rules and their tests come with
Story 1.2b.

## Error reports (AD-17): Crashlytics on Android, Sentry on web

Checked on 2026-11-28 with `firebase_crashlytics` 6.1.0: the Flutter plugin
declares only Android, iOS and macOS. There is no Flutter web implementation,
so the Crashlytics web SDK (preview) cannot be reached from Flutter without
writing a JavaScript interop layer of our own. Decision: **web uses Sentry**
(the Dart `sentry` package 10.7.0, so no native Sentry SDK goes into the
Android app), Android keeps Crashlytics.

- Every report goes through `ConsentGatedErrorReporter`, which wraps the sink
  in `ScrubbingErrorSink` (AD-15): only the error type name and the stack
  leave the device; the message and `reason` are dropped. Type names are
  obfuscated in release builds and need the symbols to read.
- Collection is off at every start: the Android manifest sets
  `firebase_crashlytics_collection_enabled=false` and the initializer calls
  `setCrashlyticsCollectionEnabled(false)`. Sentry is not even started until
  collection is enabled. Only `ErrorReporter.setCollectionEnabled(true)`
  (Story 1.6, after consent) turns the SDK on, and `false` turns it off again.
- Sentry runs with the plain Dart `Sentry.init`, not `SentryFlutter.init`, so
  it installs no error handlers of its own; `beforeSend` drops every event
  that did not come through the sink, and there are no breadcrumbs and no
  default PII.
- Android release builds do not upload R8 mapping files to Crashlytics
  (`mappingFileUploadEnabled = false`), so CI never writes to a real project.
  This is turned on with the Play release pipeline (Epic 5).

## Android backup (AD-15)

`allowBackup="false"`, `fullBackupContent="false"` and
`dataExtractionRules` (`res/xml/data_extraction_rules.xml`) exclude every app
data domain from cloud backup and device transfer, because the Firestore
cache holds financial data.

## Web hosting and previews (AD-18)

`wrangler.jsonc` defines the Cloudflare Worker `ourmoney-dev`, serving
`build/web` as static assets with single-page-application fallback. The CI
job `web-preview` always builds flavor `dev` and moves the source maps out
before upload:

- same-repo PR: `wrangler versions upload --preview-alias pr-<number>`, and
  one PR comment (updated on every push) with the preview URL;
- push to `main`: `wrangler deploy`, the main version of the Worker.

Fork PRs and runs without the secrets `CLOUDFLARE_API_TOKEN` and
`CLOUDFLARE_ACCOUNT_ID` skip the upload and stay green. Preview versions need
an existing Worker: until the first push to `main` deploys it, PR previews
are skipped with a notice and the job stays green.

## Console checklist (Vuong)

Done by the agent on 2026-11-28 (Firebase MCP): projects `ourmoney-dev` and
`ourmoney-prod`, Android and web apps, client configuration.

Still to do in the consoles:

- [ ] Blaze plan on both projects; budgets dev 5 USD and prod 20 USD per
  month with alerts at 50/90/100% to the email Vuong chooses.
- [ ] Firestore database `(default)` in `asia-southeast1` on both projects,
  created in production mode (deny all).
- [ ] Cloud Storage bucket in `asia-southeast1` on both projects, created in
  production mode (deny all).
- [ ] Authentication turned on (providers come with Story 1.5).
- [ ] reCAPTCHA Enterprise site key for web per project; allowed domains
  `localhost`, the `workers.dev` preview domain (`*-ourmoney-dev.<subdomain>.workers.dev`)
  and later the production domain. Put the dev key in the repository
  variable `RECAPTCHA_SITE_KEY_DEV`.
- [ ] App Check: register Play Integrity (needs the SHA-256 of the signing
  key), reCAPTCHA Enterprise, and debug tokens for development devices.
  Enforce on `prod` now; on `dev` monitor only until Story 1.5.
- [ ] Sentry account and project for web; put the DSN in the repository
  variable `SENTRY_DSN_WEB`.
- [ ] Cloudflare API token with "Workers Scripts: Edit"; GitHub secrets
  `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.

Acceptance checks that need these steps: App Check tokens accepted on `dev`
and `prod`, Crashlytics `dev` receiving no report before consent and a
message-free report after `setCollectionEnabled(true)`, and the PR preview URL
opening the `dev` web build.
