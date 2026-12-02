---
title: 'Story 3.15: Gợi ý ghi chú'
type: 'feature'
created: '2026-12-02'
baseline_revision: '5c89259c1d0f6b16acd3b4cc0eed8e06fbbc23db'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-14-mau-giao-dich-va-ghi-nhanh-tu-mau.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Nếu máy chủ từ chối vĩnh viễn một batch gợi ý, cache rollback làm harvester ghi lại mỗi ~2 giây kèm một báo lỗi.
    evidence: |-
      save() trả Ok khi batch vào hàng đợi; rollback phát snapshot mới → _onStored → _schedule → ghi lại. Chưa chỉ ra được trạng thái nào bị Rules từ chối: client chỉ ghi UUID v7 chữ thường, text đã trim ≤ 500 code unit (test Rules 500 ký tự tiếng Việt đạt), uid là chủ. Cần một document thật bị từ chối (vd. household_id cũ không phải UUID v7) để xác nhận.
    location: >-
      lib/domain/transactions/note_suggestion_harvester.dart:63
    severity: medium (unverified)
  - summary: >-
      Nhãn "N gợi ý" dùng Semantics(liveRegion) trên node mới xuất hiện; TalkBack/ARIA có thể không đọc khi danh sách vừa hiện.
    evidence: |-
      Widget test chỉ kiểm cờ liveRegion và nhãn, không kiểm thông báo thật. Cần thử TalkBack trên Android và trình đọc màn hình trên web.
    location: >-
      lib/presentation/record/note_suggestion_field.dart
    severity: medium (unverified)
  - summary: >-
      endMembership đọc và xoá mọi gợi ý của Hộ trong một transaction; người dùng có hàng nghìn gợi ý có thể chạm giới hạn kích thước/thời gian transaction.
    evidence: |-
      Test Functions chỉ seed vài document. Cần thử removeMember/leaveHousehold với vài nghìn document trên Emulator để xác nhận.
    location: >-
      functions/src/commands/end_membership.ts:108
    severity: medium (unverified)
  - summary: >-
      Vòng tiếp tục phiên build (tối đa 2 lần khi spec còn in-progress/in-review) trong run_epic.sh không có test nào.
    evidence: |-
      Repo không có harness test cho script shell; nếu biến đếm resume không tăng hoặc cận -le 2 lệch một, script lặp mãi hoặc không tiếp tục, chỉ thấy khi chạy thật. Thay đổi đến từ commit tự động hoá 018ac46, không thuộc Story 3.15.
    location: >-
      tool/automation/run_epic.sh
    severity: low
---

<intent-contract>

## Intent

**Problem:** Ô Ghi chú ở S11 là `TextField` trơn: không gợi ý ghi chú đã dùng (FR-16 "Tự hoàn thành ghi chú", UX-DR220, UX-DR373), nên phải gõ lại "Đi chợ Big C" mỗi lần; chưa có kho gợi ý theo Người dùng ở `users/{uid}/note_suggestions` (AD-3).

**Approach:** Thêm kho gợi ý theo Người dùng `users/{uid}/note_suggestions/{id}` (một document cho mỗi ghi chú khác nhau của một Hộ), được một tác vụ nền gom từ ghi chú của các Giao dịch trong `LedgerStore` (chỉ chứa những gì người đó được xem, không có Quỹ riêng của người khác), đọc bằng một truy vấn có `limit`. Ô Ghi chú ở S11 hiện tối đa 5 gợi ý `note-suggestion` khi gõ ≥ 1 ký tự; chạm hoặc ↑/↓ + Enter điền, Esc đóng. Rules + test; Command kết thúc membership xoá gợi ý của Hộ đó.

## Boundaries & Constraints

**Always:**
- **Entity** (`lib/domain/transactions/note_suggestions.dart`, freezed): `NoteSuggestion { String id (UUID v7, AD-7: không phải trường hợp v5), String householdId, String text, DateTime lastUsedAt (UTC) }`. Hằng: `noteSuggestionShown = 5`, `noteSuggestionLoadLimit = 500`, `noteSuggestionMaxLength = 500`. Hàm thuần:
  - `noteSuggestionKey(text)`: trim, chữ thường, gộp khoảng trắng — khoá khử trùng (giữ dấu: "Mua cá" ≠ "Mua cà").
  - `foldForSearch(text)`: chữ thường, bỏ dấu tiếng Việt (mọi nguyên âm dựng sẵn → chữ gốc, `đ/Đ` → `d`, dấu kết hợp U+0300–U+036F bị bỏ), kèm bảng chỉ số về chuỗi gốc để tô đậm đúng đoạn.
  - `suggestNotes(stored, query)` → tối đa 5 `NoteSuggestionMatch { text, matchStart, matchEnd }`: `query` trim rỗng → `[]`; khử trùng theo khoá (giữ bản `lastUsedAt` mới nhất); khớp khi chuỗi gấp của ghi chú chứa chuỗi gấp của query; bỏ gợi ý trùng y hệt query đã trim; thứ tự: khớp ở đầu → khớp ở đầu một từ → khớp giữa từ, trong mỗi nhóm `lastUsedAt` mới trước.
  - `harvestNoteSuggestions({snapshot, stored, householdId, newId})` → danh sách cần ghi: nguồn là `snapshot.transactions` có `ledgerVisibility(tx, snapshot).isShown`, ghi chú trim không rỗng và ≤ `noteSuggestionMaxLength`; mỗi khoá lấy `text` (đã trim) và `lastUsedAt` = `editedAt` mới nhất; chỉ xét `noteSuggestionLoadLimit` khoá mới nhất. Khoá chưa có trong `stored` → bản mới (ID `newId()`); đã có nhưng `lastUsedAt` cũ hơn → bản đó (giữ `id`) với `text`/`lastUsedAt` mới; không đổi → bỏ. Khi `stored` đã đủ `noteSuggestionLoadLimit`, bỏ khoá mới có `lastUsedAt` ≤ bản cũ nhất của `stored` (ghi cũng không hiện ra).
- **Port** (`lib/domain/transactions/note_suggestion_repository.dart`): `StoredNoteSuggestions { List<NoteSuggestion> items (mới trước), bool fromServer }`; `NoteSuggestionRepository.watch(uid, householdId)` → `Stream<StoredNoteSuggestions>`; `save(uid, List<NoteSuggestion>)` → `Future<Result<void, Failure>>`, không bao giờ throw.
- **Firestore** (`lib/data/firestore/firestore_note_suggestion_repository.dart`, khuôn `firestore_user_settings_repository.dart`): `users/{uid}/note_suggestions` `where household_id == hid` `orderBy last_used_at desc` `limit(noteSuggestionLoadLimit)`, `snapshots(includeMetadataChanges: true)`, `fromServer = !metadata.isFromCache`; document lỗi hình dạng bị bỏ qua. Wire: `id`, `household_id`, `text`, `last_used_at` (Timestamp), ghi đủ cả document bằng `set` (không merge), `WriteBatch` ≤ 500 thao tác; `save` trả `Ok` ngay khi batch đã vào hàng đợi (không chờ máy chủ — offline không treo); lỗi commit báo `SaveNoteSuggestionsFailedError` chỉ kèm mã lỗi. Bộ nhớ: `lib/data/memory/memory_note_suggestion_repository.dart` (`fromServer: true`, `seed`, ghi lại `saves` cho test).
- **Tác vụ nền** (`lib/domain/transactions/note_suggestion_harvester.dart`): `NoteSuggestionHarvester({store, runner, repository, uid, householdId, newId, delay})` nghe `repository.watch` (giữ bản mới nhất, đánh dấu đã có snapshot máy chủ) và `store.watch()`; mỗi thay đổi lên lịch một lần chạy sau `delay` (mặc định 2 giây, gộp các thay đổi dồn dập) qua `runner.run('note_suggestions', needs: LedgerChannel.values.toSet(), ...)`; chỉ gom khi `LedgerState.loaded` và kho gợi ý đã có ít nhất một snapshot từ máy chủ trong phiên; sau `save` gộp ngay bản vừa ghi vào bản đang giữ (không ghi trùng ở lần chạy kế). `dispose()` huỷ timer và subscription.
- **Providers** (`lib/app/providers.dart`): `noteSuggestionRepository` (keepAlive, mặc định bộ nhớ; `bootstrap` override bằng Firestore với `reporter`), `noteSuggestions` (`Stream<List<NoteSuggestion>>` theo uid + Hộ đang mở; rỗng khi thiếu), `noteSuggestionHarvester` (keepAlive, khuôn `outboxSettler`, dựng từ `backgroundTaskRunnerProvider` + `ledgerStoreProvider` + `ledgerScopeProvider`); `lib/app/app.dart` thêm `..listen(noteSuggestionHarvesterProvider, ...)`.
- **Ô Ghi chú S11** (`lib/presentation/record/note_suggestion_field.dart`, dùng trong `record_form_screen.dart` thay `TextField` ghi chú, giữ key `record-form-note`, `_note`, `_noteFocus`, thuộc tính hiện có): danh sách `note-suggestion` (key `record-note-suggestions`) nằm ngay dưới ô trong luồng bố cục (không overlay, để không bị bàn phím/thanh Lưu che và chịu 200%), DESIGN: nền `surface-container-lowest`, bóng `level-2`, bo `rounded.DEFAULT`, hàng cao ≥ 48 (key `note-suggestion-<i>`), chữ `body-md` `on-surface`, đoạn khớp đậm 700, tối đa 2 dòng + "…"; hàng đang chọn nền `surface-container-high`. Hiện khi ô có tiêu điểm, đang bật và có gợi ý cho văn bản hiện tại. Phím (chỉ khi danh sách hiện): ↓/↑ đổi hàng chọn (bắt đầu chưa chọn, không vòng), Enter/Numpad Enter điền hàng đang chọn (chưa chọn → Enter xuống dòng như cũ), Esc đóng danh sách và không để S11 đóng form. Điền/chạm: văn bản = gợi ý, con trỏ ở cuối, giữ tiêu điểm, danh sách đóng tới khi văn bản đổi lần nữa; Esc cũng vậy. Danh sách nằm trong `TextFieldTapRegion` (chạm hàng không làm mất tiêu điểm). Đọc: danh sách `Semantics(liveRegion)` nhãn "N gợi ý" (`recordNoteSuggestionCount`), mỗi hàng là nút có `selected`. Gợi ý là dữ liệu Hộ, không dịch.
- **Rules** `match /note_suggestions/{id}` trong `users/{uid}`: `get` chủ; `list` chủ và `request.query.limit != null && request.query.limit <= 500`; `create`/`update` chủ, khoá đúng `['id','household_id','text','last_used_at']` (hasOnly + hasAll), `id == docId` và là UUID v7 chữ thường, `household_id` UUID v7 chữ thường, `text` là chuỗi 1..500, `last_used_at` là timestamp; `update` không đổi `id`, `household_id`; `delete: false` (đặt lại ở Story 13.4). Sửa comment đầu block `users` (bỏ câu "mọi sub-collection khác không có rule" cho collection này).
- **Command** `functions/src/commands/end_membership.ts`: trong cùng transaction, đọc (`writes.query`) `users/{uid}/note_suggestions where household_id == hid` và xoá các document đó (ngoại lệ xoá cứng như vùng riêng — sửa doc `delete` trong `define_command.ts` và comment đầu file); gợi ý của Hộ khác và của người khác không đổi.
- `firestore.indexes.json`: chỉ mục ghép `note_suggestions` (COLLECTION) `household_id` ASC + `last_used_at` DESC.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; `recordNoteSuggestionCount` dạng plural ("{count} gợi ý" / "1 suggestion", "{count} suggestions") có override trong `test/support/long_text_localizations.dart`. `domain/` thuần Dart, presentation không import `data/`. Log/Analytics/báo lỗi không chứa ghi chú.

**Never:**
- Không làm "Xoá gợi ý ghi chú" / đặt lại, mốc `reset_at`, rule `delete` cho client (Story 13.4); không gợi ý ở form Mẫu, ô Phí, ô tìm kiếm; không tự điền Danh mục/số tiền theo gợi ý.
- Không query Firestore từ màn hình; không ghi gợi ý qua `LedgerWriter` (không phải dữ liệu sổ); không dùng `limit` trên truy vấn sổ; không thêm package; không đổi `.github/`, `ledgerSchemaVersion`; không dùng ID UUID v5 hay ID tự sinh của Firestore.
- Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Gõ khớp | kho: "Big C Thăng Long", "Big C – sữa cho Bin", "Đi chợ"; gõ `big` | 2 hàng, "Big" đậm, đọc "2 gợi ý" | — |
| Không dấu | gõ `di cho` | "Đi chợ" (đoạn "Đi chợ" đậm) | — |
| Thứ tự, tối đa 5 | 7 ghi chú chứa "chợ" | 5 hàng: khớp đầu trước, rồi đầu từ, rồi giữa từ; mới trước | — |
| Trống / trùng | ô trống hoặc chỉ khoảng trắng; văn bản = đúng một gợi ý | không có danh sách / gợi ý trùng bị bỏ | — |
| Bàn phím | ↓ ↓ Enter | điền hàng 2, danh sách đóng, tiêu điểm ở ô | Enter khi chưa chọn → xuống dòng |
| Esc | danh sách đang hiện | danh sách đóng, form S11 vẫn mở | Esc lần nữa (không còn danh sách) → luồng đóng form như cũ |
| Chạm | chạm hàng | điền, con trỏ cuối, bàn phím vẫn mở | — |
| Gom từ người khác | Người ghi khác lưu Giao dịch ghi chú "Học phí Bin" ở sổ chung | có document `users/{uid}/note_suggestions` của mình với `text` đó | — |
| Quỹ riêng | Giao dịch trong Quỹ riêng của người khác | không bao giờ vào kho của mình (không có trong `LedgerStore`) | — |
| Ghi chú lặp | "Đi chợ" và "đi chợ" | một document, `text` là bản dùng sau cùng | — |
| Đã xoá / quá dài | Giao dịch đã xoá; ghi chú > 500 ký tự | không gom | — |
| Offline | lưu Giao dịch khi mất mạng (kho đã có snapshot máy chủ trong phiên) | gợi ý mới vào cache ngay, đồng bộ sau | phiên mở khi offline từ đầu → chưa gom tới khi có mạng |
| Nhiều Hộ | gợi ý của Hộ A khi đang mở Hộ B | không hiện | — |
| Rời / bị xoá khỏi Hộ | `leaveHousehold`/`removeMember` | gợi ý `household_id` = Hộ đó của người đó bị xoá; Hộ khác giữ nguyên | — |
| Rules | người khác đọc/ghi; `list` không `limit` hoặc `limit` > 500; khoá lạ; `text` rỗng/> 500; `id` ≠ docId; đổi `household_id`; xoá | bị từ chối | — |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction.dart` L90 -- `Transaction` sealed (Income/Expense/Transfer) có `note` (mặc định `''`), `editedAt`, `deletedAt`; không có hằng độ dài ghi chú. Use case trim ghi chú (`transaction_use_cases.dart` L187, L300).
- `lib/domain/ledger/ledger_rules.dart` L59 `LedgerSnapshot.transactions` (gồm cả đã xoá), L144 `ledgerVisibility(tx, snapshot)` → `.isShown` L123.
- `lib/domain/ledger/ledger_store.dart` L186 `LedgerState { snapshot, loaded }`, L234 `current`, L240 `watch()`, L321 `serverSynced(channels)`, `LedgerChannel` L17. Snapshot gồm lớp lạc quan (Giao dịch vừa lưu trên máy).
- `lib/domain/sync/background_tasks.dart` L58 `BackgroundTaskRunner.run(name, needs:, task:)` (chờ snapshot máy chủ, khoá `ourmoney.{hid}.{name}`); `lib/app/providers.dart` L955 `backgroundTaskRunnerProvider` (chưa ai nghe — Story này là người dùng đầu tiên).
- `lib/domain/core/ids.dart` L76 `newId()` (UUID v7); `lib/domain/core/failure.dart`, `result.dart`.
- `lib/domain/settings/user_settings_repository.dart` L11 (khuôn port theo `uid`); `lib/data/firestore/firestore_user_settings_repository.dart` L28–45 `SaveSettingsFailedError` (khuôn lỗi chỉ mã), L76–90 constructor `reporter`/`firestore` lười, `_doc(uid)`, L131–159 lưu + báo lỗi. `firestore_household_repository.dart` L420–427 khuôn `includeMetadataChanges` + `isFromCache`.
- `lib/app/providers.dart` -- `outboxSettler` L595–645 (khuôn tác vụ sống cùng app: uid từ `authStateProvider.select`, `onDispose`), `ledgerScopeProvider` L772 (`householdId`, `uid`), `ledgerStoreProvider` L807, `recordDraftRepository` (khuôn mặc định bộ nhớ) ~L876, `backgroundTaskRunner` L955, `currentHouseholdIdProvider` L240. `lib/app/app.dart` L81–86 các `listen` giữ provider sống. `lib/app/bootstrap.dart` L222–268 override repository (khuôn `FirestoreUserSettingsRepository(reporter: errorReporter)`).
- `lib/presentation/record/record_form_screen.dart` -- `_noteFocus` L154, `_note` L156, `_textFieldFocusChanged` L231 (ô ghi chú đóng bàn phím số), Esc đóng form `CallbackShortcuts` L1066–1070 (danh sách gợi ý phải chặn Esc trước), `TextField` ghi chú L1278–1289 (thay bằng widget mới, giữ thuộc tính). Form này dùng cho cả màn compact và `RecordFormPanel` expanded.
- `lib/presentation/theme/app_colors.dart` L93/L102 (`surfaceContainerLowest`, `surfaceContainerHigh`), `app_elevation.dart` L76 `level2`; token bo góc/khoảng cách trong `lib/presentation/theme/`. `lib/presentation/theme/focus_ring.dart` L20–23 (lý do tránh `CompositedTransformFollower`).
- `firestore.rules` L120–221 block `users/{uid}` (`isOwner` L141, khuôn sub-collection `clock` L203–219); `test/rules/firestore.test.ts` L470 `describe('users/{uid}/clock/now (Story 3.12)')` (khuôn), L55/L114 danh sách "đường dẫn không có rule" (`users/alice/devices/d1` giữ nguyên).
- `firestore.indexes.json` -- `indexes: []` hiện trống.
- `functions/src/commands/end_membership.ts` L74–98 (đọc trước, ghi sau; `writes.query`), `functions/src/command/define_command.ts` L85–102 `CommandWrites` (doc `delete`); test `functions/test/remove_member.test.ts` L152–205, `leave_household.test.ts` (khuôn seed + kiểm).
- ARB `lib/l10n/app_vi.arb` L2058 `recordNoteLabel` (đặt key mới gần đây); `test/l10n/arb_keys_test.dart`; `test/support/long_text_localizations.dart`.
- Test support: `test/support/record_harness.dart` L119 `pumpRecord(..., overrides)` (thêm override `noteSuggestionRepositoryProvider`), L31 `recordNote`; `shell_harness.dart`; `ledger_fixtures.dart`, `ledger_seed.dart` (Giao dịch có ghi chú). `test/presentation/record/record_form_screen_test.dart` L878 khuôn golden; `test/presentation/layout_stress_test.dart`.
- `integration_test/app_test.dart` -- bước Story 3.14 L862–866 (thêm bước sau), `_templates` L3779–3961 (khuôn; Giao dịch ghi chú "Mẫu E2E" đã có ở máy chủ), `_readDocument` L2201 và `_readLedgerDocs` L4266 (khuôn helper đọc REST `users/{uid}/note_suggestions`), `_tap` L1431, `_pumpUntilFound` L1440. Ảnh tiếp theo: `27*`.
- `docs/firebase-environments.md` L109–118 (danh sách rule `users`), L731 mục Mẫu (khuôn mục mới), L263–267 / L294–298 (ghi chú deploy chỉ mục cùng rules/functions).

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/note_suggestions.dart`, `note_suggestion_repository.dart`, `note_suggestion_harvester.dart` (mới) -- entity, hằng, `noteSuggestionKey`, `foldForSearch`, `suggestNotes`, `harvestNoteSuggestions`, port, tác vụ nền.
- `lib/data/firestore/firestore_note_suggestion_repository.dart`, `lib/data/memory/memory_note_suggestion_repository.dart` (mới) -- adapter Firestore + bộ nhớ.
- `lib/app/providers.dart`, `lib/app/app.dart`, `lib/app/bootstrap.dart` -- ba provider, giữ harvester sống, override Firestore.
- `lib/presentation/record/note_suggestion_field.dart` (mới), `record_form_screen.dart` -- ô Ghi chú có gợi ý, đọc `noteSuggestionsProvider`.
- `firestore.rules` -- rule `note_suggestions` (giao cho subagent `firebase:firestore-rules-author`); `test/rules/firestore.test.ts` -- `describe('users/{uid}/note_suggestions (Story 3.15)')`: chủ tạo/sửa/đọc/list có `limit` ≤ 500; từ chối list không `limit`/`limit` 501, người khác, chưa đăng nhập, khoá lạ/thiếu, `text` rỗng/501 ký tự/không phải chuỗi, `id` sai/≠ docId, `household_id` sai/đổi, `last_used_at` không phải timestamp, xoá.
- `firestore.indexes.json` -- chỉ mục ghép.
- `functions/src/commands/end_membership.ts`, `functions/src/command/define_command.ts` (doc) -- xoá gợi ý của Hộ khi membership kết thúc; `functions/test/remove_member.test.ts`, `leave_household.test.ts` -- gợi ý của người bị xoá/rời cho Hộ đó mất, cho Hộ khác còn, của người khác còn.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- `recordNoteSuggestionCount`.
- `test/domain/transactions/note_suggestions_test.dart`, `note_suggestion_harvester_test.dart` (mới) -- mọi dòng I/O Matrix ở mức domain (fold, khớp, thứ tự, tối đa 5, khử trùng, gom, đã xoá, quá dài, ngưỡng đầy kho, Quỹ riêng của mình có, chỉ gom khi loaded + `fromServer`, debounce, không ghi trùng sau `save`, dispose).
- `test/data/firestore/firestore_note_suggestion_repository_test.dart` (mới; repo không có `fake_cloud_firestore`, khuôn `firestore_user_settings_repository_test.dart`: chỉ phần không cần Firebase) -- hàm wire thuần `noteSuggestionFromMap` (document hỏng → `null`) / `noteSuggestionToMap`, chia batch ≤ 500; Firestore thật được kiểm ở integration test trên Emulator.
- `test/presentation/record/note_suggestion_field_test.dart` (mới) -- qua `pumpRecord`: gõ → danh sách + đậm + nhãn "N gợi ý"; chạm điền; ↓/↑/Enter; Enter chưa chọn xuống dòng; Esc đóng danh sách mà form còn; mất tiêu điểm ẩn; expanded panel; golden light `record_note_suggestions_compact.png` (Windows + Linux qua WSL `Ubuntu`); `layout_stress_test.dart` thêm S11 có danh sách gợi ý ở 200% vi/en, 360 px.
- `integration_test/app_test.dart` -- bước `_noteSuggestions` sau `_templates`: chờ máy chủ có `users/{uid}/note_suggestions` chứa "Mẫu E2E" với `household_id` đúng (helper REST mới) → mở S11 Chi → gõ "Mẫu" ở ô Ghi chú → thấy hàng "Mẫu E2E" (`27a-note-suggestions`) → chạm → ô có "Mẫu E2E", danh sách đóng (`27b-note-filled`) → ✕ + bỏ → về hub. Chạy trên Android và web.
- `docs/firebase-environments.md` -- mục "Note suggestions (Story 3.15)": đường dẫn, trường, ai ghi (client của chính người đó, tác vụ nền), Rules, chỉ mục ghép, Command xoá khi rời Hộ, deploy cùng `firestore:rules,firestore:indexes,functions`; cập nhật danh sách rule `users` L117.

**Acceptance Criteria:**
- Given ô Ghi chú ở S11 có tiêu điểm, when gõ ≥ 1 ký tự khớp ghi chú đã dùng, then hiện tối đa 5 gợi ý ngay dưới ô (đoạn khớp đậm, đọc "N gợi ý"), lấy từ ghi chú các Giao dịch người đó được xem trong Hộ đang mở, không gồm Quỹ riêng của người khác.
- Given danh sách gợi ý đang hiện, when chạm một hàng hoặc ↑/↓ rồi Enter, then ô Ghi chú có đúng ghi chú đó và danh sách đóng; when Esc, then danh sách đóng và S11 vẫn mở.
- Given một Giao dịch có ghi chú được lưu (bởi mình hoặc Thành viên khác ở sổ chung), when tác vụ nền chạy sau snapshot máy chủ, then `users/{uid}/note_suggestions` của mình có document `{id, household_id, text, last_used_at}`; app chỉ đọc kho này bằng truy vấn có `limit` (Rules từ chối list không có `limit` ≤ 500).
- Given một người rời hoặc bị xoá khỏi Hộ, when Command chạy, then gợi ý của người đó cho Hộ ấy bị xoá.
- Given các lệnh ở Verification, when chạy, then đều đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 31 findings — high 0, medium 3, low 17, false 6, maybe-false 5
- findings:
  - `[maybe-false]` `[defer]` (Blind) Máy chủ từ chối batch → vòng ghi lại + báo lỗi mỗi ~2 giây — chưa chỉ ra trạng thái bị Rules từ chối (UUID v7, text ≤ 500, chủ); cần một document thật bị từ chối; ghi vào `deferred`.
  - `[low]` `[reject]` (Blind) Lỗi đọc bị nuốt, harvester dừng cả phiên — stream lỗi chỉ khi lỗi vĩnh viễn (thiếu chỉ mục, deploy cùng rules); người dùng chỉ mất gợi ý; thêm báo lỗi đọc là thêm nhánh cho ca hiếm.
  - `[false]` (Blind) Gợi ý không bị rút khi Giao dịch nguồn bị xoá — intent định nghĩa gợi ý là "ghi chú đã dùng"; xoá/đặt lại là Story 13.4.
  - `[low]` `[reject]` (Blind) Rules không kiểm membership còn hiệu lực của `household_id` — Design Notes đã chấp nhận máy offline ghi lại vài document, chúng chỉ chứa ghi chú máy đó đã có; thêm `exists()` tốn một lần đọc mỗi lần ghi.
  - `[low]` `[reject]` (Blind) Collection tăng không giới hạn, khoá ngoài cửa sổ 500 tạo document trùng — cần > 500 ghi chú khác nhau trong một Hộ; trùng được khử khi đọc; sửa cần truy vấn thêm.
  - `[low]` `[reject]` (Blind) Không chuẩn hoá Unicode (NFC/NFD) cho khoá — bàn phím di động và Unikey mặc định đều dựng sẵn; Dart không có normalize sẵn và không được thêm package.
  - `[false]` (Blind) `last_used_at` là giờ sửa chứ không phải giờ dùng — đúng như intent (`lastUsedAt` = `editedAt` mới nhất).
  - `[low]` `[reject]` (Blind) Form dựng lại theo mỗi snapshot, `_matches` tính nhiều lần mỗi phím — 500 chuỗi ngắn, chi phí không đáng kể; snapshot chỉ đến khi harvester ghi.
  - `[low]` `[patch]` (Blind) Độ dài 500 chỉ test bằng ASCII — đã thêm test Rules `'ệ'.repeat(500)` đạt, 501 bị từ chối (282/282 đạt).
  - `[medium]` `[patch]` (Blind) Provider mới không có test — cùng gốc với dòng Verification Gap #3; đã thêm test vòng đời ở `test/app/ledger_providers_test.dart`.
  - `[low]` `[reject]` (Blind) Ô bị tắt, kẹp hàng chọn khi danh sách co, ↓ trong ghi chú nhiều dòng — ô tắt không giữ tiêu điểm nên danh sách đã ẩn; ↓/↑ khi danh sách hiện là hành vi intent yêu cầu; kẹp chỉ là phòng thủ.
  - `[maybe-false]` `[defer]` (Blind) liveRegion trên node mới có thể không được đọc — intent yêu cầu `Semantics(liveRegion)`; cần thử TalkBack; ghi vào `deferred`.
  - `[low]` `[reject]` (Blind) `screenshots.dart` bắt mọi `PlatformException` trên Android — ảnh Android không dùng cho kiểm tra nào; mất một ảnh không che lỗi ứng dụng.
  - `[maybe-false]` `[defer]` (Edge) Cùng gốc với dòng đầu (vòng ghi lại khi bị từ chối) — như trên.
  - `[low]` `[reject]` (Edge) Khoá ngoài cửa sổ 500 tạo document mới — như dòng Blind về tăng trưởng.
  - `[maybe-false]` `[defer]` (Edge) Transaction `endMembership` quá lớn với rất nhiều gợi ý — cần thử vài nghìn document; ghi vào `deferred`.
  - `[low]` `[patch]` (Edge) Sau Esc ở T, sửa rồi gõ lại đúng T thì danh sách vẫn ẩn — `_textChanged` xoá `_closedFor` khi văn bản khác nó; thêm widget test "big" → "bigx" → "big".
  - `[false]` (Edge) `_runner.run` lỗi làm `_running` kẹt — `BackgroundTaskRunner.run` "Never throws": bắt mọi lỗi và trả `failed`.
  - `[low]` `[reject]` (Edge) Ký tự ngoài BMP trước đoạn khớp bị coi là không phải chữ — chữ cái ngoài BMP gần như không có trong ghi chú tiếng Việt; emoji vốn không phải chữ.
  - `[medium]` `[patch]` (Verification gap) Ánh xạ snapshot của adapter Firestore (`fromServer`, lọc Hộ, lọc ID) không có test — tách hàm thuần `storedNoteSuggestionsFromDocs`, `watch` dùng nó; 3 test mới.
  - `[low]` `[patch]` (Verification gap) Đường lỗi đọc chưa test ở harvester và S11 — thêm test harvester (`addError` → không ghi, không lỗi chưa bắt) và widget test (`watch` lỗi → S11 mở, không danh sách).
  - `[medium]` `[patch]` (Verification gap) Provider không được test khi đổi Hộ/đăng xuất — thêm test: đổi Hộ chỉ còn gợi ý Hộ mới, harvester cũ bị huỷ; đăng xuất → `[]`, harvester `null`.
  - `[low]` `[patch]` (Intent) Danh sách đóng theo giá trị văn bản, không theo lần đổi — cùng gốc với dòng Edge về Esc; sửa như trên.
  - `[false]` (Intent) Bỏ gợi ý trùng phân biệt hoa thường — intent nói "trùng y hệt"; gợi ý khác hoa thường có thể sửa chữ hoa.
  - `[low]` `[reject]` (Intent) "Enter → xuống dòng" chỉ kiểm phím không bị chặn — chèn dòng mới do TextField của framework làm, test không mô phỏng được qua phím.
  - `[low]` `[reject]` (Intent) "Gom từ người khác" chỉ test ở mức hàm thuần — harvester không phân biệt người ghi; test domain `createdBy: 'u-other'` đã thêm.
  - `[false]` (Intent) "Quỹ riêng" của người khác không có test loại trừ — loại trừ là cấu trúc: Rules `private/{membership_id}` chỉ cho chính membership đọc, đã có test Rules sổ.
  - `[low]` `[reject]` (Intent) "Offline" không test trên cache thật — ghi cache ngay là hành vi SDK; cổng `fromServer` đã có test harvester.
  - `[maybe-false]` `[defer]` (Intent) Vòng ghi lại khi bị từ chối chỉ xảy ra với adapter thật — cùng gốc với dòng đầu.
  - `[low]` `[reject]` (Intent) E2E không kiểm tiêu điểm/bàn phím sau khi chạm — widget test kiểm `testTextInput.isVisible` và tiêu điểm.
  - `[false]` (Intent) Chỉ mục ghép không được test — Emulator không kiểm chỉ mục; chỉ mục deploy cùng rules/functions theo docs.

### 2026-12-02 — Review pass
- verdicts: 32 findings — high 0, medium 1, low 20, false 8, maybe-false 3
- findings:
  - `[low]` `[reject]` (Blind) Lỗi đọc kho gợi ý bị nuốt, tính năng tắt cả phiên, không báo lỗi — carried: stream lỗi chỉ khi lỗi vĩnh viễn (thiếu chỉ mục); `onError` rỗng ở `note_suggestion_harvester.dart:42` vẫn như dòng đã ghi.
  - `[false]` (Blind) Gợi ý không bị dọn khi Giao dịch nguồn bị xoá/sửa — carried: intent định nghĩa gợi ý là "ghi chú đã dùng"; xoá/đặt lại là Story 13.4.
  - `[low]` `[reject]` (Blind) Rules không kiểm membership còn hiệu lực — carried: chỉ máy offline ghi lại được vài document chứa ghi chú nó đã có; thêm `get()` mỗi lần ghi.
  - `[low]` `[reject]` (Blind) Harvester chạy cả với vai trò không ghi được (người xem) — vài lần ghi cho một vai hiếm trong gia đình; sửa cần thêm nhánh theo vai trò, và gợi ý vẫn dùng được khi vai đổi.
  - `[low]` `[reject]` (Blind) Mỗi thay đổi metadata (`hasPendingWrites`, `isFromCache`) lên lịch thêm một lần gom — lần gom thừa chỉ quét bộ nhớ và không ghi gì khi không đổi; sửa cần thêm guard so sánh.
  - `[low]` `[reject]` (Blind) S11 tính lại `suggestNotes` mỗi build/phím — carried: 500 chuỗi ngắn, chi phí không đáng kể.
  - `[low]` `[reject]` (Blind) Hai listener cùng truy vấn (provider + harvester) — SDK Firestore gộp các listener trùng truy vấn thành một listen tới máy chủ; gộp lại phải đổi cấu trúc provider.
  - `[low]` `[reject]` (Blind) `text`/`id` được đánh chỉ mục đơn tự động mà không dùng — Firestore không tính phí ghi theo số chỉ mục; tối đa 500 document mỗi Hộ, dung lượng không đáng kể.
  - `[maybe-false]` `[defer]` (Blind) Truy vấn dọn gợi ý trong transaction `endMembership` không có cận — carried: đã có trong `deferred` (cần thử vài nghìn document); không ghi lại.
  - `[false]` (Blind) Các đường xoá khác (xoá Hộ, xoá tài khoản) không dọn gợi ý — `functions/src/commands/` chưa có Command xoá Hộ hay xoá tài khoản nào; chưa có đường nào để sót.
  - `[false]` (Blind) Danh sách nằm trong luồng bố cục trong khi DESIGN nói "nổi" — intent yêu cầu rõ "nằm ngay dưới ô trong luồng bố cục (không overlay)"; Design Notes ghi lý do.
  - `[low]` `[reject]` (Blind) Ghi chú dài cắt ở 2 dòng có thể giấu đoạn khớp — intent quy định "tối đa 2 dòng + …"; hiện đoạn trích quanh chỗ khớp là thêm logic cho ghi chú > 2 dòng, hiếm.
  - `[low]` `[reject]` (Blind) So trùng với query quá chặt (NFC/NFD, khoảng trắng kép) — carried phần NFC (bàn phím mặc định dựng sẵn, không được thêm package); khoảng trắng kép trong ghi chú là ca hiếm, chọn nó chỉ điền lại văn bản gần như cũ.
  - `[low]` `[reject]` (Blind) Điểm yếu test (stress chờ 3 giây theo delay riêng, E2E không kiểm `id` = tên document, không kiểm duy nhất, không test lỗi giữa nhiều batch) — `save` chỉ trả `Err` khi `batch.set` throw đồng bộ, mà `noteSuggestionToMap` luôn cho dữ liệu hợp lệ; `id` = docId đã có test Rules; các phần khác không gặp trong dùng thường.
  - `[low]` `[reject]` (Blind) Prompt resume trong `run_epic.sh` lặp câu, thông báo dừng tìm "blocking condition" không có — thay đổi từ commit tự động hoá 018ac46, không phải Story 3.15; câu lặp vô hại, chỉ thông báo dừng thiếu một chi tiết.
  - `[low]` `[reject]` (Edge) NFC/NFD tạo hai khoá — carried: như dòng chuẩn hoá Unicode lần trước.
  - `[low]` `[reject]` (Edge) Stream kho lỗi một lần → harvester không gom cả phiên — carried: như dòng "Lỗi đọc bị nuốt".
  - `[low]` `[reject]` (Edge) `noteSuggestionsProvider` lỗi một lần → S11 không gợi ý tới khi đổi Hộ — carried: cùng gốc, lỗi chỉ vĩnh viễn (thiếu chỉ mục).
  - `[false]` (Edge) `_merged` không cắt về 500 nên ngưỡng đầy kho lệch — Firestore phát snapshot cục bộ (≤ 500 nhờ `limit`) ngay khi batch vào hàng đợi, thay `_stored` trước lần gom kế (chậm 2 giây); bộ nhớ cũng phát ngay.
  - `[low]` `[reject]` (Edge) Document ngoài 500 mới nhất không bao giờ bị xoá — carried: như dòng "Collection tăng không giới hạn".
  - `[maybe-false]` `[defer]` (Edge) Transaction `endMembership` quá lớn — carried: đã có trong `deferred`.
  - `[maybe-false]` `[defer]` (Edge) Máy chủ từ chối commit → vòng ghi lại + báo lỗi — carried: đã có trong `deferred`.
  - `[false]` (Edge) Người bị xoá đang online: harvester ghi lại gợi ý vừa bị Command xoá — người dùng vẫn đọc member document của chính mình (`firestore.rules` L775–777), nên đổi `status` đến cùng commit; `ledgerScopeProvider` thành `null`, harvester bị huỷ trước khi hết debounce 2 giây, và `_harvest` kiểm `_disposed`.
  - `[false]` (Edge) Tài khoản bị đánh dấu `deleted_at` vẫn ghi được gợi ý — chưa có luồng nào đặt `deleted_at` trên `users/{uid}`; rule `users` không có trường đó.
  - `[medium]` `[patch]` (Verification gap) Test bootstrap không kiểm override `noteSuggestionRepositoryProvider` — đã thêm vào test "without auth, bootstrap installs the Firebase adapter…" (`test/app/bootstrap_test.dart`) kiểm `FirestoreNoteSuggestionRepository` và `reporter` đúng; test đạt.
  - `[low]` `[defer]` (Verification gap) Vòng resume của `run_epic.sh` không có test — tooling từ commit 018ac46, không thuộc story; repo không có harness test shell; ghi vào `deferred`.
  - `[false]` (Verification gap, khác) Commit bị từ chối không được thử lại trong phiên — cache rollback phát snapshot thiếu các document đó, `_onStored` lên lịch lại và lần gom kế ghi lại (chính là vòng đã defer), nên có thử lại.
  - `[low]` `[reject]` (Intent) "Gom từ người khác" chỉ test ở hàm thuần — carried.
  - `[false]` (Intent) "Quỹ riêng" của người khác không có test loại trừ — carried: loại trừ là cấu trúc (Rules vùng riêng, đã có test).
  - `[low]` `[reject]` (Intent) "Offline" chỉ test ở mức domain — carried.
  - `[low]` `[reject]` (Intent) ↑/↓/Enter/Esc chỉ có widget test, không chạy trên thiết bị — bàn phím mềm di động không có phím mũi tên; widget test gửi phím thật qua `sendKeyEvent`; thêm vào E2E làm dài lượt chạy cho ca đã phủ.
  - `[low]` `[reject]` (Intent) Diff có thay đổi ngoài intent (`run_epic.sh`, `screenshots.dart`, docs) — `run_epic.sh` là commit riêng 018ac46 nằm sau baseline; `screenshots.dart` carried; mục docs nằm trong Tasks của spec.

## Design Notes

- **Kho gom từ `LedgerStore`, không chỉ từ lúc mình lưu:** AC nói gợi ý lấy từ "Giao dịch Người dùng được xem trong Hộ" (gồm Giao dịch của người khác), còn AD-3 và Story 13.4 đòi gợi ý là dữ liệu riêng của Người dùng ở `users/{uid}/note_suggestions` mà đặt lại được. Gom từ `LedgerStore` thoả cả hai, và tự loại Quỹ riêng của người khác vì adapter chỉ gộp vùng riêng của chính mình (AD-4). Story 13.4 sẽ thêm mốc đặt lại để không gom lại ghi chú cũ.
- **UUID v7 + khử trùng khi đọc:** AD-7 không cho UUID v5 ở đây, nên hai máy cùng gom một ghi chú mới có thể tạo hai document; `suggestNotes` khử trùng theo khoá, và harvester chỉ gom sau snapshot máy chủ của kho để hiếm khi xảy ra.
- **Không chờ máy chủ khi lưu:** `WriteBatch.commit()` chỉ xong khi máy chủ nhận; chờ nó khi offline sẽ giữ khoá thiết bị mãi. Bản ghi vào cache ngay nên gợi ý hiện ngay trên máy.
- **Danh sách trong luồng bố cục:** DESIGN nói "nổi ngay dưới ô"; đặt trong cột form với bóng `level-2` cho cùng hình ảnh mà không bị bàn phím hệ thống hay thanh Lưu dính đáy che, và co giãn ở 200%.
- **Xoá khi rời Hộ:** kho chứa ghi chú của người khác trong Hộ; giữ lại sau khi người đó rời/bị xoá là lộ dữ liệu Hộ. Một máy còn offline có thể ghi lại vài document sau Command; chúng không bao giờ hiện (truy vấn lọc theo Hộ đang mở).

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt.
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0.
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, gồm bước `_noteSuggestions`.

## Auto Run Result

Status: done (lần đầu; xem Follow-up review bên dưới)

**Tóm tắt:** Ô Ghi chú ở S11 gợi ý tối đa 5 ghi chú đã dùng trong Hộ đang mở (khớp không dấu, đoạn khớp đậm, chạm hoặc ↑/↓ + Enter để điền, Esc đóng danh sách mà form vẫn mở). Kho `users/{uid}/note_suggestions` do một tác vụ nền trên máy của chính người dùng gom từ `LedgerStore`. Rules, chỉ mục ghép, và `leaveHousehold`/`removeMember` xoá gợi ý của Hộ đó.

**File thay đổi:**
- `lib/domain/transactions/note_suggestions.dart`: entity, hằng, `noteSuggestionKey`, `foldForSearch`, `suggestNotes`, `harvestNoteSuggestions`.
- `lib/domain/transactions/note_suggestion_repository.dart`: port `NoteSuggestionRepository`, `StoredNoteSuggestions`.
- `lib/domain/transactions/note_suggestion_harvester.dart`: tác vụ nền (debounce 2 giây, khoá thiết bị, chờ snapshot máy chủ).
- `lib/data/firestore/firestore_note_suggestion_repository.dart`: adapter Firestore (truy vấn có `limit(500)`, ghi batch không chờ máy chủ, hàm thuần `storedNoteSuggestionsFromDocs`).
- `lib/data/memory/memory_note_suggestion_repository.dart`: adapter bộ nhớ.
- `lib/app/providers.dart`, `app.dart`, `bootstrap.dart`: 3 provider, giữ harvester sống, override Firestore.
- `lib/presentation/record/note_suggestion_field.dart` (mới), `record_form_screen.dart`: ô Ghi chú có danh sách gợi ý.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart`: `recordNoteSuggestionCount`.
- `firestore.rules`, `firestore.indexes.json`: rule `note_suggestions`, chỉ mục ghép.
- `functions/src/commands/end_membership.ts`, `functions/src/command/define_command.ts`: xoá gợi ý khi membership kết thúc.
- `docs/firebase-environments.md`: mục "Note suggestions (Story 3.15)".
- `integration_test/app_test.dart`: bước `_noteSuggestions` (ảnh `27a`, `27b`), adapter Firestore trong danh sách override.
- `integration_test/support/screenshots.dart`: ảnh Android chụp lỗi (PixelCopy) không làm hỏng cả lần chạy.
- Test: `test/domain/transactions/note_suggestions_test.dart`, `note_suggestion_harvester_test.dart`, `test/data/firestore/firestore_note_suggestion_repository_test.dart`, `test/presentation/record/note_suggestion_field_test.dart` (+ golden Windows/Linux), `test/presentation/layout_stress_test.dart`, `test/app/ledger_providers_test.dart`, `test/rules/firestore.test.ts`, `functions/test/remove_member.test.ts`, `leave_household.test.ts`, `functions/test/support/members.ts`.

**Review:** 31 phát hiện (medium 3, low 17, false 6, maybe-false 5).
- Patch (6 nhóm): danh sách mở lại khi văn bản đổi sau Esc (low); tách và test ánh xạ snapshot Firestore (medium); test đường lỗi đọc ở harvester và S11 (low); test vòng đời provider khi đổi Hộ/đăng xuất (medium); test Rules độ dài 500 ký tự tiếng Việt (low); test domain "Gom từ người khác" thêm ở bước Verify.
- Deferred (3, đều medium chưa xác nhận): vòng ghi lại nếu máy chủ từ chối batch; `liveRegion` trên node mới có thể không được đọc; transaction `endMembership` với rất nhiều gợi ý.
- Bị loại: xem từng dòng và lý do ở Review Triage Log.

**Follow-up review:** `true`. Đã patch 2 nhóm medium, 0 high. Rủi ro chưa kiểm chứng: Story 3.15 chưa chạy E2E trên web (headless Chrome như CI). Lần chạy web cục bộ của subagent hỏng ở bước phí chuyển khoản của Story 3.9 ("Phí / 3.300 ₫ · Phí" không tìm thấy), trước bước 3.15, và chưa so được với baseline 3.14.

**Verification:**
- `flutter pub get`, `dart run build_runner build`: đạt (subagent).
- `dart format --set-exit-if-changed` (mọi file Dart): exit 0.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test`: 2952 đạt, 1 bỏ qua (golden ngoài nền tảng). Golden Linux và stress 200% trong WSL Ubuntu: 160/160 (subagent, trước patch; patch không đổi giao diện).
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 313/313.
- `npm --prefix test/rules test`: 282/282. Chạy với `PROJECT_ID` tạm là `demo-ourmoney-verify`, rồi hoàn nguyên file, vì project `demo-ourmoney` trên Emulator chung có một listen stream chết từ 05:43. Stream này làm `clearFirestore` trả HTTP 500 (lỗi Emulator: `Stream is already completed` trong `firestore-debug.log`).
- Android (`emulator-5554`), `flutter test integration_test/app_test.dart --flavor dev`: lần 1 hỏng chập chờn ở bước đăng nhập Story 1.x (`pumpAndSettle timed out`, không có lỗi Emulator lúc đó); lần 2 đạt toàn bộ, gồm `_noteSuggestions`. 54 contract test Android đạt (subagent).

**Rủi ro còn lại:**
- Emulator chung cần khởi động lại (việc của người vận hành): khi `demo-ourmoney` còn listen stream chết, `npm --prefix test/rules test` sẽ hỏng ở `clearFirestore` trong mọi phiên sau, gồm cả gate của `run_epic.sh`.
- Web E2E chưa được kiểm (xem Follow-up review).
- Chỉ mục ghép phải deploy cùng rules/functions; thiếu nó thì S11 không có gợi ý và harvester dừng tới phiên sau.

### Follow-up review (2026-12-02)

Status: done

**Thay đổi:** chỉ thêm test, không đổi mã ứng dụng.
- `test/app/bootstrap_test.dart`: test "without auth, bootstrap installs the Firebase adapter…" kiểm thêm `noteSuggestionRepositoryProvider` là `FirestoreNoteSuggestionRepository` với `reporter` đúng.

**Review:** 32 phát hiện (high 0, medium 1, low 20, false 8, maybe-false 3).
- Patch: 1 medium (test override bootstrap). 0 high, 0 low.
- Deferred mới: 1 (low) — vòng resume của `run_epic.sh` không có test (tooling từ commit 018ac46). Ba mục deferred cũ vẫn giữ (carried, không ghi lại).
- Bị loại: 20 low và 8 false, mỗi dòng kèm lý do ở Review Triage Log (2026-12-02, lần thứ hai).

**Follow-up review:** `false`. Lần follow-up không patch mục high nào.

**Verification:**
- `dart format --set-exit-if-changed` (mọi file Dart, chia 40 file mỗi lần vì giới hạn dòng lệnh Windows): exit 0.
- `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test test/app/bootstrap_test.dart`: đạt. `flutter test` (toàn bộ): 2952 đạt, 1 bỏ qua.
- `npm --prefix functions run lint` / `build`: đạt. `npm --prefix functions test`: 313/313.
- `npm --prefix test/rules test`: trên `demo-ourmoney` hỏng ở `clearFirestore` (HTTP 500, lỗi Emulator chung đã ghi ở trên, không do code). Chạy lại với `PROJECT_ID` tạm `demo-ourmoney-verify`: 282/282; đã hoàn nguyên `test/rules/emulator.ts`.
- Android E2E: không chạy lại; bản vá chỉ là một assertion trong unit test, không chạm mã ứng dụng hay `integration_test/`.

**Rủi ro còn lại:**
- Emulator chung vẫn còn listen stream chết trên `demo-ourmoney`: `npm --prefix test/rules test` sẽ hỏng ở mọi phiên sau, gồm cả gate của `run_epic.sh`, tới khi người vận hành khởi động lại Emulator.
- Web E2E của Story 3.15 vẫn chưa được kiểm (xem Follow-up review ở trên).
