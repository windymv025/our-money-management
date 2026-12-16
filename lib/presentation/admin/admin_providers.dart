import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/admin/usage_marker.dart' show vietnamDay;
import 'package:our_money/domain/core/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'admin_providers.g.dart';

/// The answer of `adminGetSession`, called once when the console opens
/// (Story 18.3): the first admin Command, so the shell knows the server
/// accepts the caller. The console never reads Firestore.
@riverpod
Future<Result<AdminSession, AdminFailure>> adminSession(Ref ref) =>
    ref.watch(adminApiProvider).getSession();

/// How many days the overview chart covers.
const int adminChartDays = 30;

/// The stats of the last [adminChartDays] days up to yesterday (Vietnam
/// time), from `adminGetStats` (Story 18.4). The console never reads
/// Firestore. Invalidate it to load again.
@riverpod
Future<Result<AdminStats, AdminFailure>> adminStats(Ref ref) {
  final now = ref.watch(appClockProvider)();
  final to = vietnamDay(now.subtract(const Duration(days: 1)));
  final from = vietnamDay(now.subtract(const Duration(days: adminChartDays)));
  return ref.watch(adminApiProvider).getStats(from: from, to: to);
}

/// The users whose email is [query] or starts with it, from
/// `adminSearchUsers` (Story 18.5, S57). The caller checks the 3-character
/// minimum first. Invalidate it to search again.
@riverpod
Future<Result<List<AdminUserHit>, AdminFailure>> adminUserSearch(
  Ref ref,
  String query,
) => ref.watch(adminApiProvider).searchUsers(query: query);

/// The details of the user [uid], from `adminGetUser` (Story 18.5, S58).
/// Invalidate it after an action.
@riverpod
Future<Result<AdminUserDetail, AdminFailure>> adminUserDetail(
  Ref ref,
  String uid,
) => ref.watch(adminApiProvider).getUser(uid: uid);

/// The newest promo batches and, with [batchId], that batch's newest
/// redemptions, from `adminListPromoBatches` (Story 18.6, S59). Invalidate it
/// after a change.
@riverpod
Future<Result<AdminPromoList, AdminFailure>> adminPromoBatches(
  Ref ref,
  String? batchId,
) => ref.watch(adminApiProvider).listPromoBatches(batchId: batchId);

/// The open fraud flags, newest first, from `adminListFraudFlags`
/// (Story 18.7, S60). Invalidate it after a flag is resolved.
@riverpod
Future<Result<List<AdminFraudFlag>, AdminFailure>> adminFraudFlags(Ref ref) =>
    ref.watch(adminApiProvider).listFraudFlags();
