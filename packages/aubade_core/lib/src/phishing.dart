import 'models.dart';

enum RiskLevel { none, low, high }

class RiskFinding {
  const RiskFinding(this.level, this.code, this.message);
  final RiskLevel level;
  final String code;
  final String message;
}

int levenshtein(String a, String b) {
  if (a == b) return 0;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Heuristiques locales (aucune donnée envoyée à un serveur) :
/// 1. nom affiché contenant une adresse d'un autre domaine ;
/// 2. domaine proche d'un contact connu (homoglyphes / faute de frappe) ;
/// 3. lien dont le texte affiché pointe vers un autre domaine ;
/// 4. destinataire dont le domaine est proche d'un domaine déjà utilisé (anti-erreur d'envoi).
List<RiskFinding> analyzeSender(MailAddress from,
    {Iterable<String> knownDomains = const []}) {
  final out = <RiskFinding>[];
  final shown = RegExp(r'[\w.+-]+@([\w-]+(?:\.[\w-]+)+)')
      .firstMatch(from.name ?? '');
  if (shown != null && shown.group(1)!.toLowerCase() != from.domain) {
    out.add(const RiskFinding(RiskLevel.high, 'display-name-mismatch',
        "Le nom affiché contient une adresse d'un autre domaine."));
  }
  for (final d in knownDomains) {
    final dd = d.toLowerCase();
    if (dd != from.domain &&
        (dd.length - from.domain.length).abs() <= 1 &&
        levenshtein(dd, from.domain) <= 1) {
      out.add(RiskFinding(RiskLevel.high, 'lookalike-domain',
          'Le domaine ressemble à $dd sans être identique.'));
    }
  }
  return out;
}

/// Vérifie un lien HTML : <a href="...">texte</a>.
RiskFinding? analyzeLink(String href, String text) {
  final h = Uri.tryParse(href)?.host.toLowerCase() ?? '';
  final t = RegExp(r'(?:https?://)?((?:[\w-]+\.)+[a-z]{2,})', caseSensitive: false)
      .firstMatch(text);
  if (h.isEmpty || t == null) return null;
  final shown = t.group(1)!.toLowerCase();
  bool same(String a, String b) => a == b || a.endsWith('.$b') || b.endsWith('.$a');
  return same(h, shown)
      ? null
      : RiskFinding(RiskLevel.high, 'link-mismatch',
          'Le lien affiche $shown mais mène à $h.');
}

/// Anti-erreur d'envoi : adresse proche, sans être identique, d'un destinataire habituel.
List<RiskFinding> checkRecipients(List<String> recipients,
    Iterable<String> frequentRecipients) {
  final out = <RiskFinding>[];
  final freq = frequentRecipients.map((e) => e.toLowerCase()).toSet();
  for (final r in recipients.map((e) => e.toLowerCase())) {
    if (freq.contains(r)) continue;
    for (final f in freq) {
      if ((f.length - r.length).abs() <= 1 && levenshtein(f, r) == 1) {
        out.add(RiskFinding(RiskLevel.low, 'misdirection',
            'Vouliez-vous écrire à $f plutôt qu\'à $r ?'));
        break;
      }
    }
  }
  return out;
}
