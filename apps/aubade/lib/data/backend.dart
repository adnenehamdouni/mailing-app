import 'package:aubade_core/aubade_core.dart';

/// Contrat entre l'interface et l'accès au courrier (IMAP/SMTP ou faux pour les tests).
abstract class MailBackend {
  MailAccount? get account;
  Future<bool> restore();
  Future<void> saveAccount(MailAccount a, String password);
  Future<void> signOut();
  Future<List<MailSummary>> fetchInbox({int count = 40});
  (String, String?) body(String id);
  Future<void> markRead(String id);
  Future<void> send({
    required List<String> to,
    List<String> cc = const [],
    List<String> bcc = const [],
    required String subject,
    required String text,
  });
  Future<void> unsubscribeOneClick(String url);
}
