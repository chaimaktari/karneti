# Suivi de développement

Reprise : lire ce fichier, puis exécuter le premier module « À faire ». Hôte : Windows 11, Flutter 3.50.3, JDK 21 Temurin, pas de Docker.

| Module | État | Tests exécutés | Décisions / blocages |
|---|---|---|---|
| P00 | Fait (Compose non vérifié) | flutter analyze/test, build web ; mvnw test (health, Flyway) sur PostgreSQL 17 embarqué | Docker absent : Compose non démarré |
| P01 | Fait | flutter analyze, flutter test (20/20 dont 8 goldens), MoneyTest backend 12/12 | Goldens générés sur Windows ; à régénérer sur l’OS CI |
| P02 | Fait | mvnw test 24/24 sur PostgreSQL 17 réel (embarqué) ; flutter test 22/22 | Testcontainers utilisé si Docker présent, sinon PostgreSQL embarqué |
| P03 | Fait | mvnw test 37/37 (AuthApiTest 12) ; flutter test 30/30 | Pas de SMS : inscription téléphone refusée ; Mailpit non lancé (Docker absent) |
| P04 | Fait | mvnw test 40/40 (Onboarding 3) ; flutter test 33/33 | — |
| P05 | Fait | mvnw test 58/58 (Customer 6, normaliseur 12) ; flutter test 43/43 | Cache mémoire en attendant Drift (P13) |
| P06 | Fait | mvnw test 67/67 (Credit 9 dont concurrence) ; flutter test 52/52 ; analyze propre | Plafond strict en ligne seulement (ADR 0001) |
| P07 | Fait | mvnw test 73/73 (Payment 6) ; flutter test 61/61 ; analyze propre | Partage reçu/relevé et audio : P12/P10 |
| P08 | Fait | mvnw test 75/75 (Dashboard 2) ; flutter test 65/65 ; analyze propre | Projections locales en P13 |
| P09 | Fait | mvnw test 105/105 (parser 27, Lexicon API 3) ; flutter test 71/71 | Corpus humain consenti à ajouter |
| P10 | Fait | backend 121 / Flutter 81 verts, web + APK debug OK | Pas de test Deepgram réel (clé + corpus consenti absents), appareils réels non testés |
| P11 | Fait | backend 125 / Flutter 94 verts, APK debug OK | Biométrie et coffre OS non essayés sur appareil réel ; Web sans verrouillage local |
| P12 | Fait | backend 128 / Flutter 102 verts, web + APK debug OK | Partage natif, WhatsApp et boîtes d’enregistrement non essayés sur appareil |
| P13 | Fait | Drift local-first, outbox, UI 31/32/41, 12 tests hors ligne ; Flutter 115/115, web + APK OK | Web en ligne seulement (sqlite3.wasm à valider) |
| P14 | Fait | /sync bootstrap/push/pull, verrou de séquence, app en lots + pull ; backend 136, Flutter 118 | Pas de vrai test 2 téléphones physiques |
| P15 | Fait | UI 33/34/35, révocation immédiate (sid), effacement local ; backend 137, Flutter 129 | Pas testé sur téléphone réel |
| P16 | Fait (partiel plateformes) | 13 écrans × 5 largeurs FR/AR 200 %, règles a11y, Échap ; web + APK OK | Windows bloqué (Mode dév.), iOS/macOS/Linux en attente |
| P17 | Fait | Parcours complet, injection, invariants, métriques ; backend 142, Flutter 154 | Scan dépendances, pg_restore et appareils non exécutés |
| P18 | Fait (code) | Compose prod + Caddy TLS, readiness, backup chiffré/restore sur base distincte, smoke, CI, signature Android réelle, runbook | Docker absent : stack, backup et restore non exécutés ici |
| P19 | Fait — RC 1.0.0-rc.1 | Audit conforme ; backend verify 142 (1 ignoré), Flutter 154/154 ; NO-GO prod tant que Docker/restore/appareil/juridique non vérifiés | Voir PRODUCTION_CHECKLIST.md |

## P00 — Socle (2026-12-11)
**Fichiers :** app/ (flutter create + lib/main.dart, lib/core/{theme,router,l10n}, test/widget_test.dart, l10n.yaml), backend/ (start.spring.io Boot 4.2.0 + springdoc 3.2.1, application.yml, common/SecurityConfig.java, db/migration/V1__baseline.sql, tests, Dockerfile), infra/docker-compose.yml, infra/.env.example, scripts/{bootstrap,run,test}.ps1 + run.sh/test.sh, .github/workflows/ci.yml, .gitignore, README.md.
**Commandes exécutées et résultats réels :**
- `flutter analyze` : aucun problème. `flutter test` : 1/1 (shell 3 onglets FR). `flutter build web` : OK.
- `flutter build windows` : échec, Mode développeur Windows requis (liens symboliques plugins).
- `./mvnw test-compile` (JDK 21) : OK. `./mvnw test` : échec attendu « Could not find a valid Docker environment ». Les 3 tests (health UP sans détails, migration Flyway V1, refus des autres routes) restent **non vérifiés**.
- Compose non démarré (Docker absent).
**Décisions :** Flutter 3.50 déprécie `package:flutter/material.dart` → imports `package:material_ui/material_ui.dart`. l10n générée dans lib/core/l10n/gen (synthetic-package retiré). V1 Flyway = baseline neutre ; tables métier en P02. Sécurité : seuls health et OpenAPI publics, tout le reste denyAll. DESIGN.md absent du dépôt : palette et règles tirées du Design Book V2 (p. 2).
**Reste à valider :** installer Docker → `./scripts/run.ps1` puis `./mvnw verify` ; Mode développeur Windows ; Android cmdline-tools + `flutter doctor --android-licenses` ; iOS/macOS/Linux sur hôtes dédiés.
**Rollback :** supprimer app/, backend/, infra/, scripts/, .github/ (aucune donnée ni migration appliquée).

## P01 — Design system et navigation adaptive (2026-12-11)
**Fichiers :** app/assets/fonts (Lato Regular/Bold, Noto Sans Arabic, OFL), pubspec.yaml (fonts), lib/core/theme/app_theme.dart (KColors, KSizes, boutons 56 dp, cibles 48 dp), lib/core/money/money.dart, lib/core/ui/components.dart (MoneyText, MoneyInput, CustomerRow, StatusNotice, EmptyState, showConfirmDialog, OfflineBanner), lib/core/ui/design_preview.dart (route /design-preview en debug seulement), lib/core/router/app_router.dart (Routes, AdaptiveShell : barre < 840 dp, rail ≥ 840 dp), lib/core/locale/locale_provider.dart, arb FR/AR ; backend common/{Money,ApiException,ApiProblemHandler,SyncStatus}.java ; tests test/core/*, test/goldens/* (8 PNG), MoneyTest.java.
**Résultats réels :** analyze OK ; 20 tests Flutter OK (Money parse FR/AR/chiffres arabes, refus >3 décimales/négatif/overflow ; barre↔rail ; RTL ; guidelines tap 48 dp, labels, contraste ; 200 % texte sans overflow ; MoneyInput ; ConfirmDialog). MoneyTest 12/12 (sans Docker).
**Décisions :** montant max 999 999 999,999 DT (entier exact en JS Web, < 2^53) appliqué client et serveur. Statuts toujours icône + texte. À 200 % de texte, CustomerRow passe le montant sous le nom. Les goldens rendent les icônes en carrés (police Material non chargée en test) : normal.
**Reste à valider :** goldens sur l’OS de CI ; test manuel clavier/lecteur d’écran sur appareil.
**Rollback :** revenir aux fichiers P00 (lib/core/theme, router, main.dart) et supprimer lib/core/{ui,money,locale}, assets/fonts.

## P02 — Données PostgreSQL et moteur d’argent (2026-12-11)
**Fichiers :** backend db/migration/V2__core_schema.sql (users, businesses, memberships, refresh_sessions, reset_challenges, customers, customer_accounts, ledger_entries, voice_notes, detected_items, lexicon_entries, sync_changes, audit_events, voice_jobs), V3__seed_reference.sql (lexique épicerie minimal v1), common/Money.java (@Schema OpenAPI string), test schema/SchemaTest.java, TestcontainersConfiguration.java (repli PostgreSQL embarqué zonky 2.2.3 / binaires 17.12.0, test uniquement), pom.xml ; app lib/core/domain/models.dart (Customer, LedgerEntry, SyncStatus, EntryType), test/core/models_test.dart ; docs/ERD.md.
**Résultats réels :** `./mvnw test` : 24/24 (MoneyTest 12, app 3, SchemaTest 9 : défaut plafond désactivé 100.000, NUMERIC exact 99.500−0.001, refus 0/négatif/solde négatif, clés composites tenant, unicité idempotence, une seule contre-écriture + raison, ledger append-only, seed lexique, migration depuis vide et upgrade V1→V3). Flutter 22/22, analyze OK.
**Décisions :** sans Docker, les tests backend tournent sur un vrai PostgreSQL 17 embarqué (même SQL, même moteur) ; avec Docker ils prennent Testcontainers `postgres:17-alpine` automatiquement. `delta` colonne générée ; `seq` identity pour l’ordre serveur ; `request_hash` pour distinguer réessai identique et conflit d’idempotence. Pas encore d’entités JPA : ajoutées avec les modules qui les utilisent.
**Rollback :** migrations additives ; sur une base de dev, recréer la base (jamais de drop en prod sans autorisation).

## P03 — Authentification et récupération (2026-12-11)
**Backend :** auth/{AuthProperties, AuthController, AuthService, TokenService, LoginNormalizer, RateLimiter, OtpSender, MailOtpSender, CurrentUser}, common/SecurityConfig (resource server JWT HS256, validation iss/aud/exp/bid, CORS par liste blanche), V4__onboarding_flag.sql, application.yml (`karneti.auth.*` via env KARNETI_JWT_SECRET, KARNETI_OTP_PEPPER, KARNETI_CORS_ORIGINS, KARNETI_COOKIE_SECURE), test application-test.yml, AuthApiTest, OpenApiExportTest → docs/openapi.json. Compose : variables + Mailpit (dev).
**Flutter :** core/network/{api_client (Dio, bearer, refresh single-flight + 1 retry, withCredentials Web), api_error (codes → messages FR/AR)}, core/storage/token_store (coffre OS natif, rien en JS Web), features/auth/{auth_controller (Riverpod), data/auth_repository, presentation/auth_screens (UI 01, 02, 03, 04, 05, 35)}, router avec redirection authRedirect (splash → login → onboarding → shell).
**Résultats réels :** backend 37/37 dont auth 12 : inscription atomique OWNER, bcrypt, login neutre (inconnu = mauvais mot de passe, hachage factice anti-timing), rotation refresh + réutilisation ⇒ famille révoquée, logout, cookie Web HttpOnly SameSite=Strict + refus sans en-tête client (CSRF), CORS origine inconnue 403, OTP neutre/usage unique/expiré/5 essais, code absent des logs, jeton falsifié/mauvaise audience/absent refusés, changement de mot de passe révoque les sessions, rate limit 429. Flutter 30/30 (redirections, single-flight, formulaires, erreur réseau, visibilité mot de passe, UI 04→05, UI 35).
**Décisions :** JdbcClient (SQL explicite) plutôt qu’entités JPA pour l’auth. Rate limit en mémoire (une instance ; `shortcut:` commenté). Pas de fournisseur SMS : téléphone refusé à l’inscription (`PHONE_NOT_SUPPORTED`), activable par `karneti.auth.phone-login-enabled` quand un SMS vérifié existera. Vérification d’e-mail non exigée en V1. Accès cross-tenant : `business_id` vient uniquement du JWT (`CurrentUser`) ; tests cross-tenant sur données métier en P05.
**Reste à valider :** Mailpit réel via Compose (Docker) ; stockage sécurisé sur appareils réels.
**Rollback :** retirer auth/, restaurer SecurityConfig P00 ; V4 est additive.

## P04 — Onboarding métier (2026-12-11)
**Backend :** business/{Trade (enum stable), BusinessService, BusinessController} : `POST /api/v1/onboarding` {trade, language} idempotent (version inchangée si même choix, audit si changement), `GET /api/v1/business/settings` → profil {businessId, displayName, trade, language, currency TND, limitEnabled false, limitAmount "100.000", version, onboardingCompleted}. Test support/ApiTestSupport (merchant() + call()).
**Flutter :** features/onboarding/onboarding_screen.dart (UI 06 : bienvenue prénom, 6 tuiles métier avec icônes, FR/AR segmenté qui bascule tout de suite en RTL, Commencer) ; garde de route vers /onboarding tant que le serveur ne marque pas l’onboarding terminé ; la langue du profil serveur pilote la langue de l’app (nouvel appareil).
**Résultats réels :** backend 40/40 (idempotence + plafond désactivé 100.000, métier/langue inconnus 400, isolation : un compte ne voit que son commerce, 401 sans jeton). Flutter 33/33 (reprise onboarding, métier obligatoire, passage à l’accueil, RTL, profil arabe sur nouvel appareil).
**Décisions :** la « progression » est l’état serveur `onboarded_at` : une interruption rouvre UI 06 à la prochaine connexion ; le choix en cours n’est pas persisté localement (un seul écran). Aucun prix/stock demandé.
**Rollback :** retirer business/ et features/onboarding ; aucune migration.

## P05 — Clients et recherche locale (2026-12-11)
**Backend :** V5__customer_search.sql (search_key, sort_key, request_hash, updated_at ; index (business_id, sort_key, id) partiel non archivés), customer/{SearchNormalizer, CustomerService, CustomerController} : `GET /customers?q=&cursor=&limit=` (curseur opaque keyset), `POST /customers` {id UUID client, name, phone?, note?} idempotent (même UUID + même contenu = même résultat, sinon 409 IDEMPOTENCY_CONFLICT) avec compte à zéro dans la même transaction + sync_changes, `GET/PATCH /customers/{id}` (version optimiste → 409 VERSION_CONFLICT ; archivage logique seulement si solde 0 → 409 CUSTOMER_HAS_BALANCE ; jamais de suppression). Autre tenant = 404.
**Flutter :** core/search/search_normalizer.dart (port, mêmes vecteurs), features/business/business_profile.dart (profil + statut client : alerte ≥ 90 % en entiers, bloqué ≥ plafond), features/customers/{data/customers_repository.dart (HTTP + cache Riverpod, UUID client), presentation/customer_screens.dart (UI 08 liste/recherche debounce 200 ms, UI 09 création/édition discrète, UI 10 solde + 2 CTA + archivage, UI 11 sélection → /customers/:id/credit ou /payment, retour dans le flux après création)}. Harness de test test/helpers/app_harness.dart.
**Résultats réels :** backend 58/58 (nom seul, doublons autorisés, téléphone optionnel/validé, même UUID idempotent, conflit, autre tenant invisible même en réutilisant son UUID, recherche accents/arabe/Arabizi/téléphone, pagination 7 clients en 3 pages sans doublon, curseur invalide 400, verrou optimiste, archivage refusé si solde ≠ 0). Flutter 43/43.
**Décisions :** squelette consonantique commun (Mohamed = Mo7amed = محمد) ; « recherche locale » = filtrage sur le cache client (pas d’appel réseau par frappe). Les opérations « pending » qui bloquent l’archivage seront vérifiées côté client en P13 (le serveur ne voit que le solde confirmé).
**Rollback :** V5 additive ; retirer customer/ et features/customers.

## P06 — Ledger, crédit rapide et plafond global (2026-12-11)
**Backend :** V6__ledger_balance_after.sql (balance_after sur chaque écriture), ledger/{LedgerService, LedgerController} : `POST /customers/{id}/credits` {operationId UUID, amount "20.000", note?, clientCreatedAt?} + en-tête X-Device-Id. Transaction unique : verrou FOR UPDATE sur business puis idempotence (business_id, client_operation_id) avec request_hash (même UUID + même contenu = même résultat, sinon 409 IDEMPOTENCY_CONFLICT), verrou du compte, client archivé refusé, contrôle plafond, écriture append-only + solde, sync_changes, audit_events. Refus : 409 CREDIT_LIMIT_EXCEEDED {balance, limit, maxAllowed}. `PATCH /business/settings` : activation/montant du plafond (> 0), version optimiste.
**Flutter :** features/business/business_profile.dart (LimitCheck.of = règle serveur : alerte solde×10 ≥ plafond×9, égalité autorisée, au-delà bloqué), features/credits/{data/ledger_repository.dart, presentation/credit_screens.dart : UI 13 (montant + note facultative, nouveau solde en direct, UUID réutilisé en cas de nouvel essai et régénéré si la saisie change), UI 18/20 (confirmation), UI 39/40 (proche/atteint/bloqué, reste autorisé), UI 38 (plafond, avertissement du nombre de clients au-dessus en cas de baisse)}. Emplacement `voiceNoteButtonProvider` réservé au bouton vocal P10.
**Résultats réels :** backend 67/67 sur PostgreSQL 17 embarqué : bornes 89/90/99,5+0,5/+4,5/+5,5/+0,001, client à 105 conservé puis bloqué, désactivation débloque, conflit de version, montants invalides, rejeu/conflit d’idempotence, autre tenant 404, 8 crédits concurrents de 30 DT → exactement 3 acceptés (solde 90), même UUID concurrent écrit une seule fois. Flutter 52/52, `flutter analyze` sans problème.
**Décisions :** ADR docs/adr/0001-plafond-strict-en-ligne.md (strict seulement côté serveur ; contrôle local provisoire). Verrou au niveau business (plafond global) plutôt que par compte.
**Rollback :** V6 additive (colonne) ; retirer ledger/ et features/credits, routes credit/limit.

## P07 — Paiements, historique et corrections (2026-12-11)
**Backend :** LedgerService.payment / reverse / history / get (même transaction, verrous et idempotence que le crédit). `POST /customers/{id}/payments` (paiement > solde → 409 PAYMENT_EXCEEDS_BALANCE {balance, maxAllowed}), `POST /entries/{id}/reversal` {operationId, reason (1–300), occurredAt} : crédits seulement (sinon 409 NOT_REVERSIBLE), montant repris de l’écriture d’origine, une seule correction (409 ALREADY_REVERSED, vérifié sous le verrou + index unique), solde négatif refusé (409 REVERSAL_EXCEEDS_BALANCE), audit LEDGER_REVERSAL. `GET /customers/{id}/entries?cursor=&limit=` (keyset sur seq, plus récent d’abord), `GET /entries/{id}` (avec reversedBy). occurredAt (client) et recordedAt (serveur) distincts. Aucune migration.
**Flutter :** features/credits/presentation/payment_screens.dart : UI 19 (montant libre ou « Tout régler », reste à payer, refus local au-delà du solde ; accessible même client bloqué), UI 20 (écran de confirmation partagé avec UI 18), UI 21 (historique +/−, date, état plafond, pagination), UI 10 « Dernières opérations » (5 + Voir tout), UI 22 (montant, note, dates, « Signaler une erreur »), UI 24 (raison obligatoire, explication contre-écriture). historyProvider/entryProvider dans ledger_repository.dart, invalidés après chaque écriture. Fake ledger du harness étendu (pagination, corrections).
**Résultats réels :** backend 73/73 : 75−20=55, tout régler → 0, 105−6=99 débloque le crédit, paiement > solde rejeté, ordre stable et pagination sans doublon, correction unique/auditée/rejouable, correction refusée si solde négatif ou si paiement, isolation tenant (404 partout), concurrence paiements/crédits/corrections cohérente (solde = somme des delta, jamais négatif, ≤ 1 correction). Flutter 61/61, `flutter analyze` sans problème. docs/openapi.json régénéré.
**Limites :** « Partager le reçu » ouvre le détail ; partage PDF/WhatsApp et UI 23 en P12. Lecture du vocal sur UI 22 en P10.
**Rollback :** pas de migration ; retirer les nouvelles méthodes/endpoints de ledger/ et payment_screens.dart + routes history/payment/entries.

## P08 — Accueil et indicateurs clients (2026-12-11)
**Backend :** dashboard/DashboardController `GET /dashboard` : une seule requête agrégée tenant-scopée (somme des soldes > 0, nombre de débiteurs, réglages du plafond + version) + 5 clients récents (CustomerService.recent, tri par dernière activité compte/fiche). Pas de N+1. Le statut client reste un calcul dérivé unique côté client (BusinessProfile.statusFor = règle serveur).
**Flutter :** features/home/home_screen.dart : DashboardRepository (HTTP), dashboardProvider (re-chargé dès que le cache clients change, donc après chaque crédit/paiement/correction), UI 07 (carte vert profond « Mes clients me doivent », total + nombre de débiteurs, Ajouter un crédit → UI 11, Recevoir de l’argent → UI 11 paiement, « Mes clients » avec CustomerRow normal/ocre/rouge + icône + texte, zéro client → « Ajouter mon premier client »). Pas de graphique.
**Résultats réels :** backend 75/75 (somme/count exacts à 3 décimales, zéro, paiement complet retire un débiteur, réglages renvoyés, autre tenant ne voit rien). Flutter 65/65 (totaux, plafond désactivé = aucun signal, seuils 90/100, zéro client, rafraîchissement après paiement qui débloque).
**Rollback :** pas de migration ; retirer dashboard/, CustomerService.recent et features/home ; route /home revient au placeholder.

## P09 — Lexique interne et extraction tunisienne (2026-12-12)
**Backend :** `src/main/resources/lexicon/lexicon.json` (v2) : produits par métier (GROCERY, PRODUCE, CLOTHING, MECHANIC, HARDWARE ; OTHER vide) avec alias FR/AR/Arabizi et unités autorisées, unités (kg, g, l, pièce, plateau, paquet, boîte, bouteille), numéraux dialectaux (zouz, thletha…), fractions (nss, rob3, demi), conjonctions, négations, devises. lexicon/{Lexicon, LexiconParser, LexiconService, LexiconController}. Import au démarrage idempotent dans `lexicon_entries` (une ligne plus récente n’est jamais écrasée : mise à jour dynamique = insérer une version supérieure). `GET /lexicon?since=N` (snapshot complet ou delta par version, règles incluses), `POST /lexicon/extract {text ≤ 1000}` → items {start, end, source, productId?, nameFr?, nameAr?, quantity?, unit?, needsReview}. Aucune migration.
**Parser déterministe :** normalisation arabe partagée (SearchNormalizer.fold), segmentation (ponctuation, « w/و/et », clitiques و/ال), chiffres arabes, décimales « 1,5 », fractions exactes « 1/2 » (1/3 → à vérifier), « kilo w nos » = 1,5, unité seule = 1 (« litre hlib »), quantité avant ou après le produit, plus long alias d’abord, négation (« ma…ch », bla, pas de, بلاش) = rien d’extrait, nombre suivi d’une devise = prix ignoré, inconnus gardés dans la note (item sans nom si une quantité est dite). Jamais de prix ni de montant ; rien d’inventé : quantité/unité absentes = null + à vérifier, unité incompatible = à vérifier.
**Flutter :** features/voice/data/extraction_repository.dart (DetectedItem : source, nom nullable, quantité décimale en texte exact, unité nullable, état TO_REVIEW/CONFIRMED/REMOVED), features/voice/presentation/note_review_screen.dart (UI 37 : texte reconnu éditable, achats détectés, corriger quantité/unité ou ignorer, « Utiliser cette note », montant inchangé ; échec d’extraction non bloquant). Branché sur le vocal en P10 (aucun écran produits).
**Résultats réels :** backend 105/105 dont 24 cas UTF-8 (src/test/resources/lexicon/extraction-cases.json : exemple du Design Book en Arabizi et en arabe, harakat, demi-kilo, nss kilo, kilo w nos, code-switch, négations FR/Arabizi/AR, inconnus, bruit, unité incompatible, ambiguïté, prix ignoré) + unicité des alias par métier + import/delta/extraction par métier via l’API. Flutter 71/71.
**Limites :** corpus humain consenti non disponible ici (à ajouter au même fichier de fixtures) ; pas de suppression d’entrée de lexique en delta (V1) ; extraction côté serveur (hors ligne : la note reste saisissable, extraction à la synchro P13/P14).
**Rollback :** retirer lexicon/ et le JSON ; les lignes importées restent inoffensives (ou `delete from lexicon_entries where version = 2`).

## P10 — Vocal Deepgram Nova-3 ar-TN (fait, 2026-12-12)
**Backend.** Migration additive `V7__voice_pipeline.sql` (error_code, provider_request_id, billed_ms, updated_at, index). Paquet `voice/` :
`SpeechToTextProvider` (interface), `DeepgramProvider` (Token serveur, type réel, `model=nova-3&language=ar-TN`), `AudioSniffer`
(signatures wav/webm/ogg/mp4/mp3/aac), `AudioStore` (dossier privé, garde anti-traversée), `VoiceService` (consentement, 10 MiB,
60 s, quota mensuel par commerce + budget global, idempotence `clientVoiceId`, verrou commerce, revue versionnée, purge 30 j),
`VoiceWorker` (file PostgreSQL `voice_jobs` SKIP LOCKED, bail, 429/5xx bornés, 402 arrête tout, résultat inconnu sans
relance auto, transcription vide), `VoiceController` (`POST /voice-notes` 202, `GET /{id}`, `GET /{id}/audio` no-store/410,
`PATCH /{id}/review`, `POST /{id}/retry`). `POST /credits` accepte `voiceId` (même commerce, lien unique) ; le montant ne vient
jamais du vocal. 413 `AUDIO_TOO_LARGE`. OpenAPI régénéré.
Tests : `VoiceApiTest` (8, faux STT), `DeepgramProviderTest` (6, serveur HTTP local : en-têtes, requête, 402/429/5xx/400,
délai, réponse illisible, pas d'appel sans clé), `WerTest`. `DeepgramLiveTest` opt-in payant (`KARNETI_DEEPGRAM_LIVE=true`),
**non exécuté**.
**Flutter.** `record` 7.2.0 (flux PCM 16 kHz mono → WAV), `audioplayers` 6.8.1. `VoiceRepository` (+fake), `VoiceRecorder`,
`VoicePlayer`, consentement de session. UI 36 `VoiceRecordScreen` (permission au premier usage, minuteur, arrêt auto 60 s,
annuler, repli « Écrire la note »), UI 41 (audio gardé, renvoi avec le même id), interrogation de l'état, UI 37 avec
« Réécouter » puis `PATCH review`, note et `voiceId` renvoyés à UI 13 sans toucher au montant ; UI 22 « Écouter le vocal ».
Permissions : Android RECORD_AUDIO, iOS/macOS NSMicrophoneUsageDescription, entitlements macOS audio-input/network.client.
Infra : variables `KARNETI_VOICE_*`, volume `voice` (Dockerfile crée `/data/voice` pour l'utilisateur app).
Guide : `docs/VOICE.md` (configuration, erreurs, test réel, matrice OS).
**Commandes.** `./mvnw -B -q test` → 121/121 ; `flutter analyze` propre ; `flutter test` → 81/81 ; `flutter build web` OK ; `flutter build apk --debug` OK (record + audioplayers).
**Risques.** Qualité ar-TN non mesurée (WER à faire sur corpus consenti) ; enregistrement non essayé sur appareil réel ;
file hors ligne durable seulement en P13 (aujourd'hui l'audio en attente vit dans l'écran) ; l'arrêt 402 est en mémoire
(levé au redémarrage) ; stockage disque local (S3/objet à prévoir si plusieurs instances).
**Retour arrière.** Retirer `voiceNoteButtonProvider` (null) côté app ; vider `DEEPGRAM_API_KEY` (vocal désactivé, 503) ;
V7 est additive (aucune donnée perdue).
**Suivant.** P11 Réglages, langue, sécurité locale.

## P11 — Réglages, langue et sécurité locale (fait, 2026-12-12)
**Backend.** `PATCH /business/settings` exige le rôle OWNER (403 `FORBIDDEN`), garde la version optimiste
(409 `VERSION_CONFLICT`) et le business_id du jeton. `POST /auth/password/change` exige le mot de passe actuel,
révoque toutes les autres sessions et renvoie une nouvelle paire de jetons pour cet appareil (cookie sur le Web).
Tests : `SettingsApiTest` (4 : changement de métier sans perte de notes + lexique, langue persistée, version
périmée / plafond 0, isolement + non-membre 403), `AuthApiTest` mis à jour (mauvais mot de passe, autres
appareils déconnectés, nouvelle session valide).
**Flutter.** UI 28 `SettingsScreen` (compte, métier, langue, plafond → UI 38 existante, sécurité, sauvegarde,
déconnexion ; aucun menu produit). UI 29 `LanguageScreen` (FR/AR, RTL immédiat, mémorisé sur l'appareil avec
`shared_preferences` et dans le profil). UI 30 `SecurityScreen` (changement de mot de passe, verrouillage PIN,
biométrie si disponible). `LocalLock` (PBKDF2, coffre OS, 5 essais libres puis attente croissante, effacement
à 10, fenêtre hors ligne 72 h), `LockGate` (verrou au démarrage et après 1 min en arrière-plan, état conservé).
Dépendances : `local_auth` 3.0.3, `cryptography` 2.9.0, `shared_preferences` 2.5.6 ; Android
`FlutterFragmentActivity`, thème AppCompat, `USE_BIOMETRIC` ; iOS `NSFaceIDUsageDescription`.
Doc : `docs/SECURITY_LOCAL.md`.
**Tests.** `settings_test.dart` (13 : PIN jamais en clair, compte à rebours, attentes 30/60 s, effacement, remise à
zéro, hors ligne 72 h, démarrage verrouillé, UI 28 sans produit, métier, RTL persistant après redémarrage, mauvais
mot de passe, PIN + déverrouillage, biométrie, déconnexion après 10 essais, alerte plafond recalculée).
**Commandes.** `./mvnw -B -q test` → 125/125 ; `flutter analyze` propre ; `flutter test` → 94/94 ;
`flutter build apk --debug` OK (local_auth, FragmentActivity, AppCompat).
**Risques.** Biométrie, Keystore/Keychain et reprise après arrière-plan non essayés sur appareil réel ; PBKDF2 en Dart
pur (~100 000 itérations) peut prendre ~1 s sur un téléphone d'entrée de gamme ; détection hors ligne branchée en P13.
**Retour arrière.** Retirer `builder: LockGate` dans `main.dart` (le PIN reste inutilisé) ; l'API reste compatible
(le changement de mot de passe renvoie maintenant 200 + jetons au lieu de 204).
**Suivant.** P12 Relevés PDF et partage.

## P12 — Relevés PDF et partage (fait, 2026-12-12)
**Backend.** `StatementService` + `GET /customers/{id}/statement?from=&to=` (période sur occurred_at, solde au début,
totaux achats/paiements/corrections sur toute la période, lignes ordre serveur avec solde après, 1000 lignes max +
`truncated`, 400 `INVALID_PERIOD`, 422 `PERIOD_AMBIGUOUS` si les horloges des appareils coupent un crédit et son
paiement) et `GET /ledger/{entryId}/receipt`. Isolement par business_id du jeton. Aucun champ audio ni URL.
Tests `StatementApiTest` (3 : Ahmed 115/20/95 sans l'autre client, corrections explicites + période avec solde
d'ouverture, reçu + 404 inter-commerce).
**Flutter.** `features/statements/` : modèles + dépôt + cache mémoire (« Non synchronisé »), `statement_pdf.dart`
(relevé A4 multipage et reçu A6, FR/AR RTL, polices embarquées, contrôle des glyphes), UI 23 `StatementScreen`
(périodes Tout / Ce mois / 30 jours, totaux, Partager sur WhatsApp, Enregistrer PDF), bouton « Voir le relevé »
sur la fiche client, « Partager le reçu » sur UI 22. `PdfShare` (printing 5.15.1 + file_selector 1.1.0).
Guide : `docs/SHARING.md`.
**Tests.** `statement_test.dart` (8 : Ahmed 115/20/95 + PDF `%PDF-` et nom de fichier, enregistrement, annulation
silencieuse, corrections et périodes, hors ligne non synchronisé, reçu, PDF FR et AR sans glyphe manquant, contrôle
du détecteur).
**Commandes.** `./mvnw -B -q test` → 128/128 ; `flutter analyze` propre ; `flutter test` → 102/102 ;
`flutter build web` OK.
`flutter build apk --debug` OK (printing, file_selector).
**Risques.** Feuilles de partage et WhatsApp réels non essayés ; cache hors ligne du relevé seulement en mémoire
(P13) ; Windows/Linux « Partager » ouvre le PDF faute de feuille de partage native.
**Retour arrière.** Retirer la route `statement`, le bouton « Voir le relevé » et `ShareReceiptButton` ; les deux
endpoints sont en lecture seule (aucune migration).
**Suivant.** P13 Base locale Drift et mode hors ligne.

## P13 — Base locale Drift et mode hors ligne (FAIT)
Fichiers : `app/lib/core/storage/local_db.dart` (+ .g.dart), `app/lib/core/sync/offline.dart` (OfflineStore, repositories
local-first clients/ledger/réglages/accueil, Connectivity, OutboxSync), `app/lib/core/sync/sync_screen.dart` (UI 32 SyncBanner,
UI 31 SyncScreen, SyncRunner), providers `remote*RepositoryProvider` + version locale, `Customer.confirmedBalance/localOnly`,
`LedgerRepository.credit/payment(occurredAt)`, file vocale UI 41, tags « En attente / Refusée », route `/settings/sync`,
l10n FR/AR, `docs/OFFLINE.md`. Tests : `test/core/offline_test.dart` (12 : mode avion, kill/redémarrage sur fichier,
doublons UUID, refus en ligne, refus au rejeu, session expirée, client créé hors ligne, client refusé, isolation de compte,
réglages en cache, panne disque, vocal en attente) + `local_db_smoke_test`. Les tests widget gardent les fakes (DB null).
Commandes : `dart run build_runner build`, `flutter gen-l10n`, `dart format`, `flutter analyze` (0), `flutter test` (115/115),
`flutter build web` OK, `flutter build apk --debug` OK. Backend inchangé.
Risques : Web sans stockage local ; pas de SQLCipher (protection OS documentée) ; plafond hors ligne provisoire ; données
locales pas encore effacées à la déconnexion (P15). Retour arrière : remettre les providers `*RepositoryProvider` sur Http
(supprimer offline.dart/sync_screen.dart, local_db.dart). Suivant : P14.

## P14 — Synchronisation multi-appareils et conflits (FAIT)
Backend : `sync/SyncLog.java` (verrou consultatif par commerce avant `sync_changes`, utilisé par LedgerService,
CustomerService, BusinessService), `sync/SyncService.java` + `SyncController.java` (bootstrap, push par opération,
pull paginé à curseur opaque, lien vocal différé). Aucune migration (table `sync_changes` existante).
App : `core/sync/sync_api.dart` (HttpSyncApi), `OutboxSync` pousse en lots puis tire les changements, sérialise les
synchros, « Refaire » (nouvel UUID) ; schéma Drift v2 (`outbox.entry_op_id`, table `sync_meta`) avec migration ;
statuts « À sauvegarder / À vérifier / À jour » ; vocal hors ligne lié au crédit (`pending:<clientVoiceId>`).
Tests : backend `SyncApiTest` 8/8, suite complète 136 (0 échec, 1 ignoré = Deepgram live) ; Flutter 118/118,
`flutter analyze` 0. OpenAPI régénéré (3 chemins /sync). Doc : `docs/SYNC.md` (procédure de résolution).
Commandes : `./mvnw -B -q test`, `dart run build_runner build`, `flutter gen-l10n`, `flutter analyze`, `flutter test`.
Risques : le verrou par commerce sérialise les écritures d'un même commerce (négligeable pour un petit commerce) ;
validé avec deux bases locales simulées, pas sur deux téléphones réels. Retour arrière : retirer le paquet `sync`
et rétablir les `insert into sync_changes` ; côté app, revenir au rejeu par opération (P13). Suivant : P15.

## P15 — Déconnexion et protection des données (FAIT)
Backend : `TokenService.accessToken(..., sessionFamily)` ajoute `sid` ; `SecurityConfig` refuse un jeton dont la session est
révoquée/expirée (1 requête indexée par appel) ; `AuthService.logout` idempotent + audit `LOGOUT`. Tests `AuthApiTest`
(révocation refresh + access immédiate, idempotence, audit sans secret, autre appareil reste connecté).
App : `AuthRepository.logout({force})` ne lâche plus la session hors ligne ; `AuthController.logout` efface la copie
locale (`OfflineStore.wipe`) et le PIN après succès ; UI 33 (Réessayer / Rester connecté, renvoi vers UI 31 si refus),
UI 34, UI 35 ; hors ligne → verrouillage si PIN sinon message ; sorties forcées du verrou gardent les données.
Tests : `test/features/settings/logout_test.dart` (9 : annulation, logout normal, 2 en attente, réessai réussi, réessai
hors ligne/audio, rejet non résolu, réseau coupé avec/sans PIN, PIN effacé), `offline_test` groupe P15 (effacement,
redémarrage après logout, autre compte intact, logout hors ligne garde tout). Backend 137 (0 échec, 1 ignoré),
Flutter 129/129, analyze 0. Doc : `docs/SECURITY_LOCAL.md` § Déconnexion.
Risques : vérification de session à chaque requête = 1 SELECT indexé (ok pour la cible) ; sortie forcée garde les données
locales chiffrées par l'OS. Retour arrière : retirer le validateur `sid` et le paramètre `force`. Suivant : P16.

## P16 — Validation multiplateforme et accessibilité (FAIT, plateformes partiellement vérifiées)
Fichiers : `app/test/platform/responsive_a11y_test.dart` (24 tests), corrections de débordement à 200 % de texte
(`SelectedCustomerCard` montant en FittedBox, totaux du relevé en Wrap), raccourci Échap = retour (`main.dart`),
garde HTTPS des builds release (`main.dart`), `backend/.../common/SecurityHeadersTest.java` (2), `scripts/build.ps1`,
`docs/PLATFORMS.md` (matrice et preuves).
Résultats réels : Flutter 153/153, `flutter analyze` 0, `flutter build web` OK, `flutter build apk --debug` OK,
`flutter build windows` **échoue** (Mode développeur Windows désactivé), backend SecurityHeadersTest 2/2.
Non vérifié ici : iOS, macOS, Linux (OS absents), appareils réels (micro, biométrie, partage, lecteurs d'écran).
Retour arrière : retirer le test plateforme et revenir aux Row d'origine. Suivant : P17.

## P17 — Tests E2E, sécurité et fiabilité (FAIT)
Ajouts : `app/test/e2e/journey_test.dart` (parcours complet), `backend/src/test/java/tn/karneti/ReliabilityTest.java`
(injection, invariants après activité, métriques sans contenu), `backend/src/main/resources/db/verify/ledger_invariants.sql`
(contrôle après restauration), compteurs Micrometer `karneti.sync.operations` et `karneti.voice.transcriptions`.
Rapport : `docs/TEST_REPORT.md` (résultats réels, couverture critère par critère, non exécuté, défauts, go/no-go).
Résultats : backend 142 (0 échec, 1 ignoré), Flutter 154/154, analyze 0, format 0.
Non exécuté : scan de dépendances (téléchargement de base requis), pg_dump/pg_restore réels, tests sur appareils.
Retour arrière : supprimer les fichiers de test ajoutés et les deux compteurs. Suivant : P18.

## P18 — Infrastructure, CI/CD et livraison (FAIT côté code, à valider sur un hôte Docker)
Fichiers : `infra/docker-compose.prod.yml` (Postgres/backend non publiés, backend read-only, volumes privés DB/audio,
Caddy HTTPS automatique), `infra/Caddyfile` (API + santé seulement, HSTS, limite 11 Mo), `infra/.env.example` (variables prod),
`backend/.dockerignore`, readiness/liveness (`application.yml`, `SecurityConfig`, test dans `KarnetiApplicationTests`),
compose dev → readiness, `scripts/backup.sh` (pg_dump -Fc + audio + SHA256, AES-256 PBKDF2, phrase en fichier, rétention 14,
suppression seulement avec PRUNE=1), `scripts/restore.sh` (refuse la base vive, vérifie SHA, pg_restore, invariants),
`scripts/smoke.sh` (lecture seule), `scripts/build-web.sh` (HTTPS obligatoire, garde anti-secret dans le bundle),
`app/android/app/build.gradle.kts` (clé d'upload via key.properties ignoré par Git, sinon release non signée — plus de clé debug),
`.github/workflows/ci.yml` (format/analyze/test Flutter, mvn verify, gitleaks + osv-scanner, builds Web/APK/AAB, image
vérifiée sans secret et poussée sur GHCR depuis main seulement, déploiement manuel derrière l'environnement « production »),
`docs/OPERATIONS.md` (installation, mise à jour, rollback image + migrations additives, sauvegarde, restauration, rotation des
secrets, alertes Deepgram 402/429/budget, publication magasins).
Exécuté ici : YAML compose/CI/application valides ; `bash -n` des 4 scripts ; aller-retour chiffrement du format de sauvegarde
(OpenSSL 3.2 : SHA OK, mauvaise phrase refusée) ; `KarnetiApplicationTests` 3/3 (readiness/liveness) ; `flutter build apk --debug` OK
avec la nouvelle configuration de signature.
Non exécuté (Docker absent sur l'hôte) : `docker build`, stack prod, restart, backup/restore réels sur base distincte, smoke contre
la stack, CI GitHub (aucun push). À valider : `up -d --wait` → `smoke.sh` → `backup.sh` → `restore.sh` → redémarrage → `smoke.sh`.
Retour arrière : supprimer les fichiers ajoutés ; restaurer l'ancien healthcheck et la signature debug (déconseillé). Suivant : P19.

## P19 — Audit final et version 1.0 (FAIT : version candidate, non publiée)
Audit (commandes grep rejouables, résultats réels) : 3 onglets (Accueil, Clients, Réglages) ; aucun panier/catalogue/stock/
intérêt/simulation dans `app/lib` ni `backend/src/main` ; aucun TODO/placeholder ; aucun `double`/`float` pour l'argent
(seulement des délais SQL) ; ledger protégé par trigger `ledger_append_only` ; journaux sans PII (identifiants techniques) ;
lexique et vocal sans prix ni montant ; Swagger non exposé derrière le proxy (Caddy ne relaie que `/api` et la santé) ;
aucun secret dans le dépôt ni dans `build/web`. Aucun défaut critique trouvé.
Version : app `1.0.0+1`, backend `1.0.0-rc.1` (`pom.xml`).
Rejoué : `./mvnw -B -q verify` → 142 exécutés, 0 échec, 1 ignoré (Deepgram réel), jar `karneti-backend-1.0.0-rc.1.jar` ;
`dart format` 0 changement ; `flutter analyze` 0 ; `flutter test` 154/154 ; `flutter build web --release` (URL HTTPS) OK ;
`flutter build apk --debug` OK.
Livrables : `README.md` (final), `docs/RELEASE_NOTES.md`, `docs/REQUIREMENTS_MATRIX.md`, `docs/PRODUCTION_CHECKLIST.md`.
Décision : **GO bêta interne** après vérification Docker ; **NO-GO production** tant que les cases « Bloquant » ne sont pas
cochées (stack Docker + restore réel, CI distante, appareil Android réel, conformité INPDP / données vocales).
Retour arrière : remettre la version `0.0.1-SNAPSHOT` ; les documents ajoutés n'affectent pas le code.
Rien n'a été commité, poussé ni déployé.

## Suite P13 — Web hors ligne (12/12/2026, accord de l'utilisatrice pour le téléchargement)
`sqlite3.wasm` téléchargé depuis la release officielle `sqlite3-3.9.3` (758 836 octets, sha256 identique à celui publié par GitHub)
dans `app/web/` ; `drift_worker.js` compilé localement (drift 2.36.0) copié dans `app/web/`. `localDbProvider` ouvre la base
sur toutes les plateformes (`DriftWebOptions`) ; la synchro toutes les 30 s tourne aussi sur le Web (`SyncRunner`).
Vérifié : Chromium réel piloté par CDP, page `tool/web_db_check.dart` → lignes 1, 2, 3 sur trois chargements puis 7 après
fermeture/réouverture du navigateur (stockage `sharedIndexedDb`). `flutter analyze` 0, `flutter test` 154/154,
`flutter build web --release` OK (les deux fichiers sont dans `build/web`).
Non vérifié : Firefox, Safari ; parcours complet de l'app Web contre un backend réel. Retour arrière : remettre
`if (kIsWeb) return null;` dans `localDbProvider` et retirer les deux fichiers de `app/web/`.
