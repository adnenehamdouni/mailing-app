import 'models.dart';

/// Requête structurée issue de la saisie de l'utilisateur ou d'une traduction
/// IA optionnelle (« les factures de Léa le mois dernier » → [SearchQuery]).
class SearchQuery {
  const SearchQuery({
    this.terms = const [],
    this.from,
    this.subject,
    this.hasAttachment = false,
    this.unreadOnly = false,
    this.after,
    this.before,
  });
  final List<String> terms;
  final String? from, subject;
  final bool hasAttachment, unreadOnly;
  final DateTime? after, before;

  /// Syntaxe : mots libres, from:x, subject:x, has:attachment, is:unread,
  /// after:2026-12-01, before:2026-12-31. Les guillemets groupent un terme.
  factory SearchQuery.parse(String input) {
    final terms = <String>[];
    String? from, subject;
    var att = false, unread = false;
    DateTime? after, before;
    final tokens = RegExp(r'(\w+:)?"[^"]*"|\S+').allMatches(input);
    for (final t in tokens) {
      var s = t.group(0)!;
      final i = s.indexOf(':');
      final key = i > 0 ? s.substring(0, i).toLowerCase() : '';
      final val = (i > 0 ? s.substring(i + 1) : s).replaceAll('"', '');
      switch (key) {
        case 'from':
          from = val.toLowerCase();
        case 'subject':
          subject = val.toLowerCase();
        case 'has':
          if (val == 'attachment') att = true;
        case 'is':
          if (val == 'unread') unread = true;
        case 'after':
          after = DateTime.tryParse(val);
        case 'before':
          before = DateTime.tryParse(val);
        default:
          s = s.replaceAll('"', '').toLowerCase();
          if (s.isNotEmpty) terms.add(s);
      }
    }
    return SearchQuery(
        terms: terms,
        from: from,
        subject: subject,
        hasAttachment: att,
        unreadOnly: unread,
        after: after,
        before: before);
  }
}

class SearchHit {
  SearchHit(this.message, this.score);
  final MailSummary message;
  final int score;
}

/// Recherche locale (le futur index SQLite FTS5 implémentera la même interface).
List<SearchHit> searchMessages(List<MailSummary> all, SearchQuery q) {
  final hits = <SearchHit>[];
  for (final m in all) {
    if (q.unreadOnly && m.isRead) continue;
    if (q.hasAttachment && !m.hasAttachments) continue;
    if (q.after != null && m.date.isBefore(q.after!)) continue;
    if (q.before != null && m.date.isAfter(q.before!)) continue;
    final from = '${m.from.name ?? ''} ${m.from.email}'.toLowerCase();
    if (q.from != null && !from.contains(q.from!)) continue;
    final subj = m.subject.toLowerCase();
    if (q.subject != null && !subj.contains(q.subject!)) continue;
    var score = 0;
    var ok = true;
    final prev = m.preview.toLowerCase();
    for (final t in q.terms) {
      if (subj.contains(t)) {
        score += 3;
      } else if (from.contains(t)) {
        score += 2;
      } else if (prev.contains(t)) {
        score += 1;
      } else {
        ok = false;
        break;
      }
    }
    if (ok) hits.add(SearchHit(m, score));
  }
  hits.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : b.message.date.compareTo(a.message.date);
  });
  return hits;
}
