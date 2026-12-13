# Karneti V1.0 — version candidate 1.0.0-rc.1

Carnet de crédits pour petits commerçants. Spécification : `CLAUDE.md`, `AGENTS.md`, `docs/ARCHITECTURE.md`, `docs/Karneti_UI_UX_Design_Book_V2.pdf`. Prompts de réalisation : `prompts/P00.md` … `P19.md`. Suivi : `docs/PROGRESS.md`.

## Arborescence
```
app/        Flutter (Android, iOS, Windows, macOS, Linux, Web)
backend/    Spring Boot (Java 21, Maven Wrapper)
infra/      Compose dev (PostgreSQL + backend + Mailpit), Compose prod (+ Caddy HTTPS), .env.example
scripts/    bootstrap / run / test / build, backup / restore / smoke, build-web
docs/       Architecture, Design Book, PROGRESS, OPERATIONS, TEST_REPORT, RELEASE_NOTES, matrice, checklist prod
prompts/    Prompts numérotés
```

## Prérequis
| Outil | Version épinglée | Où |
|---|---|---|
| Flutter / Dart | 3.50.3 stable / 3.14.3 | `app/pubspec.lock` verrouille les paquets |
| JDK | 21 (Temurin) | `backend/pom.xml` `java.version` |
| Spring Boot | 4.2.0 | parent `pom.xml` |
| springdoc-openapi | 3.2.1 | `pom.xml` |
| PostgreSQL | 17 (image `postgres:17-alpine`) | Compose + Testcontainers |
| Docker | Desktop / Engine récent | requis pour Compose et les tests backend |

## Lancer
```powershell
./scripts/bootstrap.ps1          # vérifie les outils, crée infra/.env depuis .env.example
./scripts/run.ps1                # PostgreSQL + backend, attend /actuator/health = UP
cd app; flutter run -d chrome    # ou -d windows / un appareil Android
./scripts/test.ps1               # flutter analyze + test, mvnw verify (Testcontainers si Docker, sinon PostgreSQL embarqué)
```
Sans Docker (PostgreSQL 16 installé, GNU make + Git Bash) : `make dev-local` crée au premier lancement une base de dev propre au projet
(`infra/pgdata`, 127.0.0.1:5433, mot de passe de `infra/.env`, aucun mot de passe `postgres` requis), puis lance le backend sur
**http://localhost:8081** (8080 est souvent pris sous Windows). App : `flutter run --dart-define=API_BASE_URL=http://localhost:8081`.
Arrêt de la base : `make db-stop`.

### Authentification (P03)
Variables obligatoires : `KARNETI_JWT_SECRET` (≥ 32 caractères), `KARNETI_OTP_PEPPER` (≥ 16). Générer : `[Convert]::ToBase64String((1..48|%{Get-Random -Max 256}))`.
App : `flutter run --dart-define=API_BASE_URL=http://localhost:8080`.

### Mailpit (codes de réinitialisation en dev)
Le Compose lance Mailpit ; l’e-mail « Mot de passe oublié » s’affiche sur http://localhost:8025. Aucun e-mail réel n’est envoyé. Pas de SMS en V1 : l’inscription par téléphone est refusée (`PHONE_NOT_SUPPORTED`) tant qu’aucun fournisseur SMS n’est configuré.

Points d'entrée publics : `GET /actuator/health` (sans détails), `/v3/api-docs`, `/swagger-ui.html`. `/api/v1/auth/{register,login,refresh,logout,password/forgot,password/reset}` sont publics ; tout autre `/api/v1/**` exige un JWT.

## Production
Runbook : `docs/OPERATIONS.md` (installation, mise à jour, rollback, sauvegarde chiffrée, restauration sur base distincte,
rotation des secrets, alertes). Rien n'est déployé automatiquement : la CI construit et le déploiement est manuel, après approbation.
Statut : `docs/PRODUCTION_CHECKLIST.md` (NO-GO production tant que les points bloquants ne sont pas vérifiés).

## Documentation
| Sujet | Fichier |
|---|---|
| Avancement module par module | `docs/PROGRESS.md` |
| Notes de version | `docs/RELEASE_NOTES.md` |
| Exigences → tests | `docs/REQUIREMENTS_MATRIX.md` |
| Résultats de tests réels | `docs/TEST_REPORT.md` |
| Hors ligne, synchronisation, sécurité locale | `docs/OFFLINE.md`, `docs/SYNC.md`, `docs/SECURITY_LOCAL.md` |
| Vocal, partage | `docs/VOICE.md`, `docs/SHARING.md` |
| Plateformes | `docs/PLATFORMS.md` |
| API | `docs/openapi.json` (régénéré par `OpenApiExportTest`) |

## Plateformes (hôte de développement Windows 11)
| Cible | État |
|---|---|
| Web | build release OK, hors ligne via SQLite WebAssembly (vérifié dans Chromium) |
| Android | APK debug OK ; release signée dès que `android/key.properties` existe |
| Windows | nécessite le Mode développeur Windows |
| iOS / macOS | nécessite un Mac |
| Linux | nécessite un hôte Linux |
