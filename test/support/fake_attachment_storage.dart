import 'dart:typed_data';

import 'package:our_money/services/attachment_storage.dart';

/// An [AttachmentStorage] in memory for tests: files by path, with switches
/// that make every call fail, and a log of the calls.
class FakeAttachmentStorage implements AttachmentStorage {
  /// Creates an empty store that takes everything.
  new();

  /// The files by path.
  final Map<String, Uint8List> files = {};

  /// Whether every call fails (no network, or refused by the rules).
  bool failing = false;

  /// The paths put, in order, successful or not.
  final List<String> puts = [];

  /// The paths deleted, in order, successful or not.
  final List<String> deletes = [];

  /// The (from, to) paths copied, in order, successful or not.
  final List<(String, String)> copies = [];

  /// A path whose put throws, or `null`.
  String? throwOn;

  /// Runs before each put and is waited for, or `null`.
  Future<void> Function()? beforePut;

  /// Whether a put waits on [beforePut].
  bool putting = false;

  /// The paths downloaded, in order.
  final List<String> downloads = [];

  @override
  Future<bool> put(String path, Uint8List bytes) async {
    puts.add(path);
    if (path == throwOn) throw StateError('boom');
    if (beforePut != null) {
      putting = true;
      await beforePut!();
      putting = false;
    }
    if (failing) return false;
    files[path] = bytes;
    return true;
  }

  @override
  Future<bool> copy(String from, String to) async {
    copies.add((from, to));
    final bytes = files[from];
    if (failing || bytes == null) return false;
    files[to] = bytes;
    return true;
  }

  @override
  Future<bool> delete(String path) async {
    deletes.add(path);
    if (failing) return false;
    files.remove(path);
    return true;
  }

  @override
  Future<Uint8List?> download(String path) async {
    downloads.add(path);
    return failing ? null : files[path];
  }
}
