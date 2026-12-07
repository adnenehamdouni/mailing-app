import 'dart:async';

import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../data/mail_service.dart';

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
  Timer? _undo;

  void _send() {
    final to = _to.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (to.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    // « Annuler l'envoi » : l'envoi réel est différé de defaultUndoSendDelay.
    _undo = Timer(defaultUndoSendDelay, () async {
      try {
        await MailService.instance
            .send(to: to, subject: _subject.text, text: _body.text);
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text("Échec de l'envoi : $e")));
      }
    });
    messenger.showSnackBar(SnackBar(
      duration: defaultUndoSendDelay,
      content: const Text('Message en cours d\'envoi…'),
      action: SnackBarAction(label: 'Annuler', onPressed: () => _undo?.cancel()),
    ));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nouveau message'), actions: [
          IconButton(onPressed: _send, icon: const Icon(Icons.send)),
        ]),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            TextField(controller: _to, decoration: const InputDecoration(labelText: 'À')),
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
