/// File d'envoi : envoi différé (annulation) et envoi programmé.
enum OutboxState { queued, sent, cancelled, failed }

class OutboxItem {
  OutboxItem({
    required this.id,
    required this.to,
    required this.subject,
    required this.body,
    required this.sendAt,
    this.cc = const [],
    this.bcc = const [],
    this.state = OutboxState.queued,
    this.attempts = 0,
  });
  final String id, subject, body;
  final List<String> to, cc, bcc;
  final DateTime sendAt;
  OutboxState state;
  int attempts;
}

/// Réglages « Auto CC/BCC » par compte.
class AutoCopyPolicy {
  const AutoCopyPolicy({this.cc = const [], this.bcc = const []});
  final List<String> cc, bcc;

  /// Ajoute les copies automatiques sans doublon ni auto-référence.
  ({List<String> cc, List<String> bcc}) apply(
      List<String> to, List<String> existingCc, List<String> existingBcc) {
    final seen = {...to.map((e) => e.toLowerCase())};
    List<String> merge(List<String> a, List<String> b) {
      final out = <String>[];
      for (final e in [...a, ...b]) {
        if (seen.add(e.toLowerCase())) out.add(e);
      }
      return out;
    }

    return (cc: merge(existingCc, cc), bcc: merge(existingBcc, bcc));
  }
}

class Outbox {
  final List<OutboxItem> _items = [];
  static const maxAttempts = 3;

  void enqueue(OutboxItem i) => _items.add(i);

  bool cancel(String id, DateTime now) {
    for (final i in _items) {
      if (i.id == id && i.state == OutboxState.queued && i.sendAt.isAfter(now)) {
        i.state = OutboxState.cancelled;
        return true;
      }
    }
    return false;
  }

  List<OutboxItem> due(DateTime now) => _items
      .where((i) => i.state == OutboxState.queued && !i.sendAt.isAfter(now))
      .toList()
    ..sort((a, b) => a.sendAt.compareTo(b.sendAt));

  void markSent(String id) => _find(id).state = OutboxState.sent;

  /// Échec : réessaie jusqu'à [maxAttempts] puis abandonne.
  void markFailed(String id) {
    final i = _find(id);
    i.attempts++;
    if (i.attempts >= maxAttempts) i.state = OutboxState.failed;
  }

  OutboxItem _find(String id) => _items.firstWhere((e) => e.id == id);
  List<OutboxItem> get all => List.unmodifiable(_items);
}
