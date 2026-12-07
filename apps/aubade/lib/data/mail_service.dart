import 'package:aubade_core/aubade_core.dart' as core;
import 'package:enough_mail/enough_mail.dart' as em;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Accès IMAP/SMTP direct (local-first : aucun serveur intermédiaire).
/// MVP : mot de passe d'application. OAuth2 prévu en phase 2.
class MailService {
  MailService._();
  static final instance = MailService._();

  final _store = const FlutterSecureStorage(
    mOptions: MacOsOptions(useDataProtectionKeyChain: false),
  );
  core.MailAccount? account;
  String? _password;
  em.ImapClient? _imap;
  final Map<String, em.MimeMessage> _cache = {};

  Future<void> saveAccount(core.MailAccount a, String password) async {
    await _store.write(key: 'email', value: a.email);
    await _store.write(key: 'password', value: password);
    await _store.write(key: 'imap', value: '${a.imapHost}:${a.imapPort}');
    await _store.write(key: 'smtp', value: '${a.smtpHost}:${a.smtpPort}');
    account = a;
    _password = password;
  }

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
      out.add(core.MailSummary(
        id: id,
        from: core.MailAddress(from?.email ?? '?', name: from?.personalName),
        subject: m.decodeSubject() ?? '(sans objet)',
        date: m.decodeDate() ?? DateTime.now(),
        preview: text.replaceAll(RegExp(r'\s+'), ' ').trim().take(140),
        isRead: m.isSeen,
        hasAttachments: m.hasAttachments(),
        messageId: m.getHeaderValue('message-id'),
        inReplyTo: m.getHeaderValue('in-reply-to'),
        references: (m.getHeaderValue('references') ?? '')
            .split(RegExp(r'\s+'))
            .where((e) => e.isNotEmpty)
            .toList(),
        listUnsubscribe: m.getHeaderValue('list-unsubscribe'),
      ));
    }
    return out;
  }

  /// Corps du message : (texte, html).
  (String, String?) body(String id) {
    final m = _cache[id];
    return (m?.decodeTextPlainPart() ?? '', m?.decodeTextHtmlPart());
  }

  Future<void> markRead(String id) async {
    final m = _cache[id];
    if (m == null || _imap == null) return;
    await _imap!.store(em.MessageSequence.fromMessage(m), ['\\Seen']);
  }

  Future<void> send(
      {required List<String> to, required String subject, required String text}) async {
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
      b.subject = subject;
      await smtp.sendMessage(b.buildMimeMessage());
    } finally {
      await smtp.quit();
    }
  }
}

extension _Take on String {
  String take(int n) => length <= n ? this : substring(0, n);
}
