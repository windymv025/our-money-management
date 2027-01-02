/// What the router does with a location of the admin console.
enum AdminGate {
  /// Open it.
  allow,

  /// The claim is not known yet: wait on the splash screen.
  wait,

  /// Go to the book.
  deny,
}

/// The gate of `/admin` (Story 18.3, AD-34): the console opens only in a
/// build that has it ([enabled]), for a caller whose refreshed ID token carries the `admin`
/// claim ([isAdmin], `null` while it is not known).
AdminGate adminGate({required bool enabled, required bool? isAdmin}) {
  if (!enabled) return AdminGate.deny;
  if (isAdmin == null) return AdminGate.wait;
  return isAdmin ? AdminGate.allow : AdminGate.deny;
}
