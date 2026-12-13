import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_use_cases.dart';

const _household = 'h1';
const _ids = [
  '018f1b6e-7c3a-7d2b-9a4e-0123456789a1',
  '018f1b6e-7c3a-7d2b-9a4e-0123456789a2',
  '018f1b6e-7c3a-7d2b-9a4e-0123456789a3',
];

GoldTypeUseCases _useCases(
  MemoryLedgerServer server, {
  bool isOwner = true,
  String membership = 'm1',
}) {
  var next = 0;
  return GoldTypeUseCases(
    repository: MemoryGoldTypeRepository(server, isOwner: isOwner),
    writer: MemoryLedgerWriter(
      server: server,
      householdId: _household,
      uid: 'u-$membership',
      membershipId: membership,
      accountLookup: (_) => null,
    ),
    householdId: _household,
    membershipId: membership,
    newUuid: () => _ids[next++],
  );
}

void main() {
  test('the owner creates a Household gold type that every reader sees', () {
    final server = MemoryLedgerServer();
    final result = _useCases(server).createHouseholdType(
      label: ' SJC ',
      unit: GoldUnit.luong,
      priceText: '70000000,0',
      priceKey: 'sjc',
    );
    return result.then((created) async {
      final type = (created as Ok<GoldType, Failure>).value;
      expect(type.code, 'XAU-LUONG-${_ids[0]}');
      expect(type.label, 'SJC');
      expect(type.fxToMain, '70000000');
      expect(type.rateSource, RateSource.manual);
      final seen = await MemoryGoldTypeRepository(server)
          .watchHouseholdTypes(_household)
          .first;
      expect(seen, [type]);
      final stored = server.document(
        'households/$_household/currencies/${type.code}',
      );
      expect(stored?['kind'], 'gold');
      expect(stored?['unit'], 'luong');
      expect(stored?['price_key'], 'sjc');
    });
  });

  test('a non-owner is refused and nothing is written', () async {
    final server = MemoryLedgerServer();
    final result = await _useCases(
      server,
      isOwner: false,
    ).createHouseholdType(label: 'SJC', unit: GoldUnit.chi, priceText: '7');
    expect(result, const Err<GoldType, Failure>(SyncRejectedFailure()));
    expect(server.paths, isEmpty);
  });

  test('a bad label or price is refused', () async {
    final cases = _useCases(MemoryLedgerServer());
    for (final (label, price) in [('', '1'), ('x' * 41, '1'), ('SJC', '0')]) {
      final result = await cases.createHouseholdType(
        label: label,
        unit: GoldUnit.chi,
        priceText: price,
      );
      expect(result.isErr, isTrue, reason: '$label/$price');
    }
  });

  test('an edit changes the label and price, not the code', () async {
    final server = MemoryLedgerServer();
    final cases = _useCases(server);
    final created = ((await cases.createHouseholdType(
      label: 'SJC',
      unit: GoldUnit.chi,
      priceText: '7000000',
    )) as Ok<GoldType, Failure>).value;
    final edited = ((await cases.editHouseholdType(
      created,
      label: 'SJC 9999',
      priceText: '7100000',
    )) as Ok<GoldType, Failure>).value;
    expect(edited.code, created.code);
    expect(edited.unit, GoldUnit.chi);
    expect(edited.label, 'SJC 9999');
    expect(edited.fxToMain, '7100000');
  });

  test(
    'an edit keeps the price key, and the source unless the price changes',
    () async {
      final type = GoldType(
        code: 'XAU-CHI-${_ids[0]}',
        label: 'SJC',
        unit: GoldUnit.chi,
        fxToMain: '7000000',
        visibility: const GoldTypeVisibility.shared(),
        priceKey: 'sjc',
        rateSource: RateSource.market,
        rateSourceAt: DateTime.utc(2026, 12),
      );
      final server = MemoryLedgerServer();
      final cases = _useCases(server);
      await MemoryGoldTypeRepository(server)
          .createHouseholdType(_household, type);
      final renamed = ((await cases.editHouseholdType(
        type,
        label: 'SJC 9999',
        priceText: '7000000',
      )) as Ok<GoldType, Failure>).value;
      expect(renamed.priceKey, 'sjc');
      expect(renamed.rateSource, RateSource.market);
      expect(renamed.rateSourceAt, DateTime.utc(2026, 12));
      final repriced = ((await cases.editHouseholdType(
        type,
        label: 'SJC',
        priceText: '7100000',
      )) as Ok<GoldType, Failure>).value;
      expect(repriced.priceKey, 'sjc');
      expect(repriced.rateSource, RateSource.manual);
      expect(repriced.rateSourceAt, isNull);
    },
  );

  test(
    'a private gold type is written to the zone of its member only',
    () async {
      final server = MemoryLedgerServer();
      final cases = _useCases(server);
      final created = ((await cases.createPrivateType(
        label: 'Riêng',
        unit: GoldUnit.gram,
        priceText: '2000000',
      )) as Ok<GoldType, Failure>).value;
      expect(created.visibility, const GoldTypeVisibility.private('m1'));
      expect(
        server.document('households/$_household/currencies/${created.code}'),
        isNull,
      );
      expect(
        server.document(
          'households/$_household/private/m1/currencies/${created.code}',
        ),
        isNotNull,
      );
      final repository = MemoryGoldTypeRepository(server);
      expect(await repository.watchPrivateTypes(_household, 'm1').first, [
        created,
      ]);
      // Another member sees none of it, and the Household list stays empty.
      expect(
        await repository.watchPrivateTypes(_household, 'm2').first,
        isEmpty,
      );
      expect(await repository.watchHouseholdTypes(_household).first, isEmpty);
      final edited = await cases.editPrivateType(
        created,
        label: 'Riêng 2',
        priceText: '2200000',
      );
      expect((edited as Ok<GoldType, Failure>).value.label, 'Riêng 2');
      expect(
        (await repository.watchPrivateTypes(_household, 'm1').first)
            .single
            .label,
        'Riêng 2',
      );
    },
  );

  test('ISO rates in currencies are not gold types', () async {
    final server = MemoryLedgerServer()
      ..patch('households/$_household/currencies/USD', {'fx_to_main': '25000'});
    expect(
      await MemoryGoldTypeRepository(server)
          .watchHouseholdTypes(_household)
          .first,
      isEmpty,
    );
    expect(isGoldCode('USD'), isFalse);
  });
}
