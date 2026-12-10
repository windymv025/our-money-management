import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A `users/{uid}` reference whose `set` fails with [error] (or succeeds),
/// keeping every write. Only `set` and `update` are implemented.
class FakeSettingsDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  /// Creates a reference whose writes fail with [error], when not `null`.
  new(this.error);

  /// The error of every write, or `null` for success.
  final Object? error;

  /// Every write: the data and the options.
  final List<(Map<String, dynamic>, SetOptions?)> writes = [];

  /// Every `update`: the data.
  final List<Map<Object, Object?>> updates = [];

  @override
  Future<void> update(Map<Object, Object?> data) {
    updates.add(data);
    final failure = error;
    return failure == null ? Future.value() : Future.error(failure);
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) {
    writes.add((data, options));
    final failure = error;
    return failure == null ? Future.value() : Future.error(failure);
  }
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
/// A collection whose every document is [ref]; keeps the ids asked for.
class FakeSettingsCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  /// Creates the collection.
  new(this.ref);

  /// The document returned for every id.
  final FakeSettingsDoc ref;

  /// The ids asked for, in order.
  final List<String> ids = [];

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    ids.add(path!);
    return ref;
  }
}

/// A [FirebaseFirestore] whose every collection is [users]; keeps the
/// collection paths asked for.
class FakeSettingsFirestore extends Fake implements FirebaseFirestore {
  /// Creates the fake.
  new(this.users);

  /// The collection returned for every path.
  final FakeSettingsCollection users;

  /// The collection paths asked for, in order.
  final List<String> collections = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    collections.add(path);
    return users;
  }
}
