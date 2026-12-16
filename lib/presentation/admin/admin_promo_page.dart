import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/admin/usage_marker.dart' show vietnamDay;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_page_frame.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_reauth.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the promo codes page.
const Key adminPromoPageKey = ValueKey('admin-page-promo');

/// Key of the prefix field.
const Key adminPromoPrefixKey = ValueKey('admin-promo-prefix');

/// Key of the code count field.
const Key adminPromoCountKey = ValueKey('admin-promo-count');

/// Key of the uses-per-code field.
const Key adminPromoMaxUsesKey = ValueKey('admin-promo-max-uses');

/// Key of the redeem-by day field.
const Key adminPromoRedeemByKey = ValueKey('admin-promo-redeem-by');

/// Key of the "Tạo lô" button.
const Key adminPromoCreateKey = ValueKey('admin-promo-create');

/// Key of the line that says the form is not valid.
const Key adminPromoFormInvalidKey = ValueKey('admin-promo-form-invalid');

/// Key of the panel with the codes just made.
const Key adminPromoCodesPanelKey = ValueKey('admin-promo-codes-panel');

/// Key of the "Mã chỉ hiện một lần" warning.
const Key adminPromoShownOnceKey = ValueKey('admin-promo-shown-once');

/// Key of the "Tải CSV" button.
const Key adminPromoCsvKey = ValueKey('admin-promo-csv');

/// Key of the "Tắt lô" button of the open batch.
const Key adminPromoDisableBatchKey = ValueKey('admin-promo-disable-batch');

/// Key of the field for the code to disable.
const Key adminPromoCodeFieldKey = ValueKey('admin-promo-code-field');

/// Key of the "Tắt mã" button.
const Key adminPromoDisableCodeKey = ValueKey('admin-promo-disable-code');

/// Key of the "no batch yet" state.
const Key adminPromoEmptyKey = ValueKey('admin-promo-empty');

/// Key of the failure state.
const Key adminPromoFailedKey = ValueKey('admin-promo-failed');

/// Key of the list of redemptions of the open batch.
const Key adminPromoRedemptionsKey = ValueKey('admin-promo-redemptions');

/// Key of the row of batch [id].
Key adminPromoBatchRowKey(String id) => ValueKey('admin-promo-batch-$id');

/// Key of the choice of [months] months.
Key adminPromoMonthsKey(AdminPromoMonths months) =>
    ValueKey('admin-promo-months-${months.months}');

/// The codes as a CSV file: one column, one code per row.
ExportFile adminPromoCsvFile(
  String prefix,
  String batchId,
  List<String> codes,
) {
  final table = ExportTable(
    key: 'promo_codes',
    title: 'promo_codes',
    headers: const ['code'],
    rows: [
      for (final code in codes) [ExportText(code)],
    ],
  );
  final short = batchId.length > 8 ? batchId.substring(0, 8) : batchId;
  return ExportFile(
    name: 'ourmoney-promo-$prefix-$short.csv',
    mimeType: csvMimeType,
    bytes: encodeCsv(table),
  );
}

/// What the page keeps of a batch it just made: the raw codes, shown once.
class _Created {
  const new({required this.prefix, required this.batchId, required this.codes});

  final String prefix;
  final String batchId;
  final List<String> codes;
}

/// S59, "Mã ưu đãi" (Story 18.6, FR-69, UX-DR478): makes a batch of promo
/// codes (prefix, count, months, last redeem day, uses per code, and a reason
/// in the confirm dialog), shows the codes once with "Tải CSV", lists the
/// newest batches with their redemptions, and disables a batch or a code. The
/// page never queries Firestore and keeps the raw codes only in memory until
/// the admin leaves it.
class AdminPromoPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const new({super.key});

  @override
  ConsumerState<AdminPromoPage> createState() => _AdminPromoPageState();
}

class _AdminPromoPageState extends ConsumerState<AdminPromoPage> {
  final TextEditingController _prefix = TextEditingController();
  final TextEditingController _count = TextEditingController(text: '100');
  final TextEditingController _maxUses = TextEditingController(text: '1');
  late final TextEditingController _redeemBy;
  final TextEditingController _code = TextEditingController();
  AdminPromoMonths _months = AdminPromoMonths.month3;
  bool _formInvalid = false;
  bool _busy = false;
  // Every batch made in this visit, newest first: the server keeps only the
  // hashes, so a new batch must not replace codes the admin has not saved.
  final List<_Created> _created = [];
  String? _openBatchId;

  @override
  void initState() {
    super.initState();
    final now = ref.read(appClockProvider)();
    _redeemBy = TextEditingController(
      text: vietnamDay(now.add(const Duration(days: 30))),
    );
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _prefix.dispose();
    _count.dispose();
    _maxUses.dispose();
    _redeemBy.dispose();
    _code.dispose();
    super.dispose();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final input = AdminPromoBatchInput(
      prefix: _prefix.text.trim().toUpperCase(),
      count: int.tryParse(_count.text.trim()) ?? 0,
      duration: _months,
      redeemBy: _redeemBy.text.trim(),
      maxUses: int.tryParse(_maxUses.text.trim()) ?? 0,
    );
    if (!input.isValid) {
      setState(() => _formInvalid = true);
      return;
    }
    setState(() => _formInvalid = false);
    final reason = await showDialog<AdminReasonInput>(
      context: context,
      builder: (_) => AdminReasonDialog(
        title: l10n.adminPromoCreateButton,
        body: l10n.adminPromoCreateBody(
          input.count,
          input.duration.months,
          input.redeemBy,
        ),
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final result = await runAdminWithReauth<AdminCreatedBatch>(
      context,
      ref,
      () => ref
          .read(adminApiProvider)
          .createPromoBatch(input: input, reason: reason.reason),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok(:final value):
        setState(() {
          _created.insert(
            0,
            _Created(
              prefix: input.prefix,
              batchId: value.batchId,
              codes: value.codes,
            ),
          );
        });
        ref.invalidate(adminPromoBatchesProvider(null));
      case Err(:final error):
        _say(adminFailureText(l10n, error));
    }
  }

  Future<void> _downloadCsv(_Created created) async {
    final l10n = AppLocalizations.of(context);
    final shared = await ref.read(fileSharerProvider).share([
      adminPromoCsvFile(created.prefix, created.batchId, created.codes),
    ]);
    if (!mounted) return;
    if (!shared) _say(l10n.adminPromoDownloadFailed);
  }

  Future<void> _disable({
    required String title,
    required String body,
    String? batchId,
    String? code,
  }) async {
    final l10n = AppLocalizations.of(context);
    final input = await showDialog<AdminReasonInput>(
      context: context,
      builder: (_) => AdminReasonDialog(title: title, body: body),
    );
    if (input == null || !mounted) return;
    final result = await runAdminWithReauth<void>(
      context,
      ref,
      () => ref
          .read(adminApiProvider)
          .setPromoDisabled(batchId: batchId, code: code, reason: input.reason),
    );
    if (!mounted) return;
    _say(switch (result) {
      Ok() => l10n.adminActionDone,
      Err(:final error) => adminFailureText(l10n, error),
    });
    if (result is Ok) {
      if (code != null) _code.clear();
      ref
        ..invalidate(adminPromoBatchesProvider(null))
        ..invalidate(adminPromoBatchesProvider(_openBatchId));
    }
  }

  Widget _numberField(
    Key key,
    TextEditingController controller,
    String label,
  ) => TextField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
  );

  Widget _form(AppLocalizations l10n) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminPromoCreateHeading, style: AppTypography.headlineSm),
        const SizedBox(height: AppSpacing.spaceSm),
        TextField(
          key: adminPromoPrefixKey,
          controller: _prefix,
          autocorrect: false,
          maxLength: 8,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
          ],
          decoration: InputDecoration(
            labelText: l10n.adminPromoPrefixLabel,
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        _numberField(adminPromoCountKey, _count, l10n.adminPromoCountLabel),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(l10n.adminDurationLabel),
        const SizedBox(height: AppSpacing.spaceSm),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final value in AdminPromoMonths.values)
              ChoiceChip(
                key: adminPromoMonthsKey(value),
                label: Text(l10n.adminGrantMonths(value.months)),
                selected: _months == value,
                onSelected: (_) => setState(() => _months = value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        TextField(
          key: adminPromoRedeemByKey,
          controller: _redeemBy,
          keyboardType: TextInputType.datetime,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9-]')),
          ],
          decoration: InputDecoration(labelText: l10n.adminPromoRedeemByLabel),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        _numberField(
          adminPromoMaxUsesKey,
          _maxUses,
          l10n.adminPromoMaxUsesLabel,
        ),
        if (_formInvalid) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.adminPromoFormInvalid,
            key: adminPromoFormInvalidKey,
            style: AppTypography.bodyMd.copyWith(color: colors.error),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          key: adminPromoCreateKey,
          onPressed: _busy ? null : () => unawaited(_create()),
          child: Text(l10n.adminPromoCreateButton),
        ),
      ],
    );
  }

  Widget _codesPanel(AppLocalizations l10n, _Created created) {
    final colors = context.appColors;
    return DecoratedBox(
      key: adminPromoCodesPanelKey,
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.adminPromoShownOnce,
              key: adminPromoShownOnceKey,
              style: AppTypography.headlineSm.copyWith(
                color: colors.onErrorContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.adminPromoShownOnceBody,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onErrorContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                key: adminPromoCsvKey,
                onPressed: () => unawaited(_downloadCsv(created)),
                child: Text(l10n.adminPromoDownloadCsv),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            SizedBox(
              height: 200,
              child: ListView.builder(
                itemCount: created.codes.length,
                itemBuilder: (_, index) => SelectableText(
                  created.codes[index],
                  style: AppTypography.bodyMd.copyWith(
                    fontFamily: 'monospace',
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _batches(AppLocalizations l10n) {
    final language = ref.watch(appLanguageProvider);
    final list = ref.watch(adminPromoBatchesProvider(null));
    return switch (list) {
      AsyncData(value: Ok(value: final data)) =>
        data.batches.isEmpty
            ? SizedBox(
                key: adminPromoEmptyKey,
                height: 200,
                child: EmptyState(
                  icon: Symbols.sell_rounded,
                  title: l10n.adminPromoNoBatches,
                  body: '',
                ),
              )
            : GroupedListSection(
                title: l10n.adminPromoBatchesHeading,
                rows: [
                  for (final batch in data.batches)
                    SettingsRow(
                      key: adminPromoBatchRowKey(batch.id),
                      icon: Symbols.sell_rounded,
                      label: batch.isDisabled
                          ? '${batch.prefix} · ${l10n.adminPromoBatchDisabled}'
                          : batch.prefix,
                      value: l10n.adminPromoBatchValue(
                        batch.redeemed,
                        batch.codeCount * batch.maxUses,
                        batch.months,
                        adminDayText(batch.redeemBy, language, '-'),
                      ),
                      onTap: () => setState(
                        () => _openBatchId = _openBatchId == batch.id
                            ? null
                            : batch.id,
                      ),
                    ),
                ],
              ),
      AsyncData() || AsyncError() => SizedBox(
        key: adminPromoFailedKey,
        height: 200,
        child: EmptyState(
          icon: Symbols.error_rounded,
          title: l10n.adminPromoFailed,
          body: '',
          action: TextButton(
            onPressed: () => ref.invalidate(adminPromoBatchesProvider(null)),
            child: Text(l10n.authTryAgain),
          ),
        ),
      ),
      _ => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.spaceLg),
          child: CircularProgressIndicator(),
        ),
      ),
    };
  }

  Widget _openBatch(AppLocalizations l10n, String batchId) {
    final language = ref.watch(appLanguageProvider);
    final all = ref.watch(adminPromoBatchesProvider(null)).value;
    AdminPromoBatch? batch;
    if (all case Ok(value: final data)) {
      for (final one in data.batches) {
        if (one.id == batchId) batch = one;
      }
    }
    final detail = ref.watch(adminPromoBatchesProvider(batchId));
    final redemptions = switch (detail.value) {
      Ok(value: final data) => data.redemptions,
      _ => const <AdminPromoRedemption>[],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminPromoRedemptionsHeading,
          style: AppTypography.headlineSm,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (redemptions.isEmpty)
          Text(l10n.adminPromoNoRedemptions)
        else
          Column(
            key: adminPromoRedemptionsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final redemption in redemptions)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.spaceXs,
                  ),
                  child: Text(
                    '${redemption.email} · '
                    '${adminTimeText(redemption.redeemedAt, language, '-')}',
                  ),
                ),
            ],
          ),
        if (batch != null && !batch.isDisabled) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TonalButton(
              key: adminPromoDisableBatchKey,
              onPressed: () => unawaited(
                _disable(
                  title: l10n.adminPromoDisableBatch,
                  body: l10n.adminPromoDisableBatchBody,
                  batchId: batchId,
                ),
              ),
              child: Text(l10n.adminPromoDisableBatch),
            ),
          ),
        ],
      ],
    );
  }

  Widget _disableCode(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: adminPromoCodeFieldKey,
        controller: _code,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: l10n.adminPromoCodeFieldLabel),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TonalButton(
          key: adminPromoDisableCodeKey,
          onPressed: _code.text.trim().isEmpty
              ? null
              : () => unawaited(
                  _disable(
                    title: l10n.adminPromoDisableCode,
                    body: l10n.adminPromoDisableCodeBody,
                    code: _code.text.trim(),
                  ),
                ),
          child: Text(l10n.adminPromoDisableCode),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;
    final openBatchId = _openBatchId;

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminPromoIntro,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        _form(l10n),
        for (final created in _created) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          _codesPanel(l10n, created),
        ],
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _batches(l10n),
        if (openBatchId != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          _openBatch(l10n, openBatchId),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        _disableCode(l10n),
      ],
    );
    return KeyedSubtree(
      key: adminPromoPageKey,
      child: AdminPageFrame(
        maxWidth: adminPageMaxWidth,
        child: expanded
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: AppSpacing.spaceLg),
                  Expanded(child: right),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  left,
                  const SizedBox(height: AppSpacing.spaceLg),
                  right,
                ],
              ),
      ),
    );
  }
}
