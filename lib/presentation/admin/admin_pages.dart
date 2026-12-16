import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';

export 'package:our_money/presentation/admin/admin_overview_page.dart'
    show AdminOverviewPage, adminOverviewPageKey;

/// Key of the users page.
const Key adminUsersPageKey = ValueKey('admin-page-users');

/// Key of the promo codes page.
const Key adminPromoPageKey = ValueKey('admin-page-promo');

/// Key of the fraud flags page.
const Key adminFraudPageKey = ValueKey('admin-page-fraud');

/// S57, "Người dùng" (Story 18.5 fills it).
class AdminUsersPage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) => _AdminComingPage(
    key: adminUsersPageKey,
    icon: Symbols.group_rounded,
    title: AppLocalizations.of(context).adminNavUsers,
  );
}

/// S59, "Mã ưu đãi" (Story 18.6 fills it).
class AdminPromoPage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) => _AdminComingPage(
    key: adminPromoPageKey,
    icon: Symbols.sell_rounded,
    title: AppLocalizations.of(context).adminNavPromo,
  );
}

/// S60, "Dấu hiệu gian lận" (Story 18.7 fills it).
class AdminFraudPage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) => _AdminComingPage(
    key: adminFraudPageKey,
    icon: Symbols.flag_rounded,
    title: AppLocalizations.of(context).adminNavFraud,
  );
}

/// The page of a console section that is not built yet: an [EmptyState]
/// "Sẽ có ở bản sau".
class _AdminComingPage extends StatelessWidget {
  const new({required super.key, required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(icon: icon, title: title, body: l10n.adminComingTitle);
  }
}
