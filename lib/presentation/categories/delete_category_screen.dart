import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/delete_category_flow.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The screen that deletes a category that has transactions (Story 3.18,
/// FR-12, AD-27): a root route outside the navigation shell
/// ([FullScreenPage], ✕), behind a [WriteAccessGate] of
/// manage_accounts_and_categories.
///
/// It says how many transactions (the trash included) are filed under the
/// category and its subcategories, lists the subcategories that are deleted
/// with it, and has the row "Chuyển sang" that picks the category that takes
/// the transactions over (only [replacementChoices]; a subcategory starts
/// with its parent when that is one). "Chuyển và xoá" is off until one is
/// chosen. Saving deletes the category and its subcategories in one batch
/// (`DeleteCategory`): no transaction is written. It goes back to S30 and
/// the snackbar offers "Hoàn tác".
class DeleteCategoryScreen extends ConsumerStatefulWidget {
  /// Creates the screen for category [categoryId].
  const new({super.key, required this.categoryId});

  /// The category to delete.
  final String categoryId;

  @override
  ConsumerState<DeleteCategoryScreen> createState() =>
      _DeleteCategoryScreenState();
}

class _DeleteCategoryScreenState extends ConsumerState<DeleteCategoryScreen> {
  String? _target;
  bool _started = false;
  bool _busy = false;

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.categories);
    }
  }

  Future<void> _pickTarget(
    LedgerSnapshot snapshot,
    List<Category> choices,
  ) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceLg,
                vertical: AppSpacing.spaceSm,
              ),
              child: Text(
                l10n.categoryDeletePickerTitle,
                style: AppTypography.headlineSm.copyWith(
                  color: context.appColors.onSurface,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final choice in choices)
                    ListTile(
                      key: ValueKey('category-delete-choice-${choice.id}'),
                      title: Text(categoryLabel(snapshot, choice.id) ?? ''),
                      selected: choice.id == _target,
                      trailing: choice.id == _target
                          ? const Icon(Symbols.check_rounded)
                          : null,
                      onTap: () => Navigator.of(context).pop(choice.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _target = picked);
  }

  Future<void> _submit() async {
    final target = _target;
    if (target == null || _busy) return;
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final deleted = await deleteCategoryAndNotify(
      container: container,
      messenger: messenger,
      l10n: l10n,
      categoryId: widget.categoryId,
      replacedBy: target,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (deleted) context.go(AppRoutes.categories);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final category = ledger?.snapshot.category(widget.categoryId);
    final title = category == null
        ? l10n.categoryDelete
        : l10n.categoryDeleteScreenTitle(category.name);
    final Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (category == null || category.deletedAt != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceLg),
          child: Text(
            l10n.failureNotFound,
            textAlign: TextAlign.center,
            style: AppTypography.bodyLg.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    } else {
      final snapshot = ledger.snapshot;
      final choices = replacementChoices(snapshot, category.id);
      if (!_started) {
        _started = true;
        // A subcategory starts with its parent as the category that takes
        // over, when the parent is a choice.
        final parent = parentOf(snapshot, category);
        if (parent != null && choices.any((choice) => choice.id == parent.id)) {
          _target = parent.id;
        }
      }
      // A choice that went away meanwhile (hidden, deleted) is dropped.
      if (_target != null && !choices.any((choice) => choice.id == _target)) {
        _target = null;
      }
      body = WriteAccessGate(
        permission: HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) => _buildBody(
          context,
          snapshot: snapshot,
          category: category,
          choices: choices,
          canWrite: canWrite,
        ),
      );
    }
    return FullScreenPage(title: title, onClose: _close, child: body);
  }

  Widget _buildBody(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required Category category,
    required List<Category> choices,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final margin = windowClassOf(context).margin;
    final impact = categoryDeletionImpact(snapshot, category.id);
    final target = _target;
    final bodyStyle = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final mutedStyle = AppTypography.bodyMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final ready = canWrite && !_busy && target != null;
    final targetText = target == null
        ? l10n.categoryDeleteTargetNone
        : categoryLabel(snapshot, target) ?? '';
    final canPick = canWrite && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: margin,
              vertical: AppSpacing.spaceMd,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: mediumMaxContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.categoryDeleteTransactions(impact.transactionCount),
                      key: const ValueKey('category-delete-count'),
                      style: bodyStyle,
                    ),
                    if (impact.children.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.spaceSm),
                      Text(
                        l10n.categoryDeleteChildrenNote(
                          impact.children.map((child) => child.name).join(', '),
                        ),
                        key: const ValueKey('category-delete-children'),
                        style: bodyStyle,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.spaceMd),
                    if (choices.isEmpty)
                      Text(
                        l10n.categoryDeleteNoChoices,
                        key: const ValueKey('category-delete-no-choices'),
                        style: mutedStyle,
                      )
                    else
                      Semantics(
                        button: true,
                        label: l10n.categoryDeleteTargetLabel,
                        value: targetText,
                        excludeSemantics: true,
                        onTap: canPick
                            ? () => unawaited(_pickTarget(snapshot, choices))
                            : null,
                        child: InkWell(
                          key: const ValueKey('category-delete-target'),
                          onTap: canPick
                              ? () => unawaited(_pickTarget(snapshot, choices))
                              : null,
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: l10n.categoryDeleteTargetLabel,
                              enabled: canPick,
                              suffixIcon: const Icon(
                                Symbols.chevron_right_rounded,
                              ),
                            ),
                            child: Text(
                              targetText,
                              style: AppTypography.bodyLg.copyWith(
                                color: target == null
                                    ? colors.onSurfaceVariant
                                    : colors.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    Text(
                      l10n.categoryDeleteSummary,
                      key: const ValueKey('category-delete-summary'),
                      style: mutedStyle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: margin,
                vertical: AppSpacing.spaceSm,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: mediumMaxContentWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (target == null && canWrite && choices.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.spaceXs,
                          ),
                          child: Text(
                            l10n.categoryDeleteTargetNone,
                            key: const ValueKey('category-delete-reason'),
                            textAlign: TextAlign.center,
                            style: mutedStyle,
                          ),
                        ),
                      FilledButton(
                        key: const ValueKey('category-delete-submit'),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.error,
                          foregroundColor: colors.onError,
                        ),
                        onPressed: ready ? () => unawaited(_submit()) : null,
                        child: Text(l10n.categoryDeleteSubmit),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
