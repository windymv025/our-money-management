# Epic 19 review: deferred findings

No high or medium findings; the security review found nothing. Fixed (low, cheap): segmented control ignores arrow keys when disabled, guards an empty list, rescrolls when values change; stale "outlined" comment on the transfer button.

Deferred (low), with reasons:
- Net worth trend text hidden while collapsed (accounts hero): a Calm Layers design choice; still in the screen-reader label and the opened chart.
- "Home ignores showDayOfPeriod": Home never passes it; the Home hero always shows the day per 19.4.
- Segmented control TextPainter per rebuild / no width cap: cheap at 2-6 segments, no measured cost.
- Copy button not disabled during delete: separate widget, harmless action.
- Duplicate-frame screenshots in app_test.dart, theme-color not dark-aware on web: cosmetic.
- Android widget `tonal()` has no Kotlin test, unused `outline` palette field: no native test setup in the repo (pre-existing gap); Android run is skipped in batch.
- Trash/Import/budget forms not redrawn, S12 bar focus order at 200%, dark S12 screenshot, Linux golden twins, stale DESIGN.md rows: already recorded as deferred in the story specs; Linux goldens come from epic QA.
- Edits to web/*.html and licenses outside the 19.1 file list: needed for consistent colours and the OFL notice.
