import 'dart:async';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter/widgets.dart' show Brightness, Locale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/quick_tile/quick_tile_data.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'quick_record_widget_sync.g.dart';

/// The colours of [scheme] in [brightness], for a widget store.
QuickRecordWidgetPalette widgetPalette(
  FlexScheme scheme,
  Brightness brightness,
) {
  final colors = colorSchemeFor(scheme, brightness);
  return QuickRecordWidgetPalette(
    primary: colors.primary.toARGB32(),
    onPrimary: colors.onPrimary.toARGB32(),
    outline: colors.outline.toARGB32(),
    surface: colors.surface.toARGB32(),
    onSurface: colors.onSurface.toARGB32(),
  );
}

/// What the quick-record widget shows (Story 12.4), in [language] and in the
/// colours of [scheme]: the three record buttons and the Mẫu buttons
/// [templates] when [canRecord], otherwise the app name and "Chỉ xem". No
/// amount.
QuickRecordWidgetData quickRecordWidgetData({
  required AppLanguage language,
  required FlexScheme scheme,
  required bool canRecord,
  required List<TransactionTemplateLabel> templates,
  int opacityPercent = widgetMaxOpacityPercent,
}) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  return QuickRecordWidgetData(
    opacityPercent: opacityPercent,
    appName: l10n.appTitle,
    viewOnly: l10n.widgetViewOnly,
    canRecord: canRecord,
    light: widgetPalette(scheme, Brightness.light),
    dark: widgetPalette(scheme, Brightness.dark),
    expense: canRecord
        ? QuickRecordWidgetButton(
            text: l10n.widgetExpenseText,
            description: l10n.widgetExpenseLabel,
            location: widgetRecordLocation('expense'),
          )
        : null,
    income: canRecord
        ? QuickRecordWidgetButton(
            text: l10n.widgetIncomeText,
            description: l10n.widgetIncomeLabel,
            location: widgetRecordLocation('income'),
          )
        : null,
    transfer: canRecord
        ? QuickRecordWidgetButton(
            text: l10n.widgetTransferText,
            description: l10n.widgetTransferLabel,
            location: widgetRecordLocation('transfer'),
          )
        : null,
    templates: canRecord
        ? [
            for (final template in templates)
              QuickRecordWidgetButton(
                text: template.name,
                description: l10n.widgetTemplateLabel(template.name),
                location: widgetRecordLocation(
                  template.kind,
                  templateId: template.id,
                ),
              ),
          ]
        : const [],
  );
}

/// What the Quick Settings tile shows (Story 12.7), in [language]: its label,
/// "Chỉ xem" and whether the user may record. No amount, no name.
QuickTileData quickTileData({
  required AppLanguage language,
  required bool canRecord,
}) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  return QuickTileData(
    label: l10n.quickTileLabel,
    viewOnly: l10n.widgetViewOnly,
    canRecord: canRecord,
    location: tileRecordLocation,
  );
}

/// The parts of a Mẫu the widget needs.
typedef TransactionTemplateLabel = ({String id, String name, String kind});

/// Keeps the store of the quick-record widget in line with the app (Story
/// 12.4): written when the user may record and whenever the language, the
/// colour theme, the role or the first Mẫu change; emptied, so the widget
/// shows the app name only, when nobody is signed in or there is no
/// household.
///
/// Reads only what the signed-in user may see: the Mẫu of their own
/// `LedgerStore`. Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
class QuickRecordWidgetSync extends _$QuickRecordWidgetSync {
  QuickRecordWidgetData? _last;
  QuickTileData? _lastTile;
  bool _cleared = false;

  @override
  void build() {
    final surface = ref.watch(quickRecordSurfaceProvider);
    if (!surface.isSupported) return;
    final auth = ref.watch(authStateProvider);
    if (!auth.hasValue && !auth.hasError) return;
    final household = ref.watch(currentHouseholdProvider);
    if (auth.value == null || (household.hasValue && household.value == null)) {
      _last = null;
      _lastTile = null;
      if (!_cleared) {
        _cleared = true;
        unawaited(surface.clear());
      }
      return;
    }
    final current = household.value;
    if (current == null) return;
    final canRecord = current.can(HouseholdPermission.recordTransactions);
    final language = ref.watch(appLanguageProvider);
    final scheme = ref.watch(appColorThemeProvider);
    final opacity = ref.watch(currentUserSettingsProvider).widgetOpacityPercent;
    final tile = quickTileData(language: language, canRecord: canRecord);
    if (tile != _lastTile) {
      _lastTile = tile;
      unawaited(surface.writeTile(tile));
    }
    var templates = const <TransactionTemplateLabel>[];
    // Like the figures of the period widget, Mẫu names stay off the home
    // screen while the app lock is on.
    final lockOn = ref.watch(appLockControllerProvider).enabled;
    if (canRecord && !lockOn) {
      final ledger = ref.watch(ledgerStateProvider).value;
      if (ledger == null || !ledger.loaded) return;
      templates = [
        for (final template in quickRecordWidgetTemplates(
          liveTemplates(ledger.snapshot),
        ))
          (id: template.id, name: template.name, kind: template.kind.wireName),
      ];
    }
    final data = quickRecordWidgetData(
      language: language,
      scheme: scheme,
      canRecord: canRecord,
      templates: templates,
      opacityPercent: opacity,
    );
    _cleared = false;
    if (data == _last) return;
    _last = data;
    unawaited(surface.write(data));
  }
}
