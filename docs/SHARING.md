# Relevés et reçus PDF — guide de partage multi-OS (P12)

Le serveur fournit des données structurées (`GET /api/v1/customers/{id}/statement?from=&to=`,
`GET /api/v1/ledger/{entryId}/receipt`), filtrées par le business_id du jeton. L'app génère le PDF
localement (`pdf` 3.13.1) : aucune URL publique, aucun audio, une seule fiche client par document.

## Contenu
Relevé : client, commerçant, date d'établissement, période (optionnelle, sur la date de l'opération),
solde au début (si période), total des achats, argent reçu, corrections (contre-écritures, listées
explicitement avec leur motif), solde à payer, lignes (date, type, note/motif, montant, solde après).
Montants en DT à 3 décimales tels que donnés par le serveur. 1000 lignes au plus ; les totaux couvrent
toujours toute la période (`truncated` le signale). Hors ligne : dernière copie de la session marquée
« Non synchronisé » (cache en mémoire ; stockage durable avec Drift en P13).

Polices embarquées (OFL) : Lato (latin, chiffres) et Noto Sans Arabic ; arabe en RTL avec mise en forme
des lettres ; un test vérifie qu'aucun caractère des libellés FR/AR et des notes arabes ne manque.

## Partage — rien n'est envoyé automatiquement
| Plateforme | « Partager sur WhatsApp » | « Enregistrer PDF » |
|---|---|---|
| Android / iOS | feuille de partage native (WhatsApp si installé, sinon autre app) | feuille de partage → « Enregistrer dans Fichiers » |
| macOS | feuille de partage macOS | boîte « Enregistrer sous » |
| Windows / Linux | ouvre le PDF (fichier temporaire) dans le lecteur par défaut | boîte « Enregistrer sous » |
| Web | téléchargement du PDF | téléchargement du PDF |

Annuler la feuille ou la boîte ne fait rien (pas de message d'erreur, pas d'envoi). Sans WhatsApp,
la feuille propose les autres applications.

## Limites à valider sur appareil
Feuille de partage Android/iOS, WhatsApp réel, boîte d'enregistrement macOS/Linux et téléchargement
Safari non essayés ici (Windows bloqué par le Mode développeur, pas de Mac, pas d'appareil).
