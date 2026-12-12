import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show NameError, validateName;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/categories/category_icon_picker.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/categories/delete_category_flow.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The value of the parent choice "Không có (cấp cha)".
const String noParentValue = '_no_parent';

/// The name of category kind [kind]: "Chi" or "Thu".
String categoryKindLabel(AppLocalizations l10n, CategoryKind kind) =>
    switch (kind) {
      CategoryKind.expense => l10n.categoryKindExpense,
      CategoryKind.income => l10n.categoryKindIncome,
    };

/// The message under the category name field for [error].
String categoryNameErrorMessage(AppLocalizations l10n, NameError error) =>
    switch (error) {
      NameError.empty => l10n.categoryFormNameEmpty,
      NameError.tooLong => l10n.accountFormNameTooLong(categoryNameMaxLength),
    };

/// The form of a category (FR-12): create one of [initialKind] (under
/// [initialParentId] when given) when [categoryId] is `null`, otherwise
/// edit that category. A root route outside the navigation shell
/// ([FullScreenPage], ✕, no bottom bar or sidebar), with a "Lưu" bar stuck
/// to the bottom, behind a [WriteAccessGate] of
/// manage_accounts_and_categories.
///
/// The fields, in order: the kind ("Chi" or "Thu", read only), the name
/// (1 to 50 characters), "Danh mục cha" ("Không có (cấp cha)" or a shown
/// top-level category of the same kind, [parentChoices]; off, with a
/// sentence, for a category that has subcategories) and "Ẩn" (off).
///
/// Saving writes on the device and goes back where the form was opened
/// from, online or not (S30 when there is nothing to pop); a failure shows
/// its message. Closing with unsaved changes asks "Bỏ thay đổi?" first.
class CategoryFormScreen extends ConsumerStatefulWidget {
  /// Creates the form for a new category of [initialKind] under
  /// [initialParentId], or for category [categoryId].
  const new({
    super.key,
    this.categoryId,
    this.initialKind = CategoryKind.expense,
    this.initialParentId,
  });

  /// The category edited, or `null` to create one.
  final String? categoryId;

  /// The kind of a new category.
  final CategoryKind initialKind;

  /// The parent a new category starts under, or `null`.
  final String? initialParentId;

  @override
  ConsumerState<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

/// The values of the form, compared to tell whether something changed.
typedef _Values = ({String name, String parent, bool hidden, String? icon});

class _CategoryFormScreenState extends ConsumerState<CategoryFormScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  late CategoryKind _kind = widget.initialKind;
  String _parent = noParentValue;
  // Rebuilds the parent field when its value had to change under it.
  int _parentField = 0;
  bool _hidden = false;
  String? _icon;
  bool _busy = false;
  Failure? _failure;
  _Values? _initial;
  bool _closing = false;

  bool get _editing => widget.categoryId != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  _Values get _values =>
      (name: _name.text, parent: _parent, hidden: _hidden, icon: _icon);

  bool get _dirty => _initial != null && _values != _initial;

  /// Fills the form once: from [category] when editing, otherwise with the
  /// parent the form was opened for, when it is a choice.
  void _load(Category? category, LedgerSnapshot snapshot) {
    if (category != null) {
      _kind = category.kind;
      _name.text = category.name;
      _parent = parentOf(snapshot, category)?.id ?? noParentValue;
      _hidden = category.hidden;
      _icon = category.icon;
      return;
    }
    final parentId = widget.initialParentId;
    final choices = parentChoices(snapshot, _kind);
    if (parentId != null && choices.any((c) => c.id == parentId)) {
      _parent = parentId;
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.discardChangesTitle,
          body: l10n.discardChangesBody,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardChangesKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardChangesDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.categories);
    }
  }

  Future<void> _pickIcon() async {
    final choice = await showCategoryIconPicker(
      context,
      current: _icon,
      kind: transactionKindOfCategory(_kind),
    );
    if (choice != null && mounted) setState(() => _icon = choice.key);
  }

  Future<void> _save(LedgerSnapshot snapshot) async {
    if (_busy) return;
    setState(() => _failure = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final useCases = ref.read(categoryUseCasesProvider);
    if (useCases == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    final draft = CategoryDraft(
      kind: _kind,
      name: _name.text,
      parentId: _parent == noParentValue ? null : _parent,
      hidden: _hidden,
      icon: _icon,
    );
    setState(() => _busy = true);
    final result = await useCases.save(
      snapshot: snapshot,
      draft: draft,
      categoryId: widget.categoryId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() => _failure = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final id = widget.categoryId;
    final category = id == null ? null : ledger?.snapshot.category(id);
    final title = _editing ? l10n.categoryFormEditTitle : l10n.categoryCreate;
    Widget body;
    // A new category waits for the whole ledger, so the parent it was
    // opened for (`?parent=`) is a choice when the form fills.
    if (household == null ||
        ledger == null ||
        (id == null && _initial == null && !ledger.loaded)) {
      body = const Center(child: CircularProgressIndicator());
    } else if (id != null && (category == null || category.deletedAt != null)) {
      body = ledger.loaded
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                child: Text(
                  l10n.failureNotFound,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLg.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else {
      if (_initial == null) {
        _load(category, ledger.snapshot);
        _initial = _values;
      }
      body = WriteAccessGate(
        permission: HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) =>
            _buildForm(context, snapshot: ledger.snapshot, canWrite: canWrite),
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: FullScreenPage(
        title: title,
        onClose: () => unawaited(_close()),
        child: body,
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final choiceStyle = AppTypography.bodyLg.copyWith(color: colors.onSurface);
    final id = widget.categoryId;
    final hasChildren = id != null && hasLiveChildren(snapshot, id);
    final parents = parentChoices(snapshot, _kind, editingId: id);
    // A parent hidden or deleted meanwhile is no longer a choice.
    if (_parent != noParentValue &&
        !parents.any((parent) => parent.id == _parent)) {
      // Not the user's change: when they had not picked another parent,
      // the form stays unchanged.
      final initial = _initial;
      if (initial != null && initial.parent == _parent) {
        _initial = (
          name: initial.name,
          parent: noParentValue,
          hidden: initial.hidden,
          icon: initial.icon,
        );
      }
      _parent = noParentValue;
      _parentField++;
    }
    final failure = _failure;
    final margin = windowClassOf(context).margin;

    final fields = <Widget>[
      InputDecorator(
        key: const ValueKey('category-form-kind'),
        decoration: InputDecoration(
          labelText: l10n.accountFormTypeLabel,
          enabled: false,
        ),
        child: Text(categoryKindLabel(l10n, _kind), style: choiceStyle),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      TextFormField(
        key: const ValueKey('category-form-name'),
        controller: _name,
        enabled: !_busy,
        decoration: InputDecoration(labelText: l10n.accountFormNameLabel),
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        validator: (value) {
          final error = validateName(value ?? '', categoryNameMaxLength);
          return error == null ? null : categoryNameErrorMessage(l10n, error);
        },
        errorBuilder: fieldErrorBuilder,
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      _IconRow(
        key: const ValueKey('category-form-icon'),
        name: _name.text,
        iconKey: _icon,
        kind: _kind,
        onTap: _busy ? null : () => unawaited(_pickIcon()),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      KeyedSubtree(
        key: ValueKey(_parentField),
        child: DropdownButtonFormField<String>(
          icon: const Icon(Symbols.chevron_right_rounded),
          key: const ValueKey('category-form-parent'),
          initialValue: _parent,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.categoryFormParentLabel,
            helperText: hasChildren ? l10n.categoryFormHasChildren : null,
            helperMaxLines: 3,
          ),
          items: [
            DropdownMenuItem(
              value: noParentValue,
              child: Text(l10n.categoryFormNoParent, style: choiceStyle),
            ),
            for (final parent in parents)
              DropdownMenuItem(
                value: parent.id,
                child: Text(parent.name, style: choiceStyle),
              ),
          ],
          onChanged: _busy || hasChildren
              ? null
              : (value) => setState(() => _parent = value ?? noParentValue),
        ),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      GroupedListSection(
        rows: [
          SwitchListTile(
            key: const ValueKey('category-form-hidden'),
            title: Text(l10n.accountFormHidden),
            subtitle: Text(l10n.categoryFormHiddenHelper),
            value: _hidden,
            onChanged: _busy
                ? null
                : (value) => setState(() => _hidden = value),
          ),
        ],
      ),
      // Only the owner deletes a category, and never a system one (Story
      // 3.18).
      if (_editing &&
          canWrite &&
          snapshot.category(id!) != null &&
          canDeleteCategory(
            ref.read(currentHouseholdProvider).value?.id,
            snapshot.category(id)!,
          )) ...[
        const SizedBox(height: AppSpacing.spaceLg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DangerTonalButton.icon(
            key: const ValueKey('category-form-delete'),
            onPressed: _busy
                ? null
                : () => unawaited(
                    startCategoryDelete(
                      context,
                      categoryId: id,
                      leaveAfter: true,
                    ),
                  ),
            icon: const Icon(Symbols.delete_rounded),
            label: Text(l10n.categoryDelete),
          ),
        ),
      ],
      if (failure != null) ...[
        const SizedBox(height: AppSpacing.spaceMd),
        Semantics(
          liveRegion: true,
          child: FieldError(message: failureMessage(l10n, failure)),
        ),
      ],
    ];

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
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: fields,
                  ),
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
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey('category-form-save'),
                      onPressed: !canWrite || _busy
                          ? null
                          : () => unawaited(_save(snapshot)),
                      child: Text(l10n.commonSave),
                    ),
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

/// The "Icon" row of the form: the icon now chosen (or the first letter of
/// the name) and its name; a tap opens the icon picker.
class _IconRow extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.iconKey,
    required this.kind,
    required this.onTap,
  });

  final String name;
  final String? iconKey;
  final CategoryKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final entry = categoryIconOf(iconKey);
    final value = entry == null
        ? l10n.categoryIconNone
        : categoryIconName(context, entry);
    return Semantics(
      button: true,
      label: l10n.categoryFormIconLabel,
      value: value,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: l10n.categoryFormIconLabel,
            enabled: onTap != null,
            suffixIcon: const Icon(Symbols.chevron_right_rounded),
          ),
          child: Row(
            children: [
              CategoryIcon(
                name.isEmpty ? '?' : name,
                kind: transactionKindOfCategory(kind),
                iconKey: iconKey,
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  value,
                  style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
