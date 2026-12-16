import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/value_list.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'templates_providers.g.dart';

/// The live templates of the open household in the order of S31
/// ([liveTemplates]): `==` by value, so a change elsewhere in the ledger
/// notifies nobody.
@riverpod
ValueList<TransactionTemplate> templateList(Ref ref) =>
    ValueList(liveTemplates(ref.watch(bookSnapshotProvider)));
