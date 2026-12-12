# Synchronisation multi-appareils (P14)

## API (`backend/src/main/java/tn/karneti/sync`, OpenAPI `docs/openapi.json`)
| Endpoint | Rôle |
|---|---|
| `POST /api/v1/sync/bootstrap` | Copie complète (clients + soldes, réglages) + curseur, dans un seul instantané REPEATABLE READ |
| `POST /api/v1/sync/push` | ≤ 100 opérations dans l'ordre ; un résultat par opération : `APPLIED`, `REJECTED` (+ `code`), `RETRY` |
| `GET /api/v1/sync/pull?cursor=&limit=` | Changements après le curseur (état actuel de chaque objet), `hasMore`, curseur opaque |

- Opérations : `CUSTOMER`, `CREDIT`, `PAYMENT`, `VOICE` (lie un vocal enregistré hors ligne à son crédit via
  `clientVoiceId` + `entryOperationId` ; l'écriture comptable n'est jamais modifiée, le lien vit dans `voice_notes`).
- Chaque opération passe par les mêmes services que l'API REST (validation, verrou du compte, plafond, idempotence
  par UUID) dans **sa propre transaction** : un refus métier ne fait pas échouer le lot.
- Un client refusé entraîne `CUSTOMER_REJECTED` pour ses opérations du même lot. Erreur 5xx/429 : `RETRY` pour
  l'opération et toutes les suivantes (ordre causal conservé).
- Pas de « dernier qui écrit gagne » sur l'argent : chaque crédit/paiement est une écriture du ledger validée contre le
  solde **serveur** du moment. Clients et réglages gardent leur `version` (409 `VERSION_CONFLICT` en ligne).
- Séquences sans perte : `SyncLog` prend `pg_advisory_xact_lock(business)` juste avant d'écrire `sync_changes`, donc
  l'ordre des `seq` d'un commerce suit l'ordre des commits ; un curseur ne saute jamais une ligne validée en retard.
- Tombstones : un client archivé revient dans `pull` avec `archived: true` ; l'app le retire de sa liste.
- Isolation : `business_id` vient du jeton ; un autre commerce reçoit `NOT_FOUND`, rien dans `pull`.

## App (`app/lib/core/sync/offline.dart`, `sync_api.dart`)
1. Vocaux en attente envoyés d'abord (même `clientVoiceId`).
2. Outbox poussée par lots de 100, dans l'ordre `seq`. `APPLIED` → copie confirmée mise à jour + ligne supprimée ;
   `REJECTED` → « À vérifier » avec le motif ; `RETRY`/réseau/401 → on s'arrête, tout reste « À sauvegarder ».
3. Pull jusqu'à `hasMore = false` (bootstrap si aucun curseur), curseur gardé dans `sync_meta` (schéma v2).
Déclencheurs : connexion, retour du réseau, toutes les 30 s s'il reste du travail, « Synchroniser maintenant ».
Statuts : **À sauvegarder** (en attente), **À vérifier** (refusée), **À jour**.

## Procédure de résolution (UI 31)
- Opération « À vérifier » : elle n'a jamais compté dans le solde. Lire le motif (ex. plafond atteint, solde insuffisant).
- **Refaire** : renvoie les mêmes données sous un **nouvel UUID** (ex. après avoir relevé le plafond).
- **Retirer** : supprime l'opération locale ; la refaire à la main avec un autre montant si besoin.
- Un crédit déjà accepté se corrige par contre-écriture (P07), jamais en le modifiant.

## Tests
Backend `SyncApiTest` (8, PostgreSQL réel) : 2 appareils à 95 avec +4 chacun et plafond 100 → un accepté, un refusé ;
réémission après commit / crash avant ack (même UUID → même écriture, autre montant → `IDEMPOTENCY_CONFLICT`) ;
ordre client → crédit et client refusé ; pagination `limit=1` pendant 8 écritures concurrentes (aucune perte) ;
réglages obsolètes rattrapés + curseur invalide 400 ; autre commerce ; paiements concurrents ; vocal différé.
App `offline_test.dart` (groupe P14) : deux appareils, « Refaire », lien vocal, montée de schéma v1 → v2.
