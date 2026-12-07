import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../data/mail_service.dart';
import 'compose_page.dart';

class ReaderPage extends StatelessWidget {
  const ReaderPage({super.key, required this.thread, this.embedded = false});
  final MailThread thread;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final msgs = [...thread.messages]..sort((a, b) => a.date.compareTo(b.date));
    final body = ListView(padding: const EdgeInsets.all(16), children: [
      Text(thread.subject, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      for (final m in msgs) _MessageCard(m),
    ]);
    if (embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Conversation')), body: body);
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard(this.m);
  final MailSummary m;

  @override
  Widget build(BuildContext context) {
    MailService.instance.markRead(m.id);
    final (text, _) = MailService.instance.body(m.id);
    final risks = analyzeSender(m.from);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.from.toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${m.date}', style: Theme.of(context).textTheme.bodySmall),
          for (final r in risks)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Text('⚠ ${r.message}'),
            ),
          const SizedBox(height: 12),
          // MVP : texte brut. Le rendu HTML sécurisé (images distantes bloquées,
          // liens vérifiés avec analyzeLink) arrive en phase 2.
          SelectableText(text.isEmpty ? '(aucun contenu texte)' : text),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.reply),
              label: const Text('Répondre'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ComposePage(
                      to: m.from.email,
                      subject: m.subject.toLowerCase().startsWith('re:')
                          ? m.subject
                          : 'Re: ${m.subject}'))),
            ),
          ),
        ]),
      ),
    );
  }
}
