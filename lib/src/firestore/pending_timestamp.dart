import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore reports `FieldValue.serverTimestamp()` fields as `null` in local
/// snapshots until the server acknowledges the write, so readers must tolerate
/// the pending state instead of failing the whole stream.
DateTime timestampOrNow(Object? value) {
  return value is Timestamp ? value.toDate() : DateTime.now();
}
