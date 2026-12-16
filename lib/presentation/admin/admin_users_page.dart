import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_page_frame.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the users page.
const Key adminUsersPageKey = ValueKey('admin-page-users');

/// Key of the search field.
const Key adminUsersSearchFieldKey = ValueKey('admin-users-search-field');

/// Key of the search button.
const Key adminUsersSearchButtonKey = ValueKey('admin-users-search-button');

/// Key of the line that asks for 3 characters.
const Key adminUsersTooShortKey = ValueKey('admin-users-too-short');

/// Key of the "no user found" state.
const Key adminUsersEmptyKey = ValueKey('admin-users-empty');

/// Key of the failure state.
const Key adminUsersFailedKey = ValueKey('admin-users-failed');

/// Key of the result row of the user [uid].
Key adminUserRowKey(String uid) => ValueKey('admin-user-row-$uid');

/// The fewest characters of an email a search takes.
const int adminSearchMinLength = 3;

/// S57, "Người dùng" (Story 18.5, FR-71, UX-DR478): searches users by email
/// (3 characters at least; the whole address or its start). The result is a
/// list of `settings-row`s, at most 20; a tap opens S58. The page never lists
/// everyone.
class AdminUsersPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const new({super.key});

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  final TextEditingController _controller = TextEditingController();
  String? _submitted;
  bool _tooShort = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    final query = _controller.text.trim();
    setState(() {
      _tooShort = query.length < adminSearchMinLength;
      _submitted = _tooShort ? null : query;
    });
    final submitted = _submitted;
    if (!_tooShort && submitted != null) {
      ref.invalidate(adminUserSearchProvider(submitted));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final submitted = _submitted;
    return KeyedSubtree(
      key: adminUsersPageKey,
      child: AdminPageFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: adminUsersSearchFieldKey,
                    controller: _controller,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      labelText: l10n.adminUsersSearchLabel,
                      hintText: l10n.adminUsersSearchHint,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                FilledButton(
                  key: adminUsersSearchButtonKey,
                  onPressed: _search,
                  child: Text(l10n.adminUsersSearchButton),
                ),
              ],
            ),
            if (_tooShort) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              Text(
                l10n.adminUsersSearchTooShort,
                key: adminUsersTooShortKey,
                style: AppTypography.bodyMd.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.spaceMd),
            if (submitted == null)
              Text(
                l10n.adminUsersIntro,
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            else
              _Results(query: submitted),
          ],
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const new({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final search = ref.watch(adminUserSearchProvider(query));
    return switch (search) {
      AsyncData(value: Ok(value: final hits)) =>
        hits.isEmpty
            ? SizedBox(
                key: adminUsersEmptyKey,
                height: 240,
                child: EmptyState(
                  icon: Symbols.person_search_rounded,
                  title: l10n.adminUsersNoResults,
                  body: '',
                ),
              )
            : GroupedListSection(
                title: l10n.adminUsersResults,
                rows: [
                  for (final hit in hits)
                    SettingsRow(
                      key: adminUserRowKey(hit.uid),
                      icon: Symbols.person_rounded,
                      label: hit.email,
                      value: l10n.adminUsersHitValue(
                        adminTimeText(hit.createdAt, language, '-'),
                        adminDayText(
                          hit.lastActiveOn,
                          language,
                          l10n.adminUserNeverActive,
                        ),
                        adminTierLabel(l10n, hit.plan.tier),
                      ),
                      onTap: () => context.go(AppRoutes.adminUserPath(hit.uid)),
                    ),
                ],
              ),
      AsyncData() || AsyncError() => SizedBox(
        key: adminUsersFailedKey,
        height: 240,
        child: EmptyState(
          icon: Symbols.error_rounded,
          title: l10n.adminUsersFailed,
          body: '',
          action: TextButton(
            onPressed: () => ref.invalidate(adminUserSearchProvider(query)),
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
}
