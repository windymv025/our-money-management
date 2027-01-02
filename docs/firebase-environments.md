# Firebase environments and Emulator

Stories 1.2 and 1.2b. Binding decisions: architecture spine AD-5, AD-6, AD-15,
AD-16, AD-17, AD-18.

## Projects

| | `dev` | `prod` |
| --- | --- | --- |
| Firebase project ID | `ourmoney-dev` (number 1082539481188) | `ourmoney-prod` (number 1029321711137) |
| Alias in `.firebaserc` | `dev` | `prod` |
| Android app | `com.ourmoney.app.dev` | `com.ourmoney.app` |
| Web app | one web app | one web app |
| Region | Firestore `(default)` and Functions `asia-southeast1`; Storage `us-east1` | same as `dev` |
| Plan, budget | Blaze, 100,000 VND/month, alerts at 50/90/100% | Blaze, 100,000 VND/month, alerts at 50/90/100% |
| App Check | monitor only until sign-in is checked on `dev` (Story 1.5), then enforce | enforced from the start |
| Used by | flavor `dev` (Android `--flavor dev`, web `FLAVOR=dev`), the web preview on Cloudflare | flavor `prod` |

Cloud Scheduler bills each job per month, paused or not, after 3 free ones per
billing account. So `dev` deploys no scheduled function; all six are left
out by `omitsJob`
(`functions/src/command/scheduled_jobs.ts`, 02/01/2027). On `dev` market prices stay
as they were, no reminder is pushed, plans and proposals do not expire, interrupted account moves are not
resumed and admin statistics stay as they were. To test one of these there,
take out its `omit` line and deploy, then delete the function again.
`prod` also runs without `sendDueReminders` (no web push key yet, so no web
reminder) and, while no AI is connected, `expireProposals` (the app and the
rules check `expires_at` themselves) and `cleanupMcpOAuth`. Take the name out of `UNUSED_JOBS` and deploy
before turning on the web reminder or connecting an AI on `prod`.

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
- `WEB_PUSH_VAPID_KEY`: the public Web Push key pair of the project (Firebase
  console › Project settings › Cloud Messaging › Web Push certificates,
  "Generate key pair"). It is a public key, not a secret. Without it the web
  build has no bookkeeping reminder (Story 12.3): the Settings row is hidden.

CI reads the first two from the repository variables `RECAPTCHA_SITE_KEY_DEV`
and `SENTRY_DSN_WEB`. A repository variable `WEB_PUSH_VAPID_KEY_DEV` for the
third, and its `--dart-define` in the web build steps of the workflows, are
added by hand (a story session never edits `.github/`); until then CI web
builds have no reminder row.

### Web reminder (Story 12.3)

The web bookkeeping reminder is a Web Push. `sendDueReminders` (a scheduled
function, `asia-southeast1`, every 5 minutes) reads
`users/{uid}/devices/{deviceId}` where `reminder_enabled` is true, and sends a
data-only message through Firebase Cloud Messaging to the `push_token` of each
device whose time (in its `time_zone`) has come within the last 30 minutes and
that was not sent today (`reminder_last_sent_on`). The worker
`web/push/sw.js` (scope `/push/`, apart from the app shell worker of Story
1.9) shows it and opens the expense form on tap. Deploying it needs the Cloud
Scheduler API on the project (the Blaze plan has it; `firebase deploy --only
functions` enables it) and the Rules and indexes
(`--only firestore:rules,firestore:indexes`): the collection group query on
`devices.reminder_enabled` needs the field override in `firestore.indexes.json`.

## Running the Emulator

The global `firebase` command is not used; firebase-tools is pinned and run
through `npx`. The Firestore and Storage emulators need Java 21.

```sh
# Emulator Suite with the UI at http://localhost:4000
npx firebase-tools@15.37.0 emulators:start --project demo-ourmoney

# App against the Emulator
flutter run --flavor dev --dart-define=USE_EMULATOR=true
flutter run -d chrome --dart-define=FLAVOR=dev --dart-define=USE_EMULATOR=true

# Automation tests (Android emulator or device), as before a PR; build the
# Commands first so the Functions Emulator loads recordConsent
npm ci --prefix functions && npm --prefix functions run build
npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"

# The Functions Emulator has no Secret Manager: createMcpToken and the OAuth
# Commands (Epic 14) need a local value in functions/.secret.local (not
# committed), before the Emulator starts:
echo "MCP_TOKEN_PEPPER=local-only-$(openssl rand -hex 24)" > functions/.secret.local

# With --only, keep functions in the list, or S2 cannot save consent
npx firebase-tools@15.37.0 emulators:exec --only auth,firestore,functions,storage --project demo-ourmoney "flutter test integration_test --flavor dev"
```

Automation tests always start on the Emulator: `integration_test/app_test.dart`
sets the Emulator target itself and does not read `USE_EMULATOR` (it reads
`EMULATOR_HOST`, for a physical device with `adb reverse`). The
`emulators:exec` command above starts the Emulator, runs the tests and stops
it again; run without it, the tests fail.

If the Firestore Emulator stops at start with `Unable to establish loopback
connection` in `firestore-debug.log` (seen on Windows when Java cannot connect
to a Unix domain socket under `%TEMP%`), point Java's socket folder at a path
that does not exist, for example
`JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\no-such-folder`; Java then
falls back to a TCP loopback connection.

## Security rules and Commands (Story 1.2b)

- `firestore.rules`: default deny, so a path without a rule is refused to every
  client. Only the server writes `config/app`, `consents/{id}` and
  `audit_log/{id}`. Signed-in clients may read `config/app` (the outbox reads
  `min_write_schema` to tell why a write was refused, AD-12; the app reads
  the terms version, Story 1.6) and their own `consents` records (a query
  must filter on `uid ==` their uid); no client reads `audit_log`. Each
  user reads and writes their own settings in `users/{uid}` (Story 1.7,
  below), and the one server clock document `users/{uid}/clock/now`
  (Story 3.12: only its owner writes `{at}` equal to the server time and
  reads it back; nobody lists or deletes it), and their own note
  suggestions `users/{uid}/note_suggestions/{id}` (Story 3.15, below: only
  their owner reads and writes them, lists need a `limit` of at most 500,
  no client deletes them). Later stories open their own paths.
- `storage.rules`: default deny on every object until the receipt photo story
  (AD-19).
- `functions/` (TypeScript, Node 24, region `asia-southeast1`): every Command
  is written with `defineCommand` (`src/command/define_command.ts`). It
  enforces App Check (AD-6; skipped only on the Functions Emulator of a
  `demo-*` project, see Consent below), refuses callers that are
  not signed in, runs the Command in one Firestore transaction that adds
  `server_updated_at` to each write, writes one `audit_log` row with only
  `command`, `uid`, `household_id`, `target_ids`, `result`, `failure_code` and
  `server_time`, and turns any error that is not an `HttpsError` into
  `internal`. Its structured logs carry no request data: `command_succeeded`
  (INFO), `command_failed` (ERROR), `command_rejected` (WARNING, caller not
  signed in) and `audit_log_failed` (ERROR, the audit row could not be
  written). The first exported Command is `recordConsent` (Story 1.6).

Tests run on the Emulator only (project `demo-ourmoney`):

```sh
npm ci --prefix functions && npm ci --prefix test/rules
npm --prefix functions run lint && npm --prefix functions run build
npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"
```

With an Emulator already running, `npm --prefix functions test` and
`npm --prefix test/rules test` work on their own; they read
`FIRESTORE_EMULATOR_HOST` and `FIREBASE_STORAGE_EMULATOR_HOST`, defaulting to
the ports above. The Command tests call the handler through
`firebase-functions-test`, so they need the Firestore Emulator but not the
Functions Emulator. CI jobs for these tests, and deploying the rules to `dev`,
are set up by hand after Story 1.2b.

## Sign-in (Story 1.5)

`FirebaseAuthService` (`lib/services/impl/firebase/`) is the only code that
talks to Firebase Auth; screens see the `AuthService` interface.

- Providers on both projects: Email/Password (without email link) and
  Google. Nothing else (no Apple, no phone, no anonymous).
- Google on web uses `signInWithPopup` (AD-18, never redirect). The popup
  needs the page's domain in Authentication > Settings > Authorized domains:
  `localhost` and the `workers.dev` main domain are there on `dev`; a
  `pr-<number>` preview needs its own entry (the list takes no wildcard).
  Email sign-in works on every domain.
- Google on Android uses `signInWithProvider` (the Firebase browser flow in
  a Custom Tab, no `google_sign_in` package). It needs the SHA-1 and SHA-256
  of the signing key on the Firebase Android app, then a fresh
  `google-services.json`. Done for the local debug keystore on `dev` and for
  the `prod` signing key (see "Android APK on `prod`"). A missing SHA shows as "Không đăng
  nhập được" in the app.
- Signing in and resetting a password do not tell whether an email has an
  account: wrong password, unknown email, malformed email and a disabled
  account give one message, and a password reset always answers the same.
  Creating an account does tell, on purpose: it says "Email này đã có tài
  khoản" and offers sign-in and password reset. A new account gets a
  verification email but can use the app unverified.
- Verification and password reset emails are sent in the language the app
  is shown in (`setLanguageCode`, `vi` or `en`, see User settings below)
  with the console's email templates.
- An unexpected sign-in failure (Google, email sign-in or account creation)
  is passed to the `ErrorReporter` as `SignInFailedError(method, code)` with
  the reason `sign-in failed`. It carries only the action and the Firebase
  error code (for example `popup-blocked`, `unauthorized-domain`, or
  `internal-error` for a missing SHA on Android), never the message, the
  email or the password. Note: `ScrubbingErrorSink` (AD-15) still sends only
  the error type name and the stack, so today the code is visible in debug
  logs but does not reach Crashlytics or Sentry.
- "Máy dùng chung" (web only, off by default): before signing in, Auth
  persistence is set to `Persistence.NONE` (the session lives in memory;
  reloading or closing the tab signs out) and Firestore to
  `persistenceEnabled: false` (memory cache). The Firestore setting only
  works before the first Firestore use, so nothing reads Firestore before
  sign-in. A restored session at start is therefore never a shared-computer
  one.
- Automation tests sign up and sign in with email on the Auth Emulator
  (`integration_test/app_test.dart`); Google sign-in cannot run there and is
  covered by unit and widget tests with a fake.

## Consent (Story 1.6)

After sign-in the app shows S2 (`/consent`) until the user has consented to
the current terms; nothing else in the app opens before that.

- **Command `recordConsent`** (`functions/src/commands/record_consent.ts`)
  takes exactly `{policy_version, locale, platform, app_version, choices:
  {core, analytics, error_reports}}` (`locale` `vi`/`en`, `platform`
  `android`/`web`, `core` must be `true`). Any other shape fails with
  `invalid-argument`; a `policy_version` that is not the current one fails
  with `failed-precondition` and writes nothing.
- **Records:** one `consents/{id}` per purpose (`core`, `analytics`,
  `error_reports`), `id` a UUID v7 chosen by the server, with `id`, `uid`,
  `purpose`, `accepted`, `policy_version`, `locale`, `platform`,
  `app_version`, `server_time` (server clock) and `server_updated_at`. The
  audit row holds only the three IDs. Only the Command writes them; a
  signed-in user reads their own (the app needs them to decide whether S2
  shows) and nobody reads another user's.
- **Current terms:** `config/app.policy_version`, a positive integer; a
  missing document or field, or any other value, counts as `1`, in the app
  and in the Command alike. It must be a field of type **number**: the
  console creates new fields as strings by default, and a string such as
  `"2"` silently counts as `1`. To ask everyone to consent again, raise it by
  one in the console (Vuong, on `dev` first, then `prod`): open apps go back
  to S2 with the earlier optional choices filled in.
  `config/app.privacy_policy_url` (a field of type string) is the privacy
  policy link (`https://` only); while it is not set, S2, S34 and S8 open
  the page the web app serves, `<web origin>/privacy/` (Story 5.5, see
  "Public account deletion page and privacy policy" below), and show
  "Chưa mở được chính sách bảo mật" only when there is no web origin
  either or the browser fails.
- **Error reports and Analytics** are turned off at every start on Android
  (both SDKs keep the last setting across launches, overriding the
  manifest), and stay off while the consent state is
  loading, failed, missing or signed out, and turn on only for the purposes
  the user accepted (`ErrorReporter.setCollectionEnabled`,
  `AnalyticsService.setCollectionEnabled`). Analytics exists on Android only:
  the manifest turns collection off at start
  (`firebase_analytics_collection_enabled=false`), never collects the
  Advertising ID (`google_analytics_adid_collection_enabled=false`,
  `google_analytics_default_allow_ad_personalization_signals=false`, and the
  `AD_ID` permission removed). Web has no Analytics (no `measurementId`) and
  never calls `FirebaseAnalytics`. No Analytics event is logged yet.
- **App Check on the Emulator:** a `demo-*` project cannot issue App Check
  tokens, so `defineCommand` skips `enforceAppCheck` only when
  `FUNCTIONS_EMULATOR=true` **and** the project starts with `demo-`
  (`appCheckEnforced`); everywhere else it is enforced.
- **Automation tests:** the Android run (required before a PR) calls the real
  Command, so build the Commands before starting the Emulator
  (`npm ci --prefix functions && npm --prefix functions run build`); the
  test fails with that hint when `recordConsent` is not loaded. The CI web
  job does not build `functions/` yet (adding the two steps to
  `.github/workflows/ci.yml` is a manual change for Vuong), so on web without
  the Command the test writes the three records over the Firestore Emulator
  REST API with owner rights, as the Command would, and prints a notice.
- **Deployed to `dev`** by Vuong on 2026-11-29 (`--only
  firestore:rules,functions --project dev`). Still to do by Vuong: check S2
  on the `dev` build with an App Check debug token; `prod` only on purpose
  later.

## Households (Story 2.1)

After consent, a user with no active membership sees S3 (`/create-household`),
which calls the Command `createHousehold`
(`functions/src/commands/create_household.ts`). The app finds the user's
households with a collection-group query on `members` (`uid ==` the user).

- **Deploy together:** `firestore:rules`, `firestore:indexes` (the
  collection-group field override on `members.uid` in
  `firestore.indexes.json`) and the `createHousehold` function, for example
  `--only firestore:rules,firestore:indexes,functions --project dev`. The
  Emulator does not check indexes, so no test catches a missing one.
- **Until the index is deployed,** the household lookup fails with
  `failed-precondition` (reported to the error reporter with that code only)
  and signed-in users wait on the splash screen; a read error never opens
  S3.
- **Not deployed yet** to `dev` or `prod`: to do by Vuong, then check S3 and
  Home on the `dev` build; `prod` only on purpose later.

## Invite links (Story 2.3)

An invite carries a link `<origin>/join/<code>` and the code. On web the
origin is the page's own, so preview and production builds each link to
themselves. Builds that are not on the web (Android) take it from the
`WEB_ORIGIN` dart-define, for example
`--dart-define=WEB_ORIGIN=https://ourmoney.example`. Without it, `dev` links
to `https://ourmoney-dev.wmv.io.vn` and `prod` to `https://ourmoney.wmv.io.vn`
(`lib/app/flavor.dart`).

## Joining with an invite (Story 2.4)

S4 (`/join`, or the invite link `/join/<code>`) calls the Command
`redeemInvite` (`functions/src/commands/redeem_invite.ts`), first with
`join: false` to show the household and role, then with `join: true` to
join. The Command finds the invite by its code with a collection-group query
on `invites`.

- **Deploy together:** `firestore:indexes` (the collection-group field
  override on `invites.code` in `firestore.indexes.json`), `firestore:rules`
  and the `redeemInvite` function, for example
  `--only firestore:rules,firestore:indexes,functions --project dev`. The
  Emulator does not check indexes, so no test catches a missing one; until
  the index is deployed, every code is refused with an internal error.
- **`invite_attempts/{uid}`:** the wrong codes of each user
  (`failed_count`, `window_started_at`, `blocked_until`), written only by
  `redeemInvite`; no rule matches it, so clients can neither read nor write
  it. Five wrong codes within 15 minutes block the user for 15 minutes.
- **Automation tests:** the Android run makes a second account join through
  the invite link; it needs `redeemInvite` built, like the other Commands.
  The CI web run skips that part while it does not build `functions/`.
- **Not deployed yet** to `dev` or `prod`.

## Changing roles (Story 2.6)

S22 (`/household/members/<uid>`, opened by the owner from S21) calls two
Commands: `changeRole` (`functions/src/commands/change_role.ts`) makes
another member an editor or a viewer, and `transferOwnership`
(`functions/src/commands/transfer_ownership.ts`) makes them the owner and
the caller an editor, writing both roles and `households/{hid}.owner_uid`
in one transaction. The rules do not change: `members` and `households`
are written only by Commands.

- **Deploy:** the functions only, for example
  `--only functions --project dev`; no rule or index goes with them.
- **Until they are deployed,** changing a role or handing over ownership
  on S22 fails with an error message; nothing else is affected.
- **Automation tests:** the Android run changes the new member's role and
  hands the household over on S22; it needs both Commands built, like the
  other Commands. The CI web run skips that part while it does not build
  `functions/`.
- **Not deployed yet** to `dev` or `prod`.

## Removing members and leaving (Story 2.7)

The owner removes a member on S22 ("Xoá khỏi Hộ") through the Command
`removeMember` (`functions/src/commands/remove_member.ts`); a member who is
not the owner leaves from the end of S21 ("Rời Hộ") through
`leaveHousehold` (`functions/src/commands/leave_household.ts`). Both end
the membership in one transaction (`end_membership.ts`): `members/{uid}`
and `memberships/{membership_id}` get `status` (`removed` or `left`) and
`ended_at`, and the private zone `private/{membership_id}/…` is deleted
for good, and so are the member's note suggestions for that household
(`users/{uid}/note_suggestions` with its `household_id`, Story 3.15). The
member document stays, with its `display_name`. The owner
cannot leave (`failed-precondition`): they hand the household over first.
The rules do not change: an ended membership already reads nothing.

- **Deploy:** the functions only, for example
  `--only functions --project dev`; no rule or index goes with them.
- **Until they are deployed,** removing a member on S22 and "Rời Hộ" on
  S21 fail with an error message; nothing else is affected.
- **On the device:** when a membership ends while the app is open (or on
  this device after "Rời Hộ"), the app waits until its pending-change
  count is 0 (always 0 until the outbox of Epic 3 feeds it), then clears
  the Firestore cache (`terminate` + `clearPersistence`) and starts again:
  on Android it builds the app anew, on web it reloads the page.
- **Automation tests:** the Android run removes the new member, makes them
  leave, and removes them while their app is open; it needs both Commands
  built, like the other Commands. The CI web run skips that part while it
  does not build `functions/`.
- **Not deployed yet** to `dev` or `prod`.

## Deleting a household (Story 5.3)

The owner deletes a household from the end of S21 ("Xoá Hộ", or "Rời Hộ"
when alone) through the Command `deleteHousehold`
(`functions/src/commands/delete_household.ts`), after a sign-in within the
last 5 minutes (`auth_time`; the app asks to sign in again first). In one
transaction it writes the tombstones (`households/{hid}.deleted_at` and
`household_deleted_at` on every `members/*`) and the job
`jobs/delete_household:{hid}` (`status: running`); after the commit, in the
same call (timeout 540 seconds), it deletes the members' note suggestions for
the household and the whole `households/{hid}` tree (`recursiveDelete`,
every private zone included), then marks the job `done`. A call after an
interruption, by the same owner, continues the job without a new sign-in.
Nothing runs the job on its own: no trigger, no scheduler.

- **Rules:** `jobs/{id}` is closed to every client (`allow read, write: if
  false`). Members see the tombstone on their own member document through
  the collection-group rule; the household itself stays unreadable.
- **Deploy:** the functions and the rules, for example
  `--only functions,firestore:rules --project dev`.
- **On the device:** the owner's device clears itself without a notice; the
  other members see "Hộ <tên> đã bị xoá" (also when their membership is
  simply gone after being offline), with "Xuất ra file" and "Bỏ N thay
  đổi" while changes of that household wait, then the device is cleared.
- **Automation tests:** the Android run creates a test household and
  deletes it; the CI web run skips it (the restart reloads the page).
- **Not deployed yet** to `dev` or `prod`.

## Deleting an account (Story 5.4)

A user deletes their own account from S34 › Tài khoản › Xoá tài khoản (or
"Rút lại đồng ý xử lý dữ liệu" in S34 › Giới thiệu & pháp lý) through the
Command `deleteAccount` (`functions/src/commands/delete_account.ts`), after
a sign-in within the last 5 minutes, with `{new_owners}` (the new owner
chosen per household; a household left out gets the editor who joined
first, or else the member who joined first, never a child). In one
transaction it writes `users/{uid}` as `{deleted_at}` only, ends every
active membership (`status: left`, `display_name: "Thành viên cũ"`, the
owner role handed over), deletes as `deleteHousehold` every household where
the user is alone, and writes the job `jobs/delete_account:{uid}`
(`status: running`, the households and private zones to delete). After the
commit, in the same call (timeout 540 seconds), it revokes the refresh
tokens, deletes the private zones and those households (and finishes the
deletion of a household of the user that stopped halfway), every
sub-collection of `users/{uid}` and `invite_attempts/{uid}`, then the Auth
account, and marks the job `done`. A second call (no new sign-in needed)
continues an interrupted job. `consents/*` and `audit_log` stay.

- **Template:** `defineCommand` refuses every other Command with
  `permission-denied` for a uid whose `users/{uid}` has `deleted_at` (its ID
  token stays valid for up to an hour); only `deleteAccount` runs
  (`allowsDeletedCaller`).
- **Rules:** `users/{uid}/clock` and `users/{uid}/note_suggestions` refuse
  writes once `users/{uid}` has `deleted_at`, like `users/{uid}` itself; the
  household paths refuse the uid because its memberships are no longer
  `active`.
- **What stays, with no end date yet:** the tombstone `users/{uid}` (only
  `deleted_at` and `server_updated_at`), the job (the uid, its status and
  times), `consents/*` and the `audit_log` rows hold the uid and no name,
  email or amount. How long they are kept is still open (PRD Q7): Vuong
  settles it with legal advice and the privacy policy states it before the
  first release (the `consent-retention` paragraph of
  `web/privacy/index.html`, Story 5.5).
- **Tests:** `functions/test/delete_account.test.ts` needs the Auth
  Emulator too (port 9099 of `firebase.json`; `emulators:exec` and
  `emulators:start` start it), where it creates and deletes the test users.
- **On the device:** done, the device is cleared without waiting for the
  sync (the outbox is dropped) and opens S1, without the notices of the
  households that ended. An app that opens on an account with the tombstone
  calls `deleteAccount` once to continue the job, then clears the device.
- **Withdrawing consent:** S34 › Giới thiệu & pháp lý › Rút lại đồng ý turns
  usage statistics or error reports off with one `recordConsent` call (new
  records, the old ones untouched); withdrawing consent to data processing
  is deleting the account.
- **Deploy:** the functions and the rules, for example
  `--only functions,firestore:rules --project dev`.
- **Not deployed yet** to `dev` or `prod`.

## Public account deletion page and privacy policy (Story 5.5)

Both live on the web app's own Worker (Cloudflare Workers Static Assets),
so they share its domain:

- **`<web origin>/delete-account`** (S8): a route of the Flutter web app,
  outside the navigation shell and every sign-in, consent and household
  redirect. The user signs in with Google or email on the page (no account
  creation; on web the session stays in memory only), then "Xoá tài khoản"
  opens the same two steps as S37 and calls `deleteAccount` (Story 5.4).
  Once deleted the page says "Tài khoản này đã được xoá", and the page
  reload that ends the sign-out opens `/delete-account/done`, which says
  the same while nobody is signed in, with "Xoá một tài khoản khác" back to
  the sign-in. A Google sign-in that creates an account (a deleted or
  unknown Google account) deletes that account at once; if that fails, the
  user stays signed in on S8 with the error ("Thử lại" when offline) and can
  still tap "Xoá tài khoản". A deleted email account just gets "Email hoặc
  mật khẩu không đúng".
- **`<web origin>/privacy/`**: the static Vietnamese privacy policy,
  `web/privacy/index.html`, which `flutter build web` copies into
  `build/web` (no script, nothing loaded from elsewhere; `/privacy` is
  redirected to `/privacy/` by Static Assets). It links to
  `/delete-account`. The service worker (`web/sw.js`) leaves `/privacy` and
  everything below it to the browser, so the page never opens as the cached
  app shell, even offline.
- **Which policy link the app opens:** `config/app.privacy_policy_url` when
  set (see Consent above); otherwise `<origin>/privacy/`, where the origin
  is the one of invite links (the page's own on web; `WEB_ORIGIN` or the
  web app of the flavor on Android), so `config/app` needs nothing.
- **Google popup on S8** needs the page's domain in Authentication >
  Settings > Authorized domains: see "Web
  addresses" below.
- **Retention (PRD Q7) and contact**, decided by Vuong on 29/12/2026: the
  consent records, the action log and the deletion marker are kept 2 years
  after the account deletion, then deleted. No job deletes them yet: it must
  run before 29/12/2028. The page names the data controller and
  `contact@wmv.io.vn`.
- **Google Play:** both links go in the Data safety section of the Play
  listing in Story 5.6 (the deletion link and the privacy policy link), on
  the production domain.

## Live sync and offline (Story 2.8)

Every household screen reads through Firestore listeners, so a change made
on another device shows by itself, without pulling to refresh and without
any message (the snackbar of the user's own role change, Story 2.6, stays).
The data the user has opened once stays readable offline.

- **Cache (AD-2):** `FirebaseBackendInitializer` sets
  `firestoreCacheSettings` right after `Firebase.initializeApp` and before
  pointing at the Emulator: a persistent cache without a size limit
  (`Settings.CACHE_SIZE_UNLIMITED`) on Android and web, shared by every tab
  on web (`WebPersistentMultipleTabManager`).
- **"Máy dùng chung" (AD-15):** unchanged. The settings setter merges, so
  the shared-computer choice still switches to a memory cache as long as
  nothing has read Firestore yet (the app reads nothing before sign-in).
  **Emulator on web only:** `useFirestoreEmulator` creates the Firestore
  instance at start, so there the choice cannot change the cache any more
  and the web automation test runs on the persistent cache. Real projects
  do not call it.
- **Clearing the web cache with other tabs open:** `clearPersistence`
  fails (`failed-precondition`) while another tab holds the cache. Then
  `FirestoreLocalDataRepository` leaves `localStorage`
  `ourmoney.pending_cache_clear` (it holds only `1`), still reports
  `ClearLocalDataFailedError(code)`, and at the next start, before anything
  reads Firestore, `bootstrap` clears again (`clearLeftovers`); once that
  works it removes the mark and reloads the page once, so "Máy dùng chung"
  can still pick a memory cache. When that retry fails too (another tab of
  the app still holds the cache), the app runs on the instance the retry
  created, with the persistent cache, so in that session "Máy dùng chung"
  cannot switch to a memory cache. A tab that sees the user signed out by
  something else than its own sign-out (another tab, for example) reloads
  the page (`signedOutElsewhereProvider`): on S1 it no longer holds the
  cache.
- **Network state:** `ConnectivityService` (`lib/services/`), adapter
  `ConnectivityPlusService` on `connectivity_plus` (the network interfaces
  on Android, `navigator.onLine` on web; the plugin adds
  `ACCESS_NETWORK_STATE` to the Android manifest itself). A plugin error or
  an unknown state counts as online. It feeds the `offline-banner`
  ("Offline · sẽ đồng bộ khi có mạng", neutral, under the top bar or at the
  top of the content on screens without one), one screen-reader
  announcement per change ("Đã có mạng" when it comes back), and the check
  before every Command.
- **Commands offline (AD-5):** offline, `createHousehold`, `redeemInvite`
  (both `checkInvite`, when an invite link or code is opened, and joining),
  `changeRole`, `transferOwnership`, `removeMember`, `leaveHousehold`,
  `deleteHousehold`, `deleteAccount` and `recordConsent` fail at once with "Cần mạng…" and
  "Thử lại", without being called. A new invite is not written at all (no queued write, no queued
  revoke); revoking an invite is written and queued, and shows "Lời mời sẽ
  bị thu hồi khi có mạng" at once. A network that is up but goes nowhere (a captive
  portal) still waits for the SDK's 60-second timeout; that timeout is not
  shortened, because a Command that finished on the server while the
  client gave up would be reported wrongly.
- **Sync status:** Home shows "N Giao dịch chờ đồng bộ" and the sidebar
  "N thay đổi chờ đồng bộ" while changes wait to sync, and nothing at 0
  (never "all up to date"). The count is always 0 until the outbox of
  Epic 3 feeds it.
- **Automation tests:** on the Emulator, `_liveSyncAndOffline` adds a
  member, changes their role and adds an invite over REST, and expects each
  on S21 within 5 seconds (it prints the times); then goes offline
  (`ToggleConnectivityService` and `disableNetwork()`), and on Android builds
  the app again from the cache (Home with its Period card, S21 with the new
  member); a new invite says at once that it needs a connection.
- **Measuring NFR-2 on `dev` (not done yet):** two real devices signed in
  to the same household on `dev`, both online. For each kind of change
  (change a role on S22, make an invite on S21, a new member joins through
  an invite), 20 times: start a stopwatch on device A when the action is
  confirmed, stop it when device B shows the change. At least 95% (19 of
  20) must show within 5 seconds. Changing roles and joining need the
  Commands of Stories 2.4–2.7 deployed to `dev` first
  (`--only functions --project dev`).

Manual offline checks (Vuong):

- [ ] Android: open the household online, turn on flight mode, close the
  app and open it again: Home of the household with its Period card, S21
  with the members, the banner; S22 "đổi Vai trò" says "Cần mạng…" at once.
  Turn flight mode off: the banner goes, "Đã có mạng" is announced
  (TalkBack).
- [ ] Web (Chrome): open the household online, DevTools > Network >
  Offline, reload: the household opens from the cache with the banner.
- [ ] Web, two tabs: sign out in one; the other reloads to S1; the next
  start clears what was left.
- [ ] Safari on iPhone, opened from the Home Screen: open the household
  online, then flight mode and reopen: the household opens with the banner.

## Ledger sync (Story 3.3)

Binding decisions: spine AD-2, AD-4, AD-15, AD-21. While a household is
open, the app keeps one `LedgerStore` for it (`ledgerStoreProvider`, scoped
to the signed-in user, the household shown and their `active` membership);
another household, another user or sign-out disposes it, which closes every
listener and timer. Screens and reports will read only this store.

- **Channels:** delta listeners, `households/{hid}/accounts`,
  `/transactions`, `/account_groups`, `/categories`, `/history`,
  `/templates`, `/recurring_rules`, `/budgets`, `/day_notes`, `/events`,
  `/event_guests` and `/attachments` (shared book;
  groups since
  Story 3.4, categories since Story 3.6, the edit history since Story 3.12,
  transaction templates since Story 3.14, recurring rules since Story 8.1,
  budgets since Story 10.1, day notes since Story 11.3, receipt photos since Story 11.4,
  events and their guests since Story 15.1; an income or expense may carry an `event_id` in
  both zones),
  and `households/{hid}/private/{membershipId}/` `accounts`,
  `transactions`, `transfer_sides`, `history`, `templates`,
  `recurring_rules` and `attachments` (the signed-in member's private zone). No `limit`. An edit history entry's
  `before` / `after` read as the transactions of its zone (`pf:` resolved
  the same way); an entry whose `after` cannot be read is left out and
  reported once (`LedgerReadError(history)`). The history channels count
  for the store's first load.
- **Per channel:** first the whole collection from the cache
  (`Source.cache`, no server read), then a listener with metadata changes
  on `server_updated_at >= mark` (the whole collection at mark 0). A
  document already held at the same `(id, server_updated_at)` is skipped;
  `removed` changes are ignored (the ledger only soft-deletes).
- **Mark:** the highest `server_updated_at` (microseconds, read straight
  from the `Timestamp`) of a snapshot neither from the cache nor with
  pending writes; it never goes back. It is saved after each such snapshot
  in `shared_preferences` (`localStorage` on web) under
  `ourmoney.ledger_mark.{hid}.{zone}.{collection}` (`zone` is `shared` or
  the membership ID) as `{micros}:{count}`, where `count` is the number of
  documents the channel held. No user data.
- **Mark back to 0:** `FirestoreLocalDataRepository.clear()` and
  `clearLeftovers()` remove every `ourmoney.ledger_mark.` key **before**
  clearing the cache. At start, a cache holding fewer documents than the
  saved `count` (a cleared cache, or the memory cache of "Máy dùng chung")
  starts the channel from 0.
- **Reconciling:** after a channel's first snapshot from the server, then
  every hour, when its last snapshot had no pending writes: the server's
  `count()` is compared with the channel's; when they differ, the whole
  collection is read from the server (`Source.server`) and replaces the
  channel (a pending write, or a version newer than the read, stays).
  Offline or on any error the round is skipped, without a report.
- **Aliases (AD-4):** only the adapter resolves them, when reading:
  `pf:{me}` is the fund of `transfer_sides/{txId}` once that side is read,
  `PrivateFundOf(me)` until then; `pf:{other}` stays `PrivateFundOf(other)`.
  A document that cannot be read is left out and reported once as
  `LedgerReadError(collection)` (no ID, no content); a listener that stops
  on an error other than `permission-denied` is reported as
  `LedgerSyncError(collection, code)`.
- **Optimistic layer:** `ledgerWriterProvider` is an
  `OptimisticLedgerWriter`: every batch shows in the store at once (a write
  made offline shows right away), until the synced document has the same
  `write_id` or a later `edited_at`, the batch is refused, or a taken create
  finds its ID synced. The writer finds accounts (deleted ones too) in the
  store.
- **Background tasks:** `BackgroundTaskRunner.run(name, needs:, task:)`
  waits until the channels in `needs` had a snapshot from the server, then
  runs the task under the device lock `ourmoney.{hid}.{name}`; when the lock
  is held (another tab, or the previous run) the run is skipped. On web the
  lock is Web Locks (`navigator.locks.request(name, {ifAvailable: true})`),
  shared by every tab; a browser without it, and Android, use a lock inside
  the process. No real task exists yet (recurring, pinning, uploads and
  clean-up come with their stories).
- **Tests:** the same contract (`test/contract/ledger_store_contract.dart`)
  runs on `memory/` (`flutter test`) and on the Emulator
  (`integration_test/ledger_store_contract_test.dart`, which adds opening
  again offline from the cache with the saved mark, and reconciling a
  document stamped before the mark). The Web Locks test is
  `flutter test --platform chrome test/services/impl/device_lock_web_test.dart`.

## Outbox (Story 3.3b)

Binding decisions: spine AD-15, AD-18, AD-20. The outbox (`LedgerOutbox`,
`lib/data/firestore/outbox/`) keeps every batch of `LedgerWriter` on the
device, outside the Firestore cache, until the server took or refused it,
and is the app's `PendingChangesRepository`. Nothing in it ever leaves the
device.

- **Keys:** one per batch in `shared_preferences` (`localStorage` on web):
  `ourmoney.outbox.{hid}.{writeId}`, holding JSON (`write_id`, household,
  uid, `edited_at`, cache epoch, status, every planned write with moments
  and the server time tagged, the marks, the change count, receipts). It
  is written (awaited) **before** `commit()`; when it cannot be kept, it is
  reported once as `OutboxStorageError(write)` and the batch is committed
  all the same. A record that is not a batch is skipped and reported once
  as `OutboxStorageError(broken)`. No key or content is ever reported.
- **Statuses:** `pending` → `confirmed` when `commit()` works (a create
  already on the server counts, AD-12), `rejected` on `permission-denied`;
  any other failure (`unavailable`, a terminated instance) stays `pending`
  for settling. A `rejected` batch is never sent again and stays until the
  user drops it (leaving a household) or signs out. A `confirmed` batch is
  kept 30 days as a receipt (path, `edited_at`, `server_updated_at` when
  cheap: the cache after the commit, the server read when settling), then
  dropped when the outbox loads or settles.
- **Settling** (`settle()`, never throws): under the device lock
  `ourmoney.outbox.settle` (held by another tab: skipped), only online, after
  `waitForPendingWrites` (over 30 seconds: skipped), the `pending` batches
  of every household whose commit does not run in this process, oldest
  first. Of another cache epoch: sent again as they were (same IDs,
  `write_id`, `edited_at`, a new server time), then treated as a commit of
  this session. Of this epoch: their marks are read from the server
  (`Source.server`): a create's document exists, a delete's has
  `deleted_at`, any other operation has its `history:{writeId}` entry or
  its document carries the batch's `write_id`. Every mark found:
  `confirmed`; one missing or a `permission-denied` read: `rejected`; a
  network error ends the round. It runs once at start (after every channel
  of the open household synced, or as soon as the household shown is
  known when none is open) and each time the device is online again
  (`outboxSettlerProvider`), and from S36 and the household-exit cleaning
  while they wait.
- **Cache epoch:** an integer at `ourmoney.cache_epoch`, moved on by
  `FirestoreLocalDataRepository.clear()` / `clearLeftovers()` (with the
  marks, before the cache goes) and by a ledger channel that finds fewer
  documents in the cache than its saved mark counted (a lost cache, or the
  memory cache of "Máy dùng chung"). Known limit: a household with no
  document yet cannot show a lost memory cache.
- **Counts:** pending changes = the sum of the change counts of the
  `pending` batches (one Thu/Chi is 1; a transfer with a fee is 2); the
  oldest = the smallest `edited_at` among them. Home shows the household
  open ("N Giao dịch chờ đồng bộ"), the sidebar and S36 every household
  ("N thay đổi chờ đồng bộ"); hidden at 0. In Safari on an iPhone, an
  oldest change of 24 hours or more turns the `offline-banner` into its
  warning variant on every screen, online too (in a tab with the 7-day
  sentence and "Thêm vào màn hình chính"), and Home hides its line.
- **Sign-out and households:** S36 waits for 0 (offline: "Đang chờ có
  mạng…"), then signs out, clears the outbox, then the cache. Leaving a
  household with N changes waiting asks "Bỏ thay đổi và rời Hộ" and drops
  them once it left; being removed shows N and "Bỏ N thay đổi". The cache is
  cleared only once nothing waits in the other households.
- **Known limit:** each tab of the web app reads the outbox once, at
  start; a tab does not see the batches another tab wrote after that.
- **Tests:** the same contract (`test/contract/outbox_contract.dart`) runs
  on `memory/` (`test/data/memory/memory_outbox_test.dart`) and on the
  Emulator (`integration_test/outbox_contract_test.dart`, where losing the
  cache is `terminate()` + `clearPersistence()` and a new epoch).

### Refused changes and edits not kept (Story 3.12)

Binding decisions: spine AD-8, AD-12, AD-20. The outbox is also the app's
`SyncIssuesRepository` (the same instance as `PendingChangesRepository`).

- **Why a batch was refused:** after the pending batches, each settle round
  reads from the server (`Source.server`) what tells why a `rejected` batch
  without a reason was refused: the writer's `members/{uid}` (active, owner
  or editor, writes not locked; unreadable means no right to write),
  `config/app.min_write_schema` (1 when not set), the document of each
  mark, and the server time. The first that holds, in order: `lostPermission`,
  `oldSchema`, `deleted` (an update or delete of a deleted document; never
  a restore), `clockSkew` (`edited_at` more than 5 minutes after the server
  time), `olderEdit` (an update whose document has an `edited_at` at least
  as late), `unknown`. The reason and the device clock's lead on the server
  (`clock_offset`) are kept in the batch's record. Offline or unreachable:
  no reason yet ("Đang tìm lý do"). A refusal in the session starts a
  round; the settler also runs when the app comes back to the foreground.
- **Server time:** `users/{uid}/clock/now` is written with
  `{at: serverTimestamp()}` and read back from the server (only that user
  may, `at == request.time`). It holds one timestamp.
- **Older edit:** the batch's version is written to the edit history as a
  new entry per `history` write of the batch, in the same zone, ID
  `companionId(transaction_id, 'rejected:{writeId}')`, with the same
  `transaction_id`, `before`, `after` (aliased), `created_by` and
  `created_at` (the losing edit's `edited_at`), `rejected_version: true`,
  `write_op: update` and a new stamp. The `rejected:` ID never reads as the
  batch's own `history:{writeId}` trace. Refused or failed: tried again
  next round. Once written and once the user opened the transaction's
  details, the batch is dropped (its version is safe on the server).
- **Clock skew:** the batch stays on the device. Once the device clock is
  at most 4 minutes ahead of the server, it is stamped again as a new batch
  (a new `write_id`, `edited_at` = the old one less the lead,
  `history:{new writeId}`), replaces the old record and is sent again;
  refused again, it is told why again.
- **Edits the server took but another edit overwrote:** from the receipts
  (30 days): the latest receipt of a document whose transaction is now
  last edited by another member at a time between the receipt's
  `edited_at` and its `server_updated_at`. Nothing more is written: the
  user's version is the `after` of its own history entry.
- **Seen and told:** a refused batch and a receipt keep when the user
  opened the transaction's details (`seen_at`) and when the one-time
  snackbar told them (`announced_at`). Records written before 3.12 read
  with no reason and nothing seen or told.
- **On screen:** rows (book, Home, the book table) say "Bản sửa của bạn
  không được giữ — xem Lịch sử sửa" until seen, or show the reason of a
  refused change with an error edge; S12 has "Lịch sử sửa"; Home shows "N
  thay đổi cần xem lại" (refused batches kept + overwritten transactions not
  seen), which opens `/sync-review` ("Sao chép", "Xem Lịch sử sửa", "Bỏ");
  S36 and the removed-from-household screen say how many refused changes
  will be dropped.

## Money accounts and groups (Story 3.4)

Binding decisions: spine AD-2, AD-11, AD-12, AD-20. Groups are ledger
documents like accounts: written only through `LedgerWriter` (a
`AccountGroupChange`, in the outbox, shown at once by the optimistic layer),
read through the sixth sync channel, and never queried by a screen.

- **`households/{hid}/account_groups/{id}`** (shared book only): `id`,
  `name`, `sort_order` (int), `default_for_type` (`cash`, `bank`,
  `debit_card`, `e_wallet`, `fund`, or `null` for a group the owner
  made), `deleted_at`, `created_by`, `created_at` and the write protocol
  fields. No edit history. The DTO keeps fields it does not know; a type it
  does not know reads as `null` and an update leaves the stored one alone.
- **Rules:** every active member reads; the owner creates
  (`validCreate(groupId, ['create'])`) and updates (`validChange(false)`:
  a later `edited_at`, soft delete, restore within 30 days); a real delete
  is refused. Tests: `test/rules/ledger.test.ts` (each role, and the write
  protocol). The `accounts` rules are unchanged.
- **`accounts.sort_order`** (int) is new; a document written before it
  reads as 0. Accounts and groups sort by (`sort_order`, name, id), so
  every member sees the same order. A new account, or one moved to another
  group, takes the highest `sort_order` of that group (hidden accounts
  included) plus 1; a reorder numbers the section 0..n−1 and writes only the
  documents whose number changed.
- **Default groups:** the default group of a type is the first live group
  (in display order) whose `default_for_type` is that type. Saving the
  first account of a type with none creates the group, named in the app's
  language at that moment (Tiền mặt / Ngân hàng / Thẻ ghi nợ / Ví điện tử /
  Quỹ), in the same `write` call, before the account. Two devices offline
  may each make one; the owner moves the accounts and deletes the empty
  group. A group is deleted (softly) only when no live account, hidden ones
  included, is in it.
- **Collapsed groups:** kept on the device only, per user and household,
  in `shared_preferences` under `ourmoney.collapsed_groups.{uid}.{hid}`
  (a list of group IDs, or the fixed keys `_hidden` / `_ungrouped`, of
  the sections whose state differs from the default: groups open, "Đã ẩn"
  collapsed). No name, no amount. On a shared computer
  (`firestoreKeepsDataOnDevice() == false`) it is kept in memory only. A
  storage error reads as the defaults.
- **Totals:** computed on the device (`accountLayout`), never stored: a
  section adds the balances of its accounts that count in the total and are
  in the main currency; a debit card adds nothing (its spending is on its
  linked bank account); the total adds every section, hidden accounts
  included.
- **Shared funds (Story 3.5):** a shared fund is an `accounts` document with
  `type: fund` in the shared book; it goes to the "Quỹ" group
  (`default_for_type: fund`) by default, and the owner may pick any group;
  archiving a fund sets `hidden: true` (no new
  field), so the rules and the write protocol are those of `accounts`.
  S29 lists the shared funds; the collapsed "Đã lưu trữ" section uses the
  fixed key `_archived_funds`, collapsed by default.

## Categories and household settings (Story 3.6)

Binding decisions: spine AD-2, AD-6, AD-11, AD-12, AD-20. Categories are
ledger documents like account groups: written only through `LedgerWriter`
(a `CategoryChange`, in the outbox, shown at once by the optimistic layer),
read through the seventh sync channel, and never queried by a screen.

- **`households/{hid}/categories/{id}`** (shared book only): `id`, `name`,
  `kind` (`income` or `expense`, never changes), `parent_id` (`null` for a
  top-level category), `sort_order` (int), `hidden` (bool), `deleted_at`,
  `created_by`, `created_at` and the write protocol fields. No edit
  history. A missing `sort_order` reads as 0, `hidden` as `false`,
  `parent_id` as `null`; the DTO keeps fields it does not know. Two levels
  only: a category whose parent is missing, deleted, of the other kind or
  itself a subcategory shows as top-level. The app creates, edits, hides
  and reorders categories; it never deletes one (FR-12).
- **Seed:** `createHousehold` writes the default categories with
  `hidden: false` and the write protocol (`write_op: create`, one
  `write_id` for the whole seed, `updated_by`), so the sync reads them. A
  household created before Story 3.6 (on `dev` or the Emulator only) has
  seed documents without these fields: the sync skips them and reports
  each once (`LedgerReadError(categories)`); create a new household.
- **Rules:** every active member reads; the owner creates
  (`validCreate(categoryId, ['create'])`, `kind` in `income`/`expense`) and
  updates (`validChange(false)`, which keeps `kind`); a real delete is
  refused. Tests: `test/rules/ledger.test.ts` (each role, and the write
  protocol); a write without the protocol is refused for everyone
  (`test/rules/firestore.test.ts`).
- **`settings/display`** holds `subcategories_enabled` (bool, "Danh mục
  con", on when the document or the field is missing). The owner creates
  or updates it from S23 (`set` with merge of that field and
  `server_updated_at`); the rules allow only those two keys, a bool, and no
  delete. The app reads it with the household (`CurrentHousehold`); when
  off, the record form's pickers offer top-level categories only, and no
  transaction or category is written.
  Story 8.4 adds `carry_over_enabled` (bool, "Chuyển số dư sang Kỳ sau",
  off when missing), written the same way by the owner; the rules accept
  either field (a bool) with `server_updated_at` and nothing else. It only
  changes how the book works out its views; no transaction is written.
- **Collapsed sections:** the "Đã ẩn" sections of S30 use the fixed keys
  `_hidden_categories_expense` and `_hidden_categories_income`, collapsed
  by default, kept like the collapsed account groups.
- **Balance adjustment category (Story 3.13):** a balance adjustment is an
  income or expense with `origin: adjustment`, filed under the system
  category "Điều chỉnh số dư" / "Balance adjustment" of its kind. Its ID is
  fixed per household and kind (`adjustmentCategoryId`, a UUID v5 of
  `companion` + household ID + `adjustment-category:<kind>`), so two
  devices create one document. The first adjustment of a kind creates it
  (`hidden: true`, top level, last `sort_order`, named in the language
  shown then) in the same write as the transaction; a deleted one is
  restored. It is an ordinary category document: no new field and no rule
  of its own.

## Transaction templates (Story 3.14)

Binding decisions: spine AD-2, AD-3, AD-4, AD-6, AD-12, AD-20. Templates
(Mẫu giao dịch, FR-16) are ledger documents like categories: written only
through `LedgerWriter` (a `TemplateChange`, in the outbox, shown at once by
the optimistic layer), read through the tenth sync channel, and never
queried by a screen. S31 (`/household/templates`) lists them, the template
form is a root route (`/template/new`, `/template/edit/<id>`), Home shows
a row of template chips, and a chip opens S11 filled in
(`/transaction/new/<kind>?template=<id>`, or the record-form-panel on an
expanded window).

- **`households/{hid}/templates/{id}`** (shared book only): `id`, `name`,
  `kind` (`income`, `expense` or `transfer`, never changes), `amount` and
  `currency` (both `null` when the template has no amount), `account_id`
  (the account of an income or expense, the source of a transfer),
  `to_account_id` (the destination of a transfer, `null` otherwise),
  `category_id` (`null` for a transfer), `note`, `tags`, `sort_order`
  (int, last on create), `deleted_at`, `created_by`, `created_at` and the
  write protocol fields. No edit history, no trash, no restore in the app.
  Account fields hold real IDs of `accounts` only, never a `pf:` alias
  (templates on private funds come with Story 6.2, in the private zone).
  The DTO keeps fields it does not know.
- **Who writes:** the owner and editors whose writes are not locked
  (`canRecord()`, like transactions), for any template, whoever made it;
  every active member reads. Delete is soft (`deleted_at`).
- **Rules:** create `canRecord() && stampedWrite() && validCreate(id,
  ['create']) && validKind() && validTemplateRefs(true)`; update
  `canRecord() && stampedWrite() && validChange(false) &&
  validTemplateRefs(false)` (`kind` kept); a real delete is refused.
  `validTemplateRefs` checks `account_id` (and `to_account_id` of a
  transfer) with `accountExists` when new or changed, and refuses a
  `to_account_id` on income and expense. Each account checked costs one
  lookup, as for a shared-book transaction. Tests:
  `test/rules/ledger.test.ts` (each role, references, the write protocol).
- **Recording from a template:** S11 takes only what a new transaction
  may still use (a category the picker offers, a live account that is not
  hidden, the amount only in the currency of that account); the rest stays
  empty with its reason under "Lưu". The transaction is an ordinary one
  (`origin: normal`); nothing links it to the template.
- **Deploy:** the `firestore:rules` deploy with the `templates` rule must
  reach a project before (or with) an app build that has the
  `sharedTemplates` channel: without the rule the listener is refused
  (`permission-denied`, which the sync ignores), so that channel never
  loads and the ledger stays on its first load. `dev` gets it with the
  pipeline (`local_ci.sh deploy-dev`); `prod` only on purpose (Ask Vuong).

## Recurring rules (Story 8.1)

Binding decisions: spine AD-2, AD-3, AD-4, AD-6, AD-12, AD-20; Epic 8
technical decisions. A recurring rule (Giao dịch định kỳ) is a template plus
a schedule: it declares a fixed item (tuition, electricity) that repeats
every N days, weeks, months or years. Story 8.1 only stores and manages the
rules; Story 8.2 generates their transactions (below) and there is
no upcoming list or "skip once" (Story 8.3). Rules are written only through
`LedgerWriter` (a `RecurringRuleChange`, in the outbox, shown at once by the
optimistic layer), read through two sync channels and never queried by a
screen. S32 (`/household/recurring`, a Household hub row after the templates)
lists them, the form is a root route (`/recurring/new`,
`/recurring/edit/<id>`).

- **Collections:** `households/{hid}/recurring_rules/{id}` (shared book) and
  `households/{hid}/private/{membershipId}/recurring_rules/{id}` (private
  zone). A rule lives in the private zone of the member who writes it when
  its `account_id` or `to_account_id` is one of that member's private funds,
  otherwise in the shared book. An edit that changes the zone soft-deletes
  the old document and creates a new one (a new ID) in the other zone, in one
  write. Account fields hold real IDs only, never a `pf:` alias. No other
  member's private fund can be chosen: the app holds none, and the private
  zone rules only let its holder read and write.
- **Fields:** `id`, `kind` (`income`, `expense` or `transfer`, never
  changes), `account_id` (the account of an income or expense, the source of
  a transfer), `to_account_id` (the destination of a transfer, `null`
  otherwise), `category_id` (`null` for a transfer), `amount` (a signed int
  in minor units, never 0, above 0 for a transfer; required, unlike a
  template) and `currency`, `note`, `tags`, `interval` (int, 1 to 999),
  `unit` (`day`, `week`, `month` or `year`), `start_on` (`YYYY-MM-DD`),
  `show_mode` (`on_day` or `from_period_start`), `effective_from`
  (`YYYY-MM-DD`: the start day when created, the day of the change when the
  schedule is edited), `version` (int, 1 when created, +1 each time the
  schedule changes), `deleted_at`, `created_by`, `created_at` and the write
  protocol fields. No name, no edit history, no trash, no restore in the
  app. The DTO keeps fields it does not know. The editing of the schedule
  (what applies from `effective_from`) is completed in Story 8.3.
- **Who writes:** in the shared book the owner and editors whose writes are
  not locked (`canRecord()`), for any rule, whoever made it; every active
  member reads. In a private zone only its holder (`holdsZone()` to read,
  `canWriteZone()` to write; the owner has no access to another member's
  zone). Delete is soft (`deleted_at`); a real delete is refused.
- **Rules:** create `canWrite && stampedWrite() && validCreate(id,
  ['create']) && validKind() && validRecurringContent() &&
  validRecurringRefs(true)` (`validZoneRecurringRefs(true)` in a zone);
  update `canWrite && stampedWrite() && validChange(false) &&
  versionKept() && validRecurringContent() && validRecurringRefs(false)`
  (`kind` kept, `version` never goes down). `validRecurringContent` checks
  the amount, the currency, the interval, the unit, the show mode, the two
  days, the version and the kind-specific fields. Each account checked costs
  one lookup in the shared book and two in a private zone, as for a template
  (the writer counts the same). Tests: `test/rules/ledger.test.ts` (each
  role, the wrong shapes, references, the zones, the version).
- **Deploy:** the `firestore:rules` deploy with the `recurring_rules` rules
  must reach a project before (or with) an app build that has the two
  recurring channels: without the rules the listeners are refused
  (`permission-denied`, which the sync ignores), so those channels never load
  and the ledger stays on its first load. `dev` gets it with the pipeline
  (`local_ci.sh deploy-dev`); `prod` only on purpose (Ask Vuong).

## Budgets (Story 10.1)

Binding decisions: spine AD-3, AD-6, AD-12, AD-20; Epic 10 technical
decisions. A budget (Ngân sách) is the spending limit of one expense
category for one period. Story 10.1 only sets and shows the limits; the
comparison with the real spend and the trends are Stories 10.2 and 10.3.
Budgets are written only through `LedgerWriter` (a `BudgetChange`, in the
outbox, shown at once by the optimistic layer), read through one sync channel
(`sharedBudgets`) and never queried by a screen. They are not in the JSON
export or import. The "Ngân sách" tab of the reports lists them; the form is
a root route (`/budgets/edit/<category id>/<period label>`).

- **Collection:** `households/{hid}/budgets/{id}` (shared book only; no
  private zone). The ID is a UUID v5 of the category ID and the period label
  (`budgetId`), so two devices that set the same pair write one document.
- **Fields:** `id`, `category_id` (an expense category), `period_label`
  (`YYYY-MM` of the month that holds the first day of the period), `amount`
  (an int above 0 in minor units) and `currency` (the household's main
  currency), `deleted_at`, `created_by`, `created_at` and the write protocol
  fields. The DTO keeps fields it does not know. Changing the period start
  day moves the period boundaries but not the labels, so saved limits stay.
- **Never stored:** the limit a period without a budget of its own shows. It
  is the limit of the nearest earlier label (`effectiveBudget`), computed on
  read and marked "Sao từ Kỳ trước"; what is left or overspent never carries
  over. A budget of a deleted category stays and is ignored by the screens.
- **Who writes:** the owner only (`isHouseholdOwner(hid)`), as for
  categories; every active member reads. Delete is soft (`deleted_at`); a real
  delete is refused.
- **Rules:** create `isHouseholdOwner(hid) && stampedWrite() &&
  validCreate(id, ['create']) && validBudgetContent()`; update
  `isHouseholdOwner(hid) && stampedWrite() && validChange(false) &&
  validBudgetContent()`. `validBudgetContent` checks the category ID, the
  `YYYY-MM` label, the amount (int above 0) and the currency. No other
  document is read, so a budget costs the 3 base lookups. Tests:
  `test/rules/ledger.test.ts` (the role table and `budgets (Story 10.1)`).
- **Deploy:** the `firestore:rules` deploy with the `budgets` rule must reach a
  project before (or with) an app build that has the `sharedBudgets`
  channel: without the rule the listener is refused (`permission-denied`,
  which the sync ignores), so that channel never loads and the ledger stays
  on its first load. `dev` gets it with the pipeline (`local_ci.sh
  deploy-dev`); `prod` only on purpose (Ask Vuong).

## Recurring occurrences (Story 8.2)

Binding decisions: spine AD-7, AD-12, AD-21; Epic 8 technical decisions. A
background task on every device (`RecurringGenerator`, started from the root
widget for a user who may record) makes the transactions that the live rules
make due. It runs only after the channels it reads came from the server and
under the device lock `ourmoney.{hid}.generate-recurring` (Web Locks on web),
two seconds after each change of the ledger or the rules (changes in quick
succession make one run). The user sees nothing of it; there is no Cloud
Function.

- **What it makes:** for each live rule, one transaction per occurrence day
  from `effective_from` (never before `start_on`) up to today (`on_day`) or
  the last day of the current period (`from_period_start`), at most 1000 new
  ones per rule per run. Months and years count from the day of `start_on`; a
  month without that day takes its last day. Each occurrence is its own batch
  through `LedgerWriter`, with the ID `recurringOccurrenceId(rule_id, day)`
  (UUID v5). An ID the device's snapshot has already, deleted ones included,
  is left alone, so a deleted or skipped occurrence is never made again. A
  rule is skipped when it is deleted, an account or the category cannot take
  a new transaction, the amount is not in the account's currency, a needed
  rate is missing, or it is a transfer between two currencies.
- **New transaction fields** (all three kinds, `null` otherwise): `rule_id`,
  `rule_version` (int, the version of the rule when generated),
  `generated_by` (the uid on the device that generated it). A generated
  transaction has `origin: recurring`, `occurred_on` the occurrence day,
  `occurred_at` noon UTC of that day (sorting only), `created_by` the creator
  of the rule (the one exception to "the writer stamps the caller as
  `created_by`") and `updated_by` and `generated_by` the caller.
- **Rules:** creating a transaction with `origin: recurring` (shared book
  and private zone) needs `canRecord()` / `canWriteZone()`, `stampedWrite()`,
  `write_op = create`, `id` = the document ID, `generated_by` = the caller,
  and a rule named by `rule_id` that exists in the shared book or in the
  caller's own private zone, is not deleted, has the same `kind`, whose
  `version` equals `rule_version`, whose `created_by` equals the
  transaction's `created_by`, and with `occurred_on >= effective_from`
  (`validRecurringCreate`; 2 more lookups, counted by the writer as
  `recurringRuleLookups`). Any other transaction has no `rule_id`,
  `rule_version` or `generated_by`. On an edit these three never change
  (`ruleFieldsKept`). Two devices that make the same occurrence send the same
  ID: the second create finds the document and is refused, which
  `LedgerWriter` counts as taken. Tests: `test/rules/ledger.test.ts`
  (`recurring occurrences (Story 8.2)`), `test/domain/recurring/`.
- **Deploy:** the `firestore:rules` deploy must reach a project before (or
  with) an app build that generates: without the new rules the creates are
  refused and show as sync issues. `dev` gets it with the pipeline; `prod`
  only on purpose (Ask Vuong).

## Upcoming, skipped and edited occurrences (Story 8.3)

Binding decisions: Epic 8 technical decisions. S32 lists "Lần lặp sắp tới"
under the rules: `upcomingOccurrences(snapshot, today, perRule: 3)` is a pure
function (nothing is stored) that gives, for each live rule of the member's
snapshot (so never a rule of another member's private fund), the first days
on or after today and `effective_from` that have no transaction yet, deleted
ones included, looking at most 5 years ahead, sorted by day then rule ID.
Viewers see it without buttons.

- **Skip this one:** `SkipRecurringOccurrence` creates the transaction of the
  occurrence (same ID as generation, `recurringOccurrenceId`) already deleted:
  `TransactionChange.create` of a `recurring` transaction with a `deletedAt`
  is written with `deleted_at` = `edited_at`. No device generates it again
  (the ID exists), its period shows nothing, the next periods are untouched.
  It has the full content, so restoring it from the trash undoes the skip.
  Another device that skipped first is a success (same ID).
- **Edit this one:** `EditRecurringOccurrence` creates the live transaction
  of the occurrence with the amount and note given (same currency, not 0, above
  0 for a transfer) and the rule's `rule_version`; the other occurrences keep
  the rule's content. Both use cases refuse (`InvalidDataFailure`, nothing
  written) a day that is not an occurrence of a live rule, an occurrence that
  has a transaction, or a rule that cannot generate.
- **Rules:** `validRecurringCreate` now allows `deleted_at == null` or
  `deleted_at == edited_at` (the stub of a skipped occurrence); every other
  condition of Story 8.2 is unchanged, and a transaction that is not
  recurring is still never created with `deleted_at`. Tests:
  `test/rules/ledger.test.ts` (`recurring occurrences (Story 8.2)`, the
  skipped-occurrence cases), `test/domain/recurring/`.
- **Schedule edits:** unchanged from Story 8.1 (`version` + 1 and
  `effective_from` = today when the schedule changes; transactions already
  made keep their ID and `rule_version`), now covered by a test.
- **Deploy:** the `firestore:rules` change must reach a project before (or
  with) an app build that skips: without it the skip create is refused and
  shows as a sync issue. `dev` gets it with the pipeline; `prod` only on
  purpose (Ask Vuong).

## Note suggestions (Story 3.15)

Binding decisions: spine AD-3, AD-4, AD-6, AD-7, AD-15, AD-21. The note
field of S11 offers, as the user types, at most 5 notes already used in the
open household (Gợi ý ghi chú, FR-16), matched without diacritics, the
matched part in bold.

- **`users/{uid}/note_suggestions/{id}`:** one document per distinct note
  (trimmed, case and runs of white space ignored, diacritics kept) of one
  household, exactly `id` (a UUID v7, the document ID), `household_id`,
  `text` (1 to 500 characters) and `last_used_at` (the `edited_at` of the
  latest transaction with that note). The documents are not ledger data:
  never written through `LedgerWriter`, not in the outbox.
- **Who writes:** only the user's own client, in a background task
  (`NoteSuggestionHarvester`, under the device lock
  `ourmoney.{hid}.note_suggestions`). It gathers the notes of the
  household's `LedgerStore`, so the private funds of other members are never
  in it, and writes only once the ledger and the suggestions both came from
  the server in the session (a session opened offline waits for the
  network). Writes are whole documents (`set`, no merge) in batches of at
  most 500, queued without waiting for the server, so they show at once
  offline. Two devices may still create the same note twice; the app reads
  them as one.
- **Reading:** one query, `household_id ==` the open household, newest
  `last_used_at` first, `limit(500)`.
- **Rules:** `get` and `list` for the owner only, a list needs
  `request.query.limit <= 500`; `create` and `update` for the owner with
  exactly the four fields, `id` equal to the document ID and a lowercase
  UUID v7, `household_id` a lowercase UUID v7, `text` a string of 1 to 500
  characters, `last_used_at` a timestamp; `update` keeps `id` and
  `household_id`; no client delete (the reset comes with Story 13.4).
  Tests: `test/rules/firestore.test.ts`.
- **Index:** the composite index `note_suggestions` (collection scope)
  `household_id` ascending + `last_used_at` descending in
  `firestore.indexes.json`. The Emulator does not check indexes; until it
  is deployed the query fails and S11 shows no suggestion (nothing else is
  affected).
- **Leaving a household:** `removeMember` and `leaveHousehold` delete the
  member's suggestions of that household in their transaction
  (`end_membership.ts`); those of other households stay. A device still
  offline may write a few back later; they never show, as the app reads
  the open household's only.
- **Deploy together:** `firestore:rules`, `firestore:indexes` and the
  functions, for example
  `--only firestore:rules,firestore:indexes,functions --project dev`.
  `dev` gets them with the pipeline (`local_ci.sh deploy-dev`); `prod` only
  on purpose (Ask Vuong).

## User settings (Story 1.7)

Each user's language, light or dark choice and text size live in
`users/{uid}` and follow them to every device (S34, under Hộ > Cài đặt).

- **Fields:** `locale` (`vi` or `en`), `theme_mode` (`system`, `light` or
  `dark`) and `text_scale_percent` (a whole number from 100 to 200, or
  `null` to follow the system or browser text size). A missing field, or a
  value the app does not know, follows the device for that field only.
- **Before sign-in, and while the document loads or cannot be read,** the
  app follows the device: the first device language that is `vi` or `en`,
  otherwise Vietnamese; the system appearance; the system text size.
  Nothing is stored on the device outside the Firestore cache, and the
  router never waits for the settings.
- **Writes:** the app writes the document itself (no Command), one field
  at a time with `set(..., merge: true)`. The change shows at once from the
  local cache and reaches the server when the device is online; offline it
  waits without a message. A refused write (for example
  `permission-denied`) shows "Không lưu được cài đặt" and goes to the
  `ErrorReporter` as `SaveSettingsFailedError(code)` with the error code
  only, never the value.
- **Rules** (`firestore.rules`, tests in `test/rules/firestore.test.ts`):
  only the user reads their document, nobody lists `users`; a client may
  create or change only the three fields above, each to a valid value, and
  never delete the document; once the server sets the `deleted_at`
  tombstone (account deletion, a later story), every client write to this
  document is refused. Other fields belong to the server.
- **Deploy:** the rules must be deployed to `dev` (Vuong,
  `--only firestore:rules --project dev`) before settings can be saved on
  the `dev` build; until then a save is refused and the choice snaps back.
  `prod` only on purpose later.

## Sign-out (Story 1.8)

S36 opens from S34 > Tài khoản > Đăng xuất (every window size) and from the
account menu at the foot of the sidebar (expanded windows). It never signs
out while changes on the device are not on the server yet (FR-1).

- **Pending changes:** S36 reads the count from `PendingChangesRepository`
  (`lib/domain/sync/`). Until the outbox exists (Epic 3) the app uses
  `MemoryPendingChangesRepository`, which always counts 0, so S36 always
  offers "Đăng xuất" straight away. Above 0, S36 offers only "Huỷ" and
  "Đồng bộ rồi đăng xuất", which waits, without a time limit (offline, until
  the device is online again), for the count to reach 0. The sidebar footer
  shows the same count.
- **Order** (`SignOutController`, `lib/presentation/auth/`), once the count
  is 0: remove this device's push token while still signed in
  (`PushService`, a no-op until Story 12.3) → `AuthService.signOut()` (on
  failure S36 says so, the user stays signed in and nothing is cleared) →
  wait for the app to see nobody signed in, so the consent and settings
  listeners are closed → `terminate()` then `clearPersistence()` on
  Firestore (`FirestoreLocalDataRepository`) → on web, reload the page → S1.
  The router stays where it is from the sign-out until S36 has closed, so
  nobody reaches S1 and signs in again while the cache is being cleared.
- **Why web reloads the page:** after `terminate()` the Firestore web
  instance cannot be used again (FlutterFire keeps the terminated instance),
  so the page is reloaded and starts a fresh one. On Android the next
  Firestore use creates a new instance with the same settings, the Emulator
  host included, so the app goes on without a restart.
- **Errors:** an unexpected sign-out failure goes to the `ErrorReporter` as
  `SignOutFailedError(code)` (reason `sign-out failed`); a cache that could
  not be cleared as `ClearLocalDataFailedError(code)` (reason `clear local
  data failed`), and sign-out still ends on S1. Both carry the error code
  only, never an email or a name.
- **Settings changes not yet on the server are lost:** `terminate()` keeps
  writes that have not reached the server, but `clearPersistence()` drops
  them. The pending count only counts ledger changes, so a settings change
  (language, theme, text size) not yet on the server (made offline, or
  made just before signing out) is lost at sign-out. Accepted: the user can
  choose it again.
- **Other tabs (web):** the cache is shared by every tab, and
  `clearPersistence` fails while another tab holds it. Since Story 2.8 the
  failure leaves a mark that the next start clears, and the other tab
  reloads the page once it sees the user signed out (see "Live sync and
  offline (Story 2.8)").
- **Remaining risk:** if the app is killed between signing out and clearing
  the cache, the cache stays until the next sign-out on that device.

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

## Android APK on `prod` (installed by hand)

The signing key and its `key.properties` are in `keys/` next to the repo,
never in it, and need a backup: without the key a new APK cannot replace the
installed one. Copy `key.properties` into `android/` for the build and delete
it afterwards, or local `dev` release builds are signed with this key too and
Google sign-in on `dev` fails.

```bash
flutter build apk --flavor prod --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols/prod
```

Raise `--build-number` for every new APK, and open the APK once before handing it
over: R8 runs only in release builds, so debug runs and CI never see a class it
removed (`android/app/proguard-rules.pro`). On an x86_64 emulator install it with
`adb install --abi arm64-v8a <apk>`.

If Gradle stops with "Unable to establish loopback connection", set
`JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<short existing folder>`.

## Android backup (AD-15)

`allowBackup="false"`, `fullBackupContent="false"` and
`dataExtractionRules` (`res/xml/data_extraction_rules.xml`) exclude every app
data domain from cloud backup and device transfer, because the Firestore
cache holds financial data.

## Web hosting and previews (AD-18)

### Web addresses

| | Address | Worker, config |
| --- | --- | --- |
| `prod` | `https://ourmoney.wmv.io.vn` | `ourmoney`, `wrangler.prod.jsonc` |
| `dev` | `https://ourmoney-dev.wmv.io.vn` | `ourmoney-dev`, `wrangler.jsonc` |

PR previews and the old `dev` address stay on `windymv.workers.dev`. Wrangler
creates the DNS records and certificates on deploy, so do not add records for
these two names by hand. Set up once, **before** the code with these addresses
reaches `main` (its deploy fails without the zone):

1. Buy `wmv.io.vn` at a registrar accredited by VNNIC, and finish its identity
   check.
2. Cloudflare > Add a domain > `wmv.io.vn` (Free plan), on the account that
   holds the Workers. At the registrar, replace the name servers with the two
   Cloudflare shows, with DNSSEC off. Wait until the zone says Active.
3. Cloudflare API token of `CLOUDFLARE_API_TOKEN`: zone `wmv.io.vn` included,
   with Zone > Workers Routes > Edit.
4. `ourmoney-dev`: add `ourmoney-dev.wmv.io.vn` to Authentication > Settings >
   Authorized domains, and `wmv.io.vn` to the domains of the reCAPTCHA key
   `ourmoney-dev-web`. In Google Cloud > APIs & Services > Credentials, add
   `https://ourmoney-dev.wmv.io.vn/*` to the website restrictions of the
   Browser key; without it every sign-in fails with "Could not sign in".
   Keep the old domains for the previews.
5. After the deploy, set `config/app.web_origin` on `dev` to
   `https://ourmoney-dev.wmv.io.vn` (the claude.ai connection).

Browsers keep the sign-in and offline data per address: on the new `dev`
address everyone signs in and installs the web app again. Sync edits made
offline on the old address first.

### Google sign-in address

Google sign-in on web opens a helper page of Firebase. Its usual address,
`<project>.firebaseapp.com`, is blocked by the DNS of some networks (seen on
30/12/2026), so the web `authDomain` is the app's own address, and
`worker/firebase_auth_proxy.js` fetches `/__/auth/*` and `/__/firebase/*` from
Firebase. PR previews and `localhost` use the `dev` address too.

Google accepts only addresses it knows. In Google Cloud > APIs & Services >
Credentials > "Web client (auto created by Google Service)", "Authorized
redirect URIs" must hold the address below **before** the web app with it is
deployed; otherwise every Google sign-in fails with `redirect_uri_mismatch`.
Keep the `firebaseapp.com` one: Android and older web builds use it.

| Project | Authorized redirect URI |
| --- | --- |
| `ourmoney-dev` | `https://ourmoney-dev.wmv.io.vn/__/auth/handler` |
| `ourmoney-prod` | `https://ourmoney.wmv.io.vn/__/auth/handler` |

### Workers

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

## Web release on `prod`

The `prod` web app is the Cloudflare Worker `ourmoney`
(`wrangler.prod.jsonc`), at `https://ourmoney.wmv.io.vn` (set up the zone first:
"Web addresses" above). Only `tool/release/prod_web.sh` builds and deploys it, by
hand, from a clean `origin/main`; CI never does. Every step that writes to
`prod` is an "Ask Vuong" action. `prod_web.sh check` is read only and lists
what is missing.

First release, in this order:

1. Console, project `ourmoney-prod`:
   - Google Cloud > reCAPTCHA Enterprise: a website key for
     `ourmoney.wmv.io.vn`, without `localhost`.
   - Firebase > App Check: register the web app with that key.
   - Firebase > Authentication > Settings > Authorized domains: add
     `ourmoney.wmv.io.vn`.
   - The redirect URI of Google sign-in ("Google sign-in address" above).
   - Google Cloud > APIs & Services > Credentials > Browser key: when it has
     website restrictions, add `https://ourmoney.wmv.io.vn/*`; without it
     every sign-in fails.
2. Repository variables: `gh variable set RECAPTCHA_SITE_KEY_PROD`; optional
   `WEB_PUSH_VAPID_KEY_PROD` (Firebase > Cloud Messaging > Web Push
   certificates; without it there is no web reminder). Both are public values.
3. Secrets, a new random value each, never copied from `dev`:
   `MCP_TOKEN_PEPPER`, `PROMO_CODE_PEPPER` and `REVENUECAT_WEBHOOK_SECRET`. The
   deploy needs all three, also before RevenueCat is used. This prints no value:

   ```bash
   openssl rand -hex 32 | tr -d '\n' | npx firebase-tools@15.37.0 functions:secrets:set MCP_TOKEN_PEPPER --data-file - --project ourmoney-prod
   ```

4. Backups, before any real data:

   ```bash
   npx firebase-tools@15.37.0 firestore:backups:schedules:create --recurrence DAILY --retention 14d --project ourmoney-prod
   npx firebase-tools@15.37.0 firestore:databases:update "(default)" --point-in-time-recovery ENABLED --delete-protection ENABLED --project ourmoney-prod
   ```

5. `bash tool/release/prod_web.sh deploy-firebase --confirm-prod`, then the
   Remote Config template and `init-app-config` (see "Remote config and forced
   update").
6. `config/app.web_origin` = `https://ourmoney.wmv.io.vn`,
   used by the claude.ai connection (`docs/mcp.md`).
7. `bash tool/release/prod_web.sh deploy-web --confirm-prod`.
8. Sign in once with Google and once with email, then enforce App Check for
   Firestore and Storage. Commands always enforce it.

Later releases: step 5 (`deploy-firebase` only) when the Rules, indexes or
Functions changed, then step 7. To take back a bad web version, run
`npx wrangler@4.159.0 rollback --config wrangler.prod.jsonc`.

## Installable web app (Story 1.9)

The web build installs like an app (Chrome on Android and desktop "Install",
Safari on iPhone "Add to Home Screen") and opens offline once it has been
opened online.

- **Manifest** (`web/manifest.json`): `id`, `start_url` and `scope` `/`,
  `display: standalone`, name "OurMoney" (placeholder until Epic 5),
  `theme_color` = DESIGN `colors.primary`, `background_color` =
  `colors.surface`, icons 192 and 512, plain and maskable. iOS uses
  `icons/apple-touch-icon.png` (180 × 180, from `Icon-maskable-512.png`) and
  the `apple-mobile-web-app-*` tags of `web/index.html`.
- **Build id:** `index.html` sets `window.ourMoneyBuild =
  {{flutter_service_worker_version}}`. `flutter build web` puts a new random
  id there on every build (the default `--pwa-strategy`; keep it). `flutter
  run` and `flutter drive` put `null`, so development and the e2e tests
  register no service worker.
- **Service worker** (`web/sw.js`, registered by `web/sw_client.js` as
  `sw.js?v=<build id>` with `updateViaCache: 'none'`): one cache per build,
  `ourmoney-shell-<build id>`.
  - Install: `index.html`, `flutter_bootstrap.js`, `sw_client.js`,
    `main.dart.js`, `manifest.json`, `assets/AssetManifest.bin.json` and
    `assets/FontManifest.json` must all load past the HTTP cache, or the
    new build is not installed and the old one keeps running (it tries
    again at the next start). Then, best effort: the fonts of
    `FontManifest.json`, the icons, `favicon.png`, and every URL the
    previous build had cached.
  - After Flutter's first frame the page sends the files it loaded
    (CanvasKit, fonts, Firebase JS SDK) to be cached as well.
  - Page loads go to the network first (3 s at most), so `index.html`
    always knows the newest build id; offline or slow, the cached
    `index.html` answers. The app's own files come from the cache first.
    Cached from other origins: only `https://www.gstatic.com/firebasejs/`
    and `https://fonts.gstatic.com/`, whose URLs never change content
    (without the Firebase JS SDK, an offline start waits 15 seconds for
    `Firebase.initializeApp` and fails). Firestore, Auth, App Check,
    Sentry, `/__/…`, POST requests and everything else go straight to the
    network.
  - Flutter's own `flutter_service_worker.js` is still in `build/web` but
    is never registered (`web/flutter_bootstrap.js` passes no service
    worker settings); CanvasKit loads from `canvaskit/` on this origin,
    not the gstatic CDN, so it can be cached.
- **A new deploy runs at the next start, not at once.** The start that sees
  a new build id still runs the cached build and installs the new one in
  the background. At the next start, before Flutter runs, the waiting build
  takes over and the page reloads once (guarded in `sessionStorage`), so a
  start normally runs files of one build only. `index.html` is the
  exception: it always comes from the network when online, so the start
  that sees a new build runs the new `index.html` with the old build's
  scripts; keep its changes compatible with the previous build. With two
  deploys since the last start, the older waiting build takes over first
  and the newest one at a later start. A takeover that lands after
  the 3 s wait (Chrome waits until the old worker is idle) can still switch
  builds under a page that is already running. With another window of the app
  open, the takeover waits (3 s) and the old build runs until every other
  window is closed. A build whose install fails is simply retried.
- **Offline data:** since Story 2.8 web keeps Firestore in a persistent
  cache shared by every tab (not with "Máy dùng chung"), so an offline
  start after one online visit opens the household the user had open, from
  the cache. Writes made offline wait in that cache; the outbox comes in
  Epic 3.
- **Screen readers:** `bootstrap` turns the semantics tree on at start on
  web (`keepSemanticsOn`), so there is no hidden "Enable accessibility"
  button to find first.
- **S5 "Thêm vào màn hình chính":** only in Safari on an iPhone or iPod, in
  a tab (not opened from the Home Screen: neither `navigator.standalone`
  nor `display-mode: standalone`), once per device (`localStorage`
  `ourmoney.home_screen_hint_shown`; when storage is blocked, once per page
  load). It opens over the app after sign-in and consent. Never on Android,
  desktop, iPad, other iPhone browsers (Chrome, Firefox, Edge, …) or in-app
  browsers (Zalo, Facebook).
- **Unit tests:** `test/web/*.test.mjs` run the service worker and its page
  script under `node --test` (no packages); `flutter test` runs them through
  `test/web/web_shell_test.dart`, so `node` must be on the PATH.

Manual checks after a deploy to `dev` (Vuong):

- [ ] Safari on iPhone, in a tab: sign in (email; Google popup), consent,
  S5 shows once; reload: no S5. Add to Home Screen, open from the icon: no
  S5, standalone, Google sign-in popup works.
- [ ] iPhone from the Home Screen: open the Home Screen icon once online
  first (a Home Screen app has its own storage, apart from the Safari tab),
  then in flight mode: the app opens, with the household from the cache.
- [ ] Chrome on Android and on a computer: "Install app" is offered, the
  installed app opens standalone, no S5; DevTools > Application shows the
  manifest without errors and `sw.js` active.
- [ ] Offline (DevTools > Network > Offline) and reload: the app opens.
  Deploy again, reload twice: the second reload runs the new build.

## Remote config and forced update (Story 1.10)

The app reads its remote settings from Firebase Remote Config through the
`FeatureFlags` port (`lib/services/feature_flags.dart`; the Firebase adapter
is `lib/services/impl/firebase/firebase_feature_flags.dart`). Binding
decisions: AD-12, AD-14, AD-18.

- **Keys** (`snake_case`; the bundled default in brackets, the same map
  `featureFlagDefaults` in the app and `defaultValue` in
  `remoteconfig.template.json`, kept equal by a test):
  - `min_app_version` STRING [`0.0.0`]: the lowest app version that may run.
    A build below it shows S7 ("Cần cập nhật OurMoney") instead of the whole
    app, S1 and S2 included.
  - `backend_provider` STRING [`firestore`]: where a household's data lives,
    either one provider name for every household or JSON
    `{"default": "firestore", "households": {"<household_id>": "firestore"}}`.
    Only `firestore` exists.
  - `ai_assistant_enabled` BOOLEAN [`false`].
  - `plan_source_enabled` BOOLEAN [`false`] (Story 18.1): the household Plan
    is read from `households/{hid}/server/plan` (gifts, codes, store); off
    keeps every household on Free.
  - `usage_markers_enabled` BOOLEAN [`false`] (Story 18.4): the app writes
    the Vietnam day of use (`users/{uid}.last_active_on` and the monthly
    `activity` document, no amounts or content) for the admin stats. Turn it
    on only once the privacy policy names the markers (CR-11). The job
    `aggregateAdminStats` (01:00 Vietnam time) reads them. The link on the
    admin overview opens Google Analytics; set `--dart-define=GA4_URL_DEV` and
    `GA4_URL_PROD` (an https address) per build, else it opens the GA home. The
    store source on the admin user page links to Play Console and RevenueCat
    the same way: `PLAY_CONSOLE_URL_DEV`, `PLAY_CONSOLE_URL_PROD`,
    `REVENUECAT_URL_DEV` and `REVENUECAT_URL_PROD`.
  - `ads_*` (Epic 17, defaults and ranges in `docs/ads.md`): `ads_enabled`
    and `ads_rewarded_enabled` BOOLEAN [`false`], the other switches
    [`true`], numbers, and `ads_banner_screens` STRING. Never turn
    `ads_enabled` on in `prod` before the checklist in `docs/ads.md`.
  - `plan_<plan>_<limit>` NUMBER, plans `free`, `premium`, `ai_ultra_plus`,
    limits `max_members`, `max_shared_funds`, `photo_storage_mb`,
    `ai_turns_per_day`; `-1` is no limit. Defaults: `free` 3 / -1 / -1 / 5,
    `premium` -1 / -1 / -1 / 50, `ai_ultra_plus` all -1 (PRD §5, FR-40).

  Only `min_app_version` changes what the app does in P1; the switches, the
  plan limits and `backend_provider` are read but not applied (P3).
- **Wrong values:** a value of the wrong type or form (`"abc"` as a version,
  `"x"` as a number, `"yes"` as a boolean, an unknown provider, broken JSON)
  is replaced by the bundled default of that key alone, and the key names
  (never the values) go to the `ErrorReporter` as
  `InvalidRemoteConfigError(keys)`, once per set of keys. An unreadable
  `min_app_version` never blocks.
- **When values arrive:** at start the app uses the values activated at an
  earlier start (the bundled defaults the very first time, also offline),
  never waiting for the network. It then fetches in the background (timeout
  10 s; at most every 5 minutes on `dev`, every hour on `prod`) and listens
  for real-time updates, which apply while the app is open. A failed fetch
  or real-time connection (offline) is not an error and is not reported; a
  failure to start Remote Config is reported (reason `while reading remote
  config`) and the app runs on the bundled defaults.
- **Emulator:** there is no Remote Config Emulator. With
  `USE_EMULATOR=true` the app uses `BundledFeatureFlags` (the bundled
  defaults, Remote Config never called); the automation tests play Remote
  Config with a fake.
- **Before consent:** Remote Config runs from the start, before S2, since
  the app needs it to run (S7). A fetch sends the Firebase Installation ID
  and basic app and device facts (app ID and version, language, time zone,
  platform); it sends no account or ledger data, and nothing to Analytics.

### Forcing an update

A release that may ever need to be forced must raise `x.y.z` in
`pubspec.yaml` (a `+build`-only bump cannot be forced, since the app
ignores `+build`), and `appVersion` in `lib/app/app_version.dart` changes
with it (a test fails when they differ).

1. Ship the new build first, and wait until it is live for everyone:
   Play review passed and the rollout at 100%, the web deploy done.
   Raised earlier, users outside the rollout are stuck on S7 with no build
   to update to.
2. In the console (Remote Config of `dev` first, then `prod`), set
   `min_app_version` to the new build's version as `x.y.z`, the `version` of
   `pubspec.yaml` without `+build` (the app compares it with the constant
   `appVersion`, `lib/app/app_version.dart`, which a test keeps equal to
   `pubspec.yaml`). Versions compare number by number: `0.10.0` is above
   `0.9.0`, and `0.1` equals `0.1.0`.
3. Publish. Open apps show S7 within seconds (real-time updates) or at the
   next fetch; lowering the value again takes S7 away and the app is back
   on the same screen (dialogs that were open, and input not saved yet,
   are lost).

On S7, Android opens the Play page of the flavor
(`https://play.google.com/store/apps/details?id=com.ourmoney.app`, `.dev`
for `dev`). Web calls `window.ourMoneyUpdate()` (`web/sw_client.js`): it
marks the next page load in `sessionStorage` (`ourmoney.update_requested`)
and reloads. That load registers the new build's service worker, waits up
to 15 seconds for it to install, and switches to it at once, so one tap is
enough. With another tab or window of the app open, the old build keeps
running until they are closed (S7 says so); on a build without
`ourMoneyUpdate` the button simply reloads.

`dev` builds are not on Google Play yet (the Play upload comes with Epic
5): on a `dev` build the S7 button opens a Play page that may say the item
is not found, and the app cannot tell. A `dev` tester installs the new
build by hand.

### Deploying the template

`remoteconfig.template.json` (referenced from `firebase.json`) holds every
key with its type, default and description. Deploy it with
`npx firebase-tools@15.37.0 deploy --only remoteconfig --project dev` (then
`prod`, an "Ask Vuong" action). A template deploy **replaces** the whole
Remote Config of the project, values set in the console included (a
raised `min_app_version`, conditions): read the current values in the
console first and put them in the template, or set them again after the
deploy.

### `config/app.min_write_schema`

Security Rules read `config/app.min_write_schema` (AD-12; the ledger rules
of Epic 3 use it). `functions/scripts/init_app_config.ts` creates it: a
positive integer already there is kept, a missing or wrong value becomes
`1` (merged, so `policy_version` and `privacy_policy_url` stay as they
are), and it prints `created`, `updated` or `unchanged`. Running it again
changes nothing. The script only ever sets `1`; it never raises the value.

A breaking change of the ledger schema raises `min_write_schema` by hand
in the console (a field of type **number**, as for `policy_version`) and
`min_app_version` (Remote Config) together, before the release (AD-12):
writes of older builds are then refused by the Rules (once the ledger
rules of Epic 3 check it) and the builds are blocked by S7, instead of
writing the old shape.

```sh
# Emulator (needs FIRESTORE_EMULATOR_HOST, which emulators:exec sets)
npx firebase-tools@15.37.0 emulators:exec --only firestore --project demo-ourmoney "npm --prefix functions run init-app-config -- --project demo-ourmoney"

# Real projects: Application Default Credentials of an account with
# Firestore access (gcloud auth application-default login), and no
# FIRESTORE_EMULATOR_HOST
npm --prefix functions run init-app-config -- --project ourmoney-dev
npm --prefix functions run init-app-config -- --project ourmoney-prod --confirm-prod
```

Only `demo-ourmoney`, `ourmoney-dev` and `ourmoney-prod` are accepted;
`ourmoney-prod` needs `--confirm-prod` and is an "Ask Vuong" action. The
script lives outside `src/`, so it is never deployed with the Commands.

Still to do by Vuong after the merge: deploy the template to `dev`, run
`init-app-config --project ourmoney-dev`, then on the `dev` build raise
`min_app_version` and check S7 and its button on Android and web, and
lower it again; `prod` later, on purpose.

## Console checklist (Vuong)

Done by the agent on 2026-11-28 (Firebase MCP): projects `ourmoney-dev` and
`ourmoney-prod`, Android and web apps, client configuration.

Console status (2026-11-28):

- [x] Firestore database `(default)` in `asia-southeast1` on both projects,
  production mode (deny all).
- [x] Authentication turned on for both projects, with the Email/Password
  (no email link) and Google providers; public-facing names "OurMoney Dev"
  and "OurMoney"; email templates in Vietnamese.
- [x] Authorized domains on `dev`: the defaults plus
  `ourmoney-dev.windymv.workers.dev`. The list takes no wildcard,
  so Google sign-in on a `pr-<number>` preview works only after that
  preview's domain is added; email sign-in works everywhere.
- [x] SHA-1 and SHA-256 of the local debug keystore on the `dev` Android
  app (Google sign-in on Android needs them); `android/app/src/dev/google-services.json`
  downloaded again afterwards. Same for the `prod` signing key (01/01/2027).
- [ ] After Google and email sign-in are checked by hand on the `dev`
  build (Android and web): switch App Check on `dev` from monitor to
  enforce.
- [x] reCAPTCHA Enterprise site key `ourmoney-dev-web` on `ourmoney-dev`
  (domains `localhost`, `workers.dev`), in the repository variable
  `RECAPTCHA_SITE_KEY_DEV`.
- [x] App Check: `dev` web app registered with reCAPTCHA Enterprise, not
  enforced; debug token for the local Android emulator (`Pixel_API_36`)
  registered on the `dev` Android app. Another device prints its own token
  in logcat (`DebugAppCheckProvider`); register it with
  `npx firebase-tools@15.37.0 appcheck:debugtokens:create <token> --project ourmoney-dev --app <android app id>`.
- [x] Sentry project `windymv/ourmoney-web` (EU region); DSN in the
  repository variable `SENTRY_DSN_WEB`.
- [x] Blaze plan on both projects, both linked to the one prepaid billing
  account "Firebase Payment"; a budget per project of 100,000 VND per month
  with alerts at 50/90/100%.
- [x] Default Cloud Storage bucket on both projects
  (`ourmoney-{dev,prod}.firebasestorage.app`) in `us-east1`, the no-cost
  location (5 GB stored, 1 GB downloaded per day free). It differs from the
  spine's `asia-southeast1` on purpose: images load a little slower from
  Vietnam, and the location cannot change without a new bucket.
- [x] App Check on `prod` for Android (01/01/2027): Play Integrity with the
  SHA-256 of the signing key, `PLAY_RECOGNIZED` not required and device
  integrity required, because the APK is installed by hand. Require
  `PLAY_RECOGNIZED` again when the app ships through Google Play.
- [ ] App Check, still open: a
  production-domain reCAPTCHA key on `prod`, then enforce Firestore and
  Storage on `prod` (the console offers Enforce only after an app is
  registered).
- [x] Cloudflare account with the `windymv.workers.dev` subdomain (renamed
  on 15/12/2026; the dev web moved with it and `config/app.web_origin` on
  `dev` was updated);
  GitHub secret `CLOUDFLARE_ACCOUNT_ID` set.
- [x] Cloudflare API token from the "Edit Cloudflare Workers" template;
  GitHub secret `CLOUDFLARE_API_TOKEN`. Renew it before it expires.

Acceptance checks that need these steps: App Check tokens accepted on `dev`
and `prod`, Crashlytics `dev` receiving no report before consent and a
message-free report after `setCollectionEnabled(true)`, and the PR preview URL
opening the `dev` web build.

## What each project holds

Decided by Vuong on 2026-11-28; both projects are on Blaze.

- `dev` holds test data only. It is the target of CD on every merge to
  `main`, the PR web previews and any manual trial; its data may be reset at
  any time.
- `prod` holds the family's real data from the first P1 release. Never write
  test data to it, never run tests or scripts against it, and deploy to it
  only on purpose (an "Ask Vuong" action) after the same change is on `dev`.
  The one exception is environment setup that goes with such a deliberate
  deploy (for example `init-app-config --project ourmoney-prod
  --confirm-prod`): also an "Ask Vuong" action, and never test data.
- Every deploy names its targets (`--only firestore:rules`, `--only storage`,
  `--only functions`), never a plain `firebase deploy`, and names the project
  (`--project dev` or `--project prod`).
- Before the first P1 release on `prod`: enforce App Check on `prod` (see the
  checklist), deploy the rules and Commands, and set up the alerts below.
- Still to set up on both projects:
  - Command failure alert: a log-based metric counting the
    Command log entries with `severity=ERROR` and
    `jsonPayload.message="command_failed"`, and one counting every Command
    call (`command_succeeded` plus `command_failed`). The alert fires when
    there are 5 failures or more **and** more than 5% of calls fail within
    10 minutes, and emails the address Vuong chooses.
  - Secret `MCP_TOKEN_PEPPER` (Story 14.1, AD-26) on each project, before
    `createMcpToken` is deployed there: a random value of at least 32 bytes
    (`firebase functions:secrets:set MCP_TOKEN_PEPPER --project <project>`).
    Never reuse a value between `dev` and `prod`, and never change it while
    tokens exist: every token would stop working.
  - Secret Manager (`defineSecret`) and a least-privilege runtime service
    account per Command, added with the first Command that needs them.
  - Optional spend cap on the budgets (Cloud Billing "Budgets & caps"), which
    pauses services when the cap is reached.
  - Backups of `prod` Firestore (scheduled export or point-in-time recovery)
    before real data goes in: a daily backup kept for exactly 14 days, and
    point-in-time recovery for 7 days (AD-16, D-4). Keep the retention at
    14 days, never longer: `deleteHousehold` (Story 5.3) and
    `deleteAccount` (Story 5.4) delete live data at once and rely on the backups to
    drop it within 14 days, as the delete dialog and the privacy policy say.

### Receipt photos (Story 11.4)

- **Documents:** `attachments/{id}` (`transaction_id`, `status`
  `pending_upload` | `uploaded` | `pending_move`, `path`, `source_path`) in
  the zone of the transaction, written with it in the same batch by
  `LedgerWriter` (`AttachmentChange`). The file is a JPEG of at most 1600 px
  on the long side, kept on the device (`PendingPhotoStore`) until uploaded.
- **Storage paths:** `households/{hid}/attachments/{id}.jpg` and
  `households/{hid}/private/{membership_id}/attachments/{id}.jpg`. Rules
  (`storage.rules`): members read the shared ones, only the holder of the
  membership the private ones; owner and unlocked editors write, an image of
  at most 10 MB; each rule reads two Firestore documents (the member and the
  household).
- **Upload:** the background task `AttachmentUploader` (AD-21) puts the file,
  then marks the document `uploaded`; it never writes the transaction. A
  failed upload stays `pending_upload` and shows "Chưa tải được" with "Thử
  lại" on this device only. A transaction that changes zone gets new
  `pending_move` documents in the new zone; the task copies the file and
  deletes the old one.
