import 'data/backend.dart';
import 'data/kv.dart';
import 'data/mail_service.dart';
import 'state/app_state.dart';

/// Point d'accès simple aux services ; les tests remplacent `mail` et `state`.
class AppServices {
  static MailBackend mail = MailService.instance;
  static late AppState state;

  static Future<void> init() async {
    state = AppState(kv: SecureKv(), backend: mail);
    await state.load();
  }
}
