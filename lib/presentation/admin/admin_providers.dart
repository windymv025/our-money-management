import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'admin_providers.g.dart';

/// The answer of `adminGetSession`, called once when the console opens
/// (Story 18.3): the first admin Command, so the shell knows the server
/// accepts the caller. The console never reads Firestore.
@riverpod
Future<Result<AdminSession, AdminFailure>> adminSession(Ref ref) =>
    ref.watch(adminApiProvider).getSession();
