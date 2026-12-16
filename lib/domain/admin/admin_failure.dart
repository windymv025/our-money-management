/// Why an admin Command did not complete (Story 18.3, AD-34).
enum AdminFailure {
  /// The sign-in is too old: sign in again, then retry once (`reauth`).
  reauth,

  /// The caller has no `admin` claim.
  permissionDenied,

  /// The device could not reach the Command.
  networkRequired,

  /// The user, source or document the Command names does not exist.
  notFound,

  /// The object is not in a state that allows it: a store source to revoke,
  /// a source already revoked, the admin's own account to lock.
  failedPrecondition,

  /// The request was not accepted (a missing or too long reason).
  invalid,

  /// Anything else; the details stay on the server.
  unknown,
}

/// The answer of `adminGetSession`: the caller is an admin.
class AdminSession {
  /// Creates the session.
  const new({required this.admin});

  /// Whether the server accepted the caller as an admin.
  final bool admin;
}
