import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../app_services.dart';

/// Désabonnement guidé : 1 clic (RFC 8058), e-mail (mailto) ou lien à ouvrir.
Future<void> unsubscribeFlow(BuildContext context, MailSummary m) async {
  final action = parseUnsubscribe(m.listUnsubscribe, post: m.listUnsubscribePost);
  final messenger = ScaffoldMessenger.of(context);
  if (action == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Aucun lien de désabonnement.')));
    return;
  }
  final how = switch (action.kind) {
    UnsubscribeKind.oneClickHttp => 'Désabonnement en un clic auprès de l\'expéditeur.',
    UnsubscribeKind.mailto => 'Un e-mail de désabonnement sera envoyé.',
    UnsubscribeKind.http => 'Ce lien doit être ouvert dans un navigateur :\n${action.target}',
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Se désabonner de ${m.from.name ?? m.from.email} ?'),
      content: SelectableText(how),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        if (action.kind != UnsubscribeKind.http)
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Se désabonner')),
      ],
    ),
  );
  if (ok != true) return;
  try {
    if (action.kind == UnsubscribeKind.oneClickHttp) {
      await AppServices.mail.unsubscribeOneClick(action.target);
    } else {
      final u = Uri.parse(action.target);
      await AppServices.mail.send(
        to: [u.path],
        subject: u.queryParameters['subject'] ?? 'unsubscribe',
        text: u.queryParameters['body'] ?? 'unsubscribe',
      );
    }
    messenger.showSnackBar(const SnackBar(content: Text('Demande de désabonnement envoyée.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Échec du désabonnement : $e')));
  }
}
