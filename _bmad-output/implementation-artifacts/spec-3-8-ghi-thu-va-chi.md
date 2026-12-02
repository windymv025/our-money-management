---
title: 'Story 3.8: Ghi Thu và Chi'
type: 'feature'
created: '2026-12-01'
baseline_revision: '882d707c19eb16e4a0f5c6c57cdc27f11ebea3d5'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-7-o-so-tien-va-ban-phim-so.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** App đã có lõi ghi (`LedgerWriter`, outbox, `LedgerStore`), Tài khoản tiền, Danh mục và ô số tiền, nhưng chưa có cách nào để người dùng ghi một khoản Thu/Chi: nút [+] là `() {}`, Home không có nút ghi nhanh, chưa có use case tạo Giao dịch, chưa có S11.

**Approach:** Use case `TransactionUseCases.record` (domain) ghi `TransactionChange.create` qua `LedgerWriter`; màn S11 (`RecordFormScreen`) dùng `AmountFormLayout`/`AmountInput`/`AmountKeypad` của 3.7, `picker-sheet` Danh mục và Tài khoản tiền, ô ngày giờ, ghi chú, chip Tag; mở từ [+] và nút ghi nhanh Chi/Thu ở Home (compact/medium: route toàn màn; expanded: hộp thoại `record-form-panel` không bàn phím số); bản nháp lưu trên máy (port domain + adapter `SharedPreferencesAsync`) và tự mở lại sau khi app bị dừng.

## Boundaries & Constraints

**Always:**
- **Use case (`lib/domain/transactions/transaction_use_cases.dart`, mới)** — `TransactionDraft {kind (income|expense), Money amount, String categoryId, String accountId, CalendarDay occurredOn, DateTime occurredAt (UTC), String note, List<String> tags}`; `TransactionUseCases(writer, {newId})` với `Future<Result<Transaction, Failure>> record({required LedgerSnapshot snapshot, required TransactionDraft draft})`: kiểm (trả `InvalidDataFailure`) kind không phải transfer; tài khoản nằm trong `pickableAccounts(snapshot)`; Danh mục tồn tại, chưa xoá, không ẩn (kể cả cha không ẩn), `CategoryKind` khớp kind; `amount.currency == account.currency`; amount ≠ 0. Note `trim()`; tag `trim()`, bỏ rỗng, bỏ trùng giữ thứ tự. Dựng `Transaction.income/expense` (id = `newId()`, `origin` normal, `AccountRef.owned(accountId)`; `createdBy/createdAt/updatedBy/editedAt` để writer đóng dấu) → `writer.write([LedgerOperation(TransactionChange.create(tx))])` → trả tx. Không kiểm Vai trò ở use case (theo khuôn hiện có; UI gate + Rules). Provider `transactionUseCasesProvider` cạnh `categoryUseCasesProvider`.
- **Tài khoản mặc định** — hàm thuần `String? lastUsedAccountId(LedgerSnapshot, String uid)` (`lib/domain/transactions/`): Giao dịch chưa xoá có `createdBy == uid`, mới nhất theo `createdAt` (hoà → `occurredAt`), lấy tài khoản (Thu/Chi: `account`; Chuyển khoản: phía nguồn) là `Owned` và còn trong `pickableAccounts`; không có → `null` (trường trống, người dùng chọn). Suy ra từ sổ, không lưu.
- **Tag gợi ý** — hàm thuần `List<String> knownTags(LedgerSnapshot)`: tag của Giao dịch chưa xoá trong snapshot, bỏ trùng, sắp theo `compareTo` không phân biệt hoa thường.
- **Bản nháp (port `lib/domain/transactions/record_draft.dart`, mới)** — `RecordDraft {TransactionKind kind, String expression, String? categoryId, String? accountId, CalendarDay occurredOn, int minuteOfDay, String note, List<String> tags}`; `RecordDraftRepository { Future<RecordDraft?> read(uid, householdId); Future<void> save(uid, householdId, RecordDraft); Future<void> clear(uid, householdId); Future<void> clearAll(); }`. Adapter `lib/data/device/shared_preferences_record_draft_repository.dart` (JSON dưới key `ourmoney.record_draft.$uid.$householdId`, `clearAll` xoá mọi key tiền tố `ourmoney.record_draft.`; JSON hỏng → `null` + xoá) + `SessionAware…` theo khuôn collapsed groups (máy dùng chung → chỉ giữ trong bộ nhớ); bản memory ở `lib/data/memory/`. Provider `recordDraftRepositoryProvider` (mặc định memory), override trong `bootstrap.dart` như `collapsedGroupsRepositoryProvider`. `SignOutController._run` gọi `clearAll()` (lỗi bỏ qua, không chặn đăng xuất) trước `localDataRepository.clear()`.
- **Mở form** — một helper `openRecordForm(BuildContext context, {required TransactionKind kind, FocusNode? returnFocus})` (`lib/presentation/record/`): `windowClassOf(context)` expanded → `showDialog` với `RecordFormScreen(kind, panel: true)` trong khung `record-form-panel` (DESIGN `record-form-panel`: nền `surfaceContainerLowest`, bo `xl`, đệm `spaceLg`, bóng `level-3`, tiêu đề `headline-sm`, rộng tối đa 560, không bàn phím số); ngược lại `context.push(AppRoutes.newTransaction(kind))` — root `GoRoute` `/transaction/new/:kind` (`expense|income`, sai → expense) ngoài shell, như S25. Khi form đóng (bất kể cách nào) → `returnFocus?.requestFocus()`.
- **Điểm mở** — `AppShell`: `onRecord` = `openRecordForm(kind: expense, returnFocus: fab node)`; `FabRecord`/`AppBottomNav` nhận thêm `FocusNode? recordFocusNode` và `FabRecord` có `ValueKey('fab-record')`. Home: phần "Ghi nhanh" (heading `_SectionHeading`) giữa Period card và "Số dư", hai `quick-record-button` Chi (`ValueKey('quick-record-expense')`) và Thu (`'quick-record-income'`) theo token DESIGN `quick-record-button` (cao tối thiểu 48, `label-md`, biểu tượng 18 màu theo loại, panel nền chuyển `surfaceContainerLow`→`surfaceContainerHigh`), ẩn khi `!can(recordTransactions)`; mỗi nút giữ `FocusNode` riêng làm `returnFocus`.
- **S11 (`lib/presentation/record/record_form_screen.dart`)** — `ConsumerStatefulWidget(kind, panel)`; chờ `currentHousehold` + `ledgerState.loaded` (spinner), như `AccountFormScreen`. Khung compact/medium: `FullScreenPage(title: "Giao dịch mới", onClose)` (OfflineBanner có sẵn dưới thanh trên) + `AmountFormLayout(fields, saveButton, keypad)`; panel: tiêu đề + ✕ + cùng các trường cuộn + thanh Lưu, `keypad: null`. `WriteAccessGate(permission: recordTransactions)`: mất quyền → Lưu tắt.
  - Thứ tự hiển thị và tiêu điểm: chọn loại (`SegmentedButton<TransactionKind>` Chi | Thu, key `record-form-kind`) → `AmountInput` (autofocus, tone theo loại, `onSubmitted` = Lưu nếu hợp lệ) → Danh mục → Tài khoản tiền → Ngày giờ → Ghi chú → chip Tag → Lưu. Mỗi trường một hàng rộng hết, nhãn hiện cố định ("Số tiền" có sẵn, "Danh mục", "Tài khoản tiền", "Ngày giờ", "Ghi chú"). Key: `record-form-amount|category|account|date|date-prev|date-next|note|tags|save`.
  - Trường chọn (Danh mục / Tài khoản tiền) là hàng chạm được: giá trị (Danh mục: `categoryLabel` "Cha › Con"; Tài khoản tiền: tên) hoặc chữ gợi "Chọn Danh mục"/"Chọn Tài khoản tiền" màu `onSurfaceVariant`; semantics nút, nhãn = nhãn trường + giá trị.
  - Bàn phím số (`AmountKeypad` dùng chung controller) chỉ ở compact/medium: mở khi ô số tiền có tiêu điểm hoặc được chạm; đóng khi ô Ghi chú có tiêu điểm hoặc bấm "Ẩn bàn phím số" (TextButton biểu tượng `keyboard_hide`, key `record-form-hide-keypad`, nằm ngay trên lưới phím); mở picker không đổi trạng thái này.
  - Tiền tệ của controller = tiền tệ Tài khoản tiền đã chọn, chưa chọn → Tiền chính của Hộ; đổi tài khoản → đổi `currency` (giữ biểu thức).
  - Đổi loại: giữ số tiền, Tài khoản tiền, ngày giờ, ghi chú, Tag; xoá Danh mục nếu `kind` không khớp.
  - **Lưu:** nhãn "Lưu · 392.000 ₫" (`formatMoney` của giá trị đã tính, không dấu; chưa có giá trị → "Lưu"); `amountTextScaleOf(context) >= amountLargeTextScale` → chỉ "Lưu"; semantics luôn "Lưu " + `amountSpokenLabel` ("Lưu Chi 392.000 đồng"). Chưa hợp lệ → nút tắt + dòng lý do ngay dưới nút (cũng là `hint` semantics), lý do đầu tiên theo thứ tự: lỗi số tiền (`amountExpressionErrorMessage`, rỗng = "Nhập số tiền") → "Chọn Danh mục" → "Chọn Tài khoản tiền". Đang ghi → tắt (chống bấm hai lần). `Err` → `FieldError(failureMessage)` (live region) cuối các trường, form ở lại.
  - **Sau Lưu `Ok`:** xoá bản nháp, đóng form, snackbar trên `ScaffoldMessenger` gốc (tự ẩn 4 giây, không hành động): online (`isOnlineProvider` không phải `false`) chữ "Đã lưu Chi 392.000 ₫" (`recordSaved(kindLabel, formatMoney)`), offline "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng."; chữ snackbar có `semanticsLabel` = thông báo đọc: online "Đã lưu " + `amountSpokenLabel` ("Đã lưu Chi 392.000 đồng"), offline "Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ" — SnackBar tự là live region nên không gọi thêm `sendAnnouncement`. Tiêu điểm về `returnFocus`.
  - **Bỏ:** ✕ / Back (`PopScope`) / Esc (`CallbackShortcuts` trong form; lớp trên cùng — sheet, hộp thoại, picker giờ — tự đóng trước vì là route riêng) khi form "có dữ liệu" (khác giá trị lúc mở: biểu thức, Danh mục, Tài khoản tiền, ngày giờ, ghi chú, Tag; hoặc form mở từ bản nháp) → `ConfirmDialog` "Bỏ Giao dịch này?" với `discardChangesBody`, nút "Tiếp tục sửa" / "Bỏ" (key có sẵn `discardChangesKeepEditing`/`discardChangesDiscard`); Bỏ → xoá bản nháp, đóng. Không có dữ liệu → đóng ngay.
  - **Bản nháp:** mỗi lần giá trị đổi: có dữ liệu → `save` (ghi nối tiếp, không chặn UI), không → `clear`; thêm `save` khi `AppLifecycleState` thành `inactive`/`hidden`/`paused`. Mở form: có bản nháp cho `(uid, householdId)` của `ledgerScopeProvider` → nạp lại (bản nháp thắng `kind` của nút mở), bỏ Danh mục/Tài khoản tiền không còn chọn được, hiện dòng trạng thái "Đã khôi phục bản nháp chưa lưu" (live region) ở đầu các trường.
  - **Mở lại sau khi app bị dừng:** widget `RecordDraftResumer` bọc `AppShell` trong router; mỗi tiến trình kiểm một lần (provider `keepAlive`) khi có `ledgerScope` và quyền ghi: có bản nháp → `openRecordForm(kind: draft.kind)`. Web tải lại đúng route `/transaction/new/...` thì form tự nạp bản nháp (shell không dựng nên không mở trùng).
- **Picker (`lib/presentation/record/record_pickers.dart`)** — `showAppModalBottomSheet` (`useRootNavigator`, `isScrollControlled`, `useSafeArea`, `showDragHandle`; expanded: `constraints` rộng tối đa 560), token DESIGN `picker-sheet` (nền `surfaceContainerLowest`, bo `xl`, tiêu đề `headline-sm`, hàng ≥ 56 `body-lg`, dòng phụ `body-sm` `onSurfaceVariant`, hàng đang chọn có `check` màu `primary` + chữ đậm), có nút "Đóng" (`commonClose`), đóng bằng scrim/Back/vuốt; trả giá trị chọn hoặc `null`.
  - **Danh mục** ("Chọn Danh mục"): `pickableCategories(snapshot, kind, subcategoriesEnabled: household.subcategoriesEnabled)`. Lưới cha 4 cột (ô ≥ 72, vòng tròn 40 nền `surfaceContainerHigh` chứa chữ cái đầu của tên — Danh mục chưa có biểu tượng, + tên); `textScale ≥ 1.5` → danh sách thay lưới. Chạm cha không có con (hoặc Danh mục con tắt) → chọn cha; chạm cha có con → danh sách con (hàng quay lại "‹ <cha>", hàng "Chỉ <cha>" chọn cha, rồi từng con). Trống → `EmptyState` "Không có Danh mục Chi đang dùng"/"…Thu…" + Chủ hộ (`manageAccountsAndCategories`): nút "Mở Danh mục" → `context.push` S30; người khác: "Nhờ Chủ hộ bật lại Danh mục".
  - **Tài khoản tiền** ("Chọn Tài khoản tiền"): chỉ `pickableAccounts(snapshot)`, nhóm và thứ tự như S24 (`accountLayout(snapshot, mainCurrency).sections`, tiêu đề nhóm như `AccountGroupHeader`/section label, bỏ section rỗng sau lọc), mỗi hàng tên + Số dư (`MoneyText` neutral, âm có `−` màu `expenseText`) + dòng loại. Trống → `EmptyState` "Chưa có Tài khoản tiền": Chủ hộ có nút "Tạo Tài khoản tiền" → đóng sheet, `push(AppRoutes.newMoneyAccount)`, quay lại thì nếu có đúng một tài khoản chọn được mới xuất hiện → chọn nó; người khác: "Chủ hộ chưa tạo Tài khoản tiền nào. Nhờ Chủ hộ tạo để bắt đầu ghi."
- **Ngày giờ (`date-time-field`)** — giá trị là `DateTime` giờ máy (mặc định `appClockProvider()` lúc mở); hiển thị "Hôm nay, 14:32" / "Hôm qua, …" / "Ngày mai, …" / `formatDay(...)` + ", " + `MaterialLocalizations.formatTimeOfDay`; nút ‹ › (40, vùng chạm 48, nhãn đọc "Lùi một ngày"/"Tiến một ngày") đổi ±1 ngày giữ giờ; chạm giá trị → `showDatePicker` rồi `showTimePicker` (huỷ giờ vẫn giữ ngày mới). Khi lưu: `occurredOn = CalendarDay(y, m, d)` của giá trị giờ máy, `occurredAt = value.toUtc()`.
- **Ghi chú** — `TextField` nhiều dòng (`minLines 1`, `maxLines 3`, `textInputAction.newline`), nhãn cố định. **Tag** — `input-chip` "Tag" (có giá trị: "Tag · 2") mở sheet "Tag": ô nhập + nút "Thêm" (Enter cũng thêm; trim, rỗng/trùng bỏ qua), tag đang có là chip có nút xoá (nhãn đọc "Xoá Tag <tên>"), dưới là `knownTags` chưa chọn để chạm thêm; "Xong" đóng và áp.
- Chuỗi chỉ qua ARB `vi`/`en` (mọi key có `@key.description`); key có placeholder → override ở `test/support/long_text_localizations.dart`. Analytics/log không chứa số tiền, ghi chú, tên Tài khoản tiền/Danh mục/Tag. `domain/` thuần Dart, qua `no_double_test`.

**Never:**
- Không làm tab Chuyển khoản, nút Chuyển khoản ở Home, Phí, ⇄ (3.9); sửa/xoá Giao dịch (3.11); Mẫu (3.14); gợi ý ghi chú (3.15); chip Ảnh (11.4); Trả góp/Tỷ giá (Epic 7); Quỹ riêng trong picker ngoài cái `pickableAccounts` đã trả (Epic 6); phím tắt `N`, Ctrl+Enter, "Vừa thêm" (11.5); ô tìm trong picker; dropdown thay sheet trên expanded; đọc "N Giao dịch chờ đồng bộ" khi N đổi.
- Không đổi `LedgerWriter`, `transaction_dto`, `firestore.rules` hay Functions; không lưu số dư/tổng; không lưu "tài khoản dùng gần nhất"; không gọi Firestore từ presentation; không `double` trong `domain/`.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ghi Chi (UJ-2) | Chủ hộ, [+], gõ `350000+42000`, chọn "Ăn uống", tài khoản "Ví", Lưu | doc `transactions/{uuid v7}` kind `expense`, amount 392000 VND, `category_id`, `account_id`, `occurred_on` hôm nay, `created_by` = uid; form đóng; snackbar "Đã lưu Chi 392.000 ₫" đọc "Đã lưu Chi 392.000 đồng"; tiêu điểm về [+] | — |
| Ghi Thu từ Home | nút "Thu" ở Home | S11 tab Thu, Danh mục Thu | — |
| Offline | `isOnline == false` | lưu vào store ngay (Home cập nhật), snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.", đọc "… trên máy này, chờ đồng bộ"; nút Lưu vẫn bật, chỉ có `offline-banner` | — |
| Số âm (hoàn tiền) | Chi `−25000` | lưu `amount = -25000`; nhãn Lưu "Lưu · −25.000 ₫", đọc "Lưu Hoàn tiền 25.000 đồng" | — |
| Lưu tắt | rỗng / `350000+` / chưa Danh mục / chưa tài khoản | lý do theo thứ tự: "Nhập số tiền" / "Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp" / "Chọn Danh mục" / "Chọn Tài khoản tiền" | nút tắt, vẫn đọc lý do |
| Đổi loại | Chi có Danh mục Chi, số tiền, ghi chú → Thu | số tiền, tài khoản, ngày, ghi chú, Tag giữ; Danh mục trống | — |
| Tài khoản mặc định | uid có Giao dịch gần nhất ở "Ví" (còn dùng) / "Ví" đã ẩn / chưa ghi gì | "Ví" / tài khoản của Giao dịch kế tiếp còn chọn được / trống | — |
| Picker Danh mục | Danh mục con bật; "Ăn uống" có con "Đi chợ"; "Quà" ẩn | lưới không có "Quà"; chạm "Ăn uống" → "Chỉ Ăn uống", "Đi chợ"; tắt Danh mục con → chạm "Ăn uống" chọn ngay | — |
| Picker tài khoản | tài khoản ẩn / đã xoá / Quỹ / thẻ ghi nợ | ẩn và đã xoá không có; Quỹ và thẻ trong nhóm của nó, có Số dư | — |
| Chưa có tài khoản | Chủ hộ / Người ghi | "Tạo Tài khoản tiền" → S25 → quay lại tài khoản mới được chọn / câu giải thích, không nút | — |
| Ngày ‹ › | 01/12 14:32, bấm ‹ | "Hôm qua, 14:32"; lưu `occurred_on` 2026-11-30, `occurred_at` = 30/11 14:32 giờ máy theo UTC | — |
| Bỏ | có số tiền, bấm ✕ / Back / Esc | "Bỏ Giao dịch này?"; "Tiếp tục sửa" ở lại; "Bỏ" đóng + xoá bản nháp | form trống → đóng ngay |
| Bản nháp | gõ dữ liệu, app bị dừng, mở lại | S11 tự mở với đúng giá trị + "Đã khôi phục bản nháp chưa lưu"; Lưu/Bỏ/Đăng xuất xoá bản nháp | JSON hỏng → bỏ qua |
| Mất quyền | Người ghi bị hạ thành Người xem khi form mở | `WriteAccessLostBand`, Lưu tắt | — |
| Người xem | Vai trò viewer | không có [+], không có "Ghi nhanh"; Rules từ chối ghi `transactions` | `PermissionDeniedFailure` → `FieldError` |
| Use case | tài khoản ẩn/không có, Danh mục sai loại/ẩn/không có, tiền tệ lệch, amount 0, kind transfer | — | `Err(InvalidDataFailure)`, không ghi gì |

</intent-contract>

## Code Map

- `lib/domain/transactions/transaction.dart` -- `Transaction.income`/`.expense` (L92, L114; `note`, `tags`, `origin`, `createdBy`… writer đóng dấu), `validateTransaction` (L194), `kind` (L160), `compareByOccurrence`. `account_ref.dart` -- `AccountRef.owned`.
- `lib/domain/ledger/ledger_writer.dart` -- `TransactionChange.create` (L78), `LedgerOperation` (L298), `LedgerWriter.write` (L354, xong khi áp trên máy, không chờ máy chủ). `ledger_rules.dart` -- `LedgerSnapshot` (`accounts`, `transactions`, `categories`, `account(id)`, `category(id)`).
- `lib/domain/categories/category_use_cases.dart:42,265` -- khuôn use case (`_write`, container class, `newId` tiêm được); `lib/domain/accounts/account_use_cases.dart`.
- `lib/domain/categories/category_layout.dart` -- `pickableCategories(snapshot, kind, {subcategoriesEnabled})` (L209, viết sẵn cho 3.8), `PickableCategory{parent, children}` (L193), `categoryLabel` (L224), `categoryLabelSeparator`.
- `lib/domain/accounts/account_layout.dart` -- `pickableAccounts` (L283, viết sẵn cho 3.8), `accountLayout` (L178, `AccountSection{kind,key,group,entries}`, `AccountEntry{account,balance}`), `groupKeyOf` (L138).
- `lib/domain/household/household.dart:166,173,177` -- `CurrentHousehold.can`, `mainCurrency`, `subcategoriesEnabled`; `permissions.dart` -- `HouseholdPermission.recordTransactions`, `manageAccountsAndCategories`.
- `lib/domain/period/calendar_day.dart` -- `CalendarDay(y,m,d)`, `localDateOf`, `addDays`, `iso`, `tryParse`; `day_format.dart` -- `formatDay(y, m, d, language)`.
- `lib/domain/core/ids.dart:76` -- `newId()` (UUID v7).
- `lib/domain/accounts/collapsed_groups_repository.dart`, `lib/data/device/shared_preferences_collapsed_groups_repository.dart:15,58`, `lib/data/memory/memory_collapsed_groups_repository.dart`, `test/data/device/shared_preferences_collapsed_groups_repository_test.dart` -- khuôn port + adapter `SharedPreferencesAsync` + `SessionAware…(keepOnDevice)` + test cho bản nháp.
- `lib/app/providers.dart` -- `appClockProvider` (L398), `isOnlineProvider` (L604), `ledgerScopeProvider` (L719, `uid`, `householdId`), `ledgerStateProvider` (L767), `ledgerWriterProvider` (L778), `categoryUseCasesProvider` (L800), `collapsedGroupsRepositoryProvider` (L809). `lib/app/bootstrap.dart:195,254-257` -- override repo theo `firestoreKeepsDataOnDevice`.
- `lib/app/router.dart:227-258` -- root route form (S25, S30 form), `AppRoutes` (L41-175); shell builder `HomeScreenHintGate(child: AppShell(...))` (~L271) là chỗ bọc `RecordDraftResumer`.
- `lib/presentation/shell/app_shell.dart:107-124` -- `canRecord`, placeholder `onRecord: canRecord ? () {} : null`; `app_bottom_nav.dart:53-71,154-162` -- tạo `FabRecord(onPressed:)`; `fab_record.dart` -- thêm key + `focusNode`.
- `lib/presentation/home/home_body.dart:48-135` -- thứ tự phần Home (`_SectionHeading`, `PeriodCard` L106, "Số dư"); chèn "Ghi nhanh".
- `lib/presentation/accounts/account_form_screen.dart:189-277,345` -- khuôn form: chờ dữ liệu, `_close`/`_leave`/`PopScope`, `ConfirmDialog`, `WriteAccessGate`, `FieldError(failureMessage)` khi `Err`.
- `lib/presentation/shell/full_screen_page.dart` -- `FullScreenPage({title, child, onClose})`; `window_class.dart` -- `windowClassOf`, `WindowClass.expanded`.
- `lib/presentation/amount/amount_form_layout.dart` -- `AmountFormLayout({fields, saveButton, keypad})` (tự dựng thanh Lưu), `amountLargeTextScale`, `amountTextScaleOf`; `amount_input.dart` -- `AmountInput({controller, language, tone, focusNode, autofocus, onTap, onSubmitted})`, `amountExpressionErrorMessage` (L38); `amount_input_controller.dart` -- `AmountInputController({currency, allowZero, initial})`, `currency` set được, `expression`, `evaluation`, `replaceText`; `amount_keypad.dart` -- `AmountKeypad({controller, language})`.
- `lib/presentation/common/money_text.dart` -- `MoneyText`, `AmountTone`; `money_speech.dart` -- `amountSpokenLabel`, `spokenMoney`; `lib/domain/money/money_format.dart` -- `formatMoney`.
- `lib/presentation/common/{confirm_dialog,empty_state,write_access_gate,failure_message,field_error}.dart` -- API dùng lại; `lib/presentation/theme/motion.dart:157` -- `showAppModalBottomSheet`; `lib/presentation/settings/settings_choice_row.dart` -- hàng chọn có check (khuôn hàng picker); `lib/presentation/accounts/{account_group_header,account_sections,account_type_labels}.dart` -- tiêu đề nhóm, nhãn loại.
- `lib/presentation/auth/sign_out_controller.dart:109-135` -- `_run`: chèn `recordDraftRepository.clearAll()`.
- `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md` -- token `picker-sheet` (L397-414), `date-time-field` (L377-387), `quick-record-button` (L511-519), `record-form-panel` (L676-683), S11 (L1112-1127); `EXPERIENCE.md` L251-264 (§S11), L233-236 (nút chính, confirm, sheet, snackbar); mockup `mockups/key-quick-add-mobile.html`, `key-record-form-transfer-mobile.html` (khung 3: lưới Danh mục + "Only Food").
- Test: `test/support/shell_harness.dart` (`pumpShell(... ledger:, connectivity:, overrides:)`), `ledger_seed.dart`, `ledger_fixtures.dart`, `fake_household_repository.dart` (`testHousehold(role:)`, `testClock`), `fake_connectivity_service.dart`; `test/presentation/accounts/account_form_screen_test.dart` (khuôn bỏ/lưu offline/viewer/200%/golden), `test/domain/accounts/account_use_cases_test.dart:16-80` (khuôn `_Env` + `MemoryLedgerBackend`); `test/presentation/layout_stress_test.dart` (đăng ký màn mới); `test/rules/ledger.test.ts:260` (bảng Vai trò, `newExpense` L116); `integration_test/app_test.dart:750-785` (chuỗi bước; thêm sau `_categories`/`_expectHub`), helper `_tap`, `_pumpUntilFound`, `_readLedgerDocs` (L2779), `takeScreenshot`.

## Tasks & Acceptance

**Execution:**
- `lib/domain/transactions/transaction_use_cases.dart` (mới) -- `TransactionDraft`, `TransactionUseCases.record`, `lastUsedAccountId`, `knownTags` -- lõi thuần, test được.
- `lib/domain/transactions/record_draft.dart` (mới) -- `RecordDraft`, `RecordDraftRepository` -- port bản nháp.
- `lib/data/device/shared_preferences_record_draft_repository.dart`, `lib/data/memory/memory_record_draft_repository.dart` (mới) -- adapter thiết bị + session-aware + memory.
- `lib/app/providers.dart`, `lib/app/bootstrap.dart` -- `transactionUseCasesProvider`, `recordDraftRepositoryProvider` (+ override), provider "đã kiểm bản nháp" `keepAlive`.
- `lib/app/router.dart` -- `AppRoutes.newTransactionPath`/`newTransaction(kind)`, root route S11, bọc `RecordDraftResumer`.
- `lib/presentation/record/record_form_screen.dart`, `record_pickers.dart`, `record_fields.dart` (ngày giờ, hàng chọn, chip Tag + sheet), `open_record_form.dart` (helper + `RecordDraftResumer`) (mới) -- S11 và điểm mở.
- `lib/presentation/shell/{app_shell,app_bottom_nav,fab_record}.dart`, `lib/presentation/home/home_body.dart` -- nối [+] và thêm "Ghi nhanh".
- `lib/presentation/auth/sign_out_controller.dart` -- xoá bản nháp khi đăng xuất.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới (tiêu đề, nhãn trường, chữ gợi, lý do, snackbar/đọc, picker, trống, ngày, Tag, "Ghi nhanh", "Ẩn bàn phím số", "Bỏ Giao dịch này?", khôi phục bản nháp) + override.
- `test/domain/transactions/transaction_use_cases_test.dart` (mới) -- ghi Thu/Chi đúng doc trên `MemoryLedgerServer` (kind, amount âm, `created_by`, note/tag đã chuẩn hoá), mọi dòng lỗi của ma trận, `lastUsedAccountId`, `knownTags`.
- `test/data/device/shared_preferences_record_draft_repository_test.dart`, `test/data/memory/…` (mới) -- khứ hồi, theo `(uid, hid)`, `clearAll`, JSON hỏng, session-aware.
- `test/presentation/record/record_form_screen_test.dart`, `record_pickers_test.dart`, `record_draft_test.dart` (mới) -- mọi dòng UI của ma trận: mở từ [+]/Home đúng tab và mặc định, thứ tự trường (dy) và thứ tự Tab, Lưu online/offline (doc trên server, snackbar chữ + semantics, tiêu điểm về nút mở), lý do Lưu tắt, đổi loại, picker Danh mục (lưới, con, "Chỉ <cha>", ẩn, con tắt, trống theo Vai trò), picker tài khoản (nhóm, Số dư, lọc, trống + tạo rồi tự chọn), ngày ‹ ›, Tag thêm/xoá, bỏ qua ✕/Back/Esc, bàn phím mở/ẩn, expanded là hộp thoại không bàn phím, bản nháp khôi phục + tự mở lại một lần + xoá khi Lưu/Bỏ, mất quyền, Người xem; 200% ở 360×800 vi/en không tràn; golden light `record_form_compact.png` (Chi đã điền), `record_form_expanded.png`, `record_category_picker.png`, `record_account_picker.png` (Windows + Linux qua WSL `Ubuntu`).
- `test/presentation/home/home_body_test.dart`, `test/presentation/shell/app_shell_test.dart`, `test/presentation/auth/sign_out*` -- "Ghi nhanh" theo Vai trò, [+] mở S11, đăng xuất xoá bản nháp; tạo lại golden bị đổi (shell/home, Windows + Linux).
- `test/presentation/layout_stress_test.dart` -- thêm S11 (có lý do Lưu) và picker Danh mục.
- `test/rules/ledger.test.ts` -- thêm ca bảng Vai trò `create-income` (RECORDERS) cạnh `create-transaction`; không đổi `firestore.rules`.
- `integration_test/app_test.dart` -- bước `_recordTransactions` sau `_categories`: [+] → gõ số tiền bằng bàn phím số → chọn Danh mục, tài khoản → Lưu → snackbar → đọc doc qua REST (kind, amount, `created_by`); nút "Thu" ở Home → ghi Thu; mở rồi ✕ → "Bỏ Giao dịch này?" → Bỏ; ảnh `20a`…`20e`.

**Acceptance Criteria:**
- Given Chủ hộ hoặc Người ghi, when bấm [+] hoặc "Chi"/"Thu" ở "Ghi nhanh", then compact/medium mở S11 toàn màn không bottom-nav, thanh Lưu dính đáy, tab đúng loại, ngày giờ = bây giờ, Tài khoản tiền = `lastUsedAccountId`; expanded mở hộp thoại `record-form-panel` không bàn phím số; Người xem không thấy [+] và "Ghi nhanh".
- Given S11, when đi qua bằng Tab hoặc trình đọc màn hình, then thứ tự là loại → số tiền → Danh mục → Tài khoản tiền → Ngày giờ → Ghi chú → Tag → Lưu, mỗi trường có nhãn hiện cố định.
- Given form hợp lệ, when bấm "Lưu · 392.000 ₫", then một doc `transactions` được ghi qua `LedgerWriter` với `created_by` = người ghi, form đóng, tiêu điểm về nút đã mở, snackbar và thông báo đúng trạng thái online/offline; offline chỉ có `offline-banner` và Lưu vẫn bật.
- Given form có dữ liệu, when Back/Esc/✕, then "Bỏ Giao dịch này?" (Bỏ / Tiếp tục sửa); và khi app bị dừng rồi mở lại, form tự mở với bản nháp và dòng "Đã khôi phục bản nháp chưa lưu"; Lưu, Bỏ, Đăng xuất xoá bản nháp.
- Given Hộ chưa có Tài khoản tiền, when mở picker Tài khoản tiền, then Chủ hộ thấy "Tạo Tài khoản tiền", người khác thấy câu giải thích; Rules test cho thấy chỉ Chủ hộ và Người ghi tạo được `transactions` (Thu và Chi), Người xem bị từ chối.
- Given `flutter test`, `flutter analyze`, `dart format`, `check_imports`, `npm --prefix test/rules test`, when chạy, then đều đạt; integration test Android (có bước ghi Thu/Chi) đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 34 findings — high 0, medium 0, low 25, false 8, maybe-false 1
- findings:
  - `[low]` `[reject]` (blind) Bản nháp đã khôi phục luôn tính là "có dữ liệu" nên xoá hết các trường rồi app bị dừng thì lần sau mở lại form trống — cần người dùng xoá tay mọi trường của bản nháp rồi app bị dừng; ✕ vẫn hỏi và "Bỏ" xoá bản nháp; sửa cần thêm so sánh với giá trị trống (thêm nhánh).
  - `[low]` `[reject]` (blind) Danh mục/Tài khoản tiền bị ẩn/xoá ở máy khác khi form đang mở → Lưu vẫn bật, lỗi chung `InvalidDataFailure` — hiếm (đổi cấu hình đúng lúc người khác đang ghi), không mất dữ liệu (form ở lại, chọn lại được); sửa cần thêm kiểm tra vào `_reason` và hiển thị.
  - `[low]` `[reject]` (blind) ✕/Back/Esc không bị chặn khi đang lưu — cửa sổ chỉ là lúc ghi outbox trên máy (mili giây), người dùng phải mở hộp thoại và bấm "Bỏ" trong khoảng đó; sửa là thêm guard.
  - `[false]` `[reject]` (blind) Ghi bản nháp mỗi lần gõ phím, không gộp — đúng spec ("mỗi lần giá trị đổi"), ghi nối tiếp không chặn UI; không có hậu quả thấy được.
  - `[low]` `[reject]` (blind) Ghi chú/Tag không giới hạn độ dài — có từ trước ở domain và Rules (không thuộc story này), cần dán chuỗi cực dài; PRD không nêu giới hạn.
  - `[low]` `[reject]` (blind) Ô Danh mục cha trong lưới không cho biết có Danh mục con — chạm vào mở danh sách có "Chỉ <cha>" nên vẫn chọn được cha, không sai dữ liệu; thêm dấu hiệu cần chuỗi/biểu tượng mới.
  - `[low]` `[patch]` (blind) Snackbar tiếng Anh "Saved Expense 392,000 ₫" viết hoa giữa câu — vá: `recordSaved`/`recordSavedSpoken` (en) thành "Saved: {kind} {amount}" / "Saved: {amount}". Phần "hoàn tiền hiện Chi −25.000 ₫ nhưng đọc Hoàn tiền" là đúng quy tắc (chữ hiện theo loại + số có dấu, nhãn đọc theo `amountSpokenLabel`).
  - `[low]` `[reject]` (blind) Use case nhận Danh mục con khi "Danh mục con" tắt, UI thì không — vô hại (Danh mục con vẫn hợp lệ, tắt chỉ ẩn khỏi bộ chọn theo FR-12), chỉ xảy ra khi Chủ hộ tắt cài đặt đúng lúc form đang mở.
  - `[low]` `[patch]` (blind) Chữ cái đầu Danh mục lấy theo code point, tách sai ký tự tổ hợp/emoji — vá: dùng grapheme đầu (`characters.first`).
  - `[low]` `[patch]` (blind) Bước E2E không kiểm `category_id`, `account_id`, `occurred_on` — vá: thêm assert ở `_recordTransactions`. Phần chờ cố định 5 giây cho snackbar: chậm nhưng ổn định, giữ nguyên.
  - `[low]` `[reject]` (blind) Bản nháp ở Hộ khác Hộ mở đầu tiên sau khi khởi động không tự mở lại — app mở lại vào Hộ dùng gần nhất (thường là Hộ có bản nháp); bản nháp vẫn khôi phục khi mở S11 ở Hộ đó; sửa cần đổi cờ thành tập theo Hộ.
  - `[false]` `[reject]` (blind) Tag phân biệt hoa thường — Tag là nhãn tự do (PRD), giữ đúng chữ người dùng gõ là chủ ý; không có quy tắc nào đòi gộp.
  - `[low]` `[reject]` (edge) Chạm [+] đúng lúc resumer đang đọc bản nháp → hai form chồng — chỉ trong khung hình đầu sau khi shell dựng, đọc `shared_preferences` rất nhanh; sửa là thêm guard.
  - `[false]` `[reject]` (edge) Đóng hai lần (Esc rồi ✕) mở hai hộp thoại — khi hộp thoại mở, Esc đi vào route hộp thoại và scrim chặn chạm vào ✕; hai lần chạm trong cùng một khung hình trước khi hộp thoại hiện không phải thao tác thực tế.
  - `[low]` `[reject]` (edge) Tài khoản tiền bị xoá/ẩn khi form mở — trùng mục blind thứ hai, cùng lý do.
  - `[low]` `[reject]` (edge) Danh mục bị ẩn/xoá khi form mở — trùng mục blind thứ hai, cùng lý do.
  - `[low]` `[reject]` (edge) Tắt Danh mục con trước khi Lưu vẫn lưu vào Danh mục con — trùng mục blind thứ tám, cùng lý do.
  - `[low]` `[reject]` (edge) `_when` ra ngoài [2000, 2100] làm `showDatePicker` assert — cần bấm ‹ hàng nghìn lần hoặc đồng hồ máy sai hàng chục năm.
  - `[maybe-false]` `[reject]` (edge) Hộ hiện tại và `ledgerScope` lệch nhau thoáng qua → form dùng Tiền chính của Hộ khác — form là màn modal nên không đổi Hộ khi đang mở; cần kiểm thứ tự phát của hai provider lúc tải lại để biết; nếu đúng chỉ là low (tiền tệ được đặt lại khi chọn tài khoản).
  - `[low]` `[reject]` (edge) Expanded: "Mở Danh mục" trong picker trống đẩy S30 nằm dưới hộp thoại — chỉ khi Hộ không còn Danh mục nào của loại đó đang dùng (Hộ mới đã có Danh mục mặc định); sửa cần đổi luồng điều hướng của panel.
  - `[false]` `[reject]` (edge) `keepOnDevice()` ném lỗi thì ghi bản nháp xuống máy dùng chung — `firestoreKeepsDataOnDevice` (`firestore_outbox_server.dart:155`) tự bắt lỗi và không bao giờ ném; nhánh `catch` không tới được.
  - `[low]` `[reject]` (edge) Bản nháp ở Hộ khác Hộ mở đầu tiên sau khi khởi động không tự mở lại — trùng mục blind thứ mười một, cùng lý do.
  - `[low]` `[reject]` (edge) Mở thẳng `/transaction/new/*` trên expanded ra form toàn màn có bàn phím số — tải lại web khi panel đang mở không đổi URL (hộp thoại không có route) nên chỉ gặp khi gõ link tay; form vẫn dùng được.
  - `[low]` `[patch]` (verification) Enter ở ô số tiền gọi thẳng `_save` không có test — vá: test Enter lưu khi hợp lệ, không ghi khi thiếu Danh mục, không ghi với Người xem mở bằng link.
  - `[low]` `[patch]` (verification) Chặn bấm Lưu hai lần (`_busy`) không có test — vá: test chạm Lưu hai lần liền chỉ ra một Giao dịch.
  - `[low]` `[patch]` (verification) Test "mở một lần mỗi tiến trình" không làm resumer kiểm lại — vá: phát lại Hộ sau khi về Home, form không mở lại.
  - `[low]` `[patch]` (verification) `bootstrap_test` chưa ghim override `recordDraftRepositoryProvider` — vá: assert `isA<SessionAwareRecordDraftRepository>()`.
  - `[low]` `[reject]` (intent) Cỡ medium không có test riêng — cùng nhánh code với compact (mọi cỡ không phải expanded dùng route), không có hành vi riêng để sai.
  - `[low]` `[reject]` (intent) Vòng đời thật (khoá app, tải lại web, Android dừng app) chỉ giả lập trong widget test — bản nháp lưu ngay mỗi lần đổi nên không phụ thuộc thời điểm bị dừng; E2E dùng repo bộ nhớ như mọi repo thiết bị khác của dự án.
  - `[low]` `[reject]` (intent) Máy dùng chung tải lại web mất bản nháp, lệch chữ AC "web tải lại" — theo AD-15 của spine (đứng trên UX về kỹ thuật): máy dùng chung không giữ gì trên máy; trên máy thường bản nháp vẫn sống qua tải lại.
  - `[false]` `[reject]` (intent) Rules không đổi, chỉ thêm test — Rules của 3.2 đã đúng AC (Chủ hộ, Người ghi được; Người xem bị từ chối); AC chỉ đòi có test, nay có cả Thu và Chi.
  - `[false]` `[reject]` (intent) Ghi được vào Tài khoản tiền khác tiền tệ khi chưa có Tỷ giá — form tài khoản (`account_form_screen.dart:62,281`) chỉ tạo tài khoản theo Tiền chính (thẻ ghi nợ theo tài khoản liên kết), nên chưa có đường nào tạo tài khoản khác tiền tệ trước Epic 7.
  - `[false]` `[reject]` (intent) Câu đọc offline khác câu AC — AC trích câu snackbar (hiện đúng nguyên văn); câu đọc theo UX-DR310 "Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ".
  - `[false]` `[reject]` (intent) Expanded chỉ mở từ Home — sidebar không có nút ghi theo EXPERIENCE; "Giao dịch mới" ở đầu Sổ (S14) thuộc 3.10.

## Design Notes

**Quyết định cho chỗ tài liệu để mở:**
- Nhập Tag: tài liệu chỉ nói chip một chạm, Tag là chuỗi tự do → sheet thêm/xoá + gợi ý từ `knownTags` (dẫn xuất, không lưu danh sách Tag).
- Không có Danh mục mặc định (tài liệu không nêu; `validateTransaction` đòi Danh mục) → trống, lý do "Chọn Danh mục".
- Chưa có Giao dịch nào của mình → Tài khoản tiền trống thay vì đoán, tránh ghi nhầm tài khoản.
- Bàn phím số: mở theo ô số tiền, đóng khi vào Ghi chú hoặc "Ẩn bàn phím số" (3.7 để lại cho 3.8).
- Snackbar online: tài liệu chỉ có câu đọc → chữ hiện "Đã lưu Chi 392.000 ₫", đọc "Đã lưu Chi 392.000 đồng".
- Hộp thoại bỏ dùng đúng nhãn AC "Bỏ / Tiếp tục sửa" (key có sẵn), không thêm "Huỷ".
- Expanded mở từ Home = hộp thoại rộng 560 (DESIGN L1127); ngăn bên cạnh bảng chờ S14 (3.10). Picker trên expanded vẫn là sheet (giới hạn 560), menu thả xuống để sau.
- Chỉ hai tab Chi | Thu; 3.9 thêm Chuyển khoản.
- Bản nháp trên máy dùng chung chỉ nằm trong bộ nhớ (như nhóm thu gọn) → tải lại web trên máy dùng chung mất bản nháp: đúng tinh thần "không để dữ liệu trên máy dùng chung".
- Tự mở lại bản nháp dựa vào kiểm một lần mỗi tiến trình ở shell thay cho state restoration của Android: cùng hành vi thấy được, không phụ thuộc nền tảng.

```dart
// Mở form: một chỗ quyết định route hay hộp thoại, một chỗ trả tiêu điểm.
Future<void> openRecordForm(BuildContext context,
    {required TransactionKind kind, FocusNode? returnFocus}) async {
  if (windowClassOf(context) == WindowClass.expanded) {
    await showDialog<void>(context: context, builder: (_) => RecordFormPanel(kind: kind));
  } else {
    await context.push(AppRoutes.newTransaction(kind));
  }
  returnFocus?.requestFocus();
}
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test && npm --prefix test/rules test"` -- expected: đạt (có ca `create-income`).
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: đạt, có bước ghi Thu/Chi.

## Auto Run Result

Status: done

**Thay đổi:** Ghi Thu/Chi (S11) chạy đầu-cuối. Domain: `TransactionUseCases.record` kiểm tài khoản chọn được, Danh mục đúng loại/không ẩn, tiền tệ khớp, số tiền ≠ 0, chuẩn hoá ghi chú/Tag rồi ghi `TransactionChange.create` qua `LedgerWriter` (writer đóng dấu Người tạo); `lastUsedAccountId` (suy từ sổ theo uid), `knownTags`; port bản nháp `RecordDraftRepository`. Data: bản nháp trong `shared_preferences` (máy dùng chung chỉ trong bộ nhớ) + bản memory. App: route `/transaction/new/:kind`, provider use case/bản nháp, `RecordDraftResumer` tự mở lại bản nháp một lần mỗi tiến trình, đăng xuất xoá mọi bản nháp. Presentation: S11 (`RecordFormScreen`: Chi | Thu, ô số tiền + bàn phím số, picker Danh mục lưới cha → con có "Chỉ <cha>", picker Tài khoản tiền theo nhóm có Số dư, ngày giờ ‹ ›, ghi chú, chip Tag + sheet, "Lưu · 392.000 ₫" với dòng lý do, snackbar online/offline, "Bỏ Giao dịch này?" qua ✕/Back/Esc, khôi phục bản nháp); expanded là hộp thoại `record-form-panel` không bàn phím; [+] mở S11, Home có "Ghi nhanh" Chi/Thu; tiêu điểm trả về nút đã mở.

**File:**
- `lib/domain/transactions/transaction_use_cases.dart`, `record_draft.dart` (mới) — use case, hàm mặc định, port bản nháp.
- `lib/data/device/shared_preferences_record_draft_repository.dart`, `lib/data/memory/memory_record_draft_repository.dart` (mới) — adapter bản nháp.
- `lib/app/{providers,bootstrap,router}.dart` — provider, override, route S11, bọc `RecordDraftResumer`.
- `lib/presentation/record/{record_form_screen,record_pickers,record_fields,open_record_form}.dart` (mới) — S11, picker, trường, mở form/resumer.
- `lib/presentation/home/{home_body,quick_record}.dart`, `lib/presentation/shell/{app_shell,app_bottom_nav,fab_record}.dart`, `lib/presentation/theme/motion.dart` (thêm `constraints` cho sheet), `lib/presentation/auth/sign_out_controller.dart`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 38 key mới.
- Test: domain/data/presentation record mới, `home_body_test`, `app_shell_test`, `sign_out_dialog_test`, `bootstrap_test`, `layout_stress_test`, `test/rules/ledger.test.ts` (`create-income`), `integration_test/app_test.dart` (`_recordTransactions`), support harness; golden mới (record × 4, Windows + Linux) và golden shell/home/sync/household tạo lại.

**Review:** 34 phát hiện (high 0, medium 0, low 25, false 8, maybe-false 1).
- Đã vá 7 (đều low): chuỗi tiếng Anh "Saved: …"; chữ cái đầu Danh mục theo grapheme; E2E kiểm thêm `category_id`/`account_id`/`occurred_on`; test Enter ở ô số tiền (hợp lệ / thiếu Danh mục / Người xem); test chặn Lưu hai lần (giữ write); test resumer không mở lại khi Hộ phát lại; `bootstrap_test` ghim `SessionAwareRecordDraftRepository`.
- Không hoãn mục nào.
- Bác bỏ 27 (lý do từng mục ở Review Triage Log). Chính: Danh mục/Tài khoản tiền bị ẩn khi form đang mở; đóng form trong lúc đang lưu; bản nháp khôi phục bị xoá hết vẫn giữ; bản nháp ở Hộ khác không tự mở lại; "Mở Danh mục" dưới hộp thoại expanded; không giới hạn độ dài ghi chú/Tag (có từ trước); máy dùng chung tải lại mất bản nháp (theo AD-15); tài khoản khác tiền tệ chưa tạo được trước Epic 7.

**Đề xuất review tiếp: không** (`followup_review_recommended: false`): lượt đầu, bản vá 0 high, 0 medium, 7 low.

**Kiểm chứng (2026-12-01, sau bản vá):**
- `dart format --set-exit-if-changed`: 0 file đổi. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test` (Windows): 2382 đạt, 1 bỏ qua (có từ trước). Golden Linux tạo và kiểm trong WSL `Ubuntu` (Flutter 3.50.1) ở lượt triển khai.
- `npm --prefix functions run lint` + `build`: đạt. Firebase Emulator: `npm --prefix functions test` và `npm --prefix test/rules test` fail 0 (có ca `create-income`).
- Android `emulator-5554` + Firebase Emulator: `flutter test integration_test --flavor dev` đạt 45/45 (có bước ghi Chi từ [+], Thu từ Home, bỏ form bằng ✕).
- Chưa chạy `/security-review` và E2E web (headless Chrome) — bước pre-PR của pipeline.

**Rủi ro còn lại:**
- Expanded: "Mở Danh mục" trong picker Danh mục trống đẩy S30 nằm dưới hộp thoại panel (chỉ khi Hộ không còn Danh mục đang dùng của loại đó).
- Danh mục/Tài khoản tiền bị ẩn/xoá ở máy khác khi form đang mở → Lưu báo lỗi chung "Dữ liệu chưa hợp lệ".
- Thẻ ghi nợ trong picker hiện Số dư của tài khoản liên kết (thẻ không có Số dư riêng).
- Máy dùng chung: tải lại web mất bản nháp (chủ ý, AD-15).
- Bản sao repo trong WSL `~/om` (ngoài repo) còn lại sau khi tạo golden Linux.
