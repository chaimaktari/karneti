# Karneti 1.0.0-rc.1 — notes de version (candidate, non publiée)

App `1.0.0+1`, backend `1.0.0-rc.1`, schéma Flyway V1→V7, base locale Drift v2.

## Ce que fait la V1
- **Carnet de crédits** : client → montant (seul champ obligatoire, il fait foi) → note écrite ou vocale facultative.
  UI 11 → UI 13 sans écran intermédiaire. Trois onglets : Accueil, Clients, Réglages.
- **Paiements**, historique, correction d'une écriture par contre-écriture auditée (jamais de suppression).
- **Plafond global** (100,000 DT proposé, désactivé au départ) : alerte dès 90 %, égalité autorisée, au-delà refusé
  par le serveur sous verrou ; contrôle local provisoire hors ligne.
- **Vocal** (Deepgram Nova-3 ar-TN, via le backend uniquement) : consentement, limites taille/durée, quota, audio et
  transcription originale séparés de la note corrigée, produits/quantités extraits du lexique sans rien inventer.
  Le vocal ne modifie jamais un montant ; la saisie manuelle reste toujours possible.
- **Relevé PDF** FR/AR et partage.
- **Hors ligne** (Android, desktop et Web) : file d'opérations idempotentes (UUID), synchronisation multi-appareils,
  rejets visibles « À vérifier » avec « Refaire ».
- **Sécurité** : JWT court + refresh opaque rotatif, révocation immédiate à la déconnexion, verrou PIN/biométrie,
  isolation par commerce issue de l'identité, en-têtes de sécurité, limites de débit.
- Français et arabe (RTL), texte jusqu'à 200 %, 360 → 1440 dp.

## Hors périmètre (volontairement)
Panier, catalogue visible, gestion de produits, stock, intérêts, simulation bancaire, SMS. Écrans 12, 14–17 et 25–27 retirés.

## Limites connues
- Web : hors ligne après une première ouverture en ligne (pas de service worker) ; données dans le navigateur, sans verrou PIN.
- Vérifié sur Android (build) et Web ; Windows bloqué par le Mode développeur ; iOS/macOS/Linux non construits.
- Pas de chiffrement SQLCipher de la base locale (bac à sable OS).
- Plafond strict entre appareils hors ligne impossible : le serveur tranche à la synchronisation.

## Mise à niveau / retour arrière
Migrations additives uniquement ; retour arrière = image précédente (`docs/OPERATIONS.md` § 2).
