# Architecture (résumé)

Local-first : l'application ouvre elle-même les connexions IMAP/SMTP (TLS). Les identifiants sont dans le coffre de l'OS (Keychain / Keystore) via `flutter_secure_storage`.

```
UI Flutter (apps/aubade/lib/ui)
   └─ MailService (data/) ── enough_mail ── IMAP / SMTP
   └─ aubade_core (pur Dart) : fils, règles, snooze, modèles, usurpation
```

Étude complète : vault Obsidian du projet (02 – Étude technique).
