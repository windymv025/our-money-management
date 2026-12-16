---
title: 'URL máy chủ MCP dạng run.app cho claude.ai ở S41'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '32266be9fc2d1e25ec9732ff0db5d81cf630a733'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** S41 and the commands in `token-reveal` give the `cloudfunctions.net` address, where claude.ai's OAuth fails (metadata loses `/mcp`, `/authorize` returns 404), and S41 has no place that shows the address to paste into claude.ai.

**Approach:** `mcpServerUrlFor` takes the Firebase project number and returns `https://mcp-<number>.asia-southeast1.run.app`; S41 gets a "Kết nối từ claude.ai" group (address row + tonal "Sao chép" + note) shown only when AI connections are on; `docs/mcp.md` follows. (Epics.md Story 20.2, UX-DR505, FR-58.)

## Boundaries & Constraints

**Always:** constants `devFirebaseProjectNumber = '1082539481188'`, `prodFirebaseProjectNumber = '1029321711137'` replace the project-id constants; a test guards them against `messagingSenderId` in `firebase_options_dev.dart` / `firebase_options_prod.dart`; all strings via ARB `vi` + `en`; URL text selectable, not cut, wraps at 200%; copy puts the exact URL on the clipboard and shows snackbar "Đã sao chép địa chỉ".

**Never:** no change to Functions, Rules, OAuth, `config/app.web_origin`, S43. No Android/web automation run, no Linux goldens.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Switch on | Household AI connections on | Group "Kết nối từ claude.ai" after the connection list | — |
| Switch off | Off | Group absent | — |
| Copy | Tap "Sao chép" | Clipboard = URL, snackbar | — |

</intent-contract>

## Code Map

- `lib/domain/integrations/ai_connections.dart` -- constants, `mcpServerUrlFor`, `claudeCodeCommand`, `claudeDesktopConfig`.
- `lib/presentation/settings/ai_connections_providers.dart` -- `mcpServerUrl` (regenerate `.g.dart`, never commit).
- `lib/presentation/settings/ai_connections_screen.dart` -- `_HouseholdConnections.build` (list group at the end), `_CopyButton`, `_TokenRevealDialog`.
- `lib/presentation/common/tonal_button.dart`, `grouped_list.dart` -- `TonalButton`, `SettingsGroup(footer:)`.
- `lib/l10n/app_vi.arb`, `app_en.arb` -- new strings.
- `test/domain/integrations/ai_connections_test.dart`, `test/presentation/settings/ai_connections_screen_test.dart` -- tests; goldens in `test/presentation/settings/goldens/windows/` (no S41 golden exists yet).
- `integration_test/app_test.dart` -- `_aiConnections` step 2.
- `docs/mcp.md` -- Server URL, examples, claude.ai section.

## Tasks & Acceptance

**Execution:**
- `ai_connections.dart` -- number constants, new `mcpServerUrlFor(projectNumber)`, reason comment in plain English -- AC 1
- `ai_connections_providers.dart` -- pick number by flavor
- `ai_connections_screen.dart` -- group with URL row (SelectableText, semantics label with full URL), `TonalButton` copy, footer note; only when `enabled`
- ARB vi/en -- title, row label, copy, copied snackbar, note
- tests -- domain URLs, drift guard against firebase options files, claude command/config; widget: group on/off, clipboard, token-reveal has `run.app` URL, semantics; goldens `ai_connections_claude_ai_compact`, `_dark`, `_200`
- `integration_test/app_test.dart` -- after switch on, expect URL, `takeScreenshot('ai_connections_claude_ai')`; analyze only
- `docs/mcp.md` -- as in epics.md

**Acceptance Criteria:**
- Given dev/prod, then URLs are `https://mcp-1082539481188.asia-southeast1.run.app` / `https://mcp-1029321711137.asia-southeast1.run.app`.
- Given the switch is on, when S41 opens, then the claude.ai group shows the URL, copy and note; off hides it.

## Spec Change Log

## Review Triage Log

## Verification

**Commands:**
- `flutter analyze` -- expected: no issues
- `flutter test test/domain/integrations/ai_connections_test.dart test/presentation/settings/ai_connections_screen_test.dart` -- expected: pass
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `dart run tool/check_imports.dart` -- expected: pass
- Automation (`integration_test`) -- deferred to epic QA

## Auto Run Result

Status: done

Summary: S41 shows the `run.app` MCP address (`mcpServerUrlFor(projectNumber)`, dev 1082539481188, prod 1029321711137) in `token-reveal` and in a new "Kết nối từ claude.ai" group (selectable URL, tonal copy button, note) shown only while AI connections are on; `docs/mcp.md` updated.

Files: `ai_connections.dart`, `ai_connections_providers.dart`, `ai_connections_screen.dart`, ARB vi/en, `docs/mcp.md`, domain and widget tests (incl. drift guard against `messagingSenderId`), 3 new Windows goldens (`ai_connections_claude_ai_compact|_dark|_200`; no S41 golden existed before), `integration_test/app_test.dart` step.

Review: single-pass inline review of the diff by the main session; 0 findings, 0 patches, 0 deferred. Follow-up review recommended: false.

Verification: `flutter analyze` clean; `check_imports` OK; `dart format` clean on changed files; the two test files pass. Automation (`integration_test`) deferred to epic QA; Linux goldens at epic QA.

Residual risks: golden images not eyeballed (200% wrap of the URL); integration step checked with analyze only.
