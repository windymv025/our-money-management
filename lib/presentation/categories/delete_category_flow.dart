import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// Whether the owner may be offered the delete action for [category] of the
/// household [householdId]: a system category is never deleted.
bool canDeleteCategory(String? householdId, Category category) =>
    category.deletedAt == null &&
    (householdId == null || !isSystemCategory(householdId, category));

/// Starts the delete of category [categoryId] (Story 3.18): with no
/// transaction under it (or its subcategories) a dialog asks, then deletes
/// it with nobody taking over; otherwise the delete screen
/// ([AppRoutes.deleteCategory]) picks the category that takes over the
/// transactions.
///
/// With [leaveAfter] the screen the action came from (the category form)
/// is left for S30 once the category is deleted.
Future<void> startCategoryDelete(
  BuildContext context, {
  required String categoryId,
  bool leaveAfter = false,
}) async {
  final container = ProviderScope.containerOf(context);
  final snapshot = container.read(ledgerStateProvider).value?.snapshot;
  final category = snapshot?.category(categoryId);
  if (snapshot == null || category == null || category.deletedAt != null) {
    return;
  }
  final impact = categoryDeletionImpact(snapshot, categoryId);
  if (impact.transactionCount > 0) {
    unawaited(context.push(AppRoutes.deleteCategory(categoryId)));
    return;
  }
  final l10n = AppLocalizations.of(context);
  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: l10n.categoryDeleteTitle(category.name),
      body: l10n.categoryDeleteEmptyBody,
      status: impact.children.isEmpty
          ? null
          : Text(
              l10n.categoryDeleteWithChildren(
                impact.children.length,
                impact.children.map((child) => child.name).join(', '),
              ),
              key: const ValueKey('category-delete-children'),
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
      actions: [
        TextButton(
          key: const ValueKey('category-delete-cancel'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('category-delete-confirm'),
          style: TextButton.styleFrom(foregroundColor: colors.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await deleteCategoryAndNotify(
    container: container,
    messenger: messenger,
    l10n: l10n,
    categoryId: categoryId,
  );
  if (deleted && leaveAfter && context.mounted) {
    context.go(AppRoutes.categories);
  }
}

/// Deletes category [categoryId] with [replacedBy] taking over its
/// transactions, then shows the snackbar with "Hoàn tác" (which restores
/// it), or the failure. Returns whether the category was deleted.
Future<bool> deleteCategoryAndNotify({
  required ProviderContainer container,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required String categoryId,
  String? replacedBy,
}) async {
  final useCases = container.read(categoryUseCasesProvider);
  // The ledger as it is now: it may have changed while a dialog was open.
  final current = container.read(ledgerStateProvider).value?.snapshot;
  final category = current?.category(categoryId);
  final Result<void, Failure> result;
  if (useCases == null || current == null || category == null) {
    result = const Err(NotFoundFailure());
  } else {
    result = await useCases.delete(current, categoryId, replacedBy: replacedBy);
  }
  switch (result) {
    case Ok():
      final snapshot = container.read(ledgerStateProvider).value?.snapshot;
      final target = replacedBy == null || snapshot == null
          ? null
          : categoryLabel(snapshot, replacedBy);
      final name = category!.name;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('category-deleted-snackbar'),
            duration: const Duration(seconds: 8),
            content: Text(
              target == null
                  ? l10n.categoryDeleted(name)
                  : l10n.categoryDeletedMoved(name, target),
            ),
            action: SnackBarAction(
              key: const ValueKey('category-delete-undo'),
              label: l10n.categoryDeleteUndo,
              onPressed: () => unawaited(
                _undo(
                  container: container,
                  messenger: messenger,
                  l10n: l10n,
                  categoryId: categoryId,
                  name: name,
                ),
              ),
            ),
          ),
        );
      return true;
    case Err(:final error):
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('category-delete-failed-snackbar'),
            content: Text(failureMessage(l10n, error)),
          ),
        );
      return false;
  }
}

Future<void> _undo({
  required ProviderContainer container,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required String categoryId,
  required String name,
}) async {
  final useCases = container.read(categoryUseCasesProvider);
  final snapshot = container.read(ledgerStateProvider).value?.snapshot;
  final Result<void, Failure> result;
  if (useCases == null || snapshot == null) {
    result = const Err(NotFoundFailure());
  } else {
    result = await useCases.restore(snapshot, categoryId);
  }
  final message = switch (result) {
    Ok() => l10n.categoryRestored(name),
    Err(:final error) => failureMessage(l10n, error),
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
