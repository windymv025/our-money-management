import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/admin_api.dart';

/// An [AdminApi] for tests: the claim is [admin], `getSession` answers the
/// first of [sessionAnswers] each call (the last one repeats), and the calls
/// are counted.
class FakeAdminApi implements AdminApi {
  /// Creates the fake.
  new({
    this.admin = true,
    List<Result<AdminSession, AdminFailure>>? sessionAnswers,
  }) : sessionAnswers = sessionAnswers ?? [const Ok(AdminSession(admin: true))];

  /// Whether the ID token has the claim.
  bool admin;

  /// The answers of `getSession`, in order; the last one repeats.
  final List<Result<AdminSession, AdminFailure>> sessionAnswers;

  /// Number of `getSession` calls.
  int sessionCalls = 0;

  /// The `refresh` argument of every `hasAdminClaim` call.
  final List<bool> claimRefreshes = [];

  @override
  Future<bool> hasAdminClaim({bool refresh = false}) async {
    claimRefreshes.add(refresh);
    return admin;
  }

  @override
  Future<Result<AdminSession, AdminFailure>> getSession() async {
    final index = sessionCalls < sessionAnswers.length
        ? sessionCalls
        : sessionAnswers.length - 1;
    sessionCalls++;
    return sessionAnswers[index];
  }
}
