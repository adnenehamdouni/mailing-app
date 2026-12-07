import 'package:aubade_core/aubade_core.dart';

var _fail = 0, _n = 0;
void check(String name, bool ok) {
  _n++;
  if (!ok) {
    _fail++;
    print('FAIL $name');
  }
}

MailSummary msg(String id, String subj, int min,
        {String? mid, String? irt, String from = 'a@x.fr', bool pin = false, String? unsub}) =>
    MailSummary(
        id: id,
        from: MailAddress(from),
        subject: subj,
        date: DateTime(2026, 12, 6, 12, min),
        messageId: mid,
        inReplyTo: irt,
        isPinned: pin,
        listUnsubscribe: unsub);

void main() {
  check('subject', normalizeSubject('RE: Fwd: TR : Hello') == 'hello');
  final t = groupThreads([
    msg('1', 'Projet', 1, mid: '<1>'),
    msg('2', 'Re: Projet', 5, mid: '<2>', irt: '<1>'),
    msg('3', 'Autre', 9, mid: '<3>'),
    msg('4', 'Re: Projet', 7),
  ]);
  check('threads count', t.length == 2);
  check('thread size', t.any((x) => x.messages.length == 3));
  check('order', t.first.subject == 'Autre');
  final p = groupThreads([msg('1', 'A', 1), msg('2', 'B', 2, pin: true)]);
  check('pinned first', p.first.subject == 'B');
  check('nosub-merge', groupThreads([msg('1', 'Hello', 1), msg('2', 'Hello', 2)]).length == 2);

  final r = Rule(name: 'news', conditions: [RuleCondition(RuleField.unsubscribe, RuleOp.isTrue)], actions: [RuleAction.markRead], label: 'Promo');
  final res = applyRules([r], [msg('1', 'x', 1, unsub: '<mailto:u@x>'), msg('2', 'y', 2)]);
  check('rules', res.length == 1 && res.first.labels.contains('Promo'));
  check('graymail', grayMail([msg('1', 'x', 1, unsub: 'u')]).length == 1);
  check('empty rule', !Rule(name: 'e', conditions: [], actions: [RuleAction.pin]).appliesTo(msg('1', 'x', 1)));

  final now = DateTime(2026, 12, 6, 14, 30); // dimanche
  check('tonight', snoozeUntil(SnoozePreset.tonight, now) == DateTime(2026, 12, 6, 20));
  check('tomorrow', snoozeUntil(SnoozePreset.tomorrowMorning, now) == DateTime(2026, 12, 7, 8));
  check('weekend', snoozeUntil(SnoozePreset.thisWeekend, now).weekday == DateTime.saturday);
  check('nextweek', snoozeUntil(SnoozePreset.nextWeek, now) == DateTime(2026, 12, 7, 8));
  check('due', dueSnoozes([SnoozeEntry('a', now), SnoozeEntry('b', now.add(const Duration(hours: 1)))], now).length == 1);
  check('undo', !isReadyToSend(now, now.add(const Duration(seconds: 2))) && isReadyToSend(now, now.add(const Duration(seconds: 5))));

  const tpl = MailTemplate('x', 'Re {{sujet}}', 'Bonjour {{ prenom }}, {{inconnu}}');
  check('tpl', tpl.renderBody({'prenom': 'Léa'}) == 'Bonjour Léa, {{inconnu}}');

  check('lev', levenshtein('kitten', 'sitting') == 3);
  check('displayname', analyzeSender(const MailAddress('x@evil.ru', name: 'banque@bnp.fr')).any((f) => f.code == 'display-name-mismatch'));
  check('lookalike', analyzeSender(const MailAddress('a@paypa1.com'), knownDomains: ['paypal.com']).any((f) => f.code == 'lookalike-domain'));
  check('clean', analyzeSender(const MailAddress('a@paypal.com'), knownDomains: ['paypal.com']).isEmpty);
  check('link', analyzeLink('https://evil.ru/x', 'https://www.bnp.fr/login') != null);
  check('link ok', analyzeLink('https://www.bnp.fr/a', 'bnp.fr') == null);
  check('misdirect', checkRecipients(['jean.dupond@x.fr'], ['jean.dupont@x.fr']).length == 1);
  check('guess', MailAccount.guess('a@gmail.com')?.imapHost == 'imap.gmail.com' && MailAccount.guess('a@inconnu.io') == null);

  final base = [
    MailSummary(id: '1', from: const MailAddress('lea@x.fr', name: 'Léa Martin'), subject: 'Facture décembre', date: DateTime(2026, 12, 3), preview: 'ci-joint le devis', hasAttachments: true),
    MailSummary(id: '2', from: const MailAddress('bob@y.fr'), subject: 'Réunion', date: DateTime(2026, 11, 20), preview: 'facture à valider', isRead: true),
    MailSummary(id: '3', from: const MailAddress('news@z.fr'), subject: 'Promo', date: DateTime(2026, 12, 5)),
  ];
  check('search terms', searchMessages(base, SearchQuery.parse('facture')).map((h) => h.message.id).toList().join() == '12');
  check('search from', searchMessages(base, SearchQuery.parse('from:lea')).length == 1);
  check('search attachment', searchMessages(base, SearchQuery.parse('has:attachment')).length == 1);
  check('search unread', searchMessages(base, SearchQuery.parse('is:unread')).length == 2);
  check('search date', searchMessages(base, SearchQuery.parse('after:2026-12-01')).length == 2);
  check('search quoted', searchMessages(base, SearchQuery.parse('subject:"facture décembre"')).length == 1);
  check('search none', searchMessages(base, SearchQuery.parse('introuvable')).isEmpty);

  final h = ReceiptHistory(retention: const Duration(days: 30));
  h.add(ReceiptEvent('a', 'x@y.fr', DateTime(2026, 10, 1)));
  h.add(ReceiptEvent('a', 'z@y.fr', DateTime(2026, 12, 5)));
  check('receipts for', h.forMessage('a').length == 2);
  check('receipts prune', h.prune(DateTime(2026, 12, 6)) == 1 && h.length == 1);
  final unlimited = ReceiptHistory()..add(ReceiptEvent('a', 'x', DateTime(2020)));
  check('receipts unlimited', unlimited.prune(DateTime(2026)) == 0);
  check('receipt header', receiptRequestHeader('me@x.fr') == 'Disposition-Notification-To: <me@x.fr>');

  // --- Désabonnement
  final u1 = parseUnsubscribe('<mailto:u@x.fr>, <https://x.fr/u?id=1>', post: 'List-Unsubscribe=One-Click');
  check('unsub oneclick', u1?.kind == UnsubscribeKind.oneClickHttp && u1!.target.startsWith('https://'));
  check('unsub http', parseUnsubscribe('<https://x.fr/u>')?.kind == UnsubscribeKind.http);
  check('unsub mailto', parseUnsubscribe('<mailto:u@x.fr>')?.kind == UnsubscribeKind.mailto);
  check('unsub insecure not oneclick', parseUnsubscribe('<http://x.fr/u>', post: 'List-Unsubscribe=One-Click')?.kind == UnsubscribeKind.http);
  check('unsub none', parseUnsubscribe(null) == null && parseUnsubscribe('rien') == null);

  // --- Pièces jointes
  check('att double', checkAttachment('facture.pdf.exe')?.code == 'double-extension');
  check('att danger', checkAttachment('setup.msi')?.code == 'dangerous-attachment');
  check('att macro', checkAttachment('budget.xlsm')?.level == RiskLevel.high);
  check('att archive', checkAttachment('photos.zip')?.level == RiskLevel.low);
  check('att ok', checkAttachment('photo.jpg') == null && checkAttachment('README') == null);
  final withAtt = [
    MailSummary(id: '1', from: const MailAddress('a@x.fr'), subject: 's', date: DateTime(2026, 12, 1), attachmentNames: ['a.pdf', 'b.png']),
    MailSummary(id: '2', from: const MailAddress('b@x.fr'), subject: 's', date: DateTime(2026, 12, 2), attachmentNames: ['c.pdf']),
  ];
  check('browse all', browseAttachments(withAtt).length == 3 && browseAttachments(withAtt).first.name == 'c.pdf');
  check('browse ext', browseAttachments(withAtt, extension: '.pdf').length == 2);
  check('browse query', browseAttachments(withAtt, query: 'b@x').length == 1);

  // --- Envoi programmé et Auto CC/BCC
  final ob = Outbox();
  final t0 = DateTime(2026, 12, 6, 10);
  ob.enqueue(OutboxItem(id: 'a', to: ['x@y.fr'], subject: 's', body: 'b', sendAt: t0.add(const Duration(hours: 1))));
  ob.enqueue(OutboxItem(id: 'b', to: ['x@y.fr'], subject: 's', body: 'b', sendAt: t0));
  check('outbox due', ob.due(t0).length == 1 && ob.due(t0).first.id == 'b');
  check('outbox cancel future', ob.cancel('a', t0) && ob.due(t0.add(const Duration(hours: 2))).length == 1);
  check('outbox cancel past', !ob.cancel('b', t0.add(const Duration(minutes: 1))));
  ob.markFailed('b'); ob.markFailed('b');
  check('outbox retry', ob.due(t0).length == 1);
  ob.markFailed('b');
  check('outbox give up', ob.due(t0).isEmpty && ob.all.firstWhere((e) => e.id == 'b').state == OutboxState.failed);
  final ac = const AutoCopyPolicy(cc: ['boss@x.fr', 'x@y.fr'], bcc: ['archive@x.fr']).apply(['x@y.fr'], [], []);
  check('autocc dedupe', ac.cc.length == 1 && ac.cc.first == 'boss@x.fr' && ac.bcc.length == 1);

  // --- Boîte unifiée et contacts
  final uni = unifiedInbox({
    'pro': [msg('1', 'A', 10, mid: '<1>')],
    'perso': [msg('1', 'A', 20, mid: '<1>')],
  });
  check('unified separate', uni.length == 2 && uni.first.latest.accountId == 'perso');
  final book = ContactBook();
  book.learnReceived(msg('1', 'x', 1, from: 'lea@x.fr'));
  book.learnSent('lea@x.fr', t0); book.learnSent('lea@x.fr', t0);
  book.learnReceived(msg('2', 'x', 2, from: 'leo@x.fr'));
  check('contacts suggest', book.suggest('le').first.email == 'lea@x.fr' && book.suggest('le').length == 2);
  check('contacts frequent', book.frequentRecipients().length == 1);
  check('contacts guard', checkRecipients(['lee@x.fr'], book.frequentRecipients()).length == 1);

  print('$_n tests, $_fail échec(s)');
  if (_fail > 0) throw StateError('tests en échec');
}
