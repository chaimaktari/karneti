# Mode hors ligne (P13)

## Ce qui marche sans Internet (natif : Android, iOS, Windows, macOS)
| Action | Hors ligne | Détail |
|---|---|---|
| Voir clients, soldes, historique | Oui | Copie locale Drift (dernière synchro) |
| Ajouter un crédit / un paiement | Oui | Écrit dans `outbox` + projection, statut « En attente d'envoi » |
| Créer un client | Oui | Ligne `localOnly`, envoyée avant ses opérations |
| Enregistrer un vocal | Oui (UI 41) | Audio gardé dans `voice_queue`, envoyé plus tard (même `clientVoiceId`) |
| Corriger (contre-écriture), modifier/archiver un client, réglages | Non | Action sensible : réseau requis (V1) |
| Première connexion | Non | Le cache est vide : erreur réseau affichée |

## Données locales (`app/lib/core/storage/local_db.dart`)
- `local_customers` : solde **confirmé** par le serveur (millimes entiers), jamais modifié par une opération en attente.
- `local_entries` : écritures confirmées (copie).
- `outbox` : opérations à envoyer, ordre causal `seq`, UUID `op_id` unique (doublon local = une seule ligne).
- `local_settings` : profil commerce (plafond) en lecture seule.
- `voice_queue` : audio en attente.
Toutes les lignes portent `business_id` : un autre compte sur le même appareil ne voit rien.
Le solde affiché = confirmé + crédits − paiements en attente ; l'écran client montre aussi « Solde confirmé ».

## Règles d'envoi (`OutboxSync`)
- Rejeu dans l'ordre `seq`, avec la date d'origine (`occurredAt`) et le même UUID : l'idempotence serveur évite tout doublon.
- Réseau absent, 401/session expirée, 429, 5xx : on s'arrête, tout reste en attente (rien n'est perdu).
- Refus métier (plafond, solde, validation) : l'opération passe « Refusée », visible (bandeau rouge, UI 31), n'entre
  jamais dans le solde ; l'utilisateur la retire puis la refait. Un client refusé entraîne le refus de ses opérations.
- Refus en ligne au moment de la saisie : rien n'est gardé, l'erreur est affichée comme avant.
- Déclencheurs : connexion, retour du réseau, toutes les 30 s s'il reste du travail, bouton « Synchroniser maintenant ».
- Le plafond hors ligne est un contrôle **provisoire** local ; le serveur reste l'autorité (pas de promesse inter-appareils).

## Sécurité
- Natif : base SQLite dans le dossier privé de l'application (sandbox OS, chiffrement disque Android/iOS).
  shortcut: pas de SQLCipher en V1 ; à ajouter si un audit exige le chiffrement applicatif.
- Audio en attente stocké dans la même base privée, supprimé après envoi.
- Effacement des données locales à la déconnexion : P15.

## Web
Même base locale et même file d'opérations que sur Android (12/12/2026).
- `app/web/sqlite3.wasm` : release officielle `sqlite3-3.9.3` de simolus3/sqlite3.dart (version du paquet `sqlite3` du
  `pubspec.lock`), 758 836 octets, sha256 `e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9` (vérifié).
  À remplacer par la release correspondante si `sqlite3` change de version dans le lockfile.
- `app/web/drift_worker.js` : compilé localement depuis `drift-2.36.0/web/drift_worker.dart` (aucun téléchargement).
  À recompiler si `drift` change de version.
- Stockage choisi par Drift selon le navigateur : OPFS si disponible, sinon IndexedDB (Chromium sans en-têtes COOP/COEP :
  `sharedIndexedDb`).
- Vérification : `tool/web_db_check.dart` (page de contrôle, non livrée) ajoute une ligne à chaque chargement ; dans
  Chromium 3 rechargements donnent 1 → 2 → 3, et après fermeture/réouverture du navigateur la suite continue (→ 7).
- Limites : pas de verrou PIN sur le Web ; données dans le stockage du navigateur (non chiffré), effacées à la déconnexion
  mais aussi si l'utilisateur vide les données du site ; l'app elle-même (HTML/JS) n'est pas mise en cache hors ligne
  (pas de service worker) : il faut l'avoir ouverte avec du réseau, puis une coupure n'empêche plus la saisie.
  Le panneau navigateur intégré de l'outil de dev refuse le `fetch` depuis le worker partagé (« Failed to fetch ») ;
  Chromium standard fonctionne.

## Contrat pour P14
Pull : `GET /sync/changes?since=` doit renvoyer clients + écritures modifiés pour remplacer la copie confirmée.
Push : l'outbox actuelle (POST credits/payments/customers avec UUID) reste le canal d'écriture.
