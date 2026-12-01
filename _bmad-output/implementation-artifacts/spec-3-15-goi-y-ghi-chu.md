---
title: 'Story 3.15: Gợi ý ghi chú'
type: 'feature'
created: '2026-12-02'
baseline_revision: '5c89259c1d0f6b16acd3b4cc0eed8e06fbbc23db'
status: 'in-progress'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-14-mau-giao-dich-va-ghi-nhanh-tu-mau.md'
warnings: ['oversized']
deferred: []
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
