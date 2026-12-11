# Announcements from OurMoney

Story 12.9. Binding decisions: architecture spine AD-16, AD-29. Vuong sends an
announcement to every user as a push notification and as a banner on Home,
composed and scheduled in Firebase Console. No code, no deploy and no server
Command is needed for each one.

Always try it on `dev` first. Sending on `prod` is done by Vuong.

## Content rules

- The same text goes to everyone. Never put user data in it: no amounts, notes,
  or account, category, fund or household names. A price of a paid plan is fine.
- Plain text only. No HTML, no Markdown, no links in the text. Never put an
  address outside the app in `route`; the app opens only the places listed
  below.
- Texts in Vietnamese and English. The English banner text may be left empty;
  the Vietnamese one is shown then.

## Push notification (Firebase Console > Messaging)

1. Open the project (`ourmoney-dev` or `ourmoney-prod`) > Engage > Messaging >
   New campaign > Firebase Notification messages.
2. Notification title and text, in the language of the topic.
3. Target: **Topic**. Send one campaign to `announcements_vi` and one to
   `announcements_en`. Every device is in exactly one of them, by the language
   of the app. (Android subscribes on the device; the web app subscribes
   through the `setAnnouncementTopic` Command.)
4. Scheduling: send now, or pick the date and time.
5. Additional options:
   - Android notification channel: `announcements`.
   - Custom data: `announcement_id` (the same ID as the banner, see below) and,
     if a tap should open a place, `route` (see below).
6. Review and publish. A tap with no `route` opens Home.

Topics belong to the Firebase project, so `dev` and `prod` never mix.

Notes:

- Android 13 and later need the notification permission. The app asks for it
  only when the user turns on "Thông báo từ OurMoney" in Settings. Without it
  the banner still shows.
- On the web the push works in Chrome, Edge and Firefox, and on iPhone only in
  the installed web app (iOS 16.4 or later). A user who turned the switch off
  gets no push; the banner still shows.
- A test to one device: Messaging > New campaign > send test message with the
  device's FCM token. The token is shown only in a debug build; never put it in
  the repo.

## Banner on Home (Firebase Console > Remote Config)

The banner reads these parameters. All are STRING. Publish the changes.

| Key | Meaning | Limit |
| --- | --- | --- |
| `announcement_id` | ID of the announcement. Empty means no banner. | `[a-z0-9_-]`, 1 to 40 characters |
| `announcement_title_vi`, `announcement_title_en` | Title | 60 characters |
| `announcement_body_vi`, `announcement_body_en` | Text | 160 characters |
| `announcement_cta_label_vi`, `announcement_cta_label_en` | Label of the button. Empty means no button. | 24 characters |
| `announcement_route` | Where the button leads | see below |
| `announcement_start` | First moment it shows. Empty means no limit. | ISO 8601 with a time zone |
| `announcement_end` | Moment it stops showing. Empty means no limit. | ISO 8601 with a time zone |
| `announcement_audience` | Who sees it: `all` (default), `free` (Free plan), `paid` (paid plan) | |

- Dates look like `2026-12-20T00:00:00+07:00` or `2026-12-20T00:00:00Z`. A date
  without a time zone is wrong.
- Before the paid plans exist (P3), `paid` shows to nobody.
- To limit it to a platform or an app version, add a condition on the
  parameter in Remote Config (for example, Platform = Web).
- If a value is wrong (ID, too long text, bad date, `start` not before `end`,
  unknown audience), the app shows no banner and sends a warning to the error
  reports without any of the content. Fix the value and publish again.
- The Android app receives a change at once; the web app on its next fetch
  (up to the fetch interval: 5 minutes on `dev`, 1 hour on `prod`).
- A user hides the banner with the close button. The ID is then kept on that
  device (the last 20) and never shown again there. A new `announcement_id`
  shows again.
- To remove a banner: empty `announcement_id`, or let `announcement_end` pass.
  It goes the next time Home is built or the app comes back to the foreground.

## Where a tap or the button can lead (`route`)

Only these. Anything else, or none, opens Home.

| Route | Opens |
| --- | --- |
| `/home` | Home |
| `/book` | Sổ |
| `/reports` | Báo cáo |
| `/accounts` | Tài khoản tiền |
| `/plan` or `/plan?offering=<id>` | The paid-plan screen, when it exists (P3); Home until then. `<id>` is `[A-Za-z0-9_-]`, 1 to 64 characters. |

The sign-in, consent and household checks and the app lock still come first.

## Flash sale for a paid plan

1. In RevenueCat, create the offering for the sale and note its ID.
2. In Remote Config set `announcement_route` to `/plan?offering=<id>`,
   `announcement_audience` to `free`, the texts, and `announcement_start` and
   `announcement_end`. Publish.
3. In Messaging send the push campaign (both topics) with the same
   `announcement_id` and `route` as custom data. Schedule it for the start.
4. When it is over, let `announcement_end` pass or empty `announcement_id`.

Before the paid-plan screen exists (P3), `/plan` opens Home. The screen uses the
offering from RevenueCat when it exists there, and the default offering when
it does not.

## Analytics

After the user agrees to usage statistics (Android only; the web has no
Analytics): `announcement_banner_shown` (once per ID per session),
`announcement_banner_dismissed`, `announcement_cta_tapped` and
`announcement_push_opened`. Each has the one parameter `announcement_id`.

## Manual check on `dev`

1. Send a test campaign to `announcements_vi` with the app in the background,
   open, and closed. Check the title, text and channel "Thông báo chung", and
   that a tap opens the right place.
2. Set the Remote Config parameters; check the banner on Home (below the Period
   card, above "Ghi nhanh"), the close button, the button, and that the banner
   does not come back after a restart.
3. In Chrome on a computer, install nothing: allow notifications from
   Settings > Thông báo từ OurMoney, and check that the Web Push arrives.
