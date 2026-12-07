import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../app_services.dart';

class ComposePage extends StatefulWidget {
  const ComposePage({super.key, this.to = '', this.subject = ''});
  final String to, subject;
  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  late final _to = TextEditingController(text: widget.to);
  late final _subject = TextEditingController(text: widget.subject);
  final _body = TextEditingController();

  List<String> _recipients() =>
      _to.text.split(RegExp(r'[,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// [at] null : envoi différé de 5 s avec « Annuler » ; sinon envoi programmé.
  Future<void> _send({DateTime? at}) async {
    final to = _recipients();
    if (to.isEmpty) return;
    final app = AppServices.state;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    // Anti-erreur d'envoi : adresse proche d'un destinataire habituel.
    final risks = checkRecipients(to, app.contacts.frequentRecipients());
    if (risks.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Vérifiez le destinataire'),
          content: Text(risks.map((r) => r.message).join('\n')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Corriger')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Envoyer quand même')),
          ],
        ),
      );
      if (go != true) return;
    }

    final copies = app.autoCopy.apply(to, const [], const []);
    final id = app.queueSend(
      to: to,
      cc: copies.cc,
      bcc: copies.bcc,
      subject: _subject.text,
      body: _body.text,
      at: at,
    );
    messenger.showSnackBar(SnackBar(
      duration: at == null ? defaultUndoSendDelay : const Duration(seconds: 4),
      content: Text(at == null
          ? 'Message en cours d\'envoi…'
          : 'Programmé pour le ${at.day}/${at.month} à ${at.hour} h ${at.minute.toString().padLeft(2, '0')}'),
      action: SnackBarAction(label: 'Annuler', onPressed: () => app.cancelSend(id)),
    ));
    nav.pop();
  }

  Future<void> _schedule() async {
    final now = AppServices.state.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
    if (t == null) return;
    await _send(at: DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nouveau message'), actions: [
          PopupMenuButton<String>(
            key: const Key('send-menu'),
            onSelected: (v) => v == 'later' ? _schedule() : _send(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'now', child: Text('Envoyer')),
              PopupMenuItem(value: 'later', child: Text('Envoyer plus tard…')),
            ],
          ),
          IconButton(
              key: const Key('send-button'),
              tooltip: 'Envoyer',
              onPressed: () => _send(),
              icon: const Icon(Icons.send)),
        ]),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            TextField(
                key: const Key('to-field'),
                controller: _to,
                decoration: const InputDecoration(labelText: 'À')),
            TextField(controller: _subject, decoration: const InputDecoration(labelText: 'Objet')),
            Expanded(
              child: TextField(
                  controller: _body,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(hintText: 'Votre message')),
            ),
          ]),
        ),
      );
}
