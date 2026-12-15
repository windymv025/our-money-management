import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:yaml/yaml.dart';

import '../../support/auth_harness.dart';
import '../../support/design_md.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_push_service.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/sync_issues_fixtures.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

const Size _compact = Size(360, 800);
const Size _expanded = Size(1280, 800);

/// The sign-out ports of one test, all writing to one [log] so the order
/// of the calls can be checked.
class _Ports {
  new({int pending = 0})
    : pending = MemoryPendingChangesRepository(count: pending) {
    auth.log = log;
  }

  final List<String> log = [];
  final FakeAuthService auth = FakeAuthService.signedIn();
  final MemoryPendingChangesRepository pending;
  late final FakeLocalDataRepository localData = FakeLocalDataRepository(
    log: log,
  );
  late final FakePushService push = FakePushService(log: log);
  late final FakePageReloader reloader = FakePageReloader(log: log);
  final FakeConsentRepository consent = FakeConsentRepository.accepted();
  final FakeUserSettingsRepository settings = FakeUserSettingsRepository();

  /// Adds `consentCancel` and `settingsCancel` to [log] when the consent
  /// and settings streams are cancelled.
  void logWatchCancels() {
    consent.onWatchCancel = () => log.add('consentCancel');
    settings.onWatchCancel = () => log.add('settingsCancel');
  }
}

/// A memory ledger whose sources add `ledgerClose` to [log] when closed.
final class _LoggingLedgerBackend implements LedgerBackend {
  new(this.log);

  final List<String> log;
  final MemoryLedgerBackend _inner = MemoryLedgerBackend(MemoryLedgerServer());

  @override
  LedgerSource source(LedgerScope scope) =>
      _LoggingLedgerSource(_inner.source(scope), log);

  @override
  LedgerWriter writer(LedgerScope scope, AccountLookup accounts) =>
      _inner.writer(scope, accounts);
}

final class _LoggingLedgerSource implements LedgerSource {
  new(this._inner, this._log);

  final LedgerSource _inner;
  final List<String> _log;

  @override
  Stream<LedgerSourceState> watch() => _inner.watch();

  @override
  Future<void> close() {
    _log.add('ledgerClose');
    return _inner.close();
  }
}

/// Record drafts in memory that add `clearDrafts` to [log] when cleared.
final class _LoggingDrafts implements RecordDraftRepository {
  new(this.log);

  final List<String> log;
  final MemoryRecordDraftRepository _inner = MemoryRecordDraftRepository();

  /// The stored drafts.
  Map<String, RecordDraft> get stored => _inner.stored;

  @override
  Future<RecordDraft?> read(String uid, String householdId) =>
      _inner.read(uid, householdId);

  @override
  Future<void> save(String uid, String householdId, RecordDraft draft) =>
      _inner.save(uid, householdId, draft);

  @override
  Future<void> clear(String uid, String householdId) =>
      _inner.clear(uid, householdId);

  @override
  Future<void> clearAll() {
    log.add('clearDrafts');
    return _inner.clearAll();
  }
}

/// The whole sign-out, in order.
const List<String> _fullSignOut = [
  'removeDeviceToken',
  'signOut',
  'clear',
  'reload',
];

Future<void> _pump(
  WidgetTester tester,
  _Ports ports, {
  Size size = _compact,
  Locale locale = fallbackLocale,
  double textScale = 1,
  PendingChangesRepository? pendingChanges,
  LedgerBackend? ledger,
  ConnectivityService? connectivity,
  SyncIssuesRepository? syncIssues,
  List<Override> overrides = const [],
}) => pumpAuthApp(
  tester,
  auth: ports.auth,
  consent: ports.consent,
  settings: ports.settings,
  localData: ports.localData,
  pendingChanges: pendingChanges ?? ports.pending,
  syncIssues: syncIssues,
  push: ports.push,
  pageReloader: ports.reloader.call,
  ledger: ledger,
  connectivity: connectivity,
  location: '/household/settings',
  overrides: overrides,
  size: size,
  locale: locale,
  textScale: textScale,
);

/// Opens S36 from S34 › Tài khoản › Đăng xuất, as on a phone.
Future<void> _openFromSettings(
  WidgetTester tester,
  AppLocalizations l10n,
) async {
  final row = find.descendant(
    of: find.byType(SettingsScreen),
    matching: find.text(l10n.signOutAction),
  );
  await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  expect(find.byType(SignOutDialog), findsOneWidget);
}

/// Opens S36 from the account menu at the foot of the sidebar.
Future<void> _openFromSidebar(
  WidgetTester tester,
  AppLocalizations l10n,
) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AppSidebarNav),
      matching: find.byIcon(Symbols.more_vert_rounded),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, l10n.signOutAction));
  await tester.pumpAndSettle();
  expect(find.byType(SignOutDialog), findsOneWidget);
}

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(SignOutDialog), matching: matching);

/// The dialog button showing [label].
Finder _button(String label) =>
    _inDialog(find.widgetWithText(TextButton, label));

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<TextButton>(_button(label)).onPressed != null;

/// The labels of the dialog buttons, in order.
List<String> _buttonLabels(WidgetTester tester) => [
  for (final button in tester.widgetList<TextButton>(
    _inDialog(find.byType(TextButton)),
  ))
    (button.child! as Text).data!,
];

SignOutPhase _phase(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(signOutControllerProvider);

/// Pumps a few frames: the progress ring never settles.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('every change synced', () {
    testWidgets('on a phone, S34 › Tài khoản › Đăng xuất opens S36; '
        'confirming signs out in order and shows S1', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports, ledger: _LoggingLedgerBackend(ports.log));
      await _openFromSettings(tester, vi);

      expect(_inDialog(find.text(vi.signOutTitle)), findsOneWidget);
      expect(_inDialog(find.text(vi.signOutBody)), findsOneWidget);
      expect(_buttonLabels(tester), [vi.commonCancel, vi.signOutAction]);
      // "Huỷ" comes first and has the focus.
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextButton>(),
        same(tester.widget<TextButton>(_button(vi.commonCancel))),
      );
      expect(ports.log, isEmpty);

      ports.logWatchCancels();
      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      // The consent and settings listeners and the ledger sync are closed
      // after signing out and before the cache is cleared.
      expect(ports.log.sublist(0, 2), ['removeDeviceToken', 'signOut']);
      expect(
        ports.log.sublist(2, 5),
        unorderedEquals(['consentCancel', 'settingsCancel', 'ledgerClose']),
      );
      expect(ports.log.sublist(5), ['clear', 'reload']);
      expect(ports.auth.user, isNull);
      expect(ports.reloader.reloads, 1);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(pathOf(tester), '/sign-in');
      expect(_phase(tester), SignOutPhase.idle);
    });

    testWidgets('empties the ads state of this device', (tester) async {
      final ports = _Ports();
      final ads = MemoryAdsStateStore()
        ..states['u1'] = const AdsState(saveCount: 3);
      await _pump(
        tester,
        ports,
        overrides: [adsStateStoreProvider.overrideWithValue(ads)],
      );
      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(ads.states, isEmpty);
    });

    testWidgets('on a wide window, the account menu at the foot of the '
        'sidebar opens S36', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports, size: _expanded);
      await _openFromSidebar(tester, vi);

      expect(_inDialog(find.text(vi.signOutTitle)), findsOneWidget);
      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('in English', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports, locale: const Locale('en'));
      await _openFromSettings(tester, en);

      expect(_inDialog(find.text(en.signOutTitle)), findsOneWidget);
      expect(_inDialog(find.text(en.signOutBody)), findsOneWidget);
      expect(_buttonLabels(tester), [en.commonCancel, en.signOutAction]);
    });

    testWidgets('the sign-out button is primary, not destructive', (
      tester,
    ) async {
      await _pump(tester, _Ports());
      await _openFromSettings(tester, vi);

      final style = Theme.of(tester.element(_button(vi.signOutAction)))
          .textButtonTheme
          .style!;
      expect(
        style.foregroundColor!.resolve(const {}),
        AppColors.defaultLight.primary,
      );
      final button = tester.widget<TextButton>(_button(vi.signOutAction));
      expect(button.style, isNull);
    });

    testWidgets('"Huỷ", the barrier and back each close S36 and call '
        'nothing', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports);

      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.commonCancel));
      await tester.pumpAndSettle();
      expect(find.byType(SignOutDialog), findsNothing);

      await _openFromSettings(tester, vi);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byType(SignOutDialog), findsNothing);

      await _openFromSettings(tester, vi);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SignOutDialog), findsNothing);

      expect(ports.log, isEmpty);
      expect(ports.auth.user, isNotNull);
      expect(pathOf(tester), '/household/settings');
      expect(_phase(tester), SignOutPhase.idle);
    });

    testWidgets('a count that rises while S36 is open switches to the '
        'unsynced content', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);
      expect(_inDialog(find.text(vi.signOutTitle)), findsOneWidget);

      ports.pending.count = 2;
      await tester.pumpAndSettle();

      expect(_inDialog(find.text(vi.signOutPendingTitle(2))), findsOneWidget);
      expect(_inDialog(find.text(vi.signOutPendingBody)), findsOneWidget);
      expect(_buttonLabels(tester), [
        vi.commonCancel,
        vi.signOutSyncThenSignOut,
      ]);
    });

    testWidgets('two quick taps sign out once', (tester) async {
      final ports = _Ports();
      ports.auth.hold = Completer<void>();
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.tap(_button(vi.signOutAction), warnIfMissed: false);
      await tester.pump();
      ports.auth.hold!.complete();
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('while signing out', () {
    testWidgets('S36 shows progress, both buttons are off, the barrier and '
        'back do nothing, and the router stays until S36 closes', (
      tester,
    ) async {
      final ports = _Ports();
      ports.localData.hold = Completer<void>();
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await _pumpFrames(tester);

      // Signed out already, the cache being cleared: no S1 yet.
      expect(ports.log, ['removeDeviceToken', 'signOut', 'clear']);
      expect(ports.auth.user, isNull);
      expect(_phase(tester), SignOutPhase.signingOut);
      expect(pathOf(tester), '/household/settings');
      expect(_inDialog(find.text(vi.signOutInProgress)), findsOneWidget);
      expect(_inDialog(find.byType(CircularProgressIndicator)), findsOneWidget);
      expect(_enabled(tester, vi.commonCancel), isFalse);
      expect(_enabled(tester, vi.signOutAction), isFalse);

      await tester.tapAt(const Offset(4, 4));
      await _pumpFrames(tester);
      expect(find.byType(SignOutDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await _pumpFrames(tester);
      expect(find.byType(SignOutDialog), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);

      ports.localData.hold!.complete();
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('a sign-in state that never says signed out delays the '
        'clearing by at most signedOutStateTimeout', (tester) async {
      final ports = _Ports();
      ports.auth.emitOnSignOut = false;
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await _pumpFrames(tester);
      expect(ports.log, ['removeDeviceToken', 'signOut']);

      await tester.pump(signedOutStateTimeout);
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(_phase(tester), SignOutPhase.idle);
    });

    for (final error in [AuthError.unknown, AuthError.networkRequired]) {
      testWidgets('a sign-out that fails with ${error.name} keeps S36 with '
          'the error, signed in and nothing cleared; trying again works', (
        tester,
      ) async {
        final ports = _Ports();
        ports.auth.errorFor = (call) =>
            call.method == FakeAuthMethod.signOut ? error : null;
        await _pump(tester, ports);
        await _openFromSettings(tester, vi);

        await tester.tap(_button(vi.signOutAction));
        await tester.pumpAndSettle();

        expect(ports.log, ['removeDeviceToken', 'signOut']);
        expect(ports.localData.clears, 0);
        expect(ports.reloader.reloads, 0);
        expect(ports.auth.user, isNotNull);
        expect(_phase(tester), SignOutPhase.failed);
        expect(find.byType(SignOutDialog), findsOneWidget);
        final failed = tester.widget<Text>(
          _inDialog(find.text(vi.signOutFailed)),
        );
        expect(failed.style!.color, AppColors.defaultLight.error);
        expect(_enabled(tester, vi.commonCancel), isTrue);
        expect(_enabled(tester, vi.signOutAction), isTrue);

        ports.auth.errorFor = (_) => null;
        await tester.tap(_button(vi.signOutAction));
        await tester.pumpAndSettle();

        expect(ports.log, ['removeDeviceToken', 'signOut', ..._fullSignOut]);
        expect(find.byType(SignInScreen), findsOneWidget);
      });
    }

    testWidgets('"Huỷ" after a failure closes S36 and forgets it', (
      tester,
    ) async {
      final ports = _Ports();
      ports.auth.errorFor = (call) =>
          call.method == FakeAuthMethod.signOut ? AuthError.unknown : null;
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      await tester.tap(_button(vi.commonCancel));
      await tester.pumpAndSettle();

      expect(find.byType(SignOutDialog), findsNothing);
      expect(_phase(tester), SignOutPhase.idle);
      await _openFromSettings(tester, vi);
      expect(_inDialog(find.text(vi.signOutFailed)), findsNothing);
    });

    testWidgets('a cache that cannot be cleared still ends on S1 and '
        'reloads', (tester) async {
      final ports = _Ports();
      ports.localData.error = Exception('broken adapter');
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(ports.reloader.reloads, 1);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('a push service that throws does not stop sign-out', (
      tester,
    ) async {
      final ports = _Ports();
      ports.push.error = Exception('broken adapter');
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('changes not synced', () {
    for (final (name, l10nOf, locale) in [
      ('vi', () => vi, const Locale('vi')),
      ('en', () => en, const Locale('en')),
    ]) {
      testWidgets('$name: only "Huỷ" and "Đồng bộ rồi đăng xuất"', (
        tester,
      ) async {
        final l10n = l10nOf();
        final ports = _Ports(pending: 3);
        await _pump(tester, ports, locale: locale);
        await _openFromSettings(tester, l10n);

        expect(
          _inDialog(find.text(l10n.signOutPendingTitle(3))),
          findsOneWidget,
        );
        expect(_inDialog(find.text(l10n.signOutPendingBody)), findsOneWidget);
        expect(_buttonLabels(tester), [
          l10n.commonCancel,
          l10n.signOutSyncThenSignOut,
        ]);
      });
    }

    test('the Vietnamese title names the count', () {
      expect(vi.signOutPendingTitle(3), 'Còn 3 thay đổi chưa đồng bộ');
      expect(en.signOutPendingTitle(1), '1 change is not synced yet');
    });

    testWidgets('"Đồng bộ rồi đăng xuất" waits as the count goes down, then '
        'signs out at 0', (tester) async {
      final ports = _Ports(pending: 3);
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);

      expect(_phase(tester), SignOutPhase.waitingForSync);
      expect(_inDialog(find.text(vi.signOutSyncing(3))), findsOneWidget);
      expect(_inDialog(find.byType(CircularProgressIndicator)), findsOneWidget);
      // Only "Huỷ" stays, and it works.
      expect(_buttonLabels(tester), [vi.commonCancel]);
      expect(_enabled(tester, vi.commonCancel), isTrue);
      expect(ports.log, isEmpty);

      ports.pending.count = 1;
      await _pumpFrames(tester);
      expect(_inDialog(find.text(vi.signOutSyncing(1))), findsOneWidget);
      expect(ports.log, isEmpty);

      ports.pending.count = 0;
      await tester.pumpAndSettle();

      expect(ports.log, _fullSignOut);
      expect(find.byType(SignOutDialog), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('while waiting it asks the outbox to settle at once when '
        'online', (tester) async {
      final ports = _Ports(pending: 3);
      await _pump(tester, ports);
      // The app settled once at start (OurMoneyApp keeps the settler).
      expect(ports.pending.settles, 1);
      await _openFromSettings(tester, vi);
      final before = ports.pending.settles;

      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);

      expect(ports.pending.settles, before + 1);
      expect(_inDialog(find.text(vi.signOutSyncing(3))), findsOneWidget);
    });

    testWidgets('offline while waiting: it says it waits for a connection, '
        'and settles once online again', (tester) async {
      final ports = _Ports(pending: 2);
      final connectivity = FakeConnectivityService.offline();
      await _pump(tester, ports, connectivity: connectivity);
      expect(ports.pending.settles, 1);
      await _openFromSettings(tester, vi);
      final before = ports.pending.settles;

      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);
      expect(
        _inDialog(find.text(vi.signOutWaitingForNetwork(2))),
        findsOneWidget,
      );
      expect(_inDialog(find.text(vi.signOutSyncing(2))), findsNothing);
      expect(ports.pending.settles, before);

      connectivity.online = true;
      await _pumpFrames(tester);
      expect(_inDialog(find.text(vi.signOutSyncing(2))), findsOneWidget);
      // The dialog's own call, and the app's on coming back online.
      expect(ports.pending.settles, before + 2);

      ports.pending.count = 0;
      await tester.pumpAndSettle();
      expect(ports.log, _fullSignOut);
      expect(ports.pending.clears, 1);
    });

    testWidgets('signing out forgets the outbox after the sign-out, before '
        'the cache goes', (tester) async {
      final ports = _Ports();
      ports.pending.onClear = () => ports.log.add('clearOutbox');
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(ports.log, [
        'removeDeviceToken',
        'signOut',
        'clearOutbox',
        'clear',
        'reload',
      ]);
    });

    testWidgets('signing out drops the record drafts of every user and '
        'household, before the cache goes', (tester) async {
      final ports = _Ports();
      final drafts = _LoggingDrafts(ports.log);
      final draft = RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 24),
        minuteOfDay: 600,
      );
      await drafts.save(testUser.uid, 'h1', draft);
      await drafts.save('someone-else', 'h2', draft);
      await pumpAuthApp(
        tester,
        auth: ports.auth,
        consent: ports.consent,
        settings: ports.settings,
        localData: ports.localData,
        pendingChanges: ports.pending,
        push: ports.push,
        pageReloader: ports.reloader.call,
        recordDrafts: drafts,
        location: '/household/settings',
      );
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(drafts.stored, isEmpty);
      expect(ports.log, [
        'removeDeviceToken',
        'signOut',
        'clearDrafts',
        'clear',
        'reload',
      ]);
    });

    testWidgets('a sign-out that fails forgets nothing', (tester) async {
      final ports = _Ports();
      ports.auth.errorFor = (call) =>
          call.method == FakeAuthMethod.signOut ? AuthError.unknown : null;
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);

      await tester.tap(_button(vi.signOutAction));
      await tester.pumpAndSettle();

      expect(_phase(tester), SignOutPhase.failed);
      expect(ports.pending.clears, 0);
    });

    testWidgets('"Huỷ" while waiting stops it: reaching 0 later calls '
        'nothing', (tester) async {
      final ports = _Ports(pending: 3);
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);

      await tester.tap(_button(vi.commonCancel));
      await tester.pumpAndSettle();
      expect(find.byType(SignOutDialog), findsNothing);
      expect(_phase(tester), SignOutPhase.idle);

      ports.pending.count = 0;
      await tester.pumpAndSettle();

      expect(ports.log, isEmpty);
      expect(ports.auth.user, isNotNull);
      expect(pathOf(tester), '/household/settings');
    });

    testWidgets('back while waiting, then 0 right away: nothing is called '
        'and the router is not frozen', (tester) async {
      final ports = _Ports(pending: 2);
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);

      // No frame between closing S36 and the count reaching 0.
      await tester.binding.handlePopRoute();
      ports.pending.count = 0;
      await tester.pumpAndSettle();

      expect(find.byType(SignOutDialog), findsNothing);
      expect(ports.log, isEmpty);
      expect(ports.auth.user, isNotNull);
      expect(_phase(tester), SignOutPhase.idle);
      expect(pathOf(tester), '/household/settings');
      // The router still follows the sign-in state.
      ports.auth.emit(null);
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('while the count is still loading, "Đăng xuất" is off and '
        'the controller waits for it', (tester) async {
      final ports = _Ports();
      final counts = StreamController<int>.broadcast();
      addTearDown(counts.close);
      await _pump(tester, ports, pendingChanges: _StreamPendingChanges(counts));
      await _openFromSettings(tester, vi);

      expect(_inDialog(find.text(vi.signOutTitle)), findsOneWidget);
      expect(_enabled(tester, vi.signOutAction), isFalse);
      expect(_enabled(tester, vi.commonCancel), isTrue);

      final controller = ProviderScope.containerOf(
        tester.element(find.byType(SignOutDialog)),
      ).read(signOutControllerProvider.notifier);
      final done = controller.signOut();
      await _pumpFrames(tester);
      expect(_phase(tester), SignOutPhase.waitingForSync);
      expect(ports.log, isEmpty);

      counts.add(0);
      await _pumpFrames(tester);
      expect(await done, isTrue);
      expect(ports.log, _fullSignOut);
    });

    testWidgets('back while waiting cancels too', (tester) async {
      final ports = _Ports(pending: 2);
      await _pump(tester, ports);
      await _openFromSettings(tester, vi);
      await tester.tap(_button(vi.signOutSyncThenSignOut));
      await _pumpFrames(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      ports.pending.count = 0;
      await tester.pumpAndSettle();

      expect(find.byType(SignOutDialog), findsNothing);
      expect(ports.log, isEmpty);
    });
  });

  group('DESIGN confirm-dialog', () {
    final frontmatter = readDesignFrontmatter();
    final tokens =
        (frontmatter['components'] as YamlMap)['confirm-dialog'] as YamlMap;

    String ref(String key, String group) {
      final match = RegExp('^\\{$group\\.([\\w-]+)\\}\$')
          .firstMatch('${tokens[key]}');
      expect(match, isNotNull, reason: '$key: ${tokens[key]}');
      return match!.group(1)!;
    }

    testWidgets('S36 uses the confirm-dialog tokens', (tester) async {
      await _pump(tester, _Ports());
      await _openFromSettings(tester, vi);

      final colors = AppColors.defaultLight;
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(ConfirmDialog),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, colors[ref('background', 'colors')]);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(radiusTokens[ref('radius', 'rounded')]!),
      );
      expect(
        decoration.boxShadow,
        AppElevation.light[ref('shadow', 'elevation')],
      );

      final padding = tester.widget<Padding>(
        find
            .descendant(of: find.byWidget(box), matching: find.byType(Padding))
            .first,
      );
      expect(
        padding.padding,
        EdgeInsets.all(spacingTokens[ref('padding', 'spacing')]!),
      );
      expect(parsePx(tokens['maxWidth']), confirmDialogMaxWidth);
      // On a phone: the window less the margin on each side.
      expect(
        tester.getSize(find.byWidget(box)).width,
        _compact.width - 2 * AppSpacing.margin,
      );

      final title = tester.widget<Text>(_inDialog(find.text(vi.signOutTitle)));
      final titleStyle =
          AppTypography.byToken[ref('titleTypography', 'typography')]!;
      expect(title.style!.fontSize, titleStyle.fontSize);
      expect(title.style!.fontWeight, titleStyle.fontWeight);
      expect(title.style!.color, colors[ref('titleColor', 'colors')]);
      final body = tester.widget<Text>(_inDialog(find.text(vi.signOutBody)));
      final bodyStyle =
          AppTypography.byToken[ref('bodyTypography', 'typography')]!;
      expect(body.style!.fontSize, bodyStyle.fontSize);
      expect(body.style!.color, colors[ref('bodyColor', 'colors')]);

      final barrier = tester
          .widgetList<ModalBarrier>(find.byType(ModalBarrier))
          .last;
      expect(
        barrier.color,
        colors[ref('scrim', 'colors')].withValues(
          alpha: (tokens['scrimOpacity'] as num).toDouble(),
        ),
      );
      expect((tokens['scrimOpacity'] as num).toDouble(), scrimOpacity);
    });

    testWidgets('on a wide window S36 is at most 560 wide', (tester) async {
      await _pump(tester, _Ports(), size: _expanded);
      await _openFromSidebar(tester, vi);

      final box = find
          .descendant(
            of: find.byType(ConfirmDialog),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getSize(box).width, confirmDialogMaxWidth);
    });

    testWidgets('S36 is a named dialog with a heading, and its buttons meet '
        'the tap target guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _Ports());
      await _openFromSettings(tester, vi);

      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(ConfirmDialog),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  (widget.properties.namesRoute ?? false),
            ),
          ),
        ),
        isSemantics(
          label: vi.signOutTitle,
          scopesRoute: true,
          namesRoute: true,
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });

    // textContrastGuideline takes the most frequent dark pixel colour in each
    // text's box. At 100 % the strokes of 14 px body text are about one pixel
    // wide, so on Linux an anti-aliasing grey can win that vote over the real
    // text colour. At 200 % (the largest text size, NFR-11) the strokes are
    // solid, and the guideline still asks 4.5:1 for 14 px text.
    testWidgets('S36 at 200 % text meets the text contrast guideline', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _Ports(), size: const Size(600, 1600), textScale: 2);
      await _openFromSettings(tester, vi);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  });

  testWidgets('S36 compact light golden', (tester) async {
    await _pump(tester, _Ports());
    await _openFromSettings(tester, vi);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/sign_out_dialog_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  group('changes that could not sync (Story 3.12)', () {
    testWidgets('S36 says how many refused changes signing out drops, every '
        'household together; the flow does not change', (tester) async {
      final ports = _Ports();
      await _pump(
        tester,
        ports,
        syncIssues: MemorySyncIssuesRepository(
          issues: SyncIssues(
            rejected: [
              refusedChange('w1', announced: true),
              refusedChange('w2', householdId: 'other', announced: true),
              // Its version is in the edit history: dropping loses nothing.
              refusedChange(
                'w3',
                reason: RejectReason.olderEdit,
                rejectedVersionWritten: true,
                announced: true,
              ),
            ],
          ),
        ),
      );
      await _openFromSettings(tester, vi);

      expect(
        _inDialog(find.text('${vi.signOutBody} ${vi.signOutRejectedBody(2)}')),
        findsOneWidget,
      );
      expect(
        vi.signOutRejectedBody(2),
        '2 thay đổi không đồng bộ được trên máy này sẽ bị bỏ khi đăng xuất.',
      );
      expect(_buttonLabels(tester), [vi.commonCancel, vi.signOutAction]);
    });

    testWidgets('nothing refused: the body as before', (tester) async {
      final ports = _Ports();
      await _pump(tester, ports, syncIssues: MemorySyncIssuesRepository());
      await _openFromSettings(tester, vi);
      expect(_inDialog(find.text(vi.signOutBody)), findsOneWidget);
    });
  });
}

/// A pending-change count that answers only when [counts] emits.
class _StreamPendingChanges implements PendingChangesRepository {
  new(this.counts);

  final StreamController<int> counts;

  @override
  Stream<int> watchCount() => counts.stream;

  @override
  Stream<PendingChanges> watch() =>
      counts.stream.map((count) => PendingChanges(byHousehold: {'h': count}));

  @override
  Future<void> discard(String householdId) async {}

  @override
  Future<List<Transaction>> unsyncedTransactionsOf(String householdId) async =>
      const [];

  @override
  Future<void> settle() async {}

  @override
  Future<void> clear() async {}
}
