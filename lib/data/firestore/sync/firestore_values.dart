import 'package:cloud_firestore/cloud_firestore.dart';

/// A document's [data] as the DTOs read it: every `Timestamp` becomes a UTC
/// `DateTime`, in nested maps and lists too. The reverse of
/// `firestoreData`.
Map<String, Object?> dataFromFirestore(Map<String, Object?> data) => {
  for (final entry in data.entries) entry.key: _plainValue(entry.value),
};

Object? _plainValue(Object? value) => switch (value) {
  final Timestamp moment => moment.toDate().toUtc(),
  final Map<Object?, Object?> map => {
    for (final entry in map.entries) '${entry.key}': _plainValue(entry.value),
  },
  final List<Object?> list => [for (final item in list) _plainValue(item)],
  _ => value,
};

/// [moment] in microseconds since the epoch, read straight from its
/// seconds and nanoseconds, so it is exact on web too, where a `DateTime`
/// keeps only milliseconds.
int microsOf(Timestamp moment) =>
    moment.seconds * Duration.microsecondsPerSecond +
    moment.nanoseconds ~/ 1000;

/// The `Timestamp` of [micros] microseconds since the epoch, exactly.
Timestamp timestampOfMicros(int micros) {
  final seconds = micros ~/ Duration.microsecondsPerSecond;
  final rest = micros - seconds * Duration.microsecondsPerSecond;
  return Timestamp(seconds, rest * 1000);
}
