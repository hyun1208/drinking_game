String nextTurnUid({required List<String> order, required String currentUid}) {
  if (order.isEmpty) return currentUid;
  final index = order.indexOf(currentUid);
  if (index < 0) return order.first;
  return order[(index + 1) % order.length];
}

List<String> neighborUids({
  required List<String> order,
  required String uid,
}) {
  if (order.length < 2) return const [];
  final index = order.indexOf(uid);
  if (index < 0) return const [];
  final left = order[(index - 1 + order.length) % order.length];
  final right = order[(index + 1) % order.length];
  if (left == right) return [left];
  return [left, right];
}
