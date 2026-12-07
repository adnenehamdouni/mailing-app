import 'dart:io';

import 'package:aubade_core/aubade_core.dart' as core;
import 'package:enough_mail/enough_mail.dart' as em;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'backend.dart';

/// Accès IMAP/SMTP direct (local-first : aucun serveur intermédiaire).
/// MVP : mot de passe d'application. OAuth2 prévu en phase 3.
class MailService implements MailBackend {
  MailService._();
  static final instance = MailService._();

  final _store = const FlutterSecureStorage(
    mOptions: MacOsOptions(useDataProtectionKeyChain: false),
  );
  @override
  core.MailAccount? account;
  String? _password;
  em.ImapClient? _imap;
  final Map<String, em.MimeMessage> _cache = {};

  @override
  Future<void> saveAccount(core.MailAccount a, String password) async {
    await _store.write(key: 'email', value: a.email);
    await _store.write(key: 'password', value: password);
    await _store.write(key: 'imap', value: '${a.imapHost}:${a.imapPort}');
    await _store.write(key: 'smtp', value: '${a.smtpHost}:${a.smtpPort}');
    account = a;
    _password = password;
  }

  @override
  Future<bool> restore() async {
    final email = await _store.read(key: 'email');
    final pw = await _store.read(key: 'password');
    final imap = (await _store.read(key: 'imap'))?.split(':');
    final smtp = (await _store.read(key: 'smtp'))?.split(':');
    if (email == null || pw == null || imap == null || smtp == null) {
      return false;
    }
    account = core.MailAccount(
      email: email,
      imapHost: imap[0],
      imapPort: int.parse(imap[1]),
      smtpHost: smtp[0],
      smtpPort: int.parse(smtp[1]),
    );
    _password = pw;
    return true;
  }

  @override
  Future<void> signOut() async {
    await _store.deleteAll();
    await _imap?.disconnect();
    _imap = null;
    account = null;
    _password = null;
    _cache.clear();
  }

  Future<em.ImapClient> _connect() async {
    final a = account!;
    final c = em.ImapClient(isLogEnabled: false);
    await c.connectToServer(a.imapHost, a.imapPort, isSecure: true);
    await c.login(a.email, _password!);
    return _imap = c;
  }

  @override
  Future<List<core.MailSummary>> fetchInbox({int count = 40}) async {
    final c = _imap?.isConnected == true ? _imap! : await _connect();
    await c.selectInbox();
    final r = await c.fetchRecentMessages(
        messageCount: count, criteria: 'BODY.PEEK[]');
    final out = <core.MailSummary>[];
    for (final m in r.messages) {
      final id = (m.uid ?? m.sequenceId ?? 0).toString();
      _cache[id] = m;
      final from = m.from?.isNotEmpty == true ? m.from!.first : null;
      final text = m.decodeTextPlainPart() ?? '';
      final names = m.hasAttachments()
          ? m.findContentInfo().map((c) => c.fileName).whereType<String>().toList()
          : <String>[];
      out.add(core.MailSummary(
        id: id,
        from: core.MailAddress(from?.email ?? '?', name: from?.personalName),
        subject: m.decodeSubject() ?? '(sans objet)',
        date: m.decodeDate() ?? DateTime.now(),
        preview: _take(text.replaceAll(RegExp(r'\s+'), ' ').trim(), 140),
        isRead: m.isSeen,
        hasAttachments: m.hasAttachments(),
        attachmentNames: names,
        accountId: account?.email ?? '',
        messageId: m.getHeaderValue('message-id'),
        inReplyTo: m.getHeaderValue('in-reply-to'),
        references: (m.getHeaderValue('references') ?? '')
            .split(RegExp(r'\s+'))
            .where((e) => e.isNotEmpty)
            .toList(),
        listUnsubscribe: m.getHeaderValue('list-unsubscribe'),
        listUnsubscribePost: m.getHeaderValue('list-unsubscribe-post'),
      ));
    }
    return out;
  }

  /// Corps du message : (texte, html).
  @override
  (String, String?) body(String id) {
    final m = _cache[id];
    return (m?.decodeTextPlainPart() ?? '', m?.decodeTextHtmlPart());
  }

  @override
  Future<void> markRead(String id) async {
    final m = _cache[id];
    if (m == null || _imap == null) return;
    try {
      await _imap!.store(em.MessageSequence.fromMessage(m), ['\\Seen']);
    } catch (_) {
      // Non bloquant : le marquage sera retenté à la prochaine ouverture.
    }
  }

  @override
  Future<void> send({
    required List<String> to,
    List<String> cc = const [],
    List<String> bcc = const [],
    required String subject,
    required String text,
  }) async {
    final a = account!;
    final smtp = em.SmtpClient('aubade.local', isLogEnabled: false);
    try {
      await smtp.connectToServer(a.smtpHost, a.smtpPort, isSecure: true);
      await smtp.ehlo();
      await smtp.authenticate(a.email, _password!, em.AuthMechanism.plain);
      final b = em.MessageBuilder.prepareMultipartAlternativeMessage(
          plainText: text, htmlText: null);
      b.from = [em.MailAddress(a.displayName, a.email)];
      b.to = to.map((e) => em.MailAddress(null, e)).toList();
      if (cc.isNotEmpty) b.cc = cc.map((e) => em.MailAddress(null, e)).toList();
      if (bcc.isNotEmpty) b.bcc = bcc.map((e) => em.MailAddress(null, e)).toList();
      b.subject = subject;
      await smtp.sendMessage(b.buildMimeMessage());
    } finally {
      await smtp.quit();
    }
  }

  /// RFC 8058 : POST « List-Unsubscribe=One-Click » sur le lien HTTPS.
  @override
  Future<void> unsubscribeOneClick(String url) async {
    final u = Uri.parse(url);
    if (u.scheme != 'https') throw ArgumentError('Lien non sécurisé');
    final c = HttpClient();
    try {
      final req = await c.postUrl(u);
      req.headers.contentType = ContentType('application', 'x-www-form-urlencoded');
      req.write('List-Unsubscribe=One-Click');
      final res = await req.close();
      await res.drain<void>();
      if (res.statusCode >= 400) throw HttpException('HTTP ${res.statusCode}');
    } finally {
      c.close();
    }
  }
}

String _take(String s, int n) => s.length <= n ? s : s.substring(0, n);
