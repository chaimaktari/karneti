# Exploitation — runbook (P18)

Un serveur Linux avec Docker suffit (pas de Kubernetes). Tout se lance depuis la racine du dépôt.

## 1. Première installation
1. `cp infra/.env.example infra/.env.prod`, `chmod 600 infra/.env.prod`, remplir :
   `DB_PASSWORD`, `KARNETI_JWT_SECRET` (`openssl rand -base64 48`), `KARNETI_OTP_PEPPER` (`openssl rand -base64 24`),
   `KARNETI_DOMAIN`, `ACME_EMAIL`, `SMTP_*`, `DEEPGRAM_API_KEY` (facultatif : sans clé, le vocal répond « indisponible »,
   la saisie manuelle reste).
2. Phrase de sauvegarde : `openssl rand -base64 32 > /etc/karneti/backup.pass && chmod 600 /etc/karneti/backup.pass`.
   Garder une copie hors du serveur (coffre) : sans elle, les sauvegardes sont illisibles.
3. Web : `./scripts/build-web.sh https://<domaine>` (ou l'artefact `app-<sha>` de la CI dans `app/build/web`).
4. `docker compose -f infra/docker-compose.prod.yml --env-file infra/.env.prod up -d --wait`
5. `./scripts/smoke.sh https://<domaine>` doit afficher uniquement des `ok`.

Seuls 80/443 (Caddy) sont publiés ; PostgreSQL et le backend restent sur le réseau Docker interne.
Flyway applique les migrations au démarrage du backend.

## 2. Mise à jour et retour arrière
- Mise à jour : `./scripts/backup.sh`, puis `KARNETI_IMAGE=ghcr.io/<owner>/karneti-backend:<sha>` dans `.env.prod`,
  `docker compose ... up -d --wait`, puis `smoke.sh`.
- Retour arrière : remettre le tag précédent dans `KARNETI_IMAGE` et `up -d --wait`. Les migrations sont **additives**
  (règle du projet) : l'ancienne image fonctionne sur le schéma plus récent. Une migration qui supprime ou renomme
  doit être livrée en deux versions (expand → contract) et jamais sans autorisation.
- Web : redéployer l'ancien `app/build/web` (artefact CI conservé 14 jours).
- Mobile : pas de retour arrière en magasin ; publier une version corrigée (versionCode +1).

## 3. Sauvegarde
`ENV_FILE=infra/.env.prod ./scripts/backup.sh` (cron quotidien conseillé, ex. `15 2 * * *`).
Produit `karneti-<date>.tar.enc` : `pg_dump -Fc` + archive du volume audio + SHA256, chiffré AES-256 (PBKDF2,
200 000 itérations), phrase lue depuis un fichier, jamais en argument. 14 sauvegardes gardées ; les plus anciennes
sont listées et supprimées seulement avec `PRUNE=1`. Copier le dossier hors du serveur (stockage objet chiffré).

## 4. Restauration (toujours sur une base distincte)
`ENV_FILE=infra/.env.prod ./scripts/restore.sh /var/backups/karneti/karneti-<date>.tar.enc [karneti_restore]`
- Refuse la cible `karneti` (base vive). Vérifie les SHA256, restaure, exécute
  `backend/src/main/resources/db/verify/ledger_invariants.sql` (0 ligne attendue) et affiche la version du schéma.
- Bascule (incident uniquement, avec accord) : arrêter `backend`, renommer les bases
  (`alter database karneti rename to karneti_old; alter database karneti_restore rename to karneti;`),
  recopier l'audio extrait dans le volume `voice`, redémarrer, `smoke.sh`. Garder `karneti_old` jusqu'à validation.

## 5. Rotation des secrets
| Secret | Procédure | Effet |
|---|---|---|
| `KARNETI_JWT_SECRET` | changer, `up -d backend` | jetons d'accès invalidés ; les apps se reconnectent via le refresh (opaque, en base) |
| Refresh tokens | `update refresh_sessions set revoked_at = now() where revoked_at is null;` | tout le monde doit se reconnecter |
| `KARNETI_OTP_PEPPER` | changer, redémarrer | codes de réinitialisation en cours invalides (10 min) |
| `DB_PASSWORD` | `alter role karneti password '...'` puis `.env.prod`, `up -d backend` | aucun |
| `DEEPGRAM_API_KEY` | nouvelle clé côté Deepgram, `.env.prod`, `up -d backend`, révoquer l'ancienne | aucun |
| Phrase de sauvegarde | nouvelle phrase pour les prochaines ; **garder l'ancienne** tant que d'anciennes sauvegardes existent | aucun |

## 6. Surveillance et alertes
- Santé : `/actuator/health/readiness` (base incluse) et `/liveness`, utilisés par Compose et `smoke.sh`.
- Métriques internes (Micrometer, non publiées) : `karneti.sync.operations{kind,status,code}`,
  `karneti.voice.transcriptions{result}`. Pour les exporter, ajouter un registre (Prometheus) sur un port interne.
- Alertes à configurer chez l'hébergeur/superviseur :
  - readiness KO 2 min ; disque > 80 % (base, audio, sauvegardes) ; sauvegarde absente depuis 26 h ;
  - Deepgram : réponses `402` (crédit épuisé) ou `429`, et budget mensuel `KARNETI_VOICE_BUDGET_SECONDS` > 80 %
    (`select sum(duration_ms)/1000 from voice_notes where created_at >= date_trunc('month', now())`) ;
  - taux de `REJECTED` en synchro anormal (plafond/solde : signal produit, pas une panne).
- Journaux : `docker compose logs backend` ; pas de PII (identifiants techniques seulement).

## 7. Publication des applications
- Android : créer la clé d'upload (`keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000
  -alias upload`), la garder hors Git, puis `app/android/key.properties` (`storeFile`, `storePassword`, `keyAlias`,
  `keyPassword`). Sans ce fichier, la release n'est **pas signée** (aucune signature fictive). CI : secrets
  `ANDROID_KEYSTORE_B64` et `ANDROID_KEY_PROPERTIES`. Publier l'AAB dans Play Console (piste interne d'abord).
- iOS/macOS : compte Apple Developer, signature Xcode sur un runner macOS ; non configuré.
- Windows/Linux : `scripts/build.ps1` sur l'OS cible ; signature de code non configurée.
