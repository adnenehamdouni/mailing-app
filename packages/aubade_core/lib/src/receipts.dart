/// Accusés de réception (MDN, RFC 8098) et leur historique.
/// Aubade n'utilise aucun pixel espion : seul l'accusé explicite du
/// destinataire (en-tête Disposition-Notification-To) est enregistré.
class ReceiptEvent {
  const ReceiptEvent(this.messageId, this.recipient, this.readAt);
  final String messageId;
  final String recipient;
  final DateTime readAt;
}

class ReceiptHistory {
  /// [retention] null = historique illimité (« historique étendu »).
  ReceiptHistory({this.retention});
  final Duration? retention;
  final List<ReceiptEvent> _events = [];

  void add(ReceiptEvent e) => _events.add(e);

  List<ReceiptEvent> forMessage(String messageId) =>
      _events.where((e) => e.messageId == messageId).toList()
        ..sort((a, b) => a.readAt.compareTo(b.readAt));

  /// Supprime les événements plus anciens que la rétention. Renvoie le nombre supprimé.
  int prune(DateTime now) {
    if (retention == null) return 0;
    final before = _events.length;
    _events.removeWhere((e) => now.difference(e.readAt) > retention!);
    return before - _events.length;
  }

  int get length => _events.length;
}

/// Ligne d'en-tête à ajouter pour demander un accusé de lecture.
String receiptRequestHeader(String myEmail) =>
    'Disposition-Notification-To: <$myEmail>';
