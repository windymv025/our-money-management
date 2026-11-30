import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/app_restart_scope.dart';
import 'package:our_money/app/providers.dart';

import '../support/fake_local_data_repository.dart';

/// Every event of a test, in order: `build`, `dispose`, `stopped`.
final List<String> _log = [];

/// A counter that logs when it is built and disposed.
class _Counter extends Notifier<int> {
  @override
  int build() {
    _log.add('build');
    ref.onDispose(() => _log.add('dispose'));
    return 0;
  }

  void increment() => state++;
}

final _counterProvider = NotifierProvider<_Counter, int>(_Counter.new);

/// A value the scope's overrides set.
final _labelProvider = Provider<String>((ref) => 'default');

/// Shows the counter and the label; keeps its [WidgetRef] in [refs].
class _Probe extends ConsumerWidget {
  const new(this.refs);

  final List<WidgetRef> refs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    refs.add(ref);
    return Text(
      '${ref.watch(_counterProvider)} ${ref.watch(_labelProvider)}',
      textDirection: TextDirection.ltr,
    );
  }
}

void main() {
  setUp(_log.clear);

  Future<List<WidgetRef>> pumpScope(
    WidgetTester tester, {
    bool isWeb = false,
    FakePageReloader? reloader,
  }) async {
    final refs = <WidgetRef>[];
    await tester.pumpWidget(
      AppRestartScope(
        isWeb: isWeb,
        reload: (reloader ?? FakePageReloader()).call,
        overrides: [_labelProvider.overrideWithValue('overridden')],
        child: _Probe(refs),
      ),
    );
    return refs;
  }

  /// Runs [restarter] with [whileStopped], pumping the frame it waits for.
  Future<void> restart(
    WidgetTester tester,
    AppRestarter restarter,
    Future<void> Function() whileStopped,
  ) async {
    final running = restarter(whileStopped);
    await tester.pump();
    await tester.pump();
    await running;
    await tester.pump();
  }

  testWidgets('a restart disposes every provider before whileStopped, then '
      'builds a new scope with the same overrides', (tester) async {
    final reloader = FakePageReloader();
    final refs = await pumpScope(tester, reloader: reloader);
    refs.last.read(_counterProvider.notifier).increment();
    await tester.pump();
    expect(find.text('1 overridden'), findsOneWidget);

    final stopped = Completer<void>();
    late Future<void> restart;
    restart = refs.last.read(appRestarterProvider)(() {
      _log.add('stopped');
      return stopped.future;
    });
    await tester.pump();
    await tester.pump();

    // Stopped: only a plain background, every provider gone.
    expect(find.byType(_Probe), findsNothing);
    expect(find.byType(ColoredBox), findsOneWidget);
    expect(_log, ['build', 'dispose', 'stopped']);

    stopped.complete();
    await restart;
    await tester.pump();

    expect(find.text('0 overridden'), findsOneWidget);
    expect(_log, ['build', 'dispose', 'stopped', 'build']);
    expect(reloader.reloads, 0);
  });

  testWidgets('the new scope restarts too', (tester) async {
    final refs = await pumpScope(tester);
    await restart(tester, refs.last.read(appRestarterProvider), () async {});
    final localData = FakeLocalDataRepository();

    await restart(
      tester,
      refs.last.read(appRestarterProvider),
      localData.clear,
    );

    expect(localData.clears, 1);
    expect(find.text('0 overridden'), findsOneWidget);
  });

  testWidgets('a call while one runs waits for it and runs nothing more', (
    tester,
  ) async {
    final refs = await pumpScope(tester);
    final restarter = refs.last.read(appRestarterProvider);
    final stopped = Completer<void>();
    var runs = 0;

    final first = restarter(() {
      runs++;
      return stopped.future;
    });
    final second = restarter(() async => runs++);
    await tester.pump();
    await tester.pump();
    stopped.complete();
    await Future.wait([first, second]);
    await tester.pump();

    expect(runs, 1);
    expect(find.byType(_Probe), findsOneWidget);
  });

  testWidgets('a whileStopped that throws still restarts', (tester) async {
    final refs = await pumpScope(tester);

    await restart(
      tester,
      refs.last.read(appRestarterProvider),
      () => Future.error(StateError('x')),
    );

    expect(find.text('0 overridden'), findsOneWidget);
  });

  testWidgets('on web: reloads the page instead of building again', (
    tester,
  ) async {
    final reloader = FakePageReloader(log: _log);
    final refs = await pumpScope(tester, isWeb: true, reloader: reloader);

    await restart(
      tester,
      refs.last.read(appRestarterProvider),
      () async => _log.add('stopped'),
    );

    expect(reloader.reloads, 1);
    expect(_log, ['build', 'dispose', 'stopped', 'reload']);
    expect(find.byType(_Probe), findsNothing);
  });

  test('without the scope, the restarter only runs whileStopped', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    var runs = 0;

    await container.read(appRestarterProvider)(() async => runs++);

    expect(runs, 1);
  });
}
