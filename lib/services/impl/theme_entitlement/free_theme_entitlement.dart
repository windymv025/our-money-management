import 'package:our_money/domain/settings/theme_entitlement.dart';

/// The [ThemeEntitlement] of P1 and P2: nobody has the paid colour themes,
/// because no plan can be bought yet.
class FreeThemeEntitlement implements ThemeEntitlement {
  /// Creates the adapter.
  const new();

  @override
  Stream<bool> watchPaidThemes() => Stream.value(false);
}
