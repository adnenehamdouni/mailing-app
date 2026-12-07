import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../data/mail_service.dart';
import 'inbox_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _imap = TextEditingController();
  final _smtp = TextEditingController();
  bool _busy = false;
  String? _error;

  void _onEmail(String v) {
    final g = MailAccount.guess(v);
    if (g != null) {
      _imap.text = g.imapHost;
      _smtp.text = g.smtpHost;
    }
  }

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final a = MailAccount(
          email: _email.text.trim(),
          imapHost: _imap.text.trim(),
          smtpHost: _smtp.text.trim());
      await MailService.instance.saveAccount(a, _pass.text);
      await MailService.instance.fetchInbox(count: 1); // test de connexion
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const InboxPage()));
    } catch (e) {
      await MailService.instance.signOut();
      setState(() => _error = 'Connexion impossible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(padding: const EdgeInsets.all(24), children: [
                Text('Aubade Mail',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                const Text('Vos mails restent sur votre appareil.'),
                const SizedBox(height: 24),
                TextField(
                    controller: _email,
                    onChanged: _onEmail,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Adresse e-mail')),
                TextField(
                    controller: _pass,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: "Mot de passe d'application")),
                TextField(
                    controller: _imap,
                    decoration: const InputDecoration(labelText: 'Serveur IMAP')),
                TextField(
                    controller: _smtp,
                    decoration: const InputDecoration(labelText: 'Serveur SMTP')),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error))),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: _busy ? null : _go,
                    child: Text(_busy ? 'Connexion…' : 'Se connecter')),
              ]),
            ),
          ),
        ),
      );
}
