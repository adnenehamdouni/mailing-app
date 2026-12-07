/// Désabonnement : en-têtes List-Unsubscribe (RFC 2369) et One-Click (RFC 8058).
enum UnsubscribeKind { oneClickHttp, http, mailto }

class UnsubscribeAction {
  const UnsubscribeAction(this.kind, this.target);
  final UnsubscribeKind kind;
  final String target;
}

/// Choisit la meilleure action : 1-clic HTTPS (POST) > lien HTTPS > mailto.
/// Ne retourne jamais de lien http non chiffré pour le 1-clic.
UnsubscribeAction? parseUnsubscribe(String? listUnsubscribe, {String? post}) {
  if (listUnsubscribe == null) return null;
  final parts = RegExp(r'<([^>]+)>')
      .allMatches(listUnsubscribe)
      .map((m) => m.group(1)!.trim())
      .toList();
  final https = parts.where((p) => p.toLowerCase().startsWith('https://'));
  final http = parts.where((p) => p.toLowerCase().startsWith('http://'));
  final mail = parts.where((p) => p.toLowerCase().startsWith('mailto:'));
  final oneClick = post != null &&
      post.toLowerCase().replaceAll(' ', '').contains('list-unsubscribe=one-click');
  if (oneClick && https.isNotEmpty) {
    return UnsubscribeAction(UnsubscribeKind.oneClickHttp, https.first);
  }
  if (https.isNotEmpty) return UnsubscribeAction(UnsubscribeKind.http, https.first);
  if (mail.isNotEmpty) return UnsubscribeAction(UnsubscribeKind.mailto, mail.first);
  if (http.isNotEmpty) return UnsubscribeAction(UnsubscribeKind.http, http.first);
  return null;
}
