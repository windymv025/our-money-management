# Stitch MCP protocol (timeout-safe)

Applies whenever a skill drives Google Stitch through the Stitch MCP tools (`mcp__stitch__*`).
Stitch generation calls (`generate_screen_from_text`, `edit_screens`, `generate_variants`) run for
several minutes and often drop the connection even though the job keeps running server-side.

## Setup (once per run)

1. Reuse the project: `list_projects` → pick the existing OurMoney project, or `create_project` only if none exists.
2. Design system first: if DESIGN.md exists, call `create_design_system_from_design_md` (or `list_design_systems`
   to reuse one already created). Keep the returned design system id and pass it as `designSystem` on every
   `generate_screen_from_text` call, so screens stay consistent and prompts stay short.
3. Set `deviceType: MOBILE` for this app unless the user asks otherwise.

## Generating

- **One screen per call.** Never batch several screens into one prompt or fire several generation calls in parallel.
- **Per-screen prompt.** Describe only that screen: its purpose, key content/components, states, and 2–4 hard
  constraints. Do not paste the whole Discovery/PRD/memlog; the design system carries the visual identity.
- **Model:** `GEMINI_3_5_FLASH_LITE` for drafts and explorations; `GEMINI_3_8_FLASH` only for screens the user
  has approved as final.
- Before each call, note the current screen IDs from `list_screens` so a new screen can be detected afterwards.

## On timeout or connection error

- **Never retry the generation call.** A retry creates duplicate screens and doubles the wait.
- Poll instead: call `list_screens` (or `get_screen` if the id is known) about every 30 seconds, up to 10 times.
  A screen ID not in the pre-call list is the result.
- After 10 empty polls, stop and tell the user: the job may still finish in the Stitch web app
  (https://stitch.withgoogle.com); offer to check again later rather than regenerating.

## Output

- Present any `output_components` text/suggestions to the user; only regenerate when they accept a suggestion.
- Download the HTML/screenshot of accepted screens with `download_file` into `{doc_workspace}/mockups/`,
  and log each accepted screen (id + file) via `memlog.py append --type event`.
