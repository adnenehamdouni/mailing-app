import 'models.dart';

class Contact {
  Contact(this.email, {this.name, this.sent = 0, this.received = 0, this.lastSeen});
  final String email;
  String? name;
  int sent, received;
  DateTime? lastSeen;
  int get score => sent * 3 + received;
}

/// Carnet local construit à partir des messages (aucune donnée externe).
class ContactBook {
  final Map<String, Contact> _c = {};

  void learnReceived(MailSummary m) {
    final k = m.from.email.toLowerCase();
    final c = _c.putIfAbsent(k, () => Contact(k, name: m.from.name));
    c.received++;
    if ((c.name ?? '').isEmpty) c.name = m.from.name;
    if (c.lastSeen == null || m.date.isAfter(c.lastSeen!)) c.lastSeen = m.date;
  }

  void learnSent(String email, DateTime when) {
    final k = email.toLowerCase();
    final c = _c.putIfAbsent(k, () => Contact(k));
    c.sent++;
    if (c.lastSeen == null || when.isAfter(c.lastSeen!)) c.lastSeen = when;
  }

  /// Suggestions de saisie : préfixe sur nom ou adresse, triées par score.
  List<Contact> suggest(String prefix, {int limit = 5}) {
    final p = prefix.toLowerCase();
    if (p.isEmpty) return [];
    return (_c.values
            .where((c) =>
                c.email.startsWith(p) || (c.name ?? '').toLowerCase().startsWith(p))
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score)))
        .take(limit)
        .toList();
  }

  /// Destinataires habituels, pour `checkRecipients` (anti-erreur d'envoi).
  List<String> frequentRecipients({int minSent = 2}) =>
      _c.values.where((c) => c.sent >= minSent).map((c) => c.email).toList();

  Contact? byEmail(String e) => _c[e.toLowerCase()];
  int get length => _c.length;
}
