# Vocal Karneti — guide Deepgram et matrice OS (P10)

## Principe
Le vocal est une aide pour la **note**, jamais pour le montant. Le client enregistre (UI 36),
envoie l'audio au backend avec consentement, le backend appelle Deepgram Nova-3 `ar-TN`, garde la
transcription brute (`original_transcript`, jamais modifiée) à part de la note corrigée
(`edited_note`), extrait les produits avec le lexique interne (P09), puis le commerçant relit (UI 37).
La saisie manuelle reste toujours possible (micro refusé, plateforme non supportée, quota, réseau).

## Configuration serveur (jamais dans le client, jamais dans Git)
| Variable | Rôle | Défaut |
|---|---|---|
| `DEEPGRAM_API_KEY` | clé serveur ; vide = vocal désactivé (503 `VOICE_UNAVAILABLE`) | vide |
| `DEEPGRAM_URL` | point d'appel | `https://api.deepgram.com/v1/listen` |
| `KARNETI_VOICE_QUOTA` | notes vocales / commerce / mois | 200 |
| `KARNETI_VOICE_BUDGET_SECONDS` | budget global de secondes / mois (toutes boutiques) | 36000 |
| `KARNETI_VOICE_DIR` | dossier privé de l'audio (hors web) | `./data/voice` |

Limites : 10 MiB, 60 s, conservation audio 30 jours (purge quotidienne 03:30, `object_key` mis à null,
`GET /audio` → 410). Appel : `POST {url}?model=nova-3&language=ar-TN&smart_format=false&punctuate=true`,
`Authorization: Token <clé>`, `Content-Type` = type réel détecté par signature (wav/webm/ogg/mp4/mp3/aac).

## Pipeline et erreurs
`POST /voice-notes` (multipart `audio`, `clientVoiceId`, `consent=true`, `durationMs`) → 202, état `UPLOADED`
(file d'attente PostgreSQL `voice_jobs`, bail de 5 min, `FOR UPDATE SKIP LOCKED`). Le worker (toutes les 2 s)
passe `TRANSCRIBING` puis `TRANSCRIBED` ou `FAILED` + `errorCode` :

| Cas fournisseur | Comportement |
|---|---|
| 200 | transcription + items détectés (`TO_REVIEW`) |
| 200 transcription vide | `FAILED EMPTY_TRANSCRIPT`, nouvel essai manuel (`POST /retry`) |
| 429 / 5xx | nouvel essai automatique borné (3 tentatives, 10 s, 20 s…), puis `PROVIDER_UNAVAILABLE` |
| 402 | `PROVIDER_PAYMENT_REQUIRED`, **tous les appels arrêtés** jusqu'au redémarrage du service |
| délai dépassé / réponse illisible | `UNKNOWN_RESULT`, **pas** de nouvel essai automatique (facturation possible) |
| autre 4xx | `AUDIO_REJECTED` |

Quota dépassé → 429 `QUOTA_EXCEEDED` avant tout appel. `PATCH /voice-notes/{id}/review` (version optimiste)
enregistre la note corrigée et les items ; `POST /customers/{id}/credits` accepte `voiceId` (même commerce,
une note vocale = un crédit) et ne lit jamais de montant dans le vocal.

## Test réel (payant, opt-in, jamais en CI)
Avec un enregistrement **consenti** :
```
KARNETI_DEEPGRAM_LIVE=true DEEPGRAM_API_KEY=... KARNETI_VOICE_SAMPLE=/chemin/note.wav \
KARNETI_VOICE_REFERENCE=/chemin/note.txt ./mvnw test -Dtest=DeepgramLiveTest
```
Affiche transcription, confiance, items extraits et WER (texte replié). **Non exécuté ici** : pas de clé
ni de corpus consenti fournis. À faire avant production : mesurer WER et exactitude produit/quantité/unité
sur un corpus tunisien consenti, vérifier les options Deepgram du moment et la politique de données du fournisseur.

## Matrice OS (Flutter)
Enregistrement `record` 7.2.0 en flux PCM 16 bits 16 kHz mono, emballé en WAV côté app (≈ 32 Ko/s,
60 s ≈ 1,9 Mo) ; lecture `audioplayers` 6.8.1 (`BytesSource`).

| OS | Permission | Configuration | Vérifié ici |
|---|---|---|---|
| Android | `RECORD_AUDIO` demandée au premier enregistrement | AndroidManifest (INTERNET, RECORD_AUDIO) | build APK debug ; pas d'appareil |
| iOS | invite système | `NSMicrophoneUsageDescription` (Info.plist) | non (pas de Mac) |
| macOS | invite système | Info.plist + entitlements `device.audio-input`, `network.client` | non (pas de Mac) |
| Windows | réglages confidentialité micro | — | build Windows bloqué (Mode développeur désactivé) |
| Linux | PulseAudio/PipeWire | — | non |
| Web | invite du navigateur (HTTPS requis) | — | `flutter build web` OK |

Si le flux PCM n'est pas supporté ou si le micro est refusé, l'écran propose « Écrire la note ».
Hors ligne (UI 41) : l'audio reste dans l'écran et peut être renvoyé avec le même `clientVoiceId`
(idempotent) ; la file d'attente durable hors ligne arrive avec Drift (P13).
