# Matrice exigences → preuves (P19)

État au 12/12/2026. « Testé » = test automatisé exécuté et vert sur cet hôte. Détails par module : `docs/PROGRESS.md`.

| Module | Exigence clé | Preuve | État |
|---|---|---|---|
| P00 | Monorepo, versions épinglées, scripts | `pubspec.lock`, `pom.xml`, `scripts/` | Testé (Compose dev non lancé : pas de Docker) |
| P01 | Design system, FR/AR, goldens | `test/goldens`, `test/core` | Testé |
| P02 | Argent exact NUMERIC(18,3), ledger append-only | `SchemaTest`, `MoneyTest`, trigger `ledger_append_only` | Testé |
| P03 | Auth, refresh rotatif, réutilisation détectée, CSRF/CORS | `AuthApiTest`, `auth_test` | Testé |
| P04 | Onboarding UI 06 | `onboarding_test` | Testé |
| P05 | Clients, recherche FR/AR/Arabizi | `CustomerApiTest`, `customers_test` | Testé |
| P06 | Crédit montant seul, plafond 90 %/égalité/refus, concurrence | `CreditApiTest` (bornes 99,5/100/104/105), `credit_test` | Testé |
| P07 | Paiements, historique, contre-écriture | `PaymentApiTest`, `payment_test` | Testé |
| P08 | Accueil, indicateurs | `DashboardApiTest`, `home_test` | Testé |
| P09 | Lexique, extraction sans prix ni invention | `LexiconParserTest` (24 cas), `LexiconApiTest` | Testé |
| P10 | Vocal : consentement, limites, quota, 402/429, montant intouché | `VoiceApiTest`, `DeepgramProviderTest`, `voice_record_test`, `note_review_test` | Testé (mock) ; appel réel non exécuté |
| P11 | Réglages, langue, verrou PIN/biométrie | `SettingsApiTest`, `settings_test` | Testé |
| P12 | Relevé PDF FR/AR, partage | `StatementApiTest`, `statement_test` | Testé |
| P13 | Hors ligne, redémarrage, pas de doublon | `offline_test` (groupe P13) | Testé |
| P14 | Sync multi-appareils, aucun dépassement confirmé | `SyncApiTest`, `offline_test` (P14) | Testé |
| P15 | Déconnexion non destructive, révocation immédiate | `logout_test`, `AuthApiTest.logout…` | Testé |
| P16 | Responsive 360–1440, 200 %, RTL, a11y, clavier | `responsive_a11y_test`, `SecurityHeadersTest` | Testé ; OS : Web + Android seulement |
| P17 | Parcours complet, injection, invariants, métriques | `journey_test`, `ReliabilityTest`, `docs/TEST_REPORT.md` | Testé |
| P18 | Compose prod TLS, backup chiffré, restore séparé, CI | `infra/`, `scripts/`, `.github/workflows/ci.yml`, `docs/OPERATIONS.md` | Code livré ; exécution Docker/CI **non faite** |

## Critères P19
| Critère | Résultat |
|---|---|
| Aucun secret | Recherche de motifs dans le dépôt et dans `build/web` : 0 ; `.env`, `key.properties`, `*.jks` ignorés ; secret JWT de test explicite |
| Tests réels | Backend `mvnw verify` 142 (0 échec, 1 ignoré : Deepgram réel payant) ; Flutter 154/154 ; analyze 0 ; format 0 |
| Restore | Invariants testés sur données réelles (`ReliabilityTest`) ; format de sauvegarde chiffré vérifié (aller-retour) ; **pg_restore réel non exécuté** |
| Aucun dépassement confirmé | Verrou serveur + tests concurrents (CreditApiTest, SyncApiTest deux appareils) |
| Aucun doublon | UUID d'opération : rejeu HTTP, rejeu sync, double tap, redémarrage (offline_test) |
| Aucun logout destructif | Opérations non sauvegardées bloquent la déconnexion ; hors ligne → verrouillage (logout_test) |
| Produit simple | 3 onglets ; aucun panier/catalogue/stock/intérêt dans le code ; vocal sans prix ni montant ; aucun TODO/placeholder dans `lib`/`src/main` |
