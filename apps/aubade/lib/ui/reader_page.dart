import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../app_services.dart';
import 'compose_page.dart';
import 'unsubscribe_flow.dart';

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
      for (final m in msgs) _MessageCard(key: ValueKey(m.id), m: m),
    ]);
    if (embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Conversation')), body: body);
  }
}

class _MessageCard extends StatefulWidget {
  const _MessageCard({super.key, required this.m});
  final MailSummary m;
  @override
  State<_MessageCard> createState() => _MessageCardState();
}

class _MessageCardState extends State<_MessageCard> {
  @override
  void initState() {
    super.initState();
    if (!widget.m.isRead) AppServices.mail.markRead(widget.m.id);
  }

  Widget _warning(BuildContext context, String text) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(8),
        color: Theme.of(context).colorScheme.errorContainer,
        child: Text('⚠ $text'),
      );

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final (text, _) = AppServices.mail.body(m.id);
    final risks = analyzeSender(m.from);
    final attRisks = m.attachmentNames
        .map(checkAttachment)
        .whereType<RiskFinding>()
        .toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.from.toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${m.date}', style: Theme.of(context).textTheme.bodySmall),
          for (final r in risks) _warning(context, r.message),
          for (final r in attRisks) _warning(context, r.message),
          if (m.attachmentNames.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, children: [
                for (final n in m.attachmentNames)
                  Chip(avatar: const Icon(Icons.attach_file, size: 16), label: Text(n)),
              ]),
            ),
          const SizedBox(height: 12),
          // Texte brut pour l'instant. Rendu HTML sécurisé (images distantes bloquées,
          // liens vérifiés avec analyzeLink) : version 0.3.
          SelectableText(text.isEmpty ? '(aucun contenu texte)' : text),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.end, children: [
            if (m.listUnsubscribe != null)
              TextButton.icon(
                icon: const Icon(Icons.unsubscribe_outlined),
                label: const Text('Se désabonner'),
                onPressed: () => unsubscribeFlow(context, m),
              ),
            TextButton.icon(
              icon: const Icon(Icons.reply),
              label: const Text('Répondre'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ComposePage(
                      to: m.from.email,
                      subject: m.subject.toLowerCase().startsWith('re:')
                          ? m.subject
                          : 'Re: ${m.subject}'))),
            ),
          ]),
        ]),
      ),
    );
  }
}
