# Rapport de tests V1.0 (P17) — 12/12/2026

Hôte : Windows 11, Flutter 3.50.3 / Dart 3.14.3, JDK 21, PostgreSQL 17 embarqué (pas de Docker sur l'hôte ;
en CI les mêmes tests utilisent Testcontainers). Aucun appel Deepgram réel (fournisseur simulé / serveur HTTP local).

## Résultats réels
| Suite | Commande | Résultat |
|---|---|---|
| Backend complet | `./mvnw -B -q test` | **142 exécutés, 0 échec, 1 ignoré** (`DeepgramLiveTest`, payant, opt-in) |
| Flutter | `flutter test` | **154/154** |
| Analyse statique | `flutter analyze` | 0 problème |
| Formatage | `dart format --set-exit-if-changed lib test` | 0 fichier modifié |
| Builds | `flutter build web`, `flutter build apk --debug` | OK |
| Build Windows | `flutter build windows` | **Échec** : Mode développeur Windows désactivé (hôte) |
| `mvn verify` | non exécuté séparément (`test` couvre les tests ; pas de plugin d'analyse supplémentaire) | — |

## Couverture des critères du prompt
| Critère | Preuve |
|---|---|
| Parcours complet signup → onboarding → client → crédit 75 + 20 → paiement 20 → historique → logout | `app/test/e2e/journey_test.dart` (écrans et routeur réels, serveur simulé) |
| Plafond 99,500 / 100 / 104 / 105 | `CreditApiTest.limitBoundariesFromTheDesignBook` (99,500 alerte ; +4,500 = 104 refusé ; +5,500 = 105 refusé ; +0,500 = 100 accepté ; +0,001 refusé), `credit_test` UI 39/40 |
| 2 appareils | `SyncApiTest.twoDevicesAt95AddFourEachOneAcceptedOneRejected`, `offline_test` groupe P14 |
| Contre-écriture (reversal) | `PaymentApiTest.reversalIsAuditedUniqueAndNeverNegative`, `concurrentPaymentsCreditsAndReversalsStayConsistent` |
| Rejeu / crash avant ack | `SyncApiTest.retryAfterCommitAndCrashBeforeAckUseTheSameUuidOnce`, `CreditApiTest.concurrentReplayOfSameUuidWritesOnce` |
| Redémarrage (reboot) | `offline_test` « kill and restart » (base sur fichier), montée de schéma v1 → v2 |
| 402 fournisseur | `VoiceApiTest.paymentRequiredStopsEveryCall`, `DeepgramProviderTest.mapsProviderErrors` |
| Transcription erronée | `note_review_test` (correction manuelle, montant jamais modifié), `VoiceApiTest.uploadTranscribeReviewAndLink…` |
| Quota | `VoiceApiTest.monthlyQuotaPerBusiness` (même API pour le Web) |
| Permission micro refusée | `voice_record_test` (`MicrophoneDenied` → saisie manuelle) |
| Argent exact | `MoneyTest`, `SchemaTest.numericIsExactAndDeltaSigned`, tests Dart `money_test` ; aucun `double` |
| Erreurs API | `credit_test` (réseau, 409 maxAllowed), `customers_test`, `auth_test` |
| Goldens FR/AR, 200 % texte, RTL | `test/goldens`, `test/platform/responsive_a11y_test.dart` |
| OWASP auth / JWT / refresh / CSRF / CORS | `AuthApiTest` (jeton forgé/mauvaise audience/non signé, rotation + réutilisation, cookie HttpOnly + en-tête CSRF, CORS liste blanche, révocation immédiate au logout) |
| IDOR / isolation tenant | `otherTenant…` dans clients, crédits, paiements, relevés, vocal, sync ; clés composites `SchemaTest` |
| Injection | `ReliabilityTest.sqlAndLikeMetacharactersAreData` (+ requêtes paramétrées partout) |
| Upload | `VoiceApiTest.consentFormatSizeAndDurationAreChecked` (format reniflé, 413, durée) |
| Rate limit | `AuthApiTest.loginRateLimited`, `VoiceApiTest.rateLimitAndServerErrors…` |
| Concurrence | crédits/paiements/rejeux concurrents (CreditApiTest, PaymentApiTest, SyncApiTest) |
| Migration | Flyway V1→V7 appliqué à chaque exécution (`SchemaTest.flywayBaselineApplied`) ; Drift v1 → v2 |
| Restauration | `db/verify/ledger_invariants.sql` vérifié par `ReliabilityTest.ledgerInvariantsHoldAfterRealActivity` ; **le pg_dump/pg_restore lui-même n'a pas été exécuté** (binaire absent, pas de Docker) |
| Logs sans PII, métriques sans contenu | journaux : identifiants techniques seulement (pas de login, jeton, montant ni transcription) ; compteurs `karneti.sync.operations{kind,status,code}`, `karneti.voice.transcriptions{result}` testés (`ReliabilityTest`) |
| Secrets | recherche de motifs (clés AWS/Stripe/GitHub/Slack/clé privée/clé Deepgram) : 0 résultat hors fixtures de test ; `.env` ignoré par Git ; secret JWT de test explicite |

## Non exécuté (à faire avant mise en production)
1. **Scan de dépendances** (OWASP dependency-check / osv-scanner) : exige le téléchargement d'une base de vulnérabilités ;
   prévu dans la CI (P18).
2. **pg_dump / pg_restore réels** : à faire sur l'environnement Docker/staging, puis exécuter `ledger_invariants.sql`.
3. **integration_test sur appareil** (Android, iOS, desktop) : le parcours est couvert en test widget, pas sur appareil.
4. **Deepgram réel** (`DeepgramLiveTest`, payant, opt-in) et mesure WER sur de vrais vocaux tunisiens.
5. iOS / macOS / Linux / Windows : voir `docs/PLATFORMS.md`.

## Défauts et risques connus
| # | Sévérité | Description | Décision |
|---|---|---|---|
| 1 | Faible | Web hors ligne vérifié dans Chromium seulement ; app non mise en cache (pas de service worker) | Documenté (OFFLINE.md) |
| 2 | Moyen | Build Windows non vérifié (Mode développeur) | Activer le mode puis `scripts/build.ps1` |
| 3 | Faible | Pas de SQLCipher : données locales protégées par le bac à sable de l'OS | Documenté (SECURITY_LOCAL.md) |
| 4 | Faible | Contrôle de session à chaque requête (1 SELECT indexé) | Acceptable pour la cible |
| 5 | Faible | Plafond hors ligne provisoire, le serveur tranche (rejet visible « À vérifier ») | Conforme au cahier |

## Go / No-go
- **Go technique pour une bêta Android + Web** : tous les tests automatisés passent, invariants financiers prouvés.
- **No-go production** tant que les points « Non exécuté » 1, 2 et 3 (Android réel au minimum) ne sont pas faits,
  et tant que la clé Deepgram de production et le domaine HTTPS ne sont pas configurés (P18).
