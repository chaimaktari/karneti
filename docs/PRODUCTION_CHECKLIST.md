# Checklist de mise en production (P19)

Statut actuel : **NO-GO production**, **GO bêta interne** (Android + Web) une fois les points « Bloquant » de
l'infrastructure faits. Aucun défaut critique trouvé dans le code ; les blocages sont des vérifications non exécutées.

## Bloquant
- [ ] Sur un hôte Docker : `docker compose -f infra/docker-compose.prod.yml up -d --wait`, `scripts/smoke.sh`, redémarrage, re-smoke.
- [ ] `scripts/backup.sh` puis `scripts/restore.sh` sur base distincte : invariants = 0, nombre de clients/écritures identique.
- [ ] CI GitHub verte (tests, gitleaks, osv-scanner) sur le dépôt distant ; corriger toute vulnérabilité haute/critique.
- [ ] Domaine HTTPS, `KARNETI_CORS_ORIGINS` = ce domaine, `KARNETI_COOKIE_SECURE=true` (fixé par le compose prod).
- [ ] Secrets générés et stockés hors Git (JWT, pepper, DB, SMTP, phrase de sauvegarde avec copie hors serveur).
- [ ] Test sur au moins un Android réel (entrée, hors ligne/retour réseau, vocal, partage PDF, verrou).
- [ ] Conformité données personnelles en Tunisie (loi organique n° 2004-63, INPDP) : déclaration/autorisation pour les données
      clients et les enregistrements vocaux, transfert vers Deepgram (hors Tunisie), mentions d'information — **à valider par un juriste**.
- [ ] Politique vocale publiée : consentement (déjà demandé dans l'app), durée de conservation de l'audio, droit d'effacement.

## Avant ouverture large
- [ ] Clé Deepgram de production, budget mensuel et alertes 402/429/80 % (`docs/OPERATIONS.md` § 6).
- [ ] Mesure de qualité sur de vrais vocaux tunisiens (consentis) ; ajuster le lexique.
- [ ] Clé d'upload Android, fiche Play Console, politique de confidentialité, piste interne puis production.
- [ ] Sauvegarde quotidienne planifiée + copie hors site + test de restauration mensuel.
- [ ] Supervision readiness, disque, âge de la dernière sauvegarde.

## Selon les plateformes visées
- [x] Web hors ligne : `sqlite3.wasm` 3.9.3 (sha256 vérifié) + worker Drift ; persistance vérifiée dans Chromium.
- [ ] Web : tester Firefox et Safari (stockage choisi peut différer).
- [ ] Windows : activer le Mode développeur, `scripts/build.ps1`, signature de code.
- [ ] iOS / macOS : Mac + compte Apple Developer. Linux : hôte Linux.

## Décision
Go production quand toutes les cases « Bloquant » sont cochées, avec la date et la personne qui valide.
