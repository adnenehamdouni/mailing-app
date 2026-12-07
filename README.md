# Aubade Mail

Client mail **libre, gratuit et local-first** pour iOS, iPadOS, Android et macOS. Tout ce qui est « Pro » ailleurs est gratuit ici : boîte unifiée, snooze, envoi différé, règles, modèles, protection contre l'usurpation, chiffrement PGP (feuille de route).

- Vos mails vont directement de votre fournisseur à votre appareil. Aucun serveur Aubade.
- Licence MIT. Projet communautaire : voir [CONTRIBUTING.md](CONTRIBUTING.md).
- Projet indépendant, **sans lien avec Canary Mail** ni aucune autre application. Conception en clean-room (voir [docs/CLEAN_ROOM.md](docs/CLEAN_ROOM.md)).

## Structure

| Dossier | Contenu |
|---|---|
| `packages/aubade_core` | Moteur pur Dart sans dépendance : fils, règles, snooze, modèles, détection d'usurpation. Testé. |
| `apps/aubade` | Application Flutter (MVP : compte IMAP, boîte, lecture, réponse/envoi avec annulation). |
| `design/` | Jetons de charte et maquettes HTML. |
| `docs/` | Architecture, clean-room. |

## Démarrer

```bash
cd packages/aubade_core && dart run test/run_tests.dart
cd ../../apps/aubade
flutter create --platforms=ios,android,macos .   # génère les dossiers de plateforme (une seule fois)
flutter pub get && flutter analyze && flutter test
flutter run -d macos            # ou un simulateur iOS / un émulateur Android
```

Prérequis macOS : activer l'entitlement réseau sortant (`com.apple.security.network.client`) dans `macos/Runner/*.entitlements`.

## État

MVP 0.1 : connexion par mot de passe d'application, boîte groupée en conversations, lecture texte, réponse, envoi avec annulation 5 s, épingles. Voir la feuille de route dans le vault Obsidian du projet.
