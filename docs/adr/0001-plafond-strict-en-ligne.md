# ADR 0001 — Plafond global strict en ligne, provisoire hors ligne

**Statut :** accepté (P06, 2026-12-11)

## Contexte
Le commerçant peut activer un plafond unique (proposé 100,000 DT, désactivé par défaut). Un nouveau crédit ne doit jamais faire dépasser ce plafond ; l'égalité est permise ; l'alerte commence à 90 %. Plusieurs appareils peuvent écrire, parfois hors ligne.

## Décision
- Le serveur est l'unique autorité. `LedgerService.apply` (utilisé par l'API REST et plus tard par la synchronisation) prend dans **une transaction** : `SELECT … FOR UPDATE` sur `businesses` (réglages du plafond), puis sur `customer_accounts` (ordre stable → pas d'interblocage), vérifie l'idempotence, applique `solde + montant ≤ plafond` en `NUMERIC` exact, ajoute l'écriture, met à jour la projection, écrit `sync_changes` et `audit_events`.
- Refus : `409 CREDIT_LIMIT_EXCEEDED` avec `balance`, `limit`, `maxAllowed = max(0, plafond − solde)`.
- Alerte : `solde × 10 ≥ plafond × 9` (comparaison entière, aucun flottant). Atteint : `solde ≥ plafond`.
- Baisser le plafond ne modifie aucun solde ni l'historique ; un solde au-dessus est conservé, seuls paiements et corrections restent possibles.
- Hors ligne (P13/P14) : le client applique la même règle sur le **dernier solde confirmé + ses opérations locales en attente**. C'est un contrôle provisoire. À la reprise, le serveur peut refuser ; l'opération refusée reste visible « à résoudre » et n'entre jamais dans le solde confirmé.

## Conséquences
- Garantie stricte **en ligne**, prouvée par `CreditApiTest.concurrentCreditsNeverExceedTheLimit` (8 crédits concurrents de 30 DT pour un plafond de 100 : exactement 3 acceptés, solde 90).
- Pas de promesse de plafond strict entre appareils hors ligne simultanément (documenté pour l'utilisateur).
- Le verrou sur la ligne `businesses` sérialise les écritures d'un même commerce : acceptable pour un petit commerce (quelques écritures/minute).
