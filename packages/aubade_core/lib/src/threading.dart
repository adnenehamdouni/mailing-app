import 'models.dart';

final _prefix = RegExp(r'^\s*((re|fwd?|tr|aw|sv)\s*(\[\d+\])?\s*:\s*)+',
    caseSensitive: false);

/// Retire les préfixes Re:/Fwd:/TR: pour comparer les sujets.
String normalizeSubject(String s) =>
    s.replaceFirst(_prefix, '').trim().toLowerCase();

class MailThread {
  MailThread(this.messages);
  final List<MailSummary> messages;
  MailSummary get latest =>
      messages.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
  int get unread => messages.where((m) => !m.isRead).length;
  bool get pinned => messages.any((m) => m.isPinned);
  String get subject => latest.subject;
}

/// Regroupe en fils : d'abord par chaînage Message-ID / In-Reply-To /
/// References, puis par sujet normalisé. Tri : épinglés, puis plus récent.
List<MailThread> groupThreads(List<MailSummary> input) {
  final parent = <int, int>{};
  int find(int x) {
    while (parent[x] != x) {
      parent[x] = parent[parent[x]!]!;
      x = parent[x]!;
    }
    return x;
  }

  void union(int a, int b) {
    final ra = find(a), rb = find(b);
    if (ra != rb) parent[ra] = rb;
  }

  for (var i = 0; i < input.length; i++) {
    parent[i] = i;
  }
  final byId = <String, int>{};
  for (var i = 0; i < input.length; i++) {
    final id = input[i].messageId;
    if (id != null) byId[id] = i;
  }
  final bySubject = <String, int>{};
  for (var i = 0; i < input.length; i++) {
    final m = input[i];
    for (final ref in [if (m.inReplyTo != null) m.inReplyTo!, ...m.references]) {
      final j = byId[ref];
      if (j != null) union(i, j);
    }
    final key = normalizeSubject(m.subject);
    if (key.isNotEmpty) {
      final j = bySubject[key];
      // Le regroupement par sujet n'est appliqué que pour une réponse.
      final isReply = _prefix.hasMatch(m.subject) || m.inReplyTo != null;
      if (j != null && (isReply || _prefix.hasMatch(input[j].subject))) {
        union(i, j);
      }
      bySubject.putIfAbsent(key, () => i);
    }
  }
  final groups = <int, List<MailSummary>>{};
  for (var i = 0; i < input.length; i++) {
    groups.putIfAbsent(find(i), () => []).add(input[i]);
  }
  final threads = groups.values.map(MailThread.new).toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.latest.date.compareTo(a.latest.date);
    });
  return threads;
}
